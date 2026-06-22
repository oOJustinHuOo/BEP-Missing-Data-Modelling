import argparse
import csv
import hashlib
import json
import os
import re
import statistics
import subprocess
import sys
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
DEFAULT_SETUP_SQL = SCRIPT_DIR / "eindhoven_experiment_queries.sql"
DEFAULT_OUTDIR = SCRIPT_DIR / "experiment_results"
DISPLAY_VARIANT_ORDER = ["baseline_naive", "baseline_aware", "option1", "option2"]


def variant_rank(variant):
    try:
        return DISPLAY_VARIANT_ORDER.index(variant)
    except ValueError:
        return len(DISPLAY_VARIANT_ORDER)


def qid_rank(qid):
    match = re.search(r"\d+", qid or "")
    return int(match.group(0)) if match else 9999


def run_psql(sql=None, *, file=None, args=None, capture=True):
    cmd = [args.psql, "-X", "-v", "ON_ERROR_STOP=1"]

    if args.host:
        cmd += ["--host", args.host]
    if args.port:
        cmd += ["--port", str(args.port)]
    if args.user:
        cmd += ["--username", args.user]
    if args.database:
        cmd += ["--dbname", args.database]

    if file is not None:
        cmd += ["--file", str(file)]
    else:
        cmd += ["--quiet", "--tuples-only", "--no-align", "--command", sql or ""]

    proc = subprocess.run(cmd, text=True, capture_output=capture, env=os.environ.copy())

    if proc.returncode != 0:
        sys.stderr.write(proc.stderr)
        raise RuntimeError(f"psql failed with exit code {proc.returncode}: {' '.join(cmd)}")

    return proc.stdout if capture else ""


def copy_query(sql, args):
    return run_psql(f"COPY ({sql}) TO STDOUT WITH CSV HEADER", args=args)


def load_registry(args):
    sql = """
        SELECT qid, variant, view_name, complexity, task, operation_type
        FROM eindhoven_experiment.benchmark_query_registry
        ORDER BY substring(qid from 2)::int,
                 CASE variant
                     WHEN 'option1' THEN 1
                     WHEN 'option2' THEN 2
                     WHEN 'baseline_naive' THEN 3
                     WHEN 'baseline_aware' THEN 4
                     ELSE 5
                 END
    """
    text = copy_query(sql, args)
    return list(csv.DictReader(text.splitlines()))


def parse_explain_json(text):
    cleaned = text.strip()
    if not cleaned:
        raise ValueError("empty EXPLAIN output")

    data = json.loads(cleaned)
    if isinstance(data, list):
        return data[0]
    return data


def sum_plan_metric(plan, key):
    total = float(plan.get(key, 0) or 0)
    for child in plan.get("Plans", []) or []:
        total += sum_plan_metric(child, key)
    return total


def plan_node_count(plan):
    return 1 + sum(plan_node_count(child) for child in plan.get("Plans", []) or [])


def run_explain(view_name, args):
    sql = f"EXPLAIN (ANALYZE, BUFFERS, TIMING, SUMMARY, FORMAT JSON) SELECT * FROM {view_name}"
    text = run_psql(sql, args=args)
    doc = parse_explain_json(text)
    root = doc["Plan"]

    return {
        "planning_time_ms": float(doc.get("Planning Time", 0) or 0),
        "execution_time_ms": float(doc.get("Execution Time", 0) or 0),
        "actual_rows": float(root.get("Actual Rows", 0) or 0),
        "plan_node_count": plan_node_count(root),
        "shared_hit_blocks": sum_plan_metric(root, "Shared Hit Blocks"),
        "shared_read_blocks": sum_plan_metric(root, "Shared Read Blocks"),
        "shared_dirtied_blocks": sum_plan_metric(root, "Shared Dirtied Blocks"),
        "shared_written_blocks": sum_plan_metric(root, "Shared Written Blocks"),
        "temp_read_blocks": sum_plan_metric(root, "Temp Read Blocks"),
        "temp_written_blocks": sum_plan_metric(root, "Temp Written Blocks"),
    }


def median(values):
    return float(statistics.median(values)) if values else float("nan")


def write_csv(path, rows, fieldnames):
    path.parent.mkdir(parents=True, exist_ok=True)

    with path.open("w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=fieldnames)
        writer.writeheader()
        for row in rows:
            writer.writerow(row)


def collect_storage(args):
    sql = """
        SELECT schemaname AS schema_name,
               SUM(pg_total_relation_size(format('%I.%I', schemaname, tablename)::regclass))::bigint AS total_bytes,
               SUM(pg_relation_size(format('%I.%I', schemaname, tablename)::regclass))::bigint AS heap_bytes,
               SUM(pg_indexes_size(format('%I.%I', schemaname, tablename)::regclass))::bigint AS index_bytes,
               COUNT(*) AS table_count
        FROM pg_tables
        WHERE schemaname IN ('eindhoven_baseline', 'eindhoven_option1', 'eindhoven_option2')
        GROUP BY schemaname
        ORDER BY schemaname
    """
    text = copy_query(sql, args)
    return list(csv.DictReader(text.splitlines()))


def main():
    parser = argparse.ArgumentParser(description="Run Eindhoven schema comparison benchmarks.")
    parser.add_argument("--database", default=os.environ.get("PGDATABASE"))
    parser.add_argument("--host", default=os.environ.get("PGHOST"))
    parser.add_argument("--port", default=os.environ.get("PGPORT"))
    parser.add_argument("--user", default=os.environ.get("PGUSER"))
    parser.add_argument("--psql", default="psql")
    parser.add_argument("--setup-sql", type=Path, default=DEFAULT_SETUP_SQL)
    parser.add_argument("--skip-setup", action="store_true")
    parser.add_argument("--repeats", type=int, default=7, help="Measured repeats per query view")
    parser.add_argument("--warmups", type=int, default=2, help="Warmup EXPLAIN runs per query view")
    parser.add_argument("--outdir", type=Path, default=DEFAULT_OUTDIR)
    args = parser.parse_args()

    args.outdir.mkdir(parents=True, exist_ok=True)
    (args.outdir / "query_results").mkdir(exist_ok=True)

    if not args.skip_setup:
        print(f"[setup] applying {args.setup_sql}")
        run_psql(file=args.setup_sql, args=args)

    registry = load_registry(args)
    print(f"[registry] {len(registry)} query views")

    result_digest_rows = []
    measurement_rows = []

    for row in registry:
        qid = row["qid"]
        variant = row["variant"]
        view_name = row["view_name"]

        print(f"[results] {view_name}")

        result_sql = (
            f"SELECT * FROM {view_name} "
            "ORDER BY metric, dimension1 NULLS FIRST, dimension2 NULLS FIRST, "
            "value_text NULLS FIRST, value_numeric NULLS FIRST"
        )
        result_csv = copy_query(result_sql, args)
        result_path = args.outdir / "query_results" / f"{qid.lower()}_{variant}.csv"
        result_path.write_text(result_csv, encoding="utf-8")

        result_lines = [line for line in result_csv.splitlines() if line.strip()]
        result_digest_rows.append({
            "qid": qid,
            "variant": variant,
            "view_name": view_name,
            "result_rows": max(0, len(result_lines) - 1),
            "result_md5": hashlib.md5(result_csv.encode("utf-8")).hexdigest(),
            "result_file": str(result_path),
        })

        for i in range(args.warmups):
            print(f"[warmup {i + 1}/{args.warmups}] {view_name}")
            run_explain(view_name, args)

        for i in range(args.repeats):
            print(f"[measure {i + 1}/{args.repeats}] {view_name}")
            metrics = run_explain(view_name, args)
            measurement_rows.append({
                "qid": qid,
                "variant": variant,
                "view_name": view_name,
                "run": i + 1,
                **metrics,
            })

    result_digest_rows = sorted(
        result_digest_rows,
        key=lambda row: (qid_rank(row["qid"]), variant_rank(row["variant"])),
    )
    measurement_rows_for_csv = sorted(
        measurement_rows,
        key=lambda row: (qid_rank(row["qid"]), variant_rank(row["variant"]), int(row["run"])),
    )

    write_csv(
        args.outdir / "result_digests.csv",
        result_digest_rows,
        ["qid", "variant", "view_name", "result_rows", "result_md5", "result_file"],
    )

    write_csv(
        args.outdir / "performance_measurements.csv",
        measurement_rows_for_csv,
        [
            "qid",
            "variant",
            "view_name",
            "run",
            "planning_time_ms",
            "execution_time_ms",
            "actual_rows",
            "plan_node_count",
            "shared_hit_blocks",
            "shared_read_blocks",
            "shared_dirtied_blocks",
            "shared_written_blocks",
            "temp_read_blocks",
            "temp_written_blocks",
        ],
    )

    groups = {}
    for row in measurement_rows:
        groups.setdefault((row["qid"], row["variant"]), []).append(row)

    summary_rows = []
    for (qid, variant), rows in sorted(
        groups.items(),
        key=lambda item: (qid_rank(item[0][0]), variant_rank(item[0][1])),
    ):
        summary_rows.append({
            "qid": qid,
            "variant": variant,
            "runs": len(rows),
            "median_execution_time_ms": median([float(r["execution_time_ms"]) for r in rows]),
            "min_execution_time_ms": min(float(r["execution_time_ms"]) for r in rows),
            "max_execution_time_ms": max(float(r["execution_time_ms"]) for r in rows),
            "median_planning_time_ms": median([float(r["planning_time_ms"]) for r in rows]),
            "median_shared_hit_blocks": median([float(r["shared_hit_blocks"]) for r in rows]),
            "median_shared_read_blocks": median([float(r["shared_read_blocks"]) for r in rows]),
            "median_plan_node_count": median([float(r["plan_node_count"]) for r in rows]),
        })

    write_csv(
        args.outdir / "performance_summary.csv",
        summary_rows,
        [
            "qid",
            "variant",
            "runs",
            "median_execution_time_ms",
            "min_execution_time_ms",
            "max_execution_time_ms",
            "median_planning_time_ms",
            "median_shared_hit_blocks",
            "median_shared_read_blocks",
            "median_plan_node_count",
        ],
    )

    storage_rows = collect_storage(args)
    write_csv(
        args.outdir / "storage_summary.csv",
        storage_rows,
        ["schema_name", "total_bytes", "heap_bytes", "index_bytes", "table_count"],
    )

    print(f"[done] wrote benchmark outputs to {args.outdir}")


if __name__ == "__main__":
    main()
