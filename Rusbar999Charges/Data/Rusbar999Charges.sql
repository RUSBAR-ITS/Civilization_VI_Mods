-- New Missionaries receive 999 base Spread Religion charges.
UPDATE Units
SET SpreadCharges = 999
WHERE UnitType = 'UNIT_MISSIONARY';

-- Marcus Licinius Crassus is the Classical Great Merchant whose activation
-- annexes an adjacent unowned plot and grants Gold.
UPDATE GreatPersonIndividuals
SET ActionCharges = 999
WHERE GreatPersonIndividualType = 'GREAT_PERSON_INDIVIDUAL_MARCUS_LICINIUS_CRASSUS';
