\set ON_ERROR_STOP on

BEGIN;

TRUNCATE TABLE
    eindhoven_option1.marriage,
    eindhoven_option1.literacy,
    eindhoven_option1.occupation,
    eindhoven_option1.person_death,
    eindhoven_option1.person_birth,
    eindhoven_option1.parental_status,
    eindhoven_option1.household_membership_status,
    eindhoven_option1.person,
    eindhoven_option1.standard_occupation,
    eindhoven_option1.standard_place,
    eindhoven_option1.household
RESTART IDENTITY CASCADE;

\copy eindhoven_option1.household (household_id, anaam, vnaam) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option1/household.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option1.standard_place (place_id, standardised_place, wagcode, x, y, prot, stad, zand) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option1/standard_place.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option1.standard_occupation (standard_occupation_id, st_occupation, giele, tulder, egp) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option1/standard_occupation.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option1.person (person_id, sexe, anaam, vnaam, relatie, generation, religion_raw, religion_status) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option1/person.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option1.household_membership_status (person_id, household_id, household_status, household_raw) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option1/household_membership_status.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option1.parental_status (person_id, father_id, father_status, father_raw, mother_id, mother_status, mother_raw) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option1/parental_status.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option1.person_birth (person_id, birth_date_raw, birth_year, birth_month, birth_day, birth_date_parsed, birth_date_status, birth_date_precision, birth_place_raw, birth_place_id, birth_place_status) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option1/person_birth.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option1.person_death (person_id, death_date_raw, death_year, death_month, death_day, death_date_parsed, death_date_status, death_date_precision) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option1/person_death.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option1.occupation (person_id, date_raw, event_year, event_month, event_day, date_parsed, date_status, date_precision, kaart, occupation_raw, standard_occupation_id, occupation_status) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option1/occupation.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option1.literacy (person_id, date_raw, event_year, event_month, event_day, date_parsed, date_status, date_precision, kaart, literacy, literacy_status) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option1/literacy.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option1.marriage (husband_id, husband_status, husband_raw, wife_id, wife_status, wife_raw, marriage_date_raw, marriage_year, marriage_month, marriage_day, marriage_date_parsed, marriage_date_status, marriage_date_precision, marriage_place_raw, marriage_place_id, marriage_place_status) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option1/marriage.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
SELECT pg_catalog.setval(
    pg_get_serial_sequence('eindhoven_option1.standard_place', 'place_id'),
    COALESCE((SELECT MAX(place_id) FROM eindhoven_option1.standard_place), 1),
    true
);
SELECT pg_catalog.setval(
    pg_get_serial_sequence('eindhoven_option1.standard_occupation', 'standard_occupation_id'),
    COALESCE((SELECT MAX(standard_occupation_id) FROM eindhoven_option1.standard_occupation), 1),
    true
);
COMMIT;
