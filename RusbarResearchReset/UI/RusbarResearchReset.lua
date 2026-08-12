-- Rusbar Research Reset - UI context

include("PopupDialog");

local NO_RESEARCH = -1;
local REFRESH_INTERVAL = 0.5;
local RESET_TECHNOLOGY = 1;
local RESET_CIVIC = 2;
local RESET_BOTH = 3;

local m_isButtonAdded = false;
local m_isInitialized = false;
local m_refreshElapsed = 0;
local m_currentTech = nil;
local m_currentCivic = nil;
local m_nextRequestID = 0;

local function SetStatus(textTag, ...)
  Controls.StatusLabel:SetText(Locale.Lookup(textTag, ...));
end

local function FormatNumber(value)
  return Locale.ToNumber(value or 0, "#,###.##");
end

local function GetLocalPlayer()
  local playerID = Game.GetLocalPlayer();
  if playerID == nil or playerID < 0 then
    return nil, nil;
  end
  return playerID, Players[playerID];
end

local function GetCurrentTechnology(player)
  local techs = player ~= nil and player:GetTechs() or nil;
  if techs == nil then
    return nil;
  end

  local techID = techs:GetResearchingTech();
  if techID == nil or techID < 0 then
    return nil;
  end

  local info = GameInfo.Technologies[techID];
  if info == nil then
    return nil;
  end

  return {
    ID = techID,
    Name = Locale.Lookup(info.Name),
    Progress = math.max(0, techs:GetResearchProgress(techID) or 0),
    Cost = math.max(0, techs:GetResearchCost(techID) or 0)
  };
end

local function GetCurrentCivic(player)
  local culture = player ~= nil and player:GetCulture() or nil;
  if culture == nil then
    return nil;
  end

  local civicID = culture:GetProgressingCivic();
  if civicID == nil or civicID < 0 then
    return nil;
  end

  local info = GameInfo.Civics[civicID];
  if info == nil then
    return nil;
  end

  return {
    ID = civicID,
    Name = Locale.Lookup(info.Name),
    Progress = math.max(0, culture:GetCulturalProgress(civicID) or 0),
    Cost = math.max(0, culture:GetCultureCost(civicID) or 0)
  };
end

local function RefreshResearchData()
  local _, player = GetLocalPlayer();
  m_currentTech = GetCurrentTechnology(player);
  m_currentCivic = GetCurrentCivic(player);

  if m_currentTech == nil then
    Controls.TechNameLabel:SetText(Locale.Lookup("LOC_RRR_NONE_SELECTED"));
    Controls.TechProgressLabel:SetText(Locale.Lookup("LOC_RRR_NO_PROGRESS"));
  else
    Controls.TechNameLabel:SetText(m_currentTech.Name);
    Controls.TechProgressLabel:SetText(Locale.Lookup(
      "LOC_RRR_PROGRESS",
      FormatNumber(m_currentTech.Progress),
      FormatNumber(m_currentTech.Cost)
    ));
  end

  if m_currentCivic == nil then
    Controls.CivicNameLabel:SetText(Locale.Lookup("LOC_RRR_NONE_SELECTED"));
    Controls.CivicProgressLabel:SetText(Locale.Lookup("LOC_RRR_NO_PROGRESS"));
  else
    Controls.CivicNameLabel:SetText(m_currentCivic.Name);
    Controls.CivicProgressLabel:SetText(Locale.Lookup(
      "LOC_RRR_PROGRESS",
      FormatNumber(m_currentCivic.Progress),
      FormatNumber(m_currentCivic.Cost)
    ));
  end

  Controls.ResetTechButton:SetDisabled(m_currentTech == nil);
  Controls.ResetCivicButton:SetDisabled(m_currentCivic == nil);
  Controls.ResetBothButton:SetDisabled(m_currentTech == nil and m_currentCivic == nil);
end

local function ExecuteReset(mode, expectedTechID, expectedCivicID, expectedCivicProgress)
  local playerID = Game.GetLocalPlayer();
  if playerID == nil or playerID < 0 then
    SetStatus("LOC_RRR_STATUS_NO_PLAYER");
    return;
  end

  local gameplayAPI = ExposedMembers.RusbarResearchReset;
  local gameplayEvents = gameplayAPI ~= nil and gameplayAPI.GameEvents or nil;
  local resetEvent = gameplayEvents ~= nil
    and gameplayEvents.RusbarResearchReset_ResetRequest or nil;
  if gameplayAPI == nil or gameplayAPI.Ready ~= true
      or resetEvent == nil or resetEvent.Call == nil then
    SetStatus("LOC_RRR_STATUS_GAMEPLAY_UNAVAILABLE");
    return;
  end

  m_nextRequestID = m_nextRequestID + 1;
  local requestID = m_nextRequestID;
  gameplayAPI.LastResult = nil;

  print("Rusbar Research Reset UI: sending gameplay request "
    .. tostring(requestID) .. ", mode " .. tostring(mode));
  local callOK, callError = pcall(function()
    resetEvent.Call(
      requestID,
      playerID,
      mode,
      expectedTechID,
      expectedCivicID,
      expectedCivicProgress
    );
  end);

  if not callOK then
    print("Rusbar Research Reset UI: request failed: " .. tostring(callError));
    SetStatus("LOC_RRR_STATUS_RUNTIME_ERROR");
    return;
  end

  local result = gameplayAPI.LastResult;
  if result == nil or result.RequestID ~= requestID then
    print("Rusbar Research Reset UI: gameplay returned no result for request "
      .. tostring(requestID));
    SetStatus("LOC_RRR_STATUS_RUNTIME_ERROR");
    return;
  end

  RefreshResearchData();
  if not result.Applied then
    SetStatus(result.MessageTag or "LOC_RRR_STATUS_RUNTIME_ERROR");
    return;
  end

  SetStatus(
    result.MessageTag or "LOC_RRR_STATUS_RESET_COMPLETE",
    FormatNumber(result.FirstValue),
    FormatNumber(result.SecondValue)
  );
end

local function ShowResetConfirmation(mode)
  RefreshResearchData();

  local techID = m_currentTech ~= nil and m_currentTech.ID or NO_RESEARCH;
  local civicID = m_currentCivic ~= nil and m_currentCivic.ID or NO_RESEARCH;
  local civicProgress = m_currentCivic ~= nil and m_currentCivic.Progress or 0;
  local message = nil;
  local resetMode = nil;

  if mode == "TECH" then
    if m_currentTech == nil then
      SetStatus("LOC_RRR_STATUS_NO_TECH");
      return;
    end
    resetMode = RESET_TECHNOLOGY;
    message = Locale.Lookup(
      "LOC_RRR_CONFIRM_TECH",
      m_currentTech.Name,
      FormatNumber(m_currentTech.Progress)
    );
  elseif mode == "CIVIC" then
    if m_currentCivic == nil then
      SetStatus("LOC_RRR_STATUS_NO_CIVIC");
      return;
    end
    resetMode = RESET_CIVIC;
    message = Locale.Lookup(
      "LOC_RRR_CONFIRM_CIVIC",
      m_currentCivic.Name,
      FormatNumber(m_currentCivic.Progress)
    );
  else
    if m_currentTech == nil and m_currentCivic == nil then
      SetStatus("LOC_RRR_STATUS_NO_RESEARCH");
      return;
    end
    resetMode = RESET_BOTH;
    if m_currentTech ~= nil and m_currentCivic ~= nil then
      message = Locale.Lookup(
        "LOC_RRR_CONFIRM_BOTH",
        m_currentTech.Name,
        m_currentCivic.Name
      );
    elseif m_currentTech ~= nil then
      message = Locale.Lookup(
        "LOC_RRR_CONFIRM_TECH",
        m_currentTech.Name,
        FormatNumber(m_currentTech.Progress)
      );
    else
      message = Locale.Lookup(
        "LOC_RRR_CONFIRM_CIVIC",
        m_currentCivic.Name,
        FormatNumber(m_currentCivic.Progress)
      );
    end
  end

  local popup = PopupDialogInGame:new("RusbarResearchResetConfirm");
  popup:ShowYesNoDialog(message, function()
    ExecuteReset(resetMode, techID, civicID, civicProgress);
  end, function() end);
end

local function SetPanelVisible(isVisible)
  Controls.EditorPanel:SetHide(not isVisible);
  if isVisible then
    m_refreshElapsed = 0;
    Controls.StatusLabel:SetText("");
    RefreshResearchData();
  end
end

local function AddButtonToTopPanel()
  if m_isButtonAdded then
    return;
  end

  local rightContents = ContextPtr:LookUpControl("/InGame/TopPanel/RightContents");
  if rightContents ~= nil then
    Controls.LaunchButton:ChangeParent(rightContents);
    rightContents:AddChildAtIndex(Controls.LaunchButton, 3);
    rightContents:CalculateSize();
    rightContents:ReprocessAnchoring();
    m_isButtonAdded = true;
    print("Rusbar Research Reset UI: launch button added to TopPanel");
  else
    print("Rusbar Research Reset UI: TopPanel is not available yet");
  end
end

local function OnUpdate(deltaTime)
  if Controls.EditorPanel:IsHidden() then
    return;
  end

  m_refreshElapsed = m_refreshElapsed + deltaTime;
  if m_refreshElapsed >= REFRESH_INTERVAL then
    m_refreshElapsed = 0;
    RefreshResearchData();
  end
end

local function OnInputHandler(input)
  if input:GetMessageType() == KeyEvents.KeyUp and input:GetKey() == Keys.VK_ESCAPE
      and not Controls.EditorPanel:IsHidden() then
    SetPanelVisible(false);
    return true;
  end
  return false;
end

local function LateInitialize()
  if m_isInitialized then
    AddButtonToTopPanel();
    return;
  end

  Controls.LaunchButton:RegisterCallback(Mouse.eLClick, function()
    print("Rusbar Research Reset UI: launch button clicked");
    SetPanelVisible(Controls.EditorPanel:IsHidden());
  end);
  Controls.CloseButton:RegisterCallback(Mouse.eLClick, function()
    SetPanelVisible(false);
  end);
  Controls.RefreshButton:RegisterCallback(Mouse.eLClick, RefreshResearchData);
  Controls.ResetTechButton:RegisterCallback(Mouse.eLClick, function()
    ShowResetConfirmation("TECH");
  end);
  Controls.ResetCivicButton:RegisterCallback(Mouse.eLClick, function()
    ShowResetConfirmation("CIVIC");
  end);
  Controls.ResetBothButton:RegisterCallback(Mouse.eLClick, function()
    ShowResetConfirmation("BOTH");
  end);

  ContextPtr:SetInputHandler(OnInputHandler, true);
  ContextPtr:SetUpdate(OnUpdate);
  ContextPtr:SetHide(false);
  Events.ResearchChanged.Add(RefreshResearchData);
  Events.ResearchQueueChanged.Add(RefreshResearchData);
  Events.CivicChanged.Add(RefreshResearchData);
  Events.CivicQueueChanged.Add(RefreshResearchData);

  m_isInitialized = true;
  AddButtonToTopPanel();
  RefreshResearchData();
  print("Rusbar Research Reset: UI initialized");
end

local function OnGameViewReady()
  LateInitialize();
end

local function Initialize()
  Events.LoadGameViewStateDone.Add(OnGameViewReady);
  Events.LoadScreenClose.Add(OnGameViewReady);
  print("Rusbar Research Reset UI: waiting for game view");
end

Initialize();
