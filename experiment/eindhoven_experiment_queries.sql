-- eindhoven_experiment_queries.sql
-- Assumed schema names: eindhoven_baseline, eindhoven_option1, eindhoven_option2
-- Outputs: qid, variant, metric, dimension1, dimension2, value_numeric, value_text

\set ON_ERROR_STOP on

BEGIN;

DROP SCHEMA IF EXISTS eindhoven_experiment CASCADE;
CREATE SCHEMA IF NOT EXISTS eindhoven_experiment;

DROP TABLE IF EXISTS eindhoven_experiment.benchmark_query_registry;
CREATE TABLE eindhoven_experiment.benchmark_query_registry (
    qid text NOT NULL,
    variant text NOT NULL CHECK (variant IN ('baseline_naive','baseline_aware','option1','option2')),
    view_name text PRIMARY KEY,
    complexity text NOT NULL,
    task text NOT NULL,
    operation_type text NOT NULL,
    semantic_target text NOT NULL,
    expected_difference text NOT NULL
);

CREATE OR REPLACE FUNCTION eindhoven_experiment.safe_yyyymmdd(raw text)
RETURNS date
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
    s text;
    y int;
    m int;
    d int;
    parsed date;
BEGIN
    s := btrim(coalesce(raw, ''));
    IF s !~ '^[0-9]{8}$' OR s IN ('00000000', '0') THEN
        RETURN NULL;
    END IF;

    y := substring(s from 1 for 4)::int;
    m := substring(s from 5 for 2)::int;
    d := substring(s from 7 for 2)::int;

    IF y < 1 OR m < 1 OR m > 12 OR d < 1 OR d > 31 THEN
        RETURN NULL;
    END IF;

    BEGIN
        parsed := make_date(y, m, d);
    EXCEPTION WHEN others THEN
        RETURN NULL;
    END;

    IF to_char(parsed, 'YYYYMMDD') <> s THEN
        RETURN NULL;
    END IF;

    RETURN parsed;
END;
$$;

CREATE OR REPLACE FUNCTION eindhoven_experiment.is_missing_source_id(raw text)
RETURNS boolean
LANGUAGE sql
IMMUTABLE
AS $$
    SELECT btrim(coalesce(raw, '')) IN ('', '0')
$$;

CREATE OR REPLACE FUNCTION eindhoven_experiment.is_missing_or_placeholder_occupation(raw text)
RETURNS boolean
LANGUAGE sql
IMMUTABLE
AS $$
    SELECT upper(btrim(regexp_replace(coalesce(raw, ''), '[^[:print:]]', '', 'g')))
           IN ('', 'GEEN', 'ZONDER', 'ZONDER.BEROEP', 'GEEN.BEROEP')
$$;

CREATE OR REPLACE FUNCTION eindhoven_experiment.naive_year(raw text)
RETURNS integer
LANGUAGE sql
IMMUTABLE
AS $$
    SELECT CASE
               WHEN btrim(coalesce(raw, '')) ~ '^[0-9]{4}'
                AND btrim(coalesce(raw, '')) NOT IN ('0', '00000000')
               THEN substring(btrim(raw) from 1 for 4)::integer
               ELSE NULL
           END
$$;

-- Q1: Average number of children per recorded father and mother.
CREATE OR REPLACE VIEW eindhoven_experiment.q01_baseline_naive
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH parent_edges AS (
    SELECT 'father'::text AS parent_role, id_vader AS parent_id
    FROM eindhoven_baseline.id_person
    WHERE btrim(coalesce(id_vader, '')) <> ''
    UNION ALL
    SELECT 'mother'::text AS parent_role, id_moeder AS parent_id
    FROM eindhoven_baseline.id_person
    WHERE btrim(coalesce(id_moeder, '')) <> ''
), children_per_parent AS (
    SELECT parent_role, parent_id, COUNT(*)::numeric AS children
    FROM parent_edges
    GROUP BY parent_role, parent_id
)
SELECT 'Q1'::text, 'baseline_naive'::text, metric, parent_role, NULL::text, value_numeric, NULL::text
FROM (
    SELECT parent_role, 'avg_children_per_parent'::text AS metric, ROUND(AVG(children), 6) AS value_numeric
    FROM children_per_parent GROUP BY parent_role
    UNION ALL
    SELECT parent_role, 'parent_identifier_count', COUNT(*)::numeric
    FROM children_per_parent GROUP BY parent_role
    UNION ALL
    SELECT parent_role, 'max_children_per_parent', MAX(children)
    FROM children_per_parent GROUP BY parent_role
) s;

CREATE OR REPLACE VIEW eindhoven_experiment.q01_baseline_aware
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH parent_edges AS (
    SELECT 'father'::text AS parent_role, p.id_vader AS parent_id
    FROM eindhoven_baseline.id_person p
    WHERE NOT eindhoven_experiment.is_missing_source_id(p.id_vader)
      AND EXISTS (SELECT 1 FROM eindhoven_baseline.id_person pp WHERE pp.id = p.id_vader)
    UNION ALL
    SELECT 'mother'::text AS parent_role, p.id_moeder AS parent_id
    FROM eindhoven_baseline.id_person p
    WHERE NOT eindhoven_experiment.is_missing_source_id(p.id_moeder)
      AND EXISTS (SELECT 1 FROM eindhoven_baseline.id_person pp WHERE pp.id = p.id_moeder)
), children_per_parent AS (
    SELECT parent_role, parent_id, COUNT(*)::numeric AS children
    FROM parent_edges
    GROUP BY parent_role, parent_id
)
SELECT 'Q1'::text, 'baseline_aware'::text, metric, parent_role, NULL::text, value_numeric, NULL::text
FROM (
    SELECT parent_role, 'avg_children_per_parent'::text AS metric, ROUND(AVG(children), 6) AS value_numeric
    FROM children_per_parent GROUP BY parent_role
    UNION ALL
    SELECT parent_role, 'parent_identifier_count', COUNT(*)::numeric
    FROM children_per_parent GROUP BY parent_role
    UNION ALL
    SELECT parent_role, 'max_children_per_parent', MAX(children)
    FROM children_per_parent GROUP BY parent_role
) s;

CREATE OR REPLACE VIEW eindhoven_experiment.q01_option1
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH parent_edges AS (
    SELECT 'father'::text AS parent_role, father_id AS parent_id
    FROM eindhoven_option1.parental_status
    WHERE father_status = 'recorded'
    UNION ALL
    SELECT 'mother'::text AS parent_role, mother_id AS parent_id
    FROM eindhoven_option1.parental_status
    WHERE mother_status = 'recorded'
), children_per_parent AS (
    SELECT parent_role, parent_id, COUNT(*)::numeric AS children
    FROM parent_edges
    GROUP BY parent_role, parent_id
)
SELECT 'Q1', 'option1', metric, parent_role, NULL::text, value_numeric, NULL::text
FROM (
    SELECT parent_role, 'avg_children_per_parent'::text AS metric, ROUND(AVG(children), 6) AS value_numeric
    FROM children_per_parent GROUP BY parent_role
    UNION ALL
    SELECT parent_role, 'parent_identifier_count', COUNT(*)::numeric
    FROM children_per_parent GROUP BY parent_role
    UNION ALL
    SELECT parent_role, 'max_children_per_parent', MAX(children)
    FROM children_per_parent GROUP BY parent_role
) s;

CREATE OR REPLACE VIEW eindhoven_experiment.q01_option2
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH children_per_parent AS (
    SELECT parent_role::text AS parent_role, parent_id, COUNT(*)::numeric AS children
    FROM eindhoven_option2.parent_link
    GROUP BY parent_role, parent_id
)
SELECT 'Q1', 'option2', metric, parent_role, NULL::text, value_numeric, NULL::text
FROM (
    SELECT parent_role, 'avg_children_per_parent'::text AS metric, ROUND(AVG(children), 6) AS value_numeric
    FROM children_per_parent GROUP BY parent_role
    UNION ALL
    SELECT parent_role, 'parent_identifier_count', COUNT(*)::numeric
    FROM children_per_parent GROUP BY parent_role
    UNION ALL
    SELECT parent_role, 'max_children_per_parent', MAX(children)
    FROM children_per_parent GROUP BY parent_role
) s;

-- Q2: Count individuals with no occupation.
CREATE OR REPLACE VIEW eindhoven_experiment.q02_baseline_naive
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
SELECT 'Q2'::text, 'baseline_naive'::text, 'persons_without_substantive_occupation'::text,
       'no_occupation_tuple'::text, NULL::text, COUNT(*)::numeric, NULL::text
FROM eindhoven_baseline.id_person p
WHERE NOT EXISTS (
    SELECT 1
    FROM eindhoven_baseline.idberoep b
    WHERE b.id = p.id
);

CREATE OR REPLACE VIEW eindhoven_experiment.q02_baseline_aware
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
SELECT 'Q2'::text, 'baseline_aware'::text, 'persons_without_substantive_occupation'::text,
       'no_recorded_substantive_occupation'::text, NULL::text, COUNT(*)::numeric, NULL::text
FROM eindhoven_baseline.id_person p
WHERE NOT EXISTS (
    SELECT 1
    FROM eindhoven_baseline.idberoep b
    WHERE b.id = p.id
      AND NOT eindhoven_experiment.is_missing_or_placeholder_occupation(b.beroep)
);

CREATE OR REPLACE VIEW eindhoven_experiment.q02_option1
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
SELECT 'Q2', 'option1', 'persons_without_substantive_occupation',
       'no_recorded_substantive_occupation', NULL::text, COUNT(*)::numeric, NULL::text
FROM eindhoven_option1.person p
WHERE NOT EXISTS (
    SELECT 1
    FROM eindhoven_option1.occupation o
    WHERE o.person_id = p.person_id
      AND o.occupation_status = 'recorded'
);

CREATE OR REPLACE VIEW eindhoven_experiment.q02_option2
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
SELECT 'Q2', 'option2', 'persons_without_substantive_occupation',
       'no_recorded_substantive_occupation', NULL::text, COUNT(*)::numeric, NULL::text
FROM eindhoven_option2.person p
WHERE NOT EXISTS (
    SELECT 1
    FROM eindhoven_option2.occupation_event oe
    JOIN eindhoven_option2.occupation_standardization os USING (occupation_event_id)
    WHERE oe.person_id = p.person_id
);

-- Q3: Count individuals with no valid death date.
CREATE OR REPLACE VIEW eindhoven_experiment.q03_baseline_naive
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
SELECT 'Q3'::text, 'baseline_naive'::text, 'persons_without_valid_death_date'::text,
       'literal_blank_or_zero_only'::text, NULL::text, COUNT(*)::numeric, NULL::text
FROM eindhoven_baseline.id_person
WHERE btrim(coalesce(odatum, '')) IN ('', '0', '00000000');

CREATE OR REPLACE VIEW eindhoven_experiment.q03_baseline_aware
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
SELECT 'Q3'::text, 'baseline_aware'::text, 'persons_without_valid_death_date'::text,
       'safe_yyyymmdd_is_null'::text, NULL::text, COUNT(*)::numeric, NULL::text
FROM eindhoven_baseline.id_person
WHERE eindhoven_experiment.safe_yyyymmdd(odatum) IS NULL;

CREATE OR REPLACE VIEW eindhoven_experiment.q03_option1
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
SELECT 'Q3', 'option1', 'persons_without_valid_death_date',
       death_date_status::text, NULL::text, COUNT(*)::numeric, NULL::text
FROM eindhoven_option1.person_death
WHERE death_date_status <> 'valid'
GROUP BY death_date_status;

CREATE OR REPLACE VIEW eindhoven_experiment.q03_option2
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
SELECT 'Q3', 'option2', 'persons_without_valid_death_date',
       death_date_status::text, NULL::text, COUNT(*)::numeric, NULL::text
FROM eindhoven_option2.person_death_date_status
GROUP BY death_date_status;

-- Q4: Average number of individuals per recorded household.
CREATE OR REPLACE VIEW eindhoven_experiment.q04_baseline_naive
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH household_counts AS (
    SELECT hid AS household_identifier, COUNT(*)::numeric AS persons
    FROM eindhoven_baseline.id_person
    WHERE btrim(coalesce(hid, '')) <> ''
    GROUP BY hid
)
SELECT 'Q4'::text, 'baseline_naive'::text, metric, 'hid_grouping'::text, NULL::text, value_numeric, NULL::text
FROM (
    SELECT 'avg_individuals_per_household'::text AS metric, ROUND(AVG(persons), 6) AS value_numeric FROM household_counts
    UNION ALL SELECT 'household_identifier_count', COUNT(*)::numeric FROM household_counts
    UNION ALL SELECT 'max_individuals_per_household', MAX(persons) FROM household_counts
) s;

CREATE OR REPLACE VIEW eindhoven_experiment.q04_baseline_aware
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH household_counts AS (
    SELECT hid AS household_identifier, COUNT(*)::numeric AS persons
    FROM eindhoven_baseline.id_person
    WHERE NOT eindhoven_experiment.is_missing_source_id(hid)
    GROUP BY hid
)
SELECT 'Q4'::text, 'baseline_aware'::text, metric, 'non_missing_hid_grouping'::text, NULL::text, value_numeric, NULL::text
FROM (
    SELECT 'avg_individuals_per_household'::text AS metric, ROUND(AVG(persons), 6) AS value_numeric FROM household_counts
    UNION ALL SELECT 'household_identifier_count', COUNT(*)::numeric FROM household_counts
    UNION ALL SELECT 'max_individuals_per_household', MAX(persons) FROM household_counts
) s;

CREATE OR REPLACE VIEW eindhoven_experiment.q04_option1
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH household_counts AS (
    SELECT household_id, COUNT(*)::numeric AS persons
    FROM eindhoven_option1.household_membership_status
    WHERE household_status = 'recorded'
    GROUP BY household_id
)
SELECT 'Q4', 'option1', metric, 'recorded_households_only', NULL::text, value_numeric, NULL::text
FROM (
    SELECT 'avg_individuals_per_household'::text AS metric, ROUND(AVG(persons), 6) AS value_numeric FROM household_counts
    UNION ALL SELECT 'household_identifier_count', COUNT(*)::numeric FROM household_counts
    UNION ALL SELECT 'max_individuals_per_household', MAX(persons) FROM household_counts
) s;

CREATE OR REPLACE VIEW eindhoven_experiment.q04_option2
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH household_counts AS (
    SELECT household_id, COUNT(*)::numeric AS persons
    FROM eindhoven_option2.person_household
    GROUP BY household_id
)
SELECT 'Q4', 'option2', metric, 'recorded_households_only', NULL::text, value_numeric, NULL::text
FROM (
    SELECT 'avg_individuals_per_household'::text AS metric, ROUND(AVG(persons), 6) AS value_numeric FROM household_counts
    UNION ALL SELECT 'household_identifier_count', COUNT(*)::numeric FROM household_counts
    UNION ALL SELECT 'max_individuals_per_household', MAX(persons) FROM household_counts
) s;

-- Q5: Average most recent literacy rate among individuals with a literacy record.
CREATE OR REPLACE VIEW eindhoven_experiment.q05_baseline_naive
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH ranked AS (
    SELECT id AS person_id,
           CASE WHEN analf = '1' THEN 1 ELSE 0 END AS literate,
           ROW_NUMBER() OVER (
               PARTITION BY id
               ORDER BY datum DESC NULLS LAST,
                        kaart DESC NULLS LAST
           ) AS rn
    FROM eindhoven_baseline.idanalf
), latest AS (
    SELECT * FROM ranked WHERE rn = 1
)
SELECT 'Q5'::text, 'baseline_naive'::text, metric, 'latest_raw_literacy_record_per_person'::text, NULL::text, value_numeric, NULL::text
FROM (
    SELECT 'persons_with_literacy_record'::text AS metric, COUNT(*)::numeric AS value_numeric FROM latest
    UNION ALL SELECT 'average_most_recent_literacy_rate', ROUND(AVG(literate::numeric), 6) FROM latest
) s;

CREATE OR REPLACE VIEW eindhoven_experiment.q05_baseline_aware
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH ranked AS (
    SELECT id AS person_id,
           CASE WHEN analf = '1' THEN 1 WHEN analf = '0' THEN 0 END AS literate,
           ROW_NUMBER() OVER (
               PARTITION BY id
               ORDER BY eindhoven_experiment.safe_yyyymmdd(datum) DESC NULLS LAST,
                        datum DESC NULLS LAST,
                        kaart DESC NULLS LAST
           ) AS rn
    FROM eindhoven_baseline.idanalf
    WHERE analf IN ('0','1')
), latest AS (
    SELECT * FROM ranked WHERE rn = 1
)
SELECT 'Q5'::text, 'baseline_aware'::text, metric, 'latest_valid_literacy_record_per_person'::text, NULL::text, value_numeric, NULL::text
FROM (
    SELECT 'persons_with_literacy_record'::text AS metric, COUNT(*)::numeric AS value_numeric FROM latest
    UNION ALL SELECT 'average_most_recent_literacy_rate', ROUND(AVG(literate::numeric), 6) FROM latest
) s;

CREATE OR REPLACE VIEW eindhoven_experiment.q05_option1
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH ranked AS (
    SELECT person_id,
           CASE WHEN literacy = 'literate' THEN 1 WHEN literacy = 'illiterate' THEN 0 END AS literate,
           ROW_NUMBER() OVER (
               PARTITION BY person_id
               ORDER BY date_parsed DESC NULLS LAST,
                        date_raw DESC NULLS LAST,
                        literacy_id DESC
           ) AS rn
    FROM eindhoven_option1.literacy
    WHERE literacy_status = 'recorded'
), latest AS (
    SELECT * FROM ranked WHERE rn = 1
)
SELECT 'Q5', 'option1', metric, 'latest_literacy_record_per_person', NULL::text, value_numeric, NULL::text
FROM (
    SELECT 'persons_with_literacy_record'::text AS metric, COUNT(*)::numeric AS value_numeric FROM latest
    UNION ALL SELECT 'average_most_recent_literacy_rate', ROUND(AVG(literate::numeric), 6) FROM latest
) s;

CREATE OR REPLACE VIEW eindhoven_experiment.q05_option2
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH ranked AS (
    SELECT le.person_id,
           CASE WHEN lv.literacy = 'literate' THEN 1 WHEN lv.literacy = 'illiterate' THEN 0 END AS literate,
           ROW_NUMBER() OVER (
               PARTITION BY le.person_id
               ORDER BY led.date_parsed DESC NULLS LAST,
                        le.literacy_event_id DESC
           ) AS rn
    FROM eindhoven_option2.literacy_event le
    JOIN eindhoven_option2.literacy_value lv USING (literacy_event_id)
    LEFT JOIN eindhoven_option2.literacy_event_date led USING (literacy_event_id)
), latest AS (
    SELECT * FROM ranked WHERE rn = 1
)
SELECT 'Q5', 'option2', metric, 'latest_literacy_record_per_person', NULL::text, value_numeric, NULL::text
FROM (
    SELECT 'persons_with_literacy_record'::text AS metric, COUNT(*)::numeric AS value_numeric FROM latest
    UNION ALL SELECT 'average_most_recent_literacy_rate', ROUND(AVG(literate::numeric), 6) FROM latest
) s;

-- Q6: Average age at marriage per gender.
CREATE OR REPLACE VIEW eindhoven_experiment.q06_baseline_naive
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH partner_edges AS (
    SELECT h.id_man AS person_id, 'husband'::text AS role, h.hdatum
    FROM eindhoven_baseline.idhuw h
    UNION ALL
    SELECT h.id_vrouw AS person_id, 'wife'::text AS role, h.hdatum
    FROM eindhoven_baseline.idhuw h
), cohort AS (
    SELECT p.sexe,
           pe.role,
           eindhoven_experiment.naive_year(p.gdatum) AS birth_year,
           eindhoven_experiment.naive_year(pe.hdatum) AS marriage_year
    FROM partner_edges pe
    JOIN eindhoven_baseline.id_person p ON p.id = pe.person_id
), valid AS (
    SELECT * FROM cohort
    WHERE birth_year IS NOT NULL
      AND marriage_year IS NOT NULL
      AND marriage_year >= birth_year
)
SELECT 'Q6'::text, 'baseline_naive'::text, metric, sexe::text, NULL::text, value_numeric, NULL::text
FROM (
    SELECT sexe, 'persons_used'::text AS metric, COUNT(*)::numeric AS value_numeric FROM valid GROUP BY sexe
    UNION ALL
    SELECT sexe, 'avg_age_at_marriage_years', ROUND(AVG((marriage_year - birth_year)::numeric), 6) FROM valid GROUP BY sexe
) s;

CREATE OR REPLACE VIEW eindhoven_experiment.q06_baseline_aware
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH partner_edges AS (
    SELECT h.id_man AS person_id, 'husband'::text AS role, h.hdatum
    FROM eindhoven_baseline.idhuw h
    UNION ALL
    SELECT h.id_vrouw AS person_id, 'wife'::text AS role, h.hdatum
    FROM eindhoven_baseline.idhuw h
), cohort AS (
    SELECT p.sexe,
           pe.role,
           eindhoven_experiment.safe_yyyymmdd(p.gdatum) AS birth_date,
           eindhoven_experiment.safe_yyyymmdd(pe.hdatum) AS marriage_date
    FROM partner_edges pe
    JOIN eindhoven_baseline.id_person p ON p.id = pe.person_id
), valid AS (
    SELECT * FROM cohort
    WHERE birth_date IS NOT NULL
      AND marriage_date IS NOT NULL
      AND marriage_date >= birth_date
)
SELECT 'Q6'::text, 'baseline_aware'::text, metric, sexe::text, NULL::text, value_numeric, NULL::text
FROM (
    SELECT sexe, 'persons_used'::text AS metric, COUNT(*)::numeric AS value_numeric FROM valid GROUP BY sexe
    UNION ALL
    SELECT sexe, 'avg_age_at_marriage_years', ROUND(AVG((marriage_date - birth_date)::numeric / 365.2425), 6) FROM valid GROUP BY sexe
) s;

CREATE OR REPLACE VIEW eindhoven_experiment.q06_option1
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH partner_edges AS (
    SELECT marriage_id, husband_id AS person_id, 'husband'::text AS role, marriage_date_parsed
    FROM eindhoven_option1.marriage
    WHERE husband_status = 'recorded' AND marriage_date_status = 'valid'
    UNION ALL
    SELECT marriage_id, wife_id AS person_id, 'wife'::text AS role, marriage_date_parsed
    FROM eindhoven_option1.marriage
    WHERE wife_status = 'recorded' AND marriage_date_status = 'valid'
), valid AS (
    SELECT p.sexe, pe.role, pb.birth_date_parsed, pe.marriage_date_parsed
    FROM partner_edges pe
    JOIN eindhoven_option1.person p ON p.person_id = pe.person_id
    JOIN eindhoven_option1.person_birth pb ON pb.person_id = pe.person_id
    WHERE pb.birth_date_status = 'valid'
      AND pe.marriage_date_parsed >= pb.birth_date_parsed
)
SELECT 'Q6', 'option1', metric, sexe::text, NULL::text, value_numeric, NULL::text
FROM (
    SELECT sexe, 'persons_used'::text AS metric, COUNT(*)::numeric AS value_numeric FROM valid GROUP BY sexe
    UNION ALL
    SELECT sexe, 'avg_age_at_marriage_years', ROUND(AVG((marriage_date_parsed - birth_date_parsed)::numeric / 365.2425), 6) FROM valid GROUP BY sexe
) s;

CREATE OR REPLACE VIEW eindhoven_experiment.q06_option2
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH valid AS (
    SELECT p.sexe, mp.partner_role::text AS role, pbd.birth_date_parsed, md.marriage_date_parsed
    FROM eindhoven_option2.marriage_partner mp
    JOIN eindhoven_option2.marriage_date md USING (marriage_id)
    JOIN eindhoven_option2.person p ON p.person_id = mp.person_id
    JOIN eindhoven_option2.person_birth_date pbd ON pbd.person_id = mp.person_id
    WHERE md.marriage_date_parsed >= pbd.birth_date_parsed
)
SELECT 'Q6', 'option2', metric, sexe::text, NULL::text, value_numeric, NULL::text
FROM (
    SELECT sexe, 'persons_used'::text AS metric, COUNT(*)::numeric AS value_numeric FROM valid GROUP BY sexe
    UNION ALL
    SELECT sexe, 'avg_age_at_marriage_years', ROUND(AVG((marriage_date_parsed - birth_date_parsed)::numeric / 365.2425), 6) FROM valid GROUP BY sexe
) s;

-- Q7: Coverage of birthplace standardisation.
CREATE OR REPLACE VIEW eindhoven_experiment.q07_baseline_naive
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
SELECT 'Q7'::text, 'baseline_naive'::text, 'persons'::text,
       'recorded_matched_birthplace'::text, NULL::text, COUNT(*)::numeric, NULL::text
FROM eindhoven_baseline.id_person p
JOIN eindhoven_baseline.stplaats sp ON p.gplaats = sp.plaats
WHERE btrim(coalesce(p.gplaats, '')) <> '';

CREATE OR REPLACE VIEW eindhoven_experiment.q07_baseline_aware
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
SELECT 'Q7'::text, 'baseline_aware'::text, 'persons'::text, dimension1, NULL::text, value_numeric, NULL::text
FROM (
    SELECT 'missing_birthplace'::text AS dimension1, COUNT(*)::numeric AS value_numeric
    FROM eindhoven_baseline.id_person
    WHERE btrim(coalesce(gplaats, '')) = ''
    UNION ALL
    SELECT 'recorded_matched_birthplace', COUNT(*)::numeric
    FROM eindhoven_baseline.id_person p
    JOIN eindhoven_baseline.stplaats sp ON p.gplaats = sp.plaats
    WHERE btrim(coalesce(p.gplaats, '')) <> ''
    UNION ALL
    SELECT 'recorded_unresolved_birthplace', COUNT(*)::numeric
    FROM eindhoven_baseline.id_person p
    LEFT JOIN eindhoven_baseline.stplaats sp ON p.gplaats = sp.plaats
    WHERE btrim(coalesce(p.gplaats, '')) <> ''
      AND sp.plaats IS NULL
) s;

CREATE OR REPLACE VIEW eindhoven_experiment.q07_option1
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
SELECT 'Q7', 'option1', 'persons', birth_place_status::text, NULL::text, COUNT(*)::numeric, NULL::text
FROM eindhoven_option1.person_birth
GROUP BY birth_place_status;

CREATE OR REPLACE VIEW eindhoven_experiment.q07_option2
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
SELECT 'Q7', 'option2', 'persons', dimension1, NULL::text, value_numeric, NULL::text
FROM (
    SELECT 'recorded'::text AS dimension1, COUNT(*)::numeric AS value_numeric
    FROM eindhoven_option2.person_birth_place
    UNION ALL
    SELECT birth_place_status::text, COUNT(*)::numeric
    FROM eindhoven_option2.person_birth_place_status
    GROUP BY birth_place_status
) s;

-- Q8: Average age at death for individuals without parental information.
CREATE OR REPLACE VIEW eindhoven_experiment.q08_baseline_naive
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH no_parent AS (
    SELECT *
    FROM eindhoven_baseline.id_person
    WHERE coalesce(id_vader, '') = '0'
      AND coalesce(id_moeder, '') = '0'
), parsed_dates AS (
    SELECT id,
           eindhoven_experiment.naive_year(gdatum) AS birth_year,
           eindhoven_experiment.naive_year(odatum) AS death_year
    FROM no_parent
), valid AS (
    SELECT *
    FROM parsed_dates
    WHERE birth_year IS NOT NULL
      AND death_year IS NOT NULL
      AND death_year >= birth_year
)
SELECT 'Q8'::text, 'baseline_naive'::text, metric, 'literal_zero_parents_years_only'::text, NULL::text, value_numeric, NULL::text
FROM (
    SELECT 'persons_used'::text AS metric, COUNT(*)::numeric AS value_numeric FROM valid
    UNION ALL
    SELECT 'avg_age_at_death_years', ROUND(AVG((death_year - birth_year)::numeric), 6) FROM valid
) s;

CREATE OR REPLACE VIEW eindhoven_experiment.q08_baseline_aware
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH no_usable_parent AS (
    SELECT p.*
    FROM eindhoven_baseline.id_person p
    WHERE (eindhoven_experiment.is_missing_source_id(p.id_vader)
           OR NOT EXISTS (SELECT 1 FROM eindhoven_baseline.id_person fp WHERE fp.id = p.id_vader))
      AND (eindhoven_experiment.is_missing_source_id(p.id_moeder)
           OR NOT EXISTS (SELECT 1 FROM eindhoven_baseline.id_person mp WHERE mp.id = p.id_moeder))
), parsed_dates AS (
    SELECT id,
           eindhoven_experiment.safe_yyyymmdd(gdatum) AS birth_date,
           eindhoven_experiment.safe_yyyymmdd(odatum) AS death_date
    FROM no_usable_parent
), valid AS (
    SELECT *
    FROM parsed_dates
    WHERE birth_date IS NOT NULL
      AND death_date IS NOT NULL
      AND death_date >= birth_date
)
SELECT 'Q8'::text, 'baseline_aware'::text, metric, 'no_usable_recorded_parents_valid_dates'::text, NULL::text, value_numeric, NULL::text
FROM (
    SELECT 'persons_used'::text AS metric, COUNT(*)::numeric AS value_numeric FROM valid
    UNION ALL
    SELECT 'avg_age_at_death_years', ROUND(AVG((death_date - birth_date)::numeric / 365.2425), 6) FROM valid
) s;

CREATE OR REPLACE VIEW eindhoven_experiment.q08_option1
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH cohort AS (
    SELECT ps.person_id, b.birth_date_parsed, d.death_date_parsed
    FROM eindhoven_option1.parental_status ps
    JOIN eindhoven_option1.person_birth b USING (person_id)
    JOIN eindhoven_option1.person_death d USING (person_id)
    WHERE ps.father_status = 'not_recorded'
      AND ps.mother_status = 'not_recorded'
      AND b.birth_date_status = 'valid'
      AND d.death_date_status = 'valid'
      AND d.death_date_parsed >= b.birth_date_parsed
)
SELECT 'Q8', 'option1', metric, 'no_recorded_parents_valid_dates', NULL::text, value_numeric, NULL::text
FROM (
    SELECT 'persons_used'::text AS metric, COUNT(*)::numeric AS value_numeric FROM cohort
    UNION ALL
    SELECT 'avg_age_at_death_years', ROUND(AVG((death_date_parsed - birth_date_parsed)::numeric / 365.2425), 6) FROM cohort
) s;

CREATE OR REPLACE VIEW eindhoven_experiment.q08_option2
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH cohort AS (
    SELECT p.person_id, b.birth_date_parsed, d.death_date_parsed
    FROM eindhoven_option2.person p
    JOIN eindhoven_option2.person_birth_date b USING (person_id)
    JOIN eindhoven_option2.person_death_date d USING (person_id)
    WHERE NOT EXISTS (SELECT 1 FROM eindhoven_option2.parent_link pl WHERE pl.child_id = p.person_id AND pl.parent_role = 'father')
      AND NOT EXISTS (SELECT 1 FROM eindhoven_option2.parent_link pl WHERE pl.child_id = p.person_id AND pl.parent_role = 'mother')
      AND d.death_date_parsed >= b.birth_date_parsed
)
SELECT 'Q8', 'option2', metric, 'no_recorded_parents_valid_dates', NULL::text, value_numeric, NULL::text
FROM (
    SELECT 'persons_used'::text AS metric, COUNT(*)::numeric AS value_numeric FROM cohort
    UNION ALL
    SELECT 'avg_age_at_death_years', ROUND(AVG((death_date_parsed - birth_date_parsed)::numeric / 365.2425), 6) FROM cohort
) s;

-- Q9: Occupation distribution by sex.
CREATE OR REPLACE VIEW eindhoven_experiment.q09_baseline_naive
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH occ AS (
    SELECT p.id AS person_id,
           p.sexe::text AS sexe,
           regexp_replace(coalesce(sb.st_beroep, b.beroep), '[^[:print:]]', '', 'g') AS occupation_label
    FROM eindhoven_baseline.id_person p
    JOIN eindhoven_baseline.idberoep b ON b.id = p.id
    LEFT JOIN eindhoven_baseline.stberoep sb ON sb.beroep = b.beroep
    WHERE btrim(coalesce(b.beroep, '')) <> ''
)
SELECT 'Q9'::text, 'baseline_naive'::text, metric, sexe, occupation_label, value_numeric, NULL::text
FROM (
    SELECT 'occupation_rows'::text AS metric, sexe, occupation_label, COUNT(*)::numeric AS value_numeric
    FROM occ GROUP BY sexe, occupation_label
    UNION ALL
    SELECT 'distinct_persons'::text AS metric, sexe, occupation_label, COUNT(DISTINCT person_id)::numeric
    FROM occ GROUP BY sexe, occupation_label
) s;

CREATE OR REPLACE VIEW eindhoven_experiment.q09_baseline_aware
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH occ AS (
    SELECT p.id AS person_id,
           p.sexe::text AS sexe,
           sb.st_beroep AS occupation_label
    FROM eindhoven_baseline.id_person p
    JOIN eindhoven_baseline.idberoep b ON b.id = p.id
    JOIN eindhoven_baseline.stberoep sb ON sb.beroep = b.beroep
    WHERE NOT eindhoven_experiment.is_missing_or_placeholder_occupation(b.beroep)
)
SELECT 'Q9'::text, 'baseline_aware'::text, metric, sexe, occupation_label, value_numeric, NULL::text
FROM (
    SELECT 'occupation_rows'::text AS metric, sexe, occupation_label, COUNT(*)::numeric AS value_numeric
    FROM occ GROUP BY sexe, occupation_label
    UNION ALL
    SELECT 'distinct_persons'::text AS metric, sexe, occupation_label, COUNT(DISTINCT person_id)::numeric
    FROM occ GROUP BY sexe, occupation_label
) s;

CREATE OR REPLACE VIEW eindhoven_experiment.q09_option1
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH occ AS (
    SELECT p.person_id,
           p.sexe::text AS sexe,
           so.st_occupation AS occupation_label
    FROM eindhoven_option1.person p
    JOIN eindhoven_option1.occupation o ON o.person_id = p.person_id
    JOIN eindhoven_option1.standard_occupation so ON so.standard_occupation_id = o.standard_occupation_id
    WHERE o.occupation_status = 'recorded'
)
SELECT 'Q9', 'option1', metric, sexe, occupation_label, value_numeric, NULL::text
FROM (
    SELECT 'occupation_rows'::text AS metric, sexe, occupation_label, COUNT(*)::numeric AS value_numeric
    FROM occ GROUP BY sexe, occupation_label
    UNION ALL
    SELECT 'distinct_persons'::text AS metric, sexe, occupation_label, COUNT(DISTINCT person_id)::numeric
    FROM occ GROUP BY sexe, occupation_label
) s;

CREATE OR REPLACE VIEW eindhoven_experiment.q09_option2
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH occ AS (
    SELECT p.person_id,
           p.sexe::text AS sexe,
           so.st_occupation AS occupation_label
    FROM eindhoven_option2.person p
    JOIN eindhoven_option2.occupation_event oe ON oe.person_id = p.person_id
    JOIN eindhoven_option2.occupation_standardization os USING (occupation_event_id)
    JOIN eindhoven_option2.standard_occupation so USING (standard_occupation_id)
)
SELECT 'Q9', 'option2', metric, sexe, occupation_label, value_numeric, NULL::text
FROM (
    SELECT 'occupation_rows'::text AS metric, sexe, occupation_label, COUNT(*)::numeric AS value_numeric
    FROM occ GROUP BY sexe, occupation_label
    UNION ALL
    SELECT 'distinct_persons'::text AS metric, sexe, occupation_label, COUNT(DISTINCT person_id)::numeric
    FROM occ GROUP BY sexe, occupation_label
) s;

-- Q10: Percentage of children with the same standardised occupation as either parent.
CREATE OR REPLACE VIEW eindhoven_experiment.q10_baseline_naive
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH person_occ AS (
    SELECT DISTINCT b.id AS person_id,
           regexp_replace(coalesce(sb.st_beroep, b.beroep), '[^[:print:]]', '', 'g') AS occupation_label
    FROM eindhoven_baseline.idberoep b
    LEFT JOIN eindhoven_baseline.stberoep sb ON sb.beroep = b.beroep
    WHERE btrim(coalesce(b.beroep, '')) <> ''
), parent_edges AS (
    SELECT p.id AS child_id, p.id_vader AS parent_id, 'father'::text AS parent_role
    FROM eindhoven_baseline.id_person p
    WHERE btrim(coalesce(p.id_vader, '')) <> ''
    UNION ALL
    SELECT p.id AS child_id, p.id_moeder AS parent_id, 'mother'::text AS parent_role
    FROM eindhoven_baseline.id_person p
    WHERE btrim(coalesce(p.id_moeder, '')) <> ''
), cohort AS (
    SELECT DISTINCT pe.child_id
    FROM parent_edges pe
    WHERE EXISTS (SELECT 1 FROM person_occ co WHERE co.person_id = pe.child_id)
), same_as_parent AS (
    SELECT DISTINCT pe.child_id
    FROM parent_edges pe
    JOIN person_occ child_occ ON child_occ.person_id = pe.child_id
    JOIN person_occ parent_occ ON parent_occ.person_id = pe.parent_id
                             AND parent_occ.occupation_label = child_occ.occupation_label
)
SELECT 'Q10'::text, 'baseline_naive'::text, metric, 'source_literal_parents_and_occupations'::text, NULL::text, value_numeric, NULL::text
FROM (
    SELECT 'children_considered'::text AS metric, COUNT(*)::numeric AS value_numeric FROM cohort
    UNION ALL
    SELECT 'children_same_as_parent', COUNT(*)::numeric FROM same_as_parent
    UNION ALL
    SELECT 'percentage_same_as_parent',
           ROUND(100.0 * (SELECT COUNT(*) FROM same_as_parent)::numeric / NULLIF((SELECT COUNT(*) FROM cohort), 0), 6)
) s;

CREATE OR REPLACE VIEW eindhoven_experiment.q10_baseline_aware
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH person_occ AS (
    SELECT DISTINCT b.id AS person_id,
           sb.st_beroep AS occupation_label
    FROM eindhoven_baseline.idberoep b
    JOIN eindhoven_baseline.stberoep sb ON sb.beroep = b.beroep
    WHERE NOT eindhoven_experiment.is_missing_or_placeholder_occupation(b.beroep)
), parent_edges AS (
    SELECT p.id AS child_id, p.id_vader AS parent_id, 'father'::text AS parent_role
    FROM eindhoven_baseline.id_person p
    WHERE NOT eindhoven_experiment.is_missing_source_id(p.id_vader)
      AND EXISTS (SELECT 1 FROM eindhoven_baseline.id_person pp WHERE pp.id = p.id_vader)
    UNION ALL
    SELECT p.id AS child_id, p.id_moeder AS parent_id, 'mother'::text AS parent_role
    FROM eindhoven_baseline.id_person p
    WHERE NOT eindhoven_experiment.is_missing_source_id(p.id_moeder)
      AND EXISTS (SELECT 1 FROM eindhoven_baseline.id_person pp WHERE pp.id = p.id_moeder)
), cohort AS (
    SELECT DISTINCT pe.child_id
    FROM parent_edges pe
    WHERE EXISTS (SELECT 1 FROM person_occ co WHERE co.person_id = pe.child_id)
), same_as_parent AS (
    SELECT DISTINCT pe.child_id
    FROM parent_edges pe
    JOIN person_occ child_occ ON child_occ.person_id = pe.child_id
    JOIN person_occ parent_occ ON parent_occ.person_id = pe.parent_id
                             AND parent_occ.occupation_label = child_occ.occupation_label
)
SELECT 'Q10'::text, 'baseline_aware'::text, metric, 'recorded_parents_and_standardised_occupations'::text, NULL::text, value_numeric, NULL::text
FROM (
    SELECT 'children_considered'::text AS metric, COUNT(*)::numeric AS value_numeric FROM cohort
    UNION ALL
    SELECT 'children_same_as_parent', COUNT(*)::numeric FROM same_as_parent
    UNION ALL
    SELECT 'percentage_same_as_parent',
           ROUND(100.0 * (SELECT COUNT(*) FROM same_as_parent)::numeric / NULLIF((SELECT COUNT(*) FROM cohort), 0), 6)
) s;

CREATE OR REPLACE VIEW eindhoven_experiment.q10_option1
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH person_occ AS (
    SELECT DISTINCT o.person_id, so.st_occupation AS occupation_label
    FROM eindhoven_option1.occupation o
    JOIN eindhoven_option1.standard_occupation so ON so.standard_occupation_id = o.standard_occupation_id
    WHERE o.occupation_status = 'recorded'
), parent_edges AS (
    SELECT person_id AS child_id, father_id AS parent_id, 'father'::text AS parent_role
    FROM eindhoven_option1.parental_status
    WHERE father_status = 'recorded'
    UNION ALL
    SELECT person_id AS child_id, mother_id AS parent_id, 'mother'::text AS parent_role
    FROM eindhoven_option1.parental_status
    WHERE mother_status = 'recorded'
), cohort AS (
    SELECT DISTINCT pe.child_id
    FROM parent_edges pe
    WHERE EXISTS (SELECT 1 FROM person_occ co WHERE co.person_id = pe.child_id)
), same_as_parent AS (
    SELECT DISTINCT pe.child_id
    FROM parent_edges pe
    JOIN person_occ child_occ ON child_occ.person_id = pe.child_id
    JOIN person_occ parent_occ ON parent_occ.person_id = pe.parent_id
                             AND parent_occ.occupation_label = child_occ.occupation_label
)
SELECT 'Q10', 'option1', metric, 'recorded_parents_and_occupations', NULL::text, value_numeric, NULL::text
FROM (
    SELECT 'children_considered'::text AS metric, COUNT(*)::numeric AS value_numeric FROM cohort
    UNION ALL
    SELECT 'children_same_as_parent', COUNT(*)::numeric FROM same_as_parent
    UNION ALL
    SELECT 'percentage_same_as_parent',
           ROUND(100.0 * (SELECT COUNT(*) FROM same_as_parent)::numeric / NULLIF((SELECT COUNT(*) FROM cohort), 0), 6)
) s;

CREATE OR REPLACE VIEW eindhoven_experiment.q10_option2
(qid, variant, metric, dimension1, dimension2, value_numeric, value_text) AS
WITH person_occ AS (
    SELECT DISTINCT oe.person_id, so.st_occupation AS occupation_label
    FROM eindhoven_option2.occupation_event oe
    JOIN eindhoven_option2.occupation_standardization os USING (occupation_event_id)
    JOIN eindhoven_option2.standard_occupation so USING (standard_occupation_id)
), parent_edges AS (
    SELECT child_id, parent_id, parent_role::text AS parent_role
    FROM eindhoven_option2.parent_link
), cohort AS (
    SELECT DISTINCT pe.child_id
    FROM parent_edges pe
    WHERE EXISTS (SELECT 1 FROM person_occ co WHERE co.person_id = pe.child_id)
), same_as_parent AS (
    SELECT DISTINCT pe.child_id
    FROM parent_edges pe
    JOIN person_occ child_occ ON child_occ.person_id = pe.child_id
    JOIN person_occ parent_occ ON parent_occ.person_id = pe.parent_id
                             AND parent_occ.occupation_label = child_occ.occupation_label
)
SELECT 'Q10', 'option2', metric, 'recorded_parents_and_occupations', NULL::text, value_numeric, NULL::text
FROM (
    SELECT 'children_considered'::text AS metric, COUNT(*)::numeric AS value_numeric FROM cohort
    UNION ALL
    SELECT 'children_same_as_parent', COUNT(*)::numeric FROM same_as_parent
    UNION ALL
    SELECT 'percentage_same_as_parent',
           ROUND(100.0 * (SELECT COUNT(*) FROM same_as_parent)::numeric / NULLIF((SELECT COUNT(*) FROM cohort), 0), 6)
) s;

INSERT INTO eindhoven_experiment.benchmark_query_registry
(qid, variant, view_name, complexity, task, operation_type, semantic_target, expected_difference)
VALUES
('Q1','baseline_naive','eindhoven_experiment.q01_baseline_naive','Simple','Average number of children per recorded father and mother','Aggregation; grouping; recursive relationship validation','Measure child-to-parent relationships separately for fathers and mothers.','Naive baseline treats parent id 0 and unresolved parent identifiers as ordinary parent identifiers.'),
('Q1','baseline_aware','eindhoven_experiment.q01_baseline_aware','Simple','Average number of children per recorded father and mother','Aggregation; grouping; recursive relationship validation','Measure child-to-parent relationships separately for fathers and mothers.','Aware baseline excludes blank/zero and unresolved parent identifiers.'),
('Q1','option1','eindhoven_experiment.q01_option1','Simple','Average number of children per recorded father and mother','Aggregation; grouping; recursive relationship validation','Measure child-to-parent relationships separately for fathers and mothers.','Option 1 uses recorded father/mother statuses only.'),
('Q1','option2','eindhoven_experiment.q01_option2','Simple','Average number of children per recorded father and mother','Aggregation; grouping; recursive relationship validation','Measure child-to-parent relationships separately for fathers and mothers.','Option 2 uses recorded parent_link facts only.'),
('Q2','baseline_naive','eindhoven_experiment.q02_baseline_naive','Simple','Count individuals without a substantive occupation','Anti-join; classification; semantic placeholder decoding','Count persons without recorded substantive occupation.','Naive baseline uses only an anti-join, so explicit GEEN/ZONDER/ZONDER.BEROEP occupation rows are missed.'),
('Q2','baseline_aware','eindhoven_experiment.q02_baseline_aware','Simple','Count individuals without a substantive occupation','Anti-join; classification; semantic placeholder decoding','Count persons without recorded substantive occupation.','Aware baseline treats no tuple, blanks, GEEN, ZONDER, ZONDER.BEROEP, and GEEN.BEROEP as no substantive occupation.'),
('Q2','option1','eindhoven_experiment.q02_option1','Simple','Count individuals without a substantive occupation','Anti-join; classification; semantic placeholder decoding','Count persons without recorded substantive occupation.','Option 1 uses occupation_status to include explicit none-like occupations.'),
('Q2','option2','eindhoven_experiment.q02_option2','Simple','Count individuals without a substantive occupation','Anti-join; classification; semantic placeholder decoding','Count persons without recorded substantive occupation.','Option 2 uses absence of occupation_standardization facts, with none-like cases stored as statuses.'),
('Q3','baseline_naive','eindhoven_experiment.q03_baseline_naive','Simple','Count individuals with no death date','Classification; filtering','Measure missing or non-valid death-date information.','Naive baseline checks only literal blank/zero source values and misses invalid dates that still look filled in.'),
('Q3','baseline_aware','eindhoven_experiment.q03_baseline_aware','Simple','Count individuals with no death date','Classification; filtering','Measure missing or non-valid death-date information.','Aware baseline uses safe YYYYMMDD parsing so missing, partial, zero, and impossible dates are non-valid.'),
('Q3','option1','eindhoven_experiment.q03_option1','Simple','Count individuals with no death date','Classification; filtering','Measure missing or non-valid death-date information.','Option 1 exposes death_date_status.'),
('Q3','option2','eindhoven_experiment.q03_option2','Simple','Count individuals with no death date','Classification; filtering','Measure missing or non-valid death-date information.','Option 2 separates valid death-date facts from death-date status records.'),
('Q4','baseline_naive','eindhoven_experiment.q04_baseline_naive','Simple','Average number of individuals per recorded household','Aggregation; grouping; relationship validation','Measure persons per recorded household.','Naive baseline treats hid = 0 as an ordinary household identifier.'),
('Q4','baseline_aware','eindhoven_experiment.q04_baseline_aware','Simple','Average number of individuals per recorded household','Aggregation; grouping; relationship validation','Measure persons per recorded household.','Aware baseline excludes blank and zero household identifiers.'),
('Q4','option1','eindhoven_experiment.q04_option1','Simple','Average number of individuals per recorded household','Aggregation; grouping; relationship validation','Measure persons per recorded household.','Option 1 uses household_status = recorded.'),
('Q4','option2','eindhoven_experiment.q04_option2','Simple','Average number of individuals per recorded household','Aggregation; grouping; relationship validation','Measure persons per recorded household.','Option 2 uses person_household facts only.'),
('Q5','baseline_naive','eindhoven_experiment.q05_baseline_naive','Medium','Average most recent literacy rate among individuals with a literacy record','Aggregation; filtering; latest-record selection','Compute literacy at person level by selecting the most recent literacy observation.','Naive baseline ranks raw literacy source rows and treats any non-1 value as non-literate.'),
('Q5','baseline_aware','eindhoven_experiment.q05_baseline_aware','Medium','Average most recent literacy rate among individuals with a literacy record','Aggregation; filtering; latest-record selection','Compute literacy at person level by selecting the most recent literacy observation.','Aware baseline filters to explicit literacy values and ranks using safely parsed dates.'),
('Q5','option1','eindhoven_experiment.q05_option1','Medium','Average most recent literacy rate among individuals with a literacy record','Aggregation; filtering; latest-record selection','Compute literacy at person level by selecting the most recent literacy observation.','Option 1 uses literacy enum, status, and parsed dates.'),
('Q5','option2','eindhoven_experiment.q05_option2','Medium','Average most recent literacy rate among individuals with a literacy record','Aggregation; filtering; latest-record selection','Compute literacy at person level by selecting the most recent literacy observation.','Option 2 separates literacy events, values, and dates.'),
('Q6','baseline_naive','eindhoven_experiment.q06_baseline_naive','Medium','Average age at marriage per gender','Join; temporal calculation; aggregation','Compute average age at marriage per sex using valid birth and marriage dates.','Naive baseline uses source years only and does not validate full source dates.'),
('Q6','baseline_aware','eindhoven_experiment.q06_baseline_aware','Medium','Average age at marriage per gender','Join; temporal calculation; aggregation','Compute average age at marriage per sex using valid birth and marriage dates.','Aware baseline validates complete birth and marriage dates before calculating age.'),
('Q6','option1','eindhoven_experiment.q06_option1','Medium','Average age at marriage per gender','Join; temporal calculation; aggregation','Compute average age at marriage per sex using valid birth and marriage dates.','Option 1 uses role statuses and parsed valid dates.'),
('Q6','option2','eindhoven_experiment.q06_option2','Medium','Average age at marriage per gender','Join; temporal calculation; aggregation','Compute average age at marriage per sex using valid birth and marriage dates.','Option 2 uses marriage_partner and marriage_date facts.'),
('Q7','baseline_naive','eindhoven_experiment.q07_baseline_naive','Medium','Coverage of birthplace standardisation','Join; aggregation','Partition persons into recorded/matched, missing, and unresolved birthplace cases.','Naive baseline reports only birthplace rows that match the standard-place table.'),
('Q7','baseline_aware','eindhoven_experiment.q07_baseline_aware','Medium','Coverage of birthplace standardisation','Join; aggregation','Partition persons into recorded/matched, missing, and unresolved birthplace cases.','Aware baseline separates missing, matched, and unresolved birthplace values.'),
('Q7','option1','eindhoven_experiment.q07_option1','Medium','Coverage of birthplace standardisation','Join; aggregation','Partition persons into recorded/matched, missing, and unresolved birthplace cases.','Option 1 exposes birth_place_status.'),
('Q7','option2','eindhoven_experiment.q07_option2','Medium','Coverage of birthplace standardisation','Join; aggregation','Partition persons into recorded/matched, missing, and unresolved birthplace cases.','Option 2 separates birthplace facts from birthplace status records.'),
('Q8','baseline_naive','eindhoven_experiment.q08_baseline_naive','Complex','Average age at death for individuals without parental information','Aggregation; validation; filtering','Compute average age at death among persons with no usable recorded parents and valid dates.','Naive baseline uses literal parent id 0 and source years only.'),
('Q8','baseline_aware','eindhoven_experiment.q08_baseline_aware','Complex','Average age at death for individuals without parental information','Aggregation; validation; filtering','Compute average age at death among persons with no usable recorded parents and valid dates.','Aware baseline treats blank/zero and unresolved parent identifiers as no usable recorded parent and validates full dates.'),
('Q8','option1','eindhoven_experiment.q08_option1','Complex','Average age at death for individuals without parental information','Aggregation; validation; filtering','Compute average age at death among persons with no usable recorded parents and valid dates.','Option 1 uses parent and date statuses.'),
('Q8','option2','eindhoven_experiment.q08_option2','Complex','Average age at death for individuals without parental information','Aggregation; validation; filtering','Compute average age at death among persons with no usable recorded parents and valid dates.','Option 2 uses absence of parent_link facts plus valid date fact tables.'),
('Q9','baseline_naive','eindhoven_experiment.q09_baseline_naive','Complex','Occupation distribution by sex','Aggregation; classification; join','Compute substantive standardised occupation distribution by sex.','Naive baseline treats placeholders and unstandardised occupation strings as ordinary occupation values.'),
('Q9','baseline_aware','eindhoven_experiment.q09_baseline_aware','Complex','Occupation distribution by sex','Aggregation; classification; join','Compute substantive standardised occupation distribution by sex.','Aware baseline filters no-occupation placeholders and requires a standardised occupation match.'),
('Q9','option1','eindhoven_experiment.q09_option1','Complex','Occupation distribution by sex','Aggregation; classification; join','Compute substantive standardised occupation distribution by sex.','Option 1 filters to occupation_status = recorded.'),
('Q9','option2','eindhoven_experiment.q09_option2','Complex','Occupation distribution by sex','Aggregation; classification; join','Compute substantive standardised occupation distribution by sex.','Option 2 uses standardised occupation facts.'),
('Q10','baseline_naive','eindhoven_experiment.q10_baseline_naive','Complex','Percentage of children having the same standardised occupation as either of their parents','Recursive self-join; event-table reduction; standardisation; aggregation','Compare child and parent standardised occupation labels.','Naive baseline treats parent id 0 and placeholder/unstandardised occupations as valid comparison values.'),
('Q10','baseline_aware','eindhoven_experiment.q10_baseline_aware','Complex','Percentage of children having the same standardised occupation as either of their parents','Recursive self-join; event-table reduction; standardisation; aggregation','Compare child and parent standardised occupation labels.','Aware baseline uses only resolved parent identifiers and substantive standardised occupations.'),
('Q10','option1','eindhoven_experiment.q10_option1','Complex','Percentage of children having the same standardised occupation as either of their parents','Recursive self-join; event-table reduction; standardisation; aggregation','Compare child and parent standardised occupation labels.','Option 1 uses recorded parent links and recorded substantive occupations.'),
('Q10','option2','eindhoven_experiment.q10_option2','Complex','Percentage of children having the same standardised occupation as either of their parents','Recursive self-join; event-table reduction; standardisation; aggregation','Compare child and parent standardised occupation labels.','Option 2 uses parent_link and occupation_standardization facts.');

COMMIT;
