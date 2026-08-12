-- Rusbar Research Reset - gameplay context

local NO_RESEARCH = -1;
local RESET_TECHNOLOGY = 1;
local RESET_CIVIC = 2;
local RESET_BOTH = 3;

local function GetPlayer(playerID)
  if type(playerID) ~= "number" then
    return nil;
  end

  local player = Players[playerID];
  if player == nil or not player:IsAlive() then
    return nil;
  end

  return player;
end

local function NormalizeResearchID(researchID)
  if type(researchID) ~= "number" or researchID < 0 then
    return NO_RESEARCH;
  end
  return researchID;
end

local function NormalizeProgress(progress)
  if type(progress) ~= "number" or progress ~= progress then
    return nil;
  end
  return math.max(0, progress);
end

local function GetCurrentTechnologyID(player)
  local techs = player:GetTechs();
  if techs == nil then
    return NO_RESEARCH, nil;
  end
  return NormalizeResearchID(techs:GetResearchingTech()), techs;
end

local function GetCurrentCivicID(player)
  local culture = player:GetCulture();
  if culture == nil then
    return NO_RESEARCH, nil;
  end
  return NormalizeResearchID(culture:GetProgressingCivic()), culture;
end

local function ResetTechnology(techs, techID)
  local oldProgress = math.max(0, techs:GetResearchProgress(techID) or 0);
  techs:SetResearchProgress(techID, 0);

  local newProgress = techs:GetResearchProgress(techID) or 0;
  if newProgress ~= 0 then
    print("Rusbar Research Reset: technology reset verification failed for "
      .. tostring(techID) .. ", progress " .. tostring(newProgress));
    return false, oldProgress;
  end

  local techInfo = GameInfo.Technologies[techID];
  local techType = techInfo ~= nil and techInfo.TechnologyType or tostring(techID);
  print("Rusbar Research Reset: technology " .. techType
    .. " reset from " .. tostring(oldProgress) .. " to 0");
  return true, oldProgress;
end

local function ResetCivic(culture, civicID, expectedProgress)
  local oldProgress = NormalizeProgress(expectedProgress);
  if oldProgress == nil then
    print("Rusbar Research Reset: invalid civic progress "
      .. tostring(expectedProgress));
    return false, 0;
  end

  -- The gameplay PlayerCulture object exposes the mutator but not the progress
  -- getter.  The UI reads the value immediately before sending this request.
  if oldProgress > 0 then
    culture:ChangeCurrentCulturalProgress(-oldProgress);
  end

  local civicInfo = GameInfo.Civics[civicID];
  local civicType = civicInfo ~= nil and civicInfo.CivicType or tostring(civicID);
  print("Rusbar Research Reset: civic " .. civicType
    .. " reset from " .. tostring(oldProgress) .. " to 0");
  return true, oldProgress;
end

local function ResetCurrentTechnology(playerID, expectedTechID)
  local player = GetPlayer(playerID);
  if player == nil then
    return false, "LOC_RRR_STATUS_NO_PLAYER", 0, 0;
  end

  local techID, techs = GetCurrentTechnologyID(player);
  if techs == nil then
    return false, "LOC_RRR_STATUS_RUNTIME_ERROR", 0, 0;
  end
  if techID ~= NormalizeResearchID(expectedTechID) then
    return false, "LOC_RRR_STATUS_SELECTION_CHANGED", 0, 0;
  end
  if techID == NO_RESEARCH then
    return false, "LOC_RRR_STATUS_NO_TECH", 0, 0;
  end

  local resetOK, oldProgress = ResetTechnology(techs, techID);
  if not resetOK then
    return false, "LOC_RRR_STATUS_RUNTIME_ERROR", oldProgress, 0;
  end
  if oldProgress == 0 then
    return true, "LOC_RRR_STATUS_TECH_ALREADY_ZERO", 0, 0;
  end
  return true, "LOC_RRR_STATUS_TECH_RESET", oldProgress, 0;
end

local function ResetCurrentCivic(playerID, _, expectedCivicID, expectedCivicProgress)
  local player = GetPlayer(playerID);
  if player == nil then
    return false, "LOC_RRR_STATUS_NO_PLAYER", 0, 0;
  end

  local civicID, culture = GetCurrentCivicID(player);
  if culture == nil then
    return false, "LOC_RRR_STATUS_RUNTIME_ERROR", 0, 0;
  end
  if civicID ~= NormalizeResearchID(expectedCivicID) then
    return false, "LOC_RRR_STATUS_SELECTION_CHANGED", 0, 0;
  end
  if civicID == NO_RESEARCH then
    return false, "LOC_RRR_STATUS_NO_CIVIC", 0, 0;
  end

  local resetOK, oldProgress = ResetCivic(culture, civicID, expectedCivicProgress);
  if not resetOK then
    return false, "LOC_RRR_STATUS_RUNTIME_ERROR", oldProgress, 0;
  end
  if oldProgress == 0 then
    return true, "LOC_RRR_STATUS_CIVIC_ALREADY_ZERO", 0, 0;
  end
  return true, "LOC_RRR_STATUS_CIVIC_RESET", oldProgress, 0;
end

local function ResetBoth(playerID, expectedTechID, expectedCivicID, expectedCivicProgress)
  local player = GetPlayer(playerID);
  if player == nil then
    return false, "LOC_RRR_STATUS_NO_PLAYER", 0, 0;
  end

  local techID, techs = GetCurrentTechnologyID(player);
  local civicID, culture = GetCurrentCivicID(player);
  if techs == nil or culture == nil then
    return false, "LOC_RRR_STATUS_RUNTIME_ERROR", 0, 0;
  end
  if techID ~= NormalizeResearchID(expectedTechID)
      or civicID ~= NormalizeResearchID(expectedCivicID) then
    return false, "LOC_RRR_STATUS_SELECTION_CHANGED", 0, 0;
  end
  if techID == NO_RESEARCH and civicID == NO_RESEARCH then
    return false, "LOC_RRR_STATUS_NO_RESEARCH", 0, 0;
  end

  local techProgress = 0;
  local civicProgress = 0;

  if techID ~= NO_RESEARCH then
    local techOK;
    techOK, techProgress = ResetTechnology(techs, techID);
    if not techOK then
      return false, "LOC_RRR_STATUS_RUNTIME_ERROR", techProgress, 0;
    end
  end

  if civicID ~= NO_RESEARCH then
    local civicCallOK, civicOK;
    civicCallOK, civicOK, civicProgress = pcall(
      ResetCivic,
      culture,
      civicID,
      expectedCivicProgress
    );
    if not civicCallOK or not civicOK then
      -- Keep the combined operation atomic if the second reset unexpectedly
      -- fails after the technology was already changed.
      if techID ~= NO_RESEARCH then
        techs:SetResearchProgress(techID, techProgress);
        print("Rusbar Research Reset: restored technology progress after civic reset failure");
      end
      if not civicCallOK then
        print("Rusbar Research Reset: civic reset failed: " .. tostring(civicOK));
        civicProgress = 0;
      end
      return false, "LOC_RRR_STATUS_RUNTIME_ERROR", techProgress, civicProgress or 0;
    end
  end

  if techID == NO_RESEARCH then
    if civicProgress == 0 then
      return true, "LOC_RRR_STATUS_CIVIC_ALREADY_ZERO", 0, 0;
    end
    return true, "LOC_RRR_STATUS_CIVIC_RESET", civicProgress, 0;
  end
  if civicID == NO_RESEARCH then
    if techProgress == 0 then
      return true, "LOC_RRR_STATUS_TECH_ALREADY_ZERO", 0, 0;
    end
    return true, "LOC_RRR_STATUS_TECH_RESET", techProgress, 0;
  end
  if techProgress == 0 and civicProgress == 0 then
    return true, "LOC_RRR_STATUS_BOTH_ALREADY_ZERO", 0, 0;
  end
  return true, "LOC_RRR_STATUS_BOTH_RESET", techProgress, civicProgress;
end

local function PublishResult(requestID, applied, messageTag, firstValue, secondValue)
  local api = ExposedMembers.RusbarResearchReset;
  if api == nil then
    return;
  end

  api.LastResult = {
    RequestID = requestID,
    Applied = applied == true,
    MessageTag = messageTag or "LOC_RRR_STATUS_RUNTIME_ERROR",
    FirstValue = firstValue or 0,
    SecondValue = secondValue or 0
  };
end

local function OnResetRequest(
    requestID,
    playerID,
    mode,
    expectedTechID,
    expectedCivicID,
    expectedCivicProgress)
  local resetFunction = nil;
  if mode == RESET_TECHNOLOGY then
    resetFunction = ResetCurrentTechnology;
  elseif mode == RESET_CIVIC then
    resetFunction = ResetCurrentCivic;
  elseif mode == RESET_BOTH then
    resetFunction = ResetBoth;
  end

  if resetFunction == nil then
    print("Rusbar Research Reset: unknown reset mode " .. tostring(mode));
    PublishResult(requestID, false, "LOC_RRR_STATUS_RUNTIME_ERROR", 0, 0);
    return;
  end

  -- GameEvents invokes this handler in the gameplay Lua state.  This matters
  -- for PlayerCulture: its mutation API is not available in the UI Lua state.
  local callOK, applied, messageTag, firstValue, secondValue = pcall(
    resetFunction,
    playerID,
    expectedTechID,
    expectedCivicID,
    expectedCivicProgress
  );

  if not callOK then
    print("Rusbar Research Reset: gameplay reset failed: " .. tostring(applied));
    PublishResult(requestID, false, "LOC_RRR_STATUS_RUNTIME_ERROR", 0, 0);
    return;
  end

  PublishResult(requestID, applied, messageTag, firstValue, secondValue);
end

local function Initialize()
  ExposedMembers.RusbarResearchReset = ExposedMembers.RusbarResearchReset or {};
  ExposedMembers.RusbarResearchReset.GameEvents = GameEvents;
  ExposedMembers.RusbarResearchReset.LastResult = nil;
  ExposedMembers.RusbarResearchReset.Ready = true;

  GameEvents.RusbarResearchReset_ResetRequest.Add(OnResetRequest);
  print("Rusbar Research Reset: gameplay initialized");
end

Initialize();
