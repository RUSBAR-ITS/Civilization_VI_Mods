-- Rusbar CO2 Editor - UI context

local MAX_ADJUSTMENT = 1000000;
local m_isButtonAdded = false;
local m_isInitialized = false;
local m_refreshElapsed = 0;

local function SetStatus(textTag, ...)
  Controls.StatusLabel:SetText(Locale.Lookup(textTag, ...));
end

local function GetTotalCO2()
  if GameClimate == nil or GameClimate.GetTotalCO2Footprint == nil then
    return nil;
  end
  return GameClimate.GetTotalCO2Footprint();
end

local function RefreshTotal()
  local total = GetTotalCO2();
  if total == nil then
    Controls.TotalValue:SetText("--");
    SetStatus("LOC_RCO2_STATUS_REQUIRES_GS");
    return;
  end

  Controls.TotalValue:SetText(Locale.ToNumber(total, "#,###"));
end

local function ParseCustomAmount()
  local text = Controls.CustomAmountInput:GetText() or "";
  local matched = string.match(text, "^%s*(%d+)%s*$");
  if matched == nil then
    return nil;
  end

  local amount = tonumber(matched);
  if amount == nil or amount ~= math.floor(amount)
      or amount < 1 or amount > MAX_ADJUSTMENT then
    return nil;
  end
  return amount;
end

local function AdjustBy(adjustment)
  print("Rusbar CO2 Editor UI: adjustment requested: " .. tostring(adjustment));

  local playerID = Game.GetLocalPlayer();
  if playerID == nil or playerID < 0 then
    SetStatus("LOC_RCO2_STATUS_NO_PLAYER");
    return;
  end

  local gameplayAPI = ExposedMembers.RusbarCO2Editor;
  if gameplayAPI == nil or gameplayAPI.AdjustGlobalCO2 == nil then
    SetStatus("LOC_RCO2_STATUS_GAMEPLAY_UNAVAILABLE");
    return;
  end

  local callOK, applied, actualAdjustment, updatedTotal, messageTag = pcall(
    gameplayAPI.AdjustGlobalCO2,
    playerID,
    adjustment
  );

  if not callOK then
    print("Rusbar CO2 Editor UI: adjustment failed: " .. tostring(applied));
    SetStatus("LOC_RCO2_STATUS_RUNTIME_ERROR");
    return;
  end

  if not applied then
    SetStatus(messageTag or "LOC_RCO2_STATUS_RUNTIME_ERROR");
    RefreshTotal();
    return;
  end

  RefreshTotal();
  if actualAdjustment == 0 then
    SetStatus(messageTag or "LOC_RCO2_STATUS_ALREADY_ZERO");
  else
    SetStatus(
      "LOC_RCO2_STATUS_APPLIED",
      Locale.ToNumber(actualAdjustment, "+#,###;-#,###"),
      Locale.ToNumber(updatedTotal, "#,###")
    );
  end
end

local function AdjustCustom(sign)
  local amount = ParseCustomAmount();
  if amount == nil then
    SetStatus("LOC_RCO2_STATUS_INVALID_FIELD", MAX_ADJUSTMENT);
    return;
  end
  AdjustBy(amount * sign);
end

local function SetPanelVisible(isVisible)
  Controls.EditorPanel:SetHide(not isVisible);
  if isVisible then
    m_refreshElapsed = 0;
    Controls.StatusLabel:SetText("");
    RefreshTotal();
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
    print("Rusbar CO2 Editor UI: launch button added to TopPanel");
  else
    print("Rusbar CO2 Editor UI: TopPanel is not available yet");
  end
end

local function OnUpdate(deltaTime)
  if Controls.EditorPanel:IsHidden() then
    return;
  end

  m_refreshElapsed = m_refreshElapsed + deltaTime;
  if m_refreshElapsed >= 1 then
    m_refreshElapsed = 0;
    RefreshTotal();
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

  Controls.CustomAmountInput:SetText("50");

  Controls.LaunchButton:RegisterCallback(Mouse.eLClick, function()
    print("Rusbar CO2 Editor UI: launch button clicked");
    SetPanelVisible(Controls.EditorPanel:IsHidden());
  end);
  Controls.CloseButton:RegisterCallback(Mouse.eLClick, function()
    print("Rusbar CO2 Editor UI: close button clicked");
    SetPanelVisible(false);
  end);
  Controls.RefreshButton:RegisterCallback(Mouse.eLClick, RefreshTotal);

  Controls.Remove500Button:RegisterCallback(Mouse.eLClick, function() AdjustBy(-500); end);
  Controls.Remove100Button:RegisterCallback(Mouse.eLClick, function() AdjustBy(-100); end);
  Controls.Remove50Button:RegisterCallback(Mouse.eLClick, function() AdjustBy(-50); end);
  Controls.Add50Button:RegisterCallback(Mouse.eLClick, function() AdjustBy(50); end);
  Controls.Add100Button:RegisterCallback(Mouse.eLClick, function() AdjustBy(100); end);
  Controls.Add500Button:RegisterCallback(Mouse.eLClick, function() AdjustBy(500); end);
  Controls.CustomRemoveButton:RegisterCallback(Mouse.eLClick, function() AdjustCustom(-1); end);
  Controls.CustomAddButton:RegisterCallback(Mouse.eLClick, function() AdjustCustom(1); end);

  ContextPtr:SetInputHandler(OnInputHandler, true);
  ContextPtr:SetUpdate(OnUpdate);
  ContextPtr:SetHide(false);

  m_isInitialized = true;
  AddButtonToTopPanel();
  RefreshTotal();
  print("Rusbar CO2 Editor: UI initialized");
end

local function OnGameViewReady()
  LateInitialize();
end

local function Initialize()
  Events.LoadGameViewStateDone.Add(OnGameViewReady);
  Events.LoadScreenClose.Add(OnGameViewReady);
  print("Rusbar CO2 Editor UI: waiting for game view");
end

Initialize();
