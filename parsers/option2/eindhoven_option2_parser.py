"""
This file creates Option 2 CSVs from the baseline CSVs.

Outputs: a CSV per Option 2 table.
"""
import argparse
import csv
import datetime as dt
from pathlib import Path

PLACE_UNKNOWN_VALUES = {"ONBEKEND", "UNKNOWN", "ONBEK."}
OCCUPATION_NONE_VALUES = {"GEEN", "ZONDER", "ZONDER.BEROEP"}
RELIGION_NONE_VALUES = {"GEEN"}
RELIGION_UNKNOWN_VALUES = {"ONB", "ONBEKEND", "?"}

GENERATION_POSITION_VALUES = {
    "-2": "2_generations_prior",
    "-1": "previous_generation",
    "0": "same_generation",
    "1": "next_generation",
    "2": "2_generations_post",
}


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
        return s, None
    if su in RELIGION_UNKNOWN_VALUES:
        return s, "unknown"
    return s, None


def classify_smallint_attribute(raw):
    s = norm(raw)
    if s == "":
        return None, "not_recorded", None
    parsed = parse_int(s)
    if parsed is None:
        return None, "unknown", s
    if parsed <= 0:
        return None, "not_recorded", s
    return parsed, None, None


def classify_generation(raw):
    s = norm(raw)
    if s == "":
        return None, "not_recorded", None
    generation_position = GENERATION_POSITION_VALUES.get(s)
    if generation_position is not None:
        return generation_position, None, None
    parsed = parse_int(s)
    if parsed is None:
        return None, "unknown", s
    return None, "unknown", s


def classify_place(raw, raw_to_place_id):
    s = norm(raw)
    if s == "":
        return None, "missing", None
    if norm_upper(s) in PLACE_UNKNOWN_VALUES:
        return None, "unknown", s
    if s in raw_to_place_id:
        return raw_to_place_id[s], None, None
    return None, "recorded_but_not_in_standard_place_table", s


def classify_person_ref(raw, valid_person_ids):
    s = norm(raw)
    if s in {"", "0"}:
        return None, "not_recorded", s or None
    parsed = parse_int(s)
    if parsed is None:
        return None, "unknown", s
    if parsed in valid_person_ids:
        return parsed, None, None
    return None, "recorded_but_not_in_person_table", s


def classify_household(raw, valid_household_ids):
    s = norm(raw)
    if s in {"", "0"}:
        return None, "not_recorded", s or None
    parsed = parse_int(s)
    if parsed is None:
        return None, "unknown", s
    if parsed in valid_household_ids:
        return parsed, None, None
    return None, "recorded_but_not_in_household_table", s


def classify_occupation(raw, raw_to_occ_id):
    s = norm(raw)
    su = s.upper()
    if s == "":
        return None, None, "unknown", None
    if su in OCCUPATION_NONE_VALUES:
        return None, None, "none", s
    if s in raw_to_occ_id:
        return s, raw_to_occ_id[s], None, None
    return None, None, "recorded_but_not_in_standard_occupation_table", s


def classify_literacy(raw):
    s = norm(raw)
    # For analf, 0 = analfabeet and 1 = alfabeet.
    if s == "1":
        return "literate", None
    if s == "0":
        return "illiterate", None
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
    place_rows = []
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


def add_status_date_fields(prefix, parsed):
    return {
        f"{prefix}_date_status": parsed["status"],
        f"{prefix}_date_raw": parsed["raw"],
        f"{prefix}_year": parsed["year"],
        f"{prefix}_month": parsed["month"],
        f"{prefix}_day": parsed["day"],
        f"{prefix}_date_precision": parsed["precision"],
    }


def add_event_date_status_fields(parsed):
    return {
        "date_status": parsed["status"],
        "date_raw": parsed["raw"],
        "event_year": parsed["year"],
        "event_month": parsed["month"],
        "event_day": parsed["day"],
        "date_precision": parsed["precision"],
    }


def main():
    script_dir = Path(__file__).resolve().parent
    repo_root = script_dir.parent.parent

    ap = argparse.ArgumentParser(description="Transform baseline Eindhoven CSVs into redesigned Option 2 CSVs.")
    ap.add_argument("--baseline-dir", default=str(repo_root / "data" / "eindhoven_baseline"))
    ap.add_argument("--output-dir", default=str(repo_root / "data" / "option2"))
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
        household_rows.append({
            "household_id": hid,
            "anaam": norm(row.get("anaam")) or None,
            "vnaam": norm(row.get("vnaam")) or None,
        })

    person_rows = []
    relation_rows = []
    relation_status_rows = []
    generation_rows = []
    generation_status_rows = []
    religion_rows = []
    religion_status_rows = []
    household_fact_rows = []
    household_status_rows = []
    parent_link_rows = []
    parent_status_rows = []
    birth_date_rows = []
    birth_date_status_rows = []
    birth_place_rows = []
    birth_place_status_rows = []
    death_date_rows = []
    death_date_status_rows = []

    for row in id_person_rows:
        person_id = parse_int(row.get("id"))
        person_rows.append({
            "person_id": person_id,
            "sexe": norm(row.get("sexe")) or None,
            "anaam": norm(row.get("anaam")) or None,
            "vnaam": norm(row.get("vnaam")) or None,
        })

        relatie_value, relatie_status, relatie_raw = classify_smallint_attribute(row.get("relatie"))
        if relatie_value is not None:
            relation_rows.append({"person_id": person_id, "relatie": relatie_value})
        else:
            relation_status_rows.append({
                "person_id": person_id,
                "relation_status": relatie_status,
                "relation_raw": relatie_raw,
            })

        generation_position, generation_status, generation_raw = classify_generation(row.get("generation"))
        if generation_position is not None:
            generation_rows.append({"person_id": person_id, "generation_position": generation_position})
        else:
            generation_status_rows.append({
                "person_id": person_id,
                "generation_status": generation_status,
                "generation_raw": generation_raw,
            })

        religion_value, religion_status = classify_religion(row.get("religion"))
        if religion_status is None:
            religion_rows.append({"person_id": person_id, "religion": religion_value})
        else:
            religion_status_rows.append({
                "person_id": person_id,
                "religion_status": religion_status,
                "religion_raw": religion_value,
            })

        household_id, household_status, household_raw = classify_household(row.get("hid"), household_ids)
        if household_id is not None:
            household_fact_rows.append({"person_id": person_id, "household_id": household_id})
        else:
            household_status_rows.append({
                "person_id": person_id,
                "household_status": household_status,
                "household_raw": household_raw,
            })

        for parent_role, raw_value in (("father", row.get("id_vader")), ("mother", row.get("id_moeder"))):
            parent_id, parent_status, parent_raw = classify_person_ref(raw_value, person_ids)
            if parent_id is not None:
                parent_link_rows.append({
                    "child_id": person_id,
                    "parent_role": parent_role,
                    "parent_id": parent_id,
                })
            else:
                parent_status_rows.append({
                    "child_id": person_id,
                    "parent_role": parent_role,
                    "parent_status": parent_status,
                    "parent_raw": parent_raw,
                })

        bdate = parse_source_date(row.get("gdatum"))
        if bdate["status"] == "valid":
            birth_date_rows.append({"person_id": person_id, "birth_date_parsed": bdate["parsed"]})
        else:
            birth_date_status_rows.append({"person_id": person_id, **add_status_date_fields("birth", bdate)})

        birth_place_id, birth_place_status, birth_place_raw = classify_place(row.get("gplaats"), raw_place_to_id)
        if birth_place_id is not None:
            birth_place_rows.append({"person_id": person_id, "place_id": birth_place_id})
        else:
            birth_place_status_rows.append({
                "person_id": person_id,
                "birth_place_status": birth_place_status,
                "birth_place_raw": birth_place_raw,
            })

        ddate = parse_source_date(row.get("odatum"))
        if ddate["status"] == "valid":
            death_date_rows.append({"person_id": person_id, "death_date_parsed": ddate["parsed"]})
        else:
            death_date_status_rows.append({"person_id": person_id, **add_status_date_fields("death", ddate)})

    occupation_event_rows = []
    occupation_date_rows = []
    occupation_date_status_rows = []
    occupation_value_rows = []
    occupation_std_rows = []
    occupation_status_rows = []
    occupation_event_id = 1

    for row in idberoep_rows:
        occupation_event_rows.append({
            "occupation_event_id": occupation_event_id,
            "person_id": parse_int(row.get("id")),
            "kaart": parse_int(row.get("kaart")),
        })
        d = parse_source_date(row.get("datum"))
        if d["status"] == "valid":
            occupation_date_rows.append({"occupation_event_id": occupation_event_id, "date_parsed": d["parsed"]})
        else:
            occupation_date_status_rows.append({
                "occupation_event_id": occupation_event_id,
                **add_event_date_status_fields(d),
            })

        occupation_value, standard_id, occupation_status, occupation_raw = classify_occupation(row.get("beroep"), raw_occ_to_id)
        if occupation_value is not None:
            occupation_value_rows.append({"occupation_event_id": occupation_event_id, "occupation": occupation_value})
            if standard_id is not None:
                occupation_std_rows.append({
                    "occupation_event_id": occupation_event_id,
                    "standard_occupation_id": standard_id,
                })
        else:
            occupation_status_rows.append({
                "occupation_event_id": occupation_event_id,
                "occupation_status": occupation_status,
                "occupation_raw": occupation_raw,
            })
        occupation_event_id += 1

    literacy_event_rows = []
    literacy_date_rows = []
    literacy_date_status_rows = []
    literacy_value_rows = []
    literacy_status_rows = []
    literacy_event_id = 1

    for row in idanalf_rows:
        literacy_event_rows.append({
            "literacy_event_id": literacy_event_id,
            "person_id": parse_int(row.get("id")),
            "kaart": parse_int(row.get("kaart")),
        })
        d = parse_source_date(row.get("datum"))
        if d["status"] == "valid":
            literacy_date_rows.append({"literacy_event_id": literacy_event_id, "date_parsed": d["parsed"]})
        else:
            literacy_date_status_rows.append({
                "literacy_event_id": literacy_event_id,
                **add_event_date_status_fields(d),
            })

        literacy_value, literacy_status = classify_literacy(row.get("analf"))
        if literacy_value is not None:
            literacy_value_rows.append({"literacy_event_id": literacy_event_id, "literacy": literacy_value})
        else:
            literacy_status_rows.append({
                "literacy_event_id": literacy_event_id,
                "literacy_status": literacy_status,
            })
        literacy_event_id += 1

    marriage_event_rows = []
    marriage_partner_rows = []
    marriage_partner_status_rows = []
    marriage_date_rows = []
    marriage_date_status_rows = []
    marriage_place_rows = []
    marriage_place_status_rows = []
    marriage_id = 1

    for row in idhuw_rows:
        marriage_event_rows.append({"marriage_id": marriage_id})

        for partner_role, raw_value in (("husband", row.get("id_man")), ("wife", row.get("id_vrouw"))):
            partner_id, partner_status, partner_raw = classify_person_ref(raw_value, person_ids)
            if partner_id is not None:
                marriage_partner_rows.append({
                    "marriage_id": marriage_id,
                    "partner_role": partner_role,
                    "person_id": partner_id,
                })
            else:
                marriage_partner_status_rows.append({
                    "marriage_id": marriage_id,
                    "partner_role": partner_role,
                    "partner_status": partner_status,
                    "partner_raw": partner_raw,
                })

        d = parse_source_date(row.get("hdatum"))
        if d["status"] == "valid":
            marriage_date_rows.append({"marriage_id": marriage_id, "marriage_date_parsed": d["parsed"]})
        else:
            marriage_date_status_rows.append({
                "marriage_id": marriage_id,
                **add_status_date_fields("marriage", d),
            })

        place_id, place_status, place_raw = classify_place(row.get("hplaats"), raw_place_to_id)
        if place_id is not None:
            marriage_place_rows.append({"marriage_id": marriage_id, "place_id": place_id})
        else:
            marriage_place_status_rows.append({
                "marriage_id": marriage_id,
                "marriage_place_status": place_status,
                "marriage_place_raw": place_raw,
            })
        marriage_id += 1

    files = {
        "household.csv": (["household_id", "anaam", "vnaam"], household_rows),
        "standard_place.csv": (["place_id", "standardised_place", "wagcode", "x", "y", "prot", "stad", "zand"], standard_place_rows),
        "standard_occupation.csv": (["standard_occupation_id", "st_occupation", "giele", "tulder", "egp"], standard_occ_rows),
        "person.csv": (["person_id", "sexe", "anaam", "vnaam"], person_rows),
        "person_relation.csv": (["person_id", "relatie"], relation_rows),
        "person_relation_status.csv": (["person_id", "relation_status", "relation_raw"], relation_status_rows),
        "person_generation.csv": (["person_id", "generation_position"], generation_rows),
        "person_generation_status.csv": (["person_id", "generation_status", "generation_raw"], generation_status_rows),
        "person_religion.csv": (["person_id", "religion"], religion_rows),
        "person_religion_status.csv": (["person_id", "religion_status", "religion_raw"], religion_status_rows),
        "person_household.csv": (["person_id", "household_id"], household_fact_rows),
        "person_household_status.csv": (["person_id", "household_status", "household_raw"], household_status_rows),
        "parent_link.csv": (["child_id", "parent_role", "parent_id"], parent_link_rows),
        "parent_link_status.csv": (["child_id", "parent_role", "parent_status", "parent_raw"], parent_status_rows),
        "person_birth_date.csv": (["person_id", "birth_date_parsed"], birth_date_rows),
        "person_birth_date_status.csv": (["person_id", "birth_date_status", "birth_date_raw", "birth_year", "birth_month", "birth_day", "birth_date_precision"], birth_date_status_rows),
        "person_birth_place.csv": (["person_id", "place_id"], birth_place_rows),
        "person_birth_place_status.csv": (["person_id", "birth_place_status", "birth_place_raw"], birth_place_status_rows),
        "person_death_date.csv": (["person_id", "death_date_parsed"], death_date_rows),
        "person_death_date_status.csv": (["person_id", "death_date_status", "death_date_raw", "death_year", "death_month", "death_day", "death_date_precision"], death_date_status_rows),
        "occupation_event.csv": (["occupation_event_id", "person_id", "kaart"], occupation_event_rows),
        "occupation_event_date.csv": (["occupation_event_id", "date_parsed"], occupation_date_rows),
        "occupation_event_date_status.csv": (["occupation_event_id", "date_status", "date_raw", "event_year", "event_month", "event_day", "date_precision"], occupation_date_status_rows),
        "occupation_value.csv": (["occupation_event_id", "occupation"], occupation_value_rows),
        "occupation_standardization.csv": (["occupation_event_id", "standard_occupation_id"], occupation_std_rows),
        "occupation_value_status.csv": (["occupation_event_id", "occupation_status", "occupation_raw"], occupation_status_rows),
        "literacy_event.csv": (["literacy_event_id", "person_id", "kaart"], literacy_event_rows),
        "literacy_event_date.csv": (["literacy_event_id", "date_parsed"], literacy_date_rows),
        "literacy_event_date_status.csv": (["literacy_event_id", "date_status", "date_raw", "event_year", "event_month", "event_day", "date_precision"], literacy_date_status_rows),
        "literacy_value.csv": (["literacy_event_id", "literacy"], literacy_value_rows),
        "literacy_value_status.csv": (["literacy_event_id", "literacy_status"], literacy_status_rows),
        "marriage_event.csv": (["marriage_id"], marriage_event_rows),
        "marriage_partner.csv": (["marriage_id", "partner_role", "person_id"], marriage_partner_rows),
        "marriage_partner_status.csv": (["marriage_id", "partner_role", "partner_status", "partner_raw"], marriage_partner_status_rows),
        "marriage_date.csv": (["marriage_id", "marriage_date_parsed"], marriage_date_rows),
        "marriage_date_status.csv": (["marriage_id", "marriage_date_status", "marriage_date_raw", "marriage_year", "marriage_month", "marriage_day", "marriage_date_precision"], marriage_date_status_rows),
        "marriage_place.csv": (["marriage_id", "place_id"], marriage_place_rows),
        "marriage_place_status.csv": (["marriage_id", "marriage_place_status", "marriage_place_raw"], marriage_place_status_rows),
    }

    for filename, (fieldnames, rows) in files.items():
        write_csv(output_dir / filename, fieldnames, rows)


if __name__ == "__main__":
    main()
