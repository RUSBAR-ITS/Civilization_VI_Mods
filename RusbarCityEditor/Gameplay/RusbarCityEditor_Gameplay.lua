-- Rusbar City Editor - gameplay context

local MIN_VALUE = -8191;
local MAX_VALUE = 8191;
local PROPERTY_PREFIX = "RUSBAR_CITY_EDITOR_";

local BITS = { 1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096 };
local STATS = {
  "FOOD",
  "PRODUCTION",
  "GOLD",
  "SCIENCE",
  "CULTURE",
  "FAITH",
  "HOUSING",
  "AMENITIES",
  "TRADE_ROUTES"
};

local function NormalizeInteger(value)
  if type(value) ~= "number" then
    return nil;
  end

  if value ~= math.floor(value) or value < MIN_VALUE or value > MAX_VALUE then
    return nil;
  end

  return value;
end

local function GetBuildingType(statCode, signCode, bitValue)
  return "BUILDING_RCE_" .. statCode .. "_" .. signCode .. "_" .. tostring(bitValue);
end

local function WantsBit(value, signCode, bitValue)
  if signCode == "P" and value <= 0 then
    return false;
  end

  if signCode == "N" and value >= 0 then
    return false;
  end

  local magnitude = math.abs(value);
  return math.floor(magnitude / bitValue) % 2 == 1;
end

local function FindCity(playerID, cityID)
  local player = Players[playerID];
  if player == nil or player:GetCities() == nil then
    return nil;
  end

  return player:GetCities():FindID(cityID);
end

local function ValidateRequest(playerID, cityID, requestedValues)
  if type(playerID) ~= "number" or type(cityID) ~= "number" then
    return nil, nil, "LOC_RCE_STATUS_CITY_NOT_FOUND";
  end

  local city = FindCity(playerID, cityID);
  if city == nil or city:GetOwner() ~= playerID then
    return nil, nil, "LOC_RCE_STATUS_CITY_NOT_FOUND";
  end

  if type(requestedValues) ~= "table" then
    return nil, nil, "LOC_RCE_STATUS_INVALID_VALUE";
  end

  local values = {};
  for _, statCode in ipairs(STATS) do
    local value = NormalizeInteger(requestedValues[statCode]);
    if value == nil then
      return nil, nil, "LOC_RCE_STATUS_INVALID_VALUE";
    end
    values[statCode] = value;
  end

  -- Validate every generated database row before changing the city.  If the
  -- database action failed or another mod removed a row, Apply stays atomic.
  for _, statCode in ipairs(STATS) do
    for _, signCode in ipairs({ "P", "N" }) do
      for _, bitValue in ipairs(BITS) do
        local buildingType = GetBuildingType(statCode, signCode, bitValue);
        if GameInfo.Buildings[buildingType] == nil then
          print("Rusbar City Editor: missing building " .. buildingType);
          return nil, nil, "LOC_RCE_STATUS_DATABASE_ERROR";
        end
      end
    end
  end

  return city, values, nil;
end

local function ApplyCityValues(playerID, cityID, requestedValues)
  local city, values, errorTag = ValidateRequest(playerID, cityID, requestedValues);
  if city == nil then
    return false, errorTag;
  end

  local cityBuildings = city:GetBuildings();
  local buildQueue = city:GetBuildQueue();
  local cityPlot = Map.GetPlot(city:GetX(), city:GetY());
  if cityBuildings == nil or buildQueue == nil or cityPlot == nil then
    return false, "LOC_RCE_STATUS_CITY_NOT_FOUND";
  end

  -- Remove obsolete bits first, then add the requested bits.  In particular,
  -- this prevents positive and negative versions of the same bonus coexisting.
  for _, statCode in ipairs(STATS) do
    local value = values[statCode];
    for _, signCode in ipairs({ "P", "N" }) do
      for _, bitValue in ipairs(BITS) do
        local buildingInfo = GameInfo.Buildings[GetBuildingType(statCode, signCode, bitValue)];
        local hasBuilding = cityBuildings:HasBuilding(buildingInfo.Index);
        if hasBuilding and not WantsBit(value, signCode, bitValue) then
          cityBuildings:RemoveBuilding(buildingInfo.Index);
        end
      end
    end
  end

  for _, statCode in ipairs(STATS) do
    local value = values[statCode];
    for _, signCode in ipairs({ "P", "N" }) do
      for _, bitValue in ipairs(BITS) do
        local buildingInfo = GameInfo.Buildings[GetBuildingType(statCode, signCode, bitValue)];
        if WantsBit(value, signCode, bitValue)
            and not cityBuildings:HasBuilding(buildingInfo.Index) then
          buildQueue:CreateIncompleteBuilding(buildingInfo.Index, cityPlot:GetIndex(), 100);
        end
      end
    end

    city:SetProperty(PROPERTY_PREFIX .. statCode, value);
  end

  print("Rusbar City Editor: updated " .. Locale.Lookup(city:GetName()));
  return true, "LOC_RCE_STATUS_APPLIED";
end

local function Initialize()
  ExposedMembers.RusbarCityEditor = ExposedMembers.RusbarCityEditor or {};
  ExposedMembers.RusbarCityEditor.ApplyCityValues = ApplyCityValues;
  ExposedMembers.RusbarCityEditor.MinValue = MIN_VALUE;
  ExposedMembers.RusbarCityEditor.MaxValue = MAX_VALUE;
  print("Rusbar City Editor: gameplay initialized");
end

Initialize();
