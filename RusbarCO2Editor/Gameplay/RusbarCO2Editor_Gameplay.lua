-- Rusbar CO2 Editor - gameplay context

local MAX_ADJUSTMENT = 1000000;
local BITS = {
  1, 2, 4, 8, 16, 32, 64, 128, 256, 512,
  1024, 2048, 4096, 8192, 16384, 32768, 65536,
  131072, 262144, 524288
};

local function NormalizeAdjustment(value)
  if type(value) ~= "number" or value ~= math.floor(value) then
    return nil;
  end

  if value == 0 or math.abs(value) > MAX_ADJUSTMENT then
    return nil;
  end

  return value;
end

local function GetModifierId(modeCode, bitValue)
  return "RCO2_SEQUESTERED_CARBON_" .. modeCode .. "_" .. tostring(bitValue);
end

local function WantsBit(value, bitValue)
  return math.floor(value / bitValue) % 2 == 1;
end

local function AdjustGlobalCO2(playerID, requestedAdjustment)
  if GameClimate == nil or GameClimate.GetTotalCO2Footprint == nil then
    return false, 0, 0, "LOC_RCO2_STATUS_REQUIRES_GS";
  end

  local adjustment = NormalizeAdjustment(requestedAdjustment);
  if adjustment == nil then
    return false, 0, GameClimate.GetTotalCO2Footprint(), "LOC_RCO2_STATUS_INVALID_VALUE";
  end

  local player = Players[playerID];
  if player == nil or not player:IsAlive() then
    return false, 0, GameClimate.GetTotalCO2Footprint(), "LOC_RCO2_STATUS_NO_PLAYER";
  end

  local currentTotal = math.max(0, math.floor(GameClimate.GetTotalCO2Footprint()));
  if adjustment < 0 then
    adjustment = -math.min(math.abs(adjustment), currentTotal);
    if adjustment == 0 then
      return true, 0, currentTotal, "LOC_RCO2_STATUS_ALREADY_ZERO";
    end
  end

  local modeCode = adjustment > 0 and "ADD" or "REMOVE";
  local magnitude = math.abs(adjustment);
  local requiredModifiers = {};

  -- Validate every needed database row before applying any one-shot effect.
  for _, bitValue in ipairs(BITS) do
    if WantsBit(magnitude, bitValue) then
      local modifierId = GetModifierId(modeCode, bitValue);
      if GameInfo.Modifiers[modifierId] == nil then
        print("Rusbar CO2 Editor: missing modifier " .. modifierId);
        return false, 0, currentTotal, "LOC_RCO2_STATUS_DATABASE_ERROR";
      end
      table.insert(requiredModifiers, modifierId);
    end
  end

  for _, modifierId in ipairs(requiredModifiers) do
    player:AttachModifierByID(modifierId);
  end

  local updatedTotal = GameClimate.GetTotalCO2Footprint();
  print("Rusbar CO2 Editor: adjustment " .. tostring(adjustment)
    .. ", total " .. tostring(updatedTotal));
  return true, adjustment, updatedTotal, "LOC_RCO2_STATUS_APPLIED";
end

local function Initialize()
  ExposedMembers.RusbarCO2Editor = ExposedMembers.RusbarCO2Editor or {};
  ExposedMembers.RusbarCO2Editor.AdjustGlobalCO2 = AdjustGlobalCO2;
  ExposedMembers.RusbarCO2Editor.MaxAdjustment = MAX_ADJUSTMENT;
  print("Rusbar CO2 Editor: gameplay initialized");
end

Initialize();
