-- Rusbar: 999 Charges - gameplay context

local TARGET_CHARGES = 999;
local TARGET_RELIGIOUS_STRENGTH = 10000;

local MISSIONARY_TYPE = "UNIT_MISSIONARY";
local CRASSUS_TYPE = "GREAT_PERSON_INDIVIDUAL_MARCUS_LICINIUS_CRASSUS";
local UNIT_KIND_NONE = 0;
local UNIT_KIND_MISSIONARY = 1;
local UNIT_KIND_CRASSUS = 2;

local missionaryIndex = -1;
local crassusIndex = -1;

local function ResolveDatabaseIndices()
  local missionaryInfo = GameInfo.Units[MISSIONARY_TYPE];
  if missionaryInfo ~= nil then
    missionaryIndex = missionaryInfo.Index;
  end

  local crassusInfo = GameInfo.GreatPersonIndividuals[CRASSUS_TYPE];
  if crassusInfo ~= nil then
    crassusIndex = crassusInfo.Index;
  end
end

local function NormalizeCurrentValue(value)
  if type(value) ~= "number" or value ~= value or value < 0 then
    return nil;
  end
  return value;
end

local function InvokeUnitMutation(unit, component, componentName, methodName, value)
  local componentMethod = component ~= nil and component[methodName] or nil;
  if type(componentMethod) == "function" then
    componentMethod(component, value);
    return componentName;
  end

  local unitMethod = unit ~= nil and unit[methodName] or nil;
  if type(unitMethod) == "function" then
    unitMethod(unit, value);
    return "Unit";
  end

  local managerMethod = UnitManager ~= nil and UnitManager[methodName] or nil;
  if type(managerMethod) == "function" then
    managerMethod(unit, value);
    return "UnitManager";
  end

  error("gameplay mutation is unavailable on " .. tostring(componentName)
    .. ", Unit and UnitManager: " .. tostring(methodName));
end

local function PublishResult(requestID, applied, unitKind, changed)
  local api = ExposedMembers.Rusbar999Charges;
  if api == nil then
    return;
  end

  api.LastResult = {
    RequestID = requestID,
    Applied = applied == true,
    UnitKind = unitKind or UNIT_KIND_NONE,
    Changed = changed == true
  };
end

local function RestoreMissionary(unit, currentCharges, currentStrength)
  currentCharges = NormalizeCurrentValue(currentCharges);
  currentStrength = NormalizeCurrentValue(currentStrength);
  if currentCharges == nil or currentStrength == nil then
    return false, false;
  end

  local unitReligion = unit:GetReligion();
  if unitReligion == nil then
    return false, false;
  end

  local changed = false;
  if currentCharges ~= TARGET_CHARGES then
    local mutationTarget = InvokeUnitMutation(
      unit,
      unitReligion,
      "Unit::Religion",
      "ChangeSpreadCharges",
      TARGET_CHARGES - currentCharges
    );
    print("Rusbar 999 Charges: ChangeSpreadCharges used " .. mutationTarget);
    changed = true;
  end
  if currentStrength ~= TARGET_RELIGIOUS_STRENGTH then
    local mutationTarget = InvokeUnitMutation(
      unit,
      unitReligion,
      "Unit::Religion",
      "ChangeReligiousStrength",
      TARGET_RELIGIOUS_STRENGTH - currentStrength
    );
    print("Rusbar 999 Charges: ChangeReligiousStrength used " .. mutationTarget);
    changed = true;
  end

  print("Rusbar 999 Charges: Missionary " .. tostring(unit:GetID())
    .. " restored from " .. tostring(currentCharges) .. " to "
    .. tostring(TARGET_CHARGES) .. " charges and from "
    .. tostring(currentStrength) .. " to "
    .. tostring(TARGET_RELIGIOUS_STRENGTH) .. " religious strength");
  return true, changed;
end

local function RestoreCrassus(unit, currentActionCharges)
  currentActionCharges = NormalizeCurrentValue(currentActionCharges);
  if currentActionCharges == nil then
    return false, false;
  end

  local changed = currentActionCharges ~= TARGET_CHARGES;
  if changed then
    local greatPerson = unit:GetGreatPerson();
    local mutationTarget = InvokeUnitMutation(
      unit,
      greatPerson,
      "Unit::GreatPerson",
      "SetActionCharges",
      TARGET_CHARGES
    );
    print("Rusbar 999 Charges: SetActionCharges used " .. mutationTarget);
  end

  print("Rusbar 999 Charges: Marcus Licinius Crassus "
    .. tostring(unit:GetID()) .. " restored from "
    .. tostring(currentActionCharges) .. " to "
    .. tostring(TARGET_CHARGES) .. " action charges");
  return true, changed;
end

local function RestoreRequestedUnit(
    playerID,
    unitID,
    currentSpreadCharges,
    currentReligiousStrength,
    currentActionCharges)
  if type(playerID) ~= "number" or type(unitID) ~= "number" then
    return false, UNIT_KIND_NONE, false;
  end

  local player = Players[playerID];
  if player == nil or not player:IsAlive() or not player:IsHuman() then
    return false, UNIT_KIND_NONE, false;
  end

  local unit = UnitManager.GetUnit(playerID, unitID);
  if unit == nil then
    return false, UNIT_KIND_NONE, false;
  end

  if missionaryIndex >= 0 and unit:GetType() == missionaryIndex then
    local applied, changed = RestoreMissionary(
      unit,
      currentSpreadCharges,
      currentReligiousStrength
    );
    return applied, UNIT_KIND_MISSIONARY, changed;
  end

  if crassusIndex >= 0 then
    local greatPerson = unit:GetGreatPerson();
    if greatPerson ~= nil and greatPerson:GetIndividual() == crassusIndex then
      local applied, changed = RestoreCrassus(unit, currentActionCharges);
      return applied, UNIT_KIND_CRASSUS, changed;
    end
  end

  return false, UNIT_KIND_NONE, false;
end

local function OnRestoreUnitRequest(
    requestID,
    playerID,
    unitID,
    currentSpreadCharges,
    currentReligiousStrength,
    currentActionCharges)
  local callOK, applied, unitKind, changed = pcall(
    RestoreRequestedUnit,
    playerID,
    unitID,
    currentSpreadCharges,
    currentReligiousStrength,
    currentActionCharges
  );

  if not callOK then
    print("Rusbar 999 Charges: restore request failed: " .. tostring(applied));
    PublishResult(requestID, false, UNIT_KIND_NONE, false);
    return;
  end

  PublishResult(requestID, applied, unitKind, changed);
end

local function Initialize()
  ResolveDatabaseIndices();

  ExposedMembers.Rusbar999Charges = ExposedMembers.Rusbar999Charges or {};
  ExposedMembers.Rusbar999Charges.GameEvents = GameEvents;
  ExposedMembers.Rusbar999Charges.LastResult = nil;
  ExposedMembers.Rusbar999Charges.Ready = missionaryIndex >= 0
    and crassusIndex >= 0;
  ExposedMembers.Rusbar999Charges.TargetCharges = TARGET_CHARGES;
  ExposedMembers.Rusbar999Charges.TargetReligiousStrength =
    TARGET_RELIGIOUS_STRENGTH;

  GameEvents.Rusbar999Charges_RestoreUnitRequest.Add(OnRestoreUnitRequest);
  print("Rusbar 999 Charges: gameplay initialized");
end

Initialize();
