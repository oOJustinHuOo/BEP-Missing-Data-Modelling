-- Baseline load script for the Eindhoven dataset

BEGIN;

DROP SCHEMA IF EXISTS eindhoven_baseline CASCADE;
CREATE SCHEMA eindhoven_baseline;

-- Core tables

CREATE TABLE eindhoven_baseline.id_person (
    id          TEXT,
    id_vader    TEXT,
    id_moeder   TEXT,
    hid         TEXT,
    sexe        TEXT,
    anaam       TEXT,
    vnaam       TEXT,
    gdatum      TEXT,
    gplaats     TEXT,
    odatum      TEXT,
    relatie     TEXT,
    generation  TEXT,
    religion    TEXT
);

CREATE TABLE eindhoven_baseline.idberoep (
    id       TEXT,
    datum    TEXT,
    kaart    TEXT,
    beroep   TEXT
);

CREATE TABLE eindhoven_baseline.idanalf (
    id       TEXT,
    datum    TEXT,
    kaart    TEXT,
    analf    TEXT
);

CREATE TABLE eindhoven_baseline.idhuw (
    hdatum   TEXT,
    id_man   TEXT,
    id_vrouw TEXT,
    hplaats  TEXT
);

CREATE TABLE eindhoven_baseline.hid_household (
    hid      TEXT,
    anaam    TEXT,
    vnaam    TEXT
);

CREATE TABLE eindhoven_baseline.stberoep (
    beroep     TEXT,
    st_beroep  TEXT,
    giele      TEXT,
    tulder     TEXT,
    egp        TEXT
);

CREATE TABLE eindhoven_baseline.stplaats (
    plaats      TEXT,
    st_plaats   TEXT,
    wagcode     TEXT,
    x           TEXT,
    y           TEXT,
    prot        TEXT,
    stad        TEXT,
    zand        TEXT
);

-- Loads the data from the CSVs
-- Run this from the repository root in psql


\copy eindhoven_baseline.id_person FROM 'data/eindhoven_baseline/id_person.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')

\copy eindhoven_baseline.idberoep FROM 'data/eindhoven_baseline/idberoep.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')

\copy eindhoven_baseline.idanalf FROM 'data/eindhoven_baseline/idanalf.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')

\copy eindhoven_baseline.idhuw FROM 'data/eindhoven_baseline/idhuw.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')

\copy eindhoven_baseline.hid_household FROM 'data/eindhoven_baseline/hid_household.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')

\copy eindhoven_baseline.stberoep FROM 'data/eindhoven_baseline/stberoep.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')

\copy eindhoven_baseline.stplaats FROM 'data/eindhoven_baseline/stplaats.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')

-- indices

CREATE INDEX idx_id_person_id         ON eindhoven_baseline.id_person (id);
CREATE INDEX idx_id_person_id_vader   ON eindhoven_baseline.id_person (id_vader);
CREATE INDEX idx_id_person_id_moeder  ON eindhoven_baseline.id_person (id_moeder);
CREATE INDEX idx_id_person_hid        ON eindhoven_baseline.id_person (hid);

CREATE INDEX idx_idberoep_id          ON eindhoven_baseline.idberoep (id);
CREATE INDEX idx_idberoep_beroep      ON eindhoven_baseline.idberoep (beroep);

CREATE INDEX idx_idanalf_id           ON eindhoven_baseline.idanalf (id);

CREATE INDEX idx_idhuw_id_man         ON eindhoven_baseline.idhuw (id_man);
CREATE INDEX idx_idhuw_id_vrouw       ON eindhoven_baseline.idhuw (id_vrouw);

CREATE INDEX idx_hid_household_hid    ON eindhoven_baseline.hid_household (hid);

CREATE INDEX idx_stberoep_beroep      ON eindhoven_baseline.stberoep (beroep);
CREATE INDEX idx_stplaats_plaats      ON eindhoven_baseline.stplaats (plaats);
CREATE INDEX idx_stplaats_st_plaats   ON eindhoven_baseline.stplaats (st_plaats);

COMMIT;

-- checks

SELECT 'id_person' AS table_name, COUNT(*) AS row_count
FROM eindhoven_baseline.id_person
UNION ALL
SELECT 'idberoep', COUNT(*) FROM eindhoven_baseline.idberoep
UNION ALL
SELECT 'idanalf', COUNT(*) FROM eindhoven_baseline.idanalf
UNION ALL
SELECT 'idhuw', COUNT(*) FROM eindhoven_baseline.idhuw
UNION ALL
SELECT 'hid_household', COUNT(*) FROM eindhoven_baseline.hid_household
UNION ALL
SELECT 'stberoep', COUNT(*) FROM eindhoven_baseline.stberoep
UNION ALL
SELECT 'stplaats', COUNT(*) FROM eindhoven_baseline.stplaats
ORDER BY table_name;