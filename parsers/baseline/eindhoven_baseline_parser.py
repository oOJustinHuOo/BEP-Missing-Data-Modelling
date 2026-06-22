"""
This file parses the original data zip into usable csv files.

Outputs: a CSV per original data file
"""
import argparse
import csv
import zipfile
from dataclasses import dataclass
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parents[2]
@dataclass(frozen=True)
class Field:
    name: str
    width: int
    kind: str


@dataclass(frozen=True)
class TableSpec:
    logical_name: str
    source_file: str
    output_csv: str
    fields: tuple[Field, ...]


SPECS = (
    TableSpec(
        logical_name="id_person",
        source_file="archief/d0050f01data.txt",
        output_csv="id_person.csv",
        fields=(
            Field("id", 8, "numeric"),
            Field("id_vader", 8, "numeric"),
            Field("id_moeder", 8, "numeric"),
            Field("hid", 6, "numeric"),
            Field("sexe", 1, "character"),
            Field("anaam", 20, "character"),
            Field("vnaam", 20, "character"),
            Field("gdatum", 8, "numeric"),
            Field("gplaats", 20, "character"),
            Field("odatum", 8, "character"),
            Field("relatie", 2, "numeric"),
            Field("generation", 2, "numeric"),
            Field("religion", 4, "character"),
        ),
    ),
    TableSpec(
        logical_name="idberoep",
        source_file="archief/d0050f02data.txt",
        output_csv="idberoep.csv",
        fields=(
            Field("id", 8, "numeric"),
            Field("datum", 8, "numeric"),
            Field("kaart", 1, "numeric"),
            Field("beroep", 30, "character"),
        ),
    ),
    TableSpec(
        logical_name="idanalf",
        source_file="archief/d0050f03data.txt",
        output_csv="idanalf.csv",
        fields=(
            Field("id", 8, "numeric"),
            Field("datum", 8, "numeric"),
            Field("kaart", 1, "numeric"),
            Field("analf", 1, "numeric"),
        ),
    ),
    TableSpec(
        logical_name="idhuw",
        source_file="archief/d0050f04data.txt",
        output_csv="idhuw.csv",
        fields=(
            # hdatum N8, id_man N8, id_vrouw N8, hplaats T20, different than the codebook said
            Field("hdatum", 8, "numeric"),
            Field("id_man", 8, "numeric"),
            Field("id_vrouw", 8, "numeric"),
            Field("hplaats", 20, "character"),
        ),
    ),
    TableSpec(
        logical_name="hid_household",
        source_file="archief/d0050f05data.txt",
        output_csv="hid_household.csv",
        fields=(
            Field("hid", 6, "numeric"),
            Field("anaam", 20, "character"),
            Field("vnaam", 20, "character"),
        ),
    ),
    # In the archive, f06 contains STBEROEP but the codebook said that f06 was STPLAATS
    TableSpec(
        logical_name="stberoep",
        source_file="archief/d0050f06data.txt",
        output_csv="stberoep.csv",
        fields=(
            Field("beroep", 30, "character"),
            Field("st_beroep", 30, "character"),
            Field("giele", 3, "numeric"),
            Field("tulder", 3, "numeric"),
            Field("egp", 4, "numeric"),
        ),
    ),
    # In the archive, f07 contains STPLAATS but the codebook said that f07 was STBEROEP
    TableSpec(
        logical_name="stplaats",
        source_file="archief/d0050f07data.txt",
        output_csv="stplaats.csv",
        fields=(
            Field("plaats", 20, "character"),
            Field("st_plaats", 25, "character"),
            Field("wagcode", 5, "numeric"),
            Field("X", 5, "numeric"),
            Field("Y", 5, "numeric"),
            Field("prot", 1, "character"),
            Field("stad", 1, "character"),
            Field("zand", 1, "character"),
        ),
    ),
)

def parse_field(raw, kind):
    if kind == "numeric":
        return raw.strip()
    if kind == "character":
        return raw.rstrip()
    raise ValueError(f"Unknown field: {kind}")

def parse_line(line, spec):
    pos = 0
    row: dict[str, str] = {}
    for field in spec.fields:
        chunk = line[pos : pos + field.width]
        if len(chunk) != field.width:
            raise ValueError(
                f"Line too short for {spec.logical_name}: expected width {field.width} for field {field.name} at pos {pos}, got {len(chunk)}"
            )
        row[field.name] = parse_field(chunk, field.kind)
        pos += field.width
    if pos != len(line): # In case the widths do not match up
        raise ValueError(
            f"Line width mismatch for {spec.logical_name}: consumed {pos} chars but line has {len(line)} chars"
        )
    return row

def run(zip_path, output_dir):
    output_dir.mkdir(parents=True, exist_ok=True)

    with zipfile.ZipFile(zip_path) as zf:
        for spec in SPECS:
            raw_text = zf.read(spec.source_file).decode("latin-1")
            lines = raw_text.splitlines()
            expected_width = sum(f.width for f in spec.fields)
            out_csv = output_dir / spec.output_csv
            with out_csv.open("w", newline="", encoding="utf-8") as f:
                writer = csv.DictWriter(f, fieldnames=[fld.name for fld in spec.fields])
                writer.writeheader()
                for idx, line in enumerate(lines, start=1):
                    if len(line) != expected_width:
                        raise ValueError(
                            f"{spec.source_file} line {idx} has width {len(line)}; expected {expected_width}"
                        )
                    row = parse_line(line, spec)
                    writer.writerow(row)


def main():
    parser = argparse.ArgumentParser(description="Parse Eindhoven zip into CSVs.")
    parser.add_argument(
        "zip_path",
        nargs="?",
        default= str(PROJECT_ROOT / "data" / "original_Eindhoven_dataset.zip"),
        help="Path to the Eindhoven dataset zip.",
    )
    parser.add_argument(
        "output_dir",
        nargs="?",
        default=str(PROJECT_ROOT/ "data" / "eindhoven_baseline"),
        help="Directory for parsed baseline CSVs.",
    )
    args = parser.parse_args()
    run(Path(args.zip_path), Path(args.output_dir))

if __name__ == "__main__":
    main()