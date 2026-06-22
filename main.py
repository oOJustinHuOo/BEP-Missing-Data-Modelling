import os
import sys
import getpass
import subprocess
from pathlib import Path

SCHEMA_DIR = r"./parsers"
PSQL = Path(r"C:/Program Files/PostgreSQL/18/bin/psql.exe")
DB_NAME = "eindhoven_dataset"
DB_USER = "postgres"
BENCHMARK_REPEATS = "1" # In the actual experiment the runs were 100
BENCHMARK_WARMUPS = "1" # In the actual experiment the warmups were 2


def run_command(command, env):
    print("Now running:")
    print(" ".join(str(part) for part in command))
    subprocess.run(command, env=env, check=True)

def run_python(script_path, env, extra_args=None):
    command = [sys.executable, script_path]
    if extra_args:
        command.extend(extra_args)
    run_command(command, env)

def run_sql(sql_path, env):
    run_command(
        [
            str(PSQL),
            "-U", DB_USER,
            "-d", DB_NAME,
            "-f", sql_path,
        ],
        env,
    )

def main():
    if not PSQL.exists():
        raise FileNotFoundError(f"Could not find psql.exe at: {PSQL}")

    env = os.environ.copy()

    if not env.get("PGPASSWORD"):
        env["PGPASSWORD"] = getpass.getpass("PostgreSQL password: ")

    # Baseline
    run_python(fr"{SCHEMA_DIR}/baseline/eindhoven_baseline_parser.py", env)
    run_sql(fr"{SCHEMA_DIR}/baseline/load_eindhoven_baseline.sql", env)

    # Option 1
    run_python(fr"{SCHEMA_DIR}/option1/eindhoven_option1_parser.py", env)
    run_sql(fr"{SCHEMA_DIR}/option1/eindhoven_option1_schema.sql", env)
    run_sql(fr"{SCHEMA_DIR}/option1/load_option1_from_csv.sql", env)

    # Option 2
    run_python(fr"{SCHEMA_DIR}/option2/eindhoven_option2_parser.py", env)
    run_sql(fr"{SCHEMA_DIR}/option2/eindhoven_option2_schema.sql", env)
    run_sql(fr"{SCHEMA_DIR}/option2/load_option2_from_csv.sql", env)

    print("All schemas have been created from the original data zip file.")
    
    print("Starting experiment.")

    # Start experiment
    run_python(
        r"./experiment/run_eindhoven_benchmarks.py",
        env,
        [
            "--database", DB_NAME,
            "--user", DB_USER,
            "--psql", str(PSQL),
            "--repeats", BENCHMARK_REPEATS,
            "--warmups", BENCHMARK_WARMUPS,
        ],
    )

    print("Experiment finished.")

    # Visualisations
    run_python(r"./experiment/visualisations/visualise_interpretability_results.py", env)
    run_python(r"./experiment/visualisations/visualisations.py", env)


if __name__ == "__main__":
    main()