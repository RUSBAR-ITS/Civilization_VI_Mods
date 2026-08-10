-- Rusbar City Editor
--
-- Each editable number is represented by hidden internal buildings whose
-- values are powers of two.  This lets gameplay Lua replace a city's bonus
-- at any time without touching accumulated food or production progress.

WITH
  Bits(BitValue) AS (
    VALUES (1), (2), (4), (8), (16), (32), (64),
           (128), (256), (512), (1024), (2048), (4096)
  ),
  Stats(StatCode) AS (
    VALUES ('FOOD'), ('PRODUCTION'), ('GOLD'), ('SCIENCE'),
           ('CULTURE'), ('FAITH'), ('HOUSING'), ('AMENITIES'),
           ('TRADE_ROUTES')
  ),
  Signs(SignCode) AS (
    VALUES ('P'), ('N')
  )
INSERT INTO Types (Type, Kind)
SELECT
  'BUILDING_RCE_' || StatCode || '_' || SignCode || '_' || BitValue,
  'KIND_BUILDING'
FROM Stats
CROSS JOIN Signs
CROSS JOIN Bits;

WITH
  Bits(BitValue) AS (
    VALUES (1), (2), (4), (8), (16), (32), (64),
           (128), (256), (512), (1024), (2048), (4096)
  ),
  Stats(StatCode) AS (
    VALUES ('FOOD'), ('PRODUCTION'), ('GOLD'), ('SCIENCE'),
           ('CULTURE'), ('FAITH'), ('HOUSING'), ('AMENITIES'),
           ('TRADE_ROUTES')
  ),
  Signs(SignCode, Multiplier) AS (
    VALUES ('P', 1), ('N', -1)
  )
INSERT INTO Buildings
  (BuildingType, Name, Description, PrereqDistrict, Cost, InternalOnly, Housing, Entertainment)
SELECT
  'BUILDING_RCE_' || StatCode || '_' || SignCode || '_' || BitValue,
  'LOC_BUILDING_RCE_INTERNAL_NAME',
  'LOC_BUILDING_RCE_INTERNAL_DESCRIPTION',
  'DISTRICT_CITY_CENTER',
  1,
  1,
  CASE WHEN StatCode = 'HOUSING' THEN BitValue * Multiplier ELSE 0 END,
  CASE WHEN StatCode = 'AMENITIES' THEN BitValue * Multiplier ELSE 0 END
FROM Stats
CROSS JOIN Signs
CROSS JOIN Bits;

WITH
  Bits(BitValue) AS (
    VALUES (1), (2), (4), (8), (16), (32), (64),
           (128), (256), (512), (1024), (2048), (4096)
  ),
  YieldStats(StatCode, YieldType) AS (
    VALUES
      ('FOOD', 'YIELD_FOOD'),
      ('PRODUCTION', 'YIELD_PRODUCTION'),
      ('GOLD', 'YIELD_GOLD'),
      ('SCIENCE', 'YIELD_SCIENCE'),
      ('CULTURE', 'YIELD_CULTURE'),
      ('FAITH', 'YIELD_FAITH')
  ),
  Signs(SignCode, Multiplier) AS (
    VALUES ('P', 1), ('N', -1)
  )
INSERT INTO Building_YieldChanges (BuildingType, YieldType, YieldChange)
SELECT
  'BUILDING_RCE_' || StatCode || '_' || SignCode || '_' || BitValue,
  YieldType,
  BitValue * Multiplier
FROM YieldStats
CROSS JOIN Signs
CROSS JOIN Bits;

-- Trade-route capacity belongs to the player rather than to an individual
-- city.  Each city's hidden buildings contribute their value to the owning
-- player's shared capacity, so contributions from several cities add up.
WITH
  Bits(BitValue) AS (
    VALUES (1), (2), (4), (8), (16), (32), (64),
           (128), (256), (512), (1024), (2048), (4096)
  ),
  Signs(SignCode) AS (
    VALUES ('P'), ('N')
  )
INSERT INTO Modifiers (ModifierId, ModifierType)
SELECT
  'RCE_TRADE_ROUTE_CAPACITY_' || SignCode || '_' || BitValue,
  'MODIFIER_PLAYER_ADJUST_TRADE_ROUTE_CAPACITY'
FROM Signs
CROSS JOIN Bits;

WITH
  Bits(BitValue) AS (
    VALUES (1), (2), (4), (8), (16), (32), (64),
           (128), (256), (512), (1024), (2048), (4096)
  ),
  Signs(SignCode, Multiplier) AS (
    VALUES ('P', 1), ('N', -1)
  )
INSERT INTO ModifierArguments (ModifierId, Name, Value)
SELECT
  'RCE_TRADE_ROUTE_CAPACITY_' || SignCode || '_' || BitValue,
  'Amount',
  BitValue * Multiplier
FROM Signs
CROSS JOIN Bits;

WITH
  Bits(BitValue) AS (
    VALUES (1), (2), (4), (8), (16), (32), (64),
           (128), (256), (512), (1024), (2048), (4096)
  ),
  Signs(SignCode) AS (
    VALUES ('P'), ('N')
  )
INSERT INTO BuildingModifiers (BuildingType, ModifierId)
SELECT
  'BUILDING_RCE_TRADE_ROUTES_' || SignCode || '_' || BitValue,
  'RCE_TRADE_ROUTE_CAPACITY_' || SignCode || '_' || BitValue
FROM Signs
CROSS JOIN Bits;
