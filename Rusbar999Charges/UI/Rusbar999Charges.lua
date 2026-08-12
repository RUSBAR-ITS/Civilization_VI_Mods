-- Rusbar: 999 Charges - UI context

local MISSIONARY_TYPE = "UNIT_MISSIONARY";
local CRASSUS_TYPE = "GREAT_PERSON_INDIVIDUAL_MARCUS_LICINIUS_CRASSUS";
local UNIT_KIND_NONE = 0;
local UNIT_KIND_MISSIONARY = 1;
local UNIT_KIND_CRASSUS = 2;

local missionaryInfo = GameInfo.Units[MISSIONARY_TYPE];
local crassusInfo = GameInfo.GreatPersonIndividuals[CRASSUS_TYPE];
local missionaryIndex = missionaryInfo ~= nil and missionaryInfo.Index or -1;
local crassusIndex = crassusInfo ~= nil and crassusInfo.Index or -1;

local m_isButtonAdded = false;
local m_isInitialized = false;
local m_nextRequestID = 0;

local function AddButtonToTopPanel()
  if m_isButtonAdded then
    return;
  end

  local rightContents = ContextPtr:LookUpControl("/InGame/TopPanel/RightContents");
  if rightContents ~= nil then
    Controls.RestoreButton:ChangeParent(rightContents);
    rightContents:AddChildAtIndex(Controls.RestoreButton, 3);
    rightContents:CalculateSize();
    rightContents:ReprocessAnchoring();
    m_isButtonAdded = true;
    print("Rusbar 999 Charges UI: restore button added to TopPanel");
  else
    print("Rusbar 999 Charges UI: TopPanel is not available yet");
  end
end

local function GetUnitRestoreData(unit)
  if unit == nil then
    return UNIT_KIND_NONE, 0, 0, 0;
  end

  if missionaryIndex >= 0 and unit:GetType() == missionaryIndex then
    return UNIT_KIND_MISSIONARY,
      unit:GetSpreadCharges() or 0,
      unit:GetReligiousStrength() or 0,
      0;
  end

  if crassusIndex >= 0 then
    local greatPerson = unit:GetGreatPerson();
    if greatPerson ~= nil and greatPerson:GetIndividual() == crassusIndex then
      return UNIT_KIND_CRASSUS, 0, 0,
        greatPerson:GetActionCharges() or 0;
    end
  end

  return UNIT_KIND_NONE, 0, 0, 0;
end

local function RequestRestoreUnit(
    playerID,
    unitID,
    currentSpreadCharges,
    currentReligiousStrength,
    currentActionCharges)
  local gameplayAPI = ExposedMembers.Rusbar999Charges;
  local gameplayEvents = gameplayAPI ~= nil and gameplayAPI.GameEvents or nil;
  local restoreEvent = gameplayEvents ~= nil
    and gameplayEvents.Rusbar999Charges_RestoreUnitRequest or nil;
  if gameplayAPI == nil or gameplayAPI.Ready ~= true
      or restoreEvent == nil or restoreEvent.Call == nil then
    return false, UNIT_KIND_NONE, false;
  end

  m_nextRequestID = m_nextRequestID + 1;
  local requestID = m_nextRequestID;
  gameplayAPI.LastResult = nil;

  local callOK, callError = pcall(function()
    restoreEvent.Call(
      requestID,
      playerID,
      unitID,
      currentSpreadCharges,
      currentReligiousStrength,
      currentActionCharges
    );
  end);
  if not callOK then
    print("Rusbar 999 Charges UI: request failed: " .. tostring(callError));
    return false, UNIT_KIND_NONE, false;
  end

  local result = gameplayAPI.LastResult;
  if result == nil or result.RequestID ~= requestID then
    print("Rusbar 999 Charges UI: gameplay returned no result for request "
      .. tostring(requestID));
    return false, UNIT_KIND_NONE, false;
  end

  return result.Applied == true,
    result.UnitKind or UNIT_KIND_NONE,
    result.Changed == true;
end

local function RestoreUnit(playerID, unit)
  local dataOK, unitKind, currentSpreadCharges,
    currentReligiousStrength, currentActionCharges = pcall(
      GetUnitRestoreData,
      unit
    );
  if not dataOK then
    print("Rusbar 999 Charges UI: could not inspect unit: "
      .. tostring(unitKind));
    return false, UNIT_KIND_NONE, false;
  end
  if unitKind == UNIT_KIND_NONE then
    return true, UNIT_KIND_NONE, false;
  end

  local applied, resultKind, changed = RequestRestoreUnit(
    playerID,
    unit:GetID(),
    currentSpreadCharges,
    currentReligiousStrength,
    currentActionCharges
  );
  if resultKind == UNIT_KIND_NONE then
    resultKind = unitKind;
  end
  return applied, resultKind, changed;
end

local function RestoreCharges(isAutomatic)
  local playerID = Game.GetLocalPlayer();
  if playerID == nil or playerID < 0 then
    if not isAutomatic then
      Controls.RestoreButton:SetToolTipString(
        Locale.Lookup("LOC_R999_RESTORE_ERROR")
      );
    end
    return;
  end

  local player = Players[playerID];
  local units = player ~= nil and player:GetUnits() or nil;
  if units == nil then
    return;
  end

  local missionaryCount = 0;
  local crassusCount = 0;
  local restoredCount = 0;
  local failedCount = 0;

  for _, unit in units:Members() do
    local applied, unitKind, changed = RestoreUnit(playerID, unit);
    if unitKind == UNIT_KIND_MISSIONARY then
      missionaryCount = missionaryCount + 1;
    elseif unitKind == UNIT_KIND_CRASSUS then
      crassusCount = crassusCount + 1;
    end

    if unitKind ~= UNIT_KIND_NONE and not applied then
      failedCount = failedCount + 1;
    elseif changed then
      restoredCount = restoredCount + 1;
    end
  end

  if failedCount > 0 then
    print("Rusbar 999 Charges UI: restore failed for "
      .. tostring(failedCount) .. " units");
    if not isAutomatic then
      Controls.RestoreButton:SetToolTipString(
        Locale.Lookup("LOC_R999_RESTORE_ERROR")
      );
    end
    return;
  end

  print("Rusbar 999 Charges UI: checked " .. tostring(missionaryCount)
    .. " Missionaries and " .. tostring(crassusCount)
    .. " Crassus units; restored " .. tostring(restoredCount));
  if isAutomatic then
    return;
  end

  if missionaryCount == 0 and crassusCount == 0 then
    Controls.RestoreButton:SetToolTipString(
      Locale.Lookup("LOC_R999_RESTORE_NONE")
    );
    UI.PlaySound("Play_UI_Click");
    return;
  end

  Controls.RestoreButton:SetToolTipString(Locale.Lookup(
    "LOC_R999_RESTORE_RESULT",
    missionaryCount,
    crassusCount,
    restoredCount
  ));
  UI.PlaySound("Confirm_Bed_Positive");
end

local function OnUnitAddedToMap(playerID, unitID)
  if not m_isInitialized or playerID ~= Game.GetLocalPlayer() then
    return;
  end

  local applied, unitKind = RestoreUnit(
    playerID,
    UnitManager.GetUnit(playerID, unitID)
  );
  if unitKind ~= UNIT_KIND_NONE and not applied then
    print("Rusbar 999 Charges UI: automatic restore failed for unit "
      .. tostring(unitID));
  end
end

local function LateInitialize()
  if m_isInitialized then
    AddButtonToTopPanel();
    return;
  end

  Controls.RestoreButton:RegisterCallback(Mouse.eLClick, function()
    RestoreCharges(false);
  end);
  Controls.RestoreButton:RegisterCallback(Mouse.eMouseEnter, function()
    UI.PlaySound("Main_Menu_Mouse_Over");
  end);

  ContextPtr:SetHide(false);
  Events.UnitAddedToMap.Add(OnUnitAddedToMap);
  m_isInitialized = true;
  AddButtonToTopPanel();
  RestoreCharges(true);
  print("Rusbar 999 Charges: UI initialized");
end

local function Initialize()
  Events.LoadGameViewStateDone.Add(LateInitialize);
  Events.LoadScreenClose.Add(LateInitialize);
  print("Rusbar 999 Charges UI: waiting for game view");
end

Initialize();
