"""
This file creates Option 1 CSVs from the baseline CSVs.

Outputs: a CSV per Option 1 table
"""
import argparse
import csv
import datetime as dt
from pathlib import Path

PLACE_UNKNOWN_VALUES = {"ONBEKEND", "UNKNOWN", "ONBEK."}
OCCUPATION_NONE_VALUES = {"GEEN", "ZONDER", "ZONDER.BEROEP"}
RELIGION_NONE_VALUES = {"GEEN"}
RELIGION_UNKNOWN_VALUES = {"ONB", "ONBEKEND", "?"}

def norm(value):
    return (value or "").strip()


def norm_upper(value):
    return norm(value).upper()


def parse_int(value):
    s = norm(value)
    if s == "":
        return None
    try:
        return int(s)
    except ValueError:
        return None


def parse_source_date(raw):
    """
    status for date strings.

    0/blank/00000000 -> missing.
    YYYY0000 -> partial year precision.
    YYYYMM00 -> partial month precision.
    Valid YYYYMMDD -> parsed ISO date.
    Everything else -> invalid.
    """
    s = norm(raw)
    result = {
        "raw": s or None,
        "year": None,
        "month": None,
        "day": None,
        "parsed": None,
        "status": "missing",
        "precision": "none",
    }
    if s in {"", "0", "00000000"}:
        return result
    if len(s) != 8 or not s.isdigit():
        result["status"] = "invalid"
        return result

    year = int(s[:4])
    month = int(s[4:6])
    day = int(s[6:8])
    result["year"] = year

    if month == 0 and day == 0:
        result["status"] = "partial"
        result["precision"] = "year"
        return result
    if 1 <= month <= 12 and day == 0:
        result["month"] = month
        result["status"] = "partial"
        result["precision"] = "month"
        return result

    result["month"] = month if 1 <= month <= 12 else None
    result["day"] = day if 1 <= day <= 31 else None
    try:
        parsed = dt.date(year, month, day)
    except ValueError:
        result["status"] = "invalid"
        result["precision"] = "none"
        result["year"] = None
        result["month"] = None
        result["day"] = None
        return result

    result["parsed"] = parsed.isoformat()
    result["status"] = "valid"
    result["precision"] = "day"
    return result


def classify_religion(raw):
    s = norm(raw)
    su = s.upper()
    if s == "":
        return None, "missing"
    if su in RELIGION_NONE_VALUES:
        return s, "none"
    if su in RELIGION_UNKNOWN_VALUES:
        return s, "unknown"
    return s, "recorded"


def classify_place(raw, raw_to_place_id):
    s = norm(raw)
    if s == "":
        return None, "missing", None
    if norm_upper(s) in PLACE_UNKNOWN_VALUES:
        return None, "unknown", s
    if s in raw_to_place_id:
        return raw_to_place_id[s], "recorded", s
    return None, "recorded_but_not_in_standard_place_table", s


def classify_parent(raw, valid_person_ids):
    s = norm(raw)
    if s in {"", "0"}:
        return None, "not_recorded", s or None
    parsed = parse_int(s)
    if parsed is None:
        return None, "unknown", s
    if parsed in valid_person_ids:
        return parsed, "recorded", s
    return None, "recorded_but_not_in_person_table", s


def classify_household(raw, valid_household_ids):
    s = norm(raw)
    if s in {"", "0"}:
        return None, "not_recorded", s or None
    parsed = parse_int(s)
    if parsed is None:
        return None, "unknown", s
    if parsed in valid_household_ids:
        return parsed, "recorded", s
    return None, "recorded_but_not_in_household_table", s


def classify_occupation(raw, raw_to_occ_id):
    s = norm(raw)
    su = s.upper()
    if s == "":
        return None, "unknown", None
    if su in OCCUPATION_NONE_VALUES:
        return None, "none", s
    if s in raw_to_occ_id:
        return raw_to_occ_id[s], "recorded", s
    return None, "recorded_but_not_in_standard_occupation_table", s


def classify_literacy(raw):
    s = norm(raw)
    # for analf, 0 = analfabeet and 1 = alfabeet.
    if s == "1":
        return "literate", "recorded"
    if s == "0":
        return "illiterate", "recorded"
    if s == "":
        return None, "not_recorded"
    return None, "unknown"


def prot_value(raw):
    s = norm_upper(raw)
    return s if s in {"P", "K"} else None


def stad_value(raw):
    s = norm_upper(raw)
    return s if s in {"S", "D"} else None


def zand_value(raw):
    s = norm_upper(raw)
    return s if s in {"Z", "K"} else None


def read_csv(path):
    with path.open("r", encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f))


def write_csv(path, fieldnames, rows):
    with path.open("w", encoding="utf-8", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=fieldnames, extrasaction="ignore")
        writer.writeheader()
        for row in rows:
            writer.writerow({k: ("" if row.get(k) is None else row.get(k)) for k in fieldnames})


def build_standard_place(rows):
    place_rows= []
    raw_to_place_id = {}
    key_to_id = {}
    next_id = 1

    for row in rows:
        standardised_place = norm(row.get("st_plaats"))
        raw_place = norm(row.get("plaats"))
        if standardised_place == "":
            continue
        key = (
            standardised_place,
            parse_int(row.get("wagcode")),
            parse_int(row.get("x") or row.get("X")),
            parse_int(row.get("y") or row.get("Y")),
            prot_value(row.get("prot")),
            stad_value(row.get("stad")),
            zand_value(row.get("zand")),
        )
        if key not in key_to_id:
            key_to_id[key] = next_id
            place_rows.append({
                "place_id": next_id,
                "standardised_place": key[0],
                "wagcode": key[1],
                "x": key[2],
                "y": key[3],
                "prot": key[4],
                "stad": key[5],
                "zand": key[6],
            })
            next_id += 1
        if raw_place:
            raw_to_place_id[raw_place] = key_to_id[key]
    return place_rows, raw_to_place_id


def build_standard_occupation(rows):
    occ_rows = []
    raw_to_occ_id = {}
    key_to_id = {}
    next_id = 1

    for row in rows:
        st_occupation = norm(row.get("st_beroep"))
        raw_occupation = norm(row.get("beroep"))
        if st_occupation == "":
            continue
        key = (
            st_occupation,
            parse_int(row.get("giele")),
            parse_int(row.get("tulder")),
            parse_int(row.get("egp")),
        )
        if key not in key_to_id:
            key_to_id[key] = next_id
            occ_rows.append({
                "standard_occupation_id": next_id,
                "st_occupation": key[0],
                "giele": key[1],
                "tulder": key[2],
                "egp": key[3],
            })
            next_id += 1
        if raw_occupation:
            raw_to_occ_id[raw_occupation] = key_to_id[key]
    return occ_rows, raw_to_occ_id


def add_date_fields(prefix, parsed):
    return {
        f"{prefix}_date_raw": parsed["raw"],
        f"{prefix}_year": parsed["year"],
        f"{prefix}_month": parsed["month"],
        f"{prefix}_day": parsed["day"],
        f"{prefix}_date_parsed": parsed["parsed"],
        f"{prefix}_date_status": parsed["status"],
        f"{prefix}_date_precision": parsed["precision"],
    }


def main():
    script_dir = Path(__file__).resolve().parent
    repo_root = script_dir.parent.parent

    ap = argparse.ArgumentParser(description="Transform baseline Eindhoven CSVs into redesigned Option 1 CSVs.")
    ap.add_argument("--baseline-dir", default=str(repo_root / "data" / "eindhoven_baseline"))
    ap.add_argument("--output-dir", default=str(repo_root / "data" / "option1"))
    args = ap.parse_args()

    baseline_dir = Path(args.baseline_dir)
    output_dir = Path(args.output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)

    id_person_rows = read_csv(baseline_dir / "id_person.csv")
    idberoep_rows = read_csv(baseline_dir / "idberoep.csv")
    idanalf_rows = read_csv(baseline_dir / "idanalf.csv")
    idhuw_rows = read_csv(baseline_dir / "idhuw.csv")
    hid_rows = read_csv(baseline_dir / "hid_household.csv")
    stberoep_rows = read_csv(baseline_dir / "stberoep.csv")
    stplaats_rows = read_csv(baseline_dir / "stplaats.csv")

    standard_place_rows, raw_place_to_id = build_standard_place(stplaats_rows)
    standard_occ_rows, raw_occ_to_id = build_standard_occupation(stberoep_rows)

    person_ids = {int(norm(r["id"])) for r in id_person_rows if norm(r.get("id"))}
    household_ids = {int(norm(r["hid"])) for r in hid_rows if norm(r.get("hid")) not in {"", "0"}}

    household_rows = []
    for row in hid_rows:
        hid = parse_int(row.get("hid"))
        if hid is None or hid == 0:
            continue
        household_rows.append({"household_id": hid, "anaam": norm(row.get("anaam")) or None, "vnaam": norm(row.get("vnaam")) or None})

    person_rows = []
    household_membership_rows = []
    parental_rows = []
    birth_rows = []
    death_rows = []

    for row in id_person_rows:
        person_id = parse_int(row.get("id"))
        religion_raw, religion_status = classify_religion(row.get("religion"))
        person_rows.append({
            "person_id": person_id,
            "sexe": norm(row.get("sexe")) or None,
            "anaam": norm(row.get("anaam")) or None,
            "vnaam": norm(row.get("vnaam")) or None,
            "relatie": parse_int(row.get("relatie")),
            "generation": parse_int(row.get("generation")),
            "religion_raw": religion_raw,
            "religion_status": religion_status,
        })

        household_id, household_status, household_raw = classify_household(row.get("hid"), household_ids)
        household_membership_rows.append({
            "person_id": person_id,
            "household_id": household_id,
            "household_status": household_status,
            "household_raw": household_raw,
        })

        father_id, father_status, father_raw = classify_parent(row.get("id_vader"), person_ids)
        mother_id, mother_status, mother_raw = classify_parent(row.get("id_moeder"), person_ids)
        parental_rows.append({
            "person_id": person_id,
            "father_id": father_id,
            "father_status": father_status,
            "father_raw": father_raw,
            "mother_id": mother_id,
            "mother_status": mother_status,
            "mother_raw": mother_raw,
        })

        bdate = parse_source_date(row.get("gdatum"))
        birth_place_id, birth_place_status, birth_place_raw = classify_place(row.get("gplaats"), raw_place_to_id)
        birth = {"person_id": person_id, **add_date_fields("birth", bdate)}
        birth.update({"birth_place_raw": birth_place_raw, "birth_place_id": birth_place_id, "birth_place_status": birth_place_status})
        birth_rows.append(birth)

        ddate = parse_source_date(row.get("odatum"))
        death_rows.append({"person_id": person_id, **add_date_fields("death", ddate)})

    occupation_rows = []
    for row in idberoep_rows:
        d = parse_source_date(row.get("datum"))
        occ_id, occ_status, occ_raw = classify_occupation(row.get("beroep"), raw_occ_to_id)
        occupation_rows.append({
            "person_id": parse_int(row.get("id")),
            "date_raw": d["raw"],
            "event_year": d["year"],
            "event_month": d["month"],
            "event_day": d["day"],
            "date_parsed": d["parsed"],
            "date_status": d["status"],
            "date_precision": d["precision"],
            "kaart": parse_int(row.get("kaart")),
            "occupation_raw": occ_raw,
            "standard_occupation_id": occ_id,
            "occupation_status": occ_status,
        })

    literacy_rows = []
    for row in idanalf_rows:
        d = parse_source_date(row.get("datum"))
        lit_value, lit_status = classify_literacy(row.get("analf"))
        literacy_rows.append({
            "person_id": parse_int(row.get("id")),
            "date_raw": d["raw"],
            "event_year": d["year"],
            "event_month": d["month"],
            "event_day": d["day"],
            "date_parsed": d["parsed"],
            "date_status": d["status"],
            "date_precision": d["precision"],
            "kaart": parse_int(row.get("kaart")),
            "literacy": lit_value,
            "literacy_status": lit_status,
        })

    marriage_rows = []
    for row in idhuw_rows:
        husband_id, husband_status, husband_raw = classify_parent(row.get("id_man"), person_ids)
        wife_id, wife_status, wife_raw = classify_parent(row.get("id_vrouw"), person_ids)
        d = parse_source_date(row.get("hdatum"))
        place_id, place_status, place_raw = classify_place(row.get("hplaats"), raw_place_to_id)
        marriage_rows.append({
            "husband_id": husband_id,
            "husband_status": husband_status,
            "husband_raw": husband_raw,
            "wife_id": wife_id,
            "wife_status": wife_status,
            "wife_raw": wife_raw,
            "marriage_date_raw": d["raw"],
            "marriage_year": d["year"],
            "marriage_month": d["month"],
            "marriage_day": d["day"],
            "marriage_date_parsed": d["parsed"],
            "marriage_date_status": d["status"],
            "marriage_date_precision": d["precision"],
            "marriage_place_raw": place_raw,
            "marriage_place_id": place_id,
            "marriage_place_status": place_status,
        })

    files = {
        "household.csv": (["household_id", "anaam", "vnaam"], household_rows),
        "standard_place.csv": (["place_id", "standardised_place", "wagcode", "x", "y", "prot", "stad", "zand"], standard_place_rows),
        "standard_occupation.csv": (["standard_occupation_id", "st_occupation", "giele", "tulder", "egp"], standard_occ_rows),
        "person.csv": (["person_id", "sexe", "anaam", "vnaam", "relatie", "generation", "religion_raw", "religion_status"], person_rows),
        "household_membership_status.csv": (["person_id", "household_id", "household_status", "household_raw"], household_membership_rows),
        "parental_status.csv": (["person_id", "father_id", "father_status", "father_raw", "mother_id", "mother_status", "mother_raw"], parental_rows),
        "person_birth.csv": (["person_id", "birth_date_raw", "birth_year", "birth_month", "birth_day", "birth_date_parsed", "birth_date_status", "birth_date_precision", "birth_place_raw", "birth_place_id", "birth_place_status"], birth_rows),
        "person_death.csv": (["person_id", "death_date_raw", "death_year", "death_month", "death_day", "death_date_parsed", "death_date_status", "death_date_precision"], death_rows),
        "occupation.csv": (["person_id", "date_raw", "event_year", "event_month", "event_day", "date_parsed", "date_status", "date_precision", "kaart", "occupation_raw", "standard_occupation_id", "occupation_status"], occupation_rows),
        "literacy.csv": (["person_id", "date_raw", "event_year", "event_month", "event_day", "date_parsed", "date_status", "date_precision", "kaart", "literacy", "literacy_status"], literacy_rows),
        "marriage.csv": (["husband_id", "husband_status", "husband_raw", "wife_id", "wife_status", "wife_raw", "marriage_date_raw", "marriage_year", "marriage_month", "marriage_day", "marriage_date_parsed", "marriage_date_status", "marriage_date_precision", "marriage_place_raw", "marriage_place_id", "marriage_place_status"], marriage_rows),
    }

    for filename, (fieldnames, rows) in files.items():
        write_csv(output_dir / filename, fieldnames, rows)


if __name__ == "__main__":
    main()
