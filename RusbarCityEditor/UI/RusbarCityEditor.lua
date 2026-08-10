-- Rusbar City Editor - UI context

local MIN_VALUE = -8191;
local MAX_VALUE = 8191;
local PROPERTY_PREFIX = "RUSBAR_CITY_EDITOR_";

local STATS = {
  { Code = "FOOD",       Control = Controls.FoodInput,       Label = "LOC_RCE_FOOD" },
  { Code = "PRODUCTION", Control = Controls.ProductionInput, Label = "LOC_RCE_PRODUCTION" },
  { Code = "GOLD",       Control = Controls.GoldInput,       Label = "LOC_RCE_GOLD" },
  { Code = "SCIENCE",    Control = Controls.ScienceInput,    Label = "LOC_RCE_SCIENCE" },
  { Code = "CULTURE",    Control = Controls.CultureInput,    Label = "LOC_RCE_CULTURE" },
  { Code = "FAITH",      Control = Controls.FaithInput,      Label = "LOC_RCE_FAITH" },
  { Code = "HOUSING",    Control = Controls.HousingInput,    Label = "LOC_RCE_HOUSING" },
  { Code = "AMENITIES",  Control = Controls.AmenitiesInput,  Label = "LOC_RCE_AMENITIES" },
  { Code = "TRADE_ROUTES", Control = Controls.TradeRoutesInput, Label = "LOC_RCE_TRADE_ROUTES" }
};

local m_isButtonAdded = false;
local m_isInitialized = false;
local m_selectedCityID = nil;

local function SetStatus(textTag, ...)
  Controls.StatusLabel:SetText(Locale.Lookup(textTag, ...));
end

local function GetLocalPlayer()
  local playerID = Game.GetLocalPlayer();
  if playerID == nil or playerID < 0 then
    return nil, nil;
  end

  return playerID, Players[playerID];
end

local function FindLocalCity(cityID)
  local playerID, player = GetLocalPlayer();
  if player == nil or player:GetCities() == nil or cityID == nil then
    return playerID, nil;
  end

  return playerID, player:GetCities():FindID(cityID);
end

local function SetPullDownCaption(city)
  if city == nil then
    Controls.CityPullDown:GetButton():SetText(Locale.Lookup("LOC_RCE_NO_CITY"));
  else
    Controls.CityPullDown:GetButton():SetText(Locale.Lookup(city:GetName()));
  end
end

local function LoadCityValues()
  local _, city = FindLocalCity(m_selectedCityID);
  SetPullDownCaption(city);

  if city == nil then
    for _, stat in ipairs(STATS) do
      stat.Control:SetText("0");
    end
    SetStatus("LOC_RCE_STATUS_NO_CITY");
    return;
  end

  for _, stat in ipairs(STATS) do
    local value = city:GetProperty(PROPERTY_PREFIX .. stat.Code);
    if type(value) ~= "number" then
      value = 0;
    end
    stat.Control:SetText(tostring(value));
  end

  Controls.StatusLabel:SetText("");
end

local function RefreshCityList(preferredCityID)
  local _, player = GetLocalPlayer();
  local cities = {};

  Controls.CityPullDown:ClearEntries();

  if player ~= nil and player:GetCities() ~= nil then
    for _, city in player:GetCities():Members() do
      table.insert(cities, {
        ID = city:GetID(),
        Name = Locale.Lookup(city:GetName())
      });
    end
  end

  table.sort(cities, function(a, b)
    return Locale.Compare(a.Name, b.Name) == -1;
  end);

  local selectedExists = false;
  for index, cityInfo in ipairs(cities) do
    local entry = {};
    Controls.CityPullDown:BuildEntry("InstanceOne", entry);
    entry.Button:SetText(cityInfo.Name);
    entry.Button:SetVoids(index, cityInfo.ID);
    if cityInfo.ID == preferredCityID then
      selectedExists = true;
    end
  end

  Controls.CityPullDown:CalculateInternals();

  if selectedExists then
    m_selectedCityID = preferredCityID;
  elseif #cities > 0 then
    m_selectedCityID = cities[1].ID;
  else
    m_selectedCityID = nil;
  end

  LoadCityValues();
end

local function SelectHeadCityIfAvailable()
  local localPlayerID = Game.GetLocalPlayer();
  local headCity = UI.GetHeadSelectedCity();
  if headCity ~= nil and headCity:GetOwner() == localPlayerID then
    return headCity:GetID();
  end
  return m_selectedCityID;
end

local function ParseInteger(text)
  local matched = string.match(text or "", "^%s*([+-]?%d+)%s*$");
  if matched == nil then
    return nil;
  end

  local value = tonumber(matched);
  if value == nil or value ~= math.floor(value) or value < MIN_VALUE or value > MAX_VALUE then
    return nil;
  end

  return value;
end

local function ReadRequestedValues()
  local values = {};
  for _, stat in ipairs(STATS) do
    local value = ParseInteger(stat.Control:GetText());
    if value == nil then
      return nil, stat.Label;
    end
    values[stat.Code] = value;
  end
  return values, nil;
end

local function ApplyCurrentInputs()
  print("Rusbar City Editor UI: Apply clicked");

  local playerID, city = FindLocalCity(m_selectedCityID);
  if city == nil then
    SetStatus("LOC_RCE_STATUS_NO_CITY");
    return;
  end

  local values, invalidLabel = ReadRequestedValues();
  if values == nil then
    SetStatus("LOC_RCE_STATUS_INVALID_FIELD", Locale.Lookup(invalidLabel), MIN_VALUE, MAX_VALUE);
    return;
  end

  local gameplayAPI = ExposedMembers.RusbarCityEditor;
  if gameplayAPI == nil or gameplayAPI.ApplyCityValues == nil then
    SetStatus("LOC_RCE_STATUS_GAMEPLAY_UNAVAILABLE");
    return;
  end

  local callOK, applied, messageTag = pcall(
    gameplayAPI.ApplyCityValues,
    playerID,
    city:GetID(),
    values
  );

  if not callOK then
    print("Rusbar City Editor UI: Apply failed: " .. tostring(applied));
    SetStatus("LOC_RCE_STATUS_RUNTIME_ERROR");
    return;
  end

  if not applied then
    SetStatus(messageTag or "LOC_RCE_STATUS_RUNTIME_ERROR");
    return;
  end

  LoadCityValues();
  SetStatus(messageTag or "LOC_RCE_STATUS_APPLIED");
end

local function OnReset()
  print("Rusbar City Editor UI: Reset clicked");

  for _, stat in ipairs(STATS) do
    stat.Control:SetText("0");
  end
  ApplyCurrentInputs();
end

local function SetPanelVisible(isVisible)
  Controls.EditorPanel:SetHide(not isVisible);
  if isVisible then
    RefreshCityList(SelectHeadCityIfAvailable());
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
    print("Rusbar City Editor UI: launch button added to TopPanel");
  else
    print("Rusbar City Editor UI: TopPanel is not available yet");
  end
end

local function OnCitySelected(_, cityID)
  local _, city = FindLocalCity(cityID);
  if city == nil then
    return;
  end

  m_selectedCityID = cityID;
  UI.SelectCity(city);
  LoadCityValues();
end

local function OnCitySelectionChanged(ownerID, cityID, _, _, _, isSelected)
  if isSelected and ownerID == Game.GetLocalPlayer() and not Controls.EditorPanel:IsHidden() then
    m_selectedCityID = cityID;
    RefreshCityList(cityID);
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
    print("Rusbar City Editor UI: launch button clicked");
    SetPanelVisible(Controls.EditorPanel:IsHidden());
  end);
  Controls.CloseButton:RegisterCallback(Mouse.eLClick, function()
    print("Rusbar City Editor UI: close button clicked");
    SetPanelVisible(false);
  end);
  Controls.ApplyButton:RegisterCallback(Mouse.eLClick, ApplyCurrentInputs);
  Controls.ResetButton:RegisterCallback(Mouse.eLClick, OnReset);
  Controls.CityPullDown:RegisterSelectionCallback(OnCitySelected);

  ContextPtr:SetInputHandler(OnInputHandler, true);
  ContextPtr:SetHide(false);
  Events.CitySelectionChanged.Add(OnCitySelectionChanged);

  m_isInitialized = true;
  AddButtonToTopPanel();
  print("Rusbar City Editor: UI initialized");
end

local function OnGameViewReady()
  LateInitialize();
end

local function Initialize()
  Events.LoadGameViewStateDone.Add(OnGameViewReady);
  Events.LoadScreenClose.Add(OnGameViewReady);
  print("Rusbar City Editor UI: waiting for game view");
end

Initialize();
