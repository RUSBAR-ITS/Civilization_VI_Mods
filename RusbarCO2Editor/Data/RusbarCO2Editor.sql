-- Rusbar CO2 Editor
--
-- Gathering Storm stores the amount used by Carbon Recapture in thousandths:
-- an Amount of 50000 removes 50 displayed CO2.  Gameplay Lua attaches these
-- RunOnce modifiers directly to the local player.

WITH Bits(BitValue) AS (
  VALUES
    (1), (2), (4), (8), (16), (32), (64), (128), (256), (512),
    (1024), (2048), (4096), (8192), (16384), (32768), (65536),
    (131072), (262144), (524288)
), Modes(ModeCode) AS (
  VALUES ('ADD'), ('REMOVE')
)
INSERT INTO Modifiers (ModifierId, ModifierType, RunOnce, Permanent)
SELECT
  'RCO2_SEQUESTERED_CARBON_' || ModeCode || '_' || BitValue,
  'MODIFIER_PLAYER_ADD_SEQUESTERED_CARBON',
  1,
  1
FROM Modes
CROSS JOIN Bits;

WITH Bits(BitValue) AS (
  VALUES
    (1), (2), (4), (8), (16), (32), (64), (128), (256), (512),
    (1024), (2048), (4096), (8192), (16384), (32768), (65536),
    (131072), (262144), (524288)
), Modes(ModeCode, SequesteredMultiplier) AS (
  -- Positive sequestration removes CO2; negative sequestration adds it.
  VALUES ('ADD', -1), ('REMOVE', 1)
)
INSERT INTO ModifierArguments (ModifierId, Name, Value)
SELECT
  'RCO2_SEQUESTERED_CARBON_' || ModeCode || '_' || BitValue,
  'Amount',
  BitValue * 1000 * SequesteredMultiplier
FROM Modes
CROSS JOIN Bits;
