\set ON_ERROR_STOP on

BEGIN;

TRUNCATE TABLE
    eindhoven_option2.marriage_place_status,
    eindhoven_option2.marriage_place,
    eindhoven_option2.marriage_date_status,
    eindhoven_option2.marriage_date,
    eindhoven_option2.marriage_partner_status,
    eindhoven_option2.marriage_partner,
    eindhoven_option2.marriage_event,
    eindhoven_option2.literacy_value_status,
    eindhoven_option2.literacy_value,
    eindhoven_option2.literacy_event_date_status,
    eindhoven_option2.literacy_event_date,
    eindhoven_option2.literacy_event,
    eindhoven_option2.occupation_value_status,
    eindhoven_option2.occupation_standardization,
    eindhoven_option2.occupation_value,
    eindhoven_option2.occupation_event_date_status,
    eindhoven_option2.occupation_event_date,
    eindhoven_option2.occupation_event,
    eindhoven_option2.person_death_date_status,
    eindhoven_option2.person_death_date,
    eindhoven_option2.person_birth_place_status,
    eindhoven_option2.person_birth_place,
    eindhoven_option2.person_birth_date_status,
    eindhoven_option2.person_birth_date,
    eindhoven_option2.parent_link_status,
    eindhoven_option2.parent_link,
    eindhoven_option2.person_household_status,
    eindhoven_option2.person_household,
    eindhoven_option2.person_religion_status,
    eindhoven_option2.person_religion,
    eindhoven_option2.person_generation_status,
    eindhoven_option2.person_generation,
    eindhoven_option2.person_relation_status,
    eindhoven_option2.person_relation,
    eindhoven_option2.person,
    eindhoven_option2.standard_occupation,
    eindhoven_option2.standard_place,
    eindhoven_option2.household
RESTART IDENTITY CASCADE;

\copy eindhoven_option2.household (household_id, anaam, vnaam) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/household.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.standard_place (place_id, standardised_place, wagcode, x, y, prot, stad, zand) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/standard_place.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.standard_occupation (standard_occupation_id, st_occupation, giele, tulder, egp) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/standard_occupation.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.person (person_id, sexe, anaam, vnaam) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/person.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.person_relation (person_id, relatie) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/person_relation.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.person_relation_status (person_id, relation_status, relation_raw) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/person_relation_status.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.person_generation (person_id, generation_position) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/person_generation.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.person_generation_status (person_id, generation_status, generation_raw) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/person_generation_status.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.person_religion (person_id, religion) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/person_religion.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.person_religion_status (person_id, religion_status, religion_raw) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/person_religion_status.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.person_household (person_id, household_id) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/person_household.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.person_household_status (person_id, household_status, household_raw) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/person_household_status.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.parent_link (child_id, parent_role, parent_id) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/parent_link.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.parent_link_status (child_id, parent_role, parent_status, parent_raw) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/parent_link_status.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.person_birth_date (person_id, birth_date_parsed) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/person_birth_date.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.person_birth_date_status (person_id, birth_date_status, birth_date_raw, birth_year, birth_month, birth_day, birth_date_precision) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/person_birth_date_status.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.person_birth_place (person_id, place_id) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/person_birth_place.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.person_birth_place_status (person_id, birth_place_status, birth_place_raw) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/person_birth_place_status.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.person_death_date (person_id, death_date_parsed) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/person_death_date.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.person_death_date_status (person_id, death_date_status, death_date_raw, death_year, death_month, death_day, death_date_precision) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/person_death_date_status.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.occupation_event (occupation_event_id, person_id, kaart) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/occupation_event.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.occupation_event_date (occupation_event_id, date_parsed) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/occupation_event_date.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.occupation_event_date_status (occupation_event_id, date_status, date_raw, event_year, event_month, event_day, date_precision) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/occupation_event_date_status.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.occupation_value (occupation_event_id, occupation) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/occupation_value.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.occupation_standardization (occupation_event_id, standard_occupation_id) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/occupation_standardization.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.occupation_value_status (occupation_event_id, occupation_status, occupation_raw) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/occupation_value_status.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.literacy_event (literacy_event_id, person_id, kaart) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/literacy_event.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.literacy_event_date (literacy_event_id, date_parsed) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/literacy_event_date.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.literacy_event_date_status (literacy_event_id, date_status, date_raw, event_year, event_month, event_day, date_precision) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/literacy_event_date_status.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.literacy_value (literacy_event_id, literacy) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/literacy_value.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.literacy_value_status (literacy_event_id, literacy_status) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/literacy_value_status.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.marriage_event (marriage_id) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/marriage_event.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.marriage_partner (marriage_id, partner_role, person_id) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/marriage_partner.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.marriage_partner_status (marriage_id, partner_role, partner_status, partner_raw) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/marriage_partner_status.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.marriage_date (marriage_id, marriage_date_parsed) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/marriage_date.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.marriage_date_status (marriage_id, marriage_date_status, marriage_date_raw, marriage_year, marriage_month, marriage_day, marriage_date_precision) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/marriage_date_status.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.marriage_place (marriage_id, place_id) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/marriage_place.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy eindhoven_option2.marriage_place_status (marriage_id, marriage_place_status, marriage_place_raw) FROM 'C:/Users/20233416/Documents/DC1/BEP_missing-values/data/option2/marriage_place_status.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
SELECT pg_catalog.setval(
    pg_get_serial_sequence('eindhoven_option2.standard_place', 'place_id'),
    COALESCE((SELECT MAX(place_id) FROM eindhoven_option2.standard_place), 1),
    true
);
SELECT pg_catalog.setval(
    pg_get_serial_sequence('eindhoven_option2.standard_occupation', 'standard_occupation_id'),
    COALESCE((SELECT MAX(standard_occupation_id) FROM eindhoven_option2.standard_occupation), 1),
    true
);
SELECT pg_catalog.setval(
    pg_get_serial_sequence('eindhoven_option2.occupation_event', 'occupation_event_id'),
    COALESCE((SELECT MAX(occupation_event_id) FROM eindhoven_option2.occupation_event), 1),
    true
);
SELECT pg_catalog.setval(
    pg_get_serial_sequence('eindhoven_option2.literacy_event', 'literacy_event_id'),
    COALESCE((SELECT MAX(literacy_event_id) FROM eindhoven_option2.literacy_event), 1),
    true
);
SELECT pg_catalog.setval(
    pg_get_serial_sequence('eindhoven_option2.marriage_event', 'marriage_id'),
    COALESCE((SELECT MAX(marriage_id) FROM eindhoven_option2.marriage_event), 1),
    true
);
COMMIT;
