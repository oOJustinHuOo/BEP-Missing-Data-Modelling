# BEP-Missing-Data-Modelling
This is the repository for the BEP on Missing Data Modelling: redesigning the Eindhoven Populations Dataset schema. The project parses the original data files zip, creates three relational schemas, loads these into PostgreSQL, runs a benchmark queries experiment and creates figures.


## Repository structure

```text
BEP_missing-values/
├─ main.py
├─ data/
│  ├─ original_Eindhoven_dataset.zip
│  ├─ eindhoven_baseline/
│  ├─ option1/
│  └─ option2/
├─ parsers/
│  ├─ baseline/
│  │  ├─ eindhoven_baseline_parser.py
│  │  └─ load_eindhoven_baseline.sql
│  ├─ option1/
│  │  ├─ eindhoven_option1_parser.py
│  │  ├─ eindhoven_option1_schema.sql
│  │  └─ load_option1_from_csv.sql
│  └─ option2/
│     ├─ eindhoven_option2_parser.py
│     ├─ eindhoven_option2_schema.sql
│     └─ load_option2_from_csv.sql
└─ experiment/
   ├─ eindhoven_experiment_queries.sql
   ├─ run_eindhoven_benchmarks.py
   ├─ experiment_results/
   ├─ original-BEP-experiment_results/
   └─ visualisations/
      ├─ visualisations.py
      ├─ visualise_interpretability_results.py
      ├─ interpretability_figures/
      ├─ main_figures/
      ├─ original-BEP-interpretability_figures/
      └─ original-BEP-main_figures/

```

## Difference between the schemas:

- The **baseline** keeps the original source encodings. 
- **Option 1** keeps the data in a relatively compact relational design, but adds explicit status fields.
- **Option 2** uses a more decomposed design. Recorded values and missingness status information are separated into different tables.

These representations are compared through query results, query performance, storage size and interpretability.

## Requirements
- Python 3.8 or newer
- PostgreSQL
- `psql.exe`
- Python packages:
  - `pandas`
  - `matplotlib`
  - `numpy`

Install the Python packages with:

```powershell
pip install pandas matplotlib numpy
```

`main.py` assumes PostgreSQL installed at:
```text
C:/Program Files/PostgreSQL/18/bin/psql.exe
```
change the `PSQL` path in `main.py` if necessary.

## Database setup

Before running the rest of the code, create an empty PostgreSQL database first.

```powershell
createdb -U postgres eindhoven_dataset
```

The database name and user are set in `main.py`:

```python
DB_NAME = "eindhoven_dataset"
DB_USER = "postgres"
```
Change these to your local database names.

## How to run the code

To run everything from the project root:

Set your PostgreSQL password:
```powershell
$env:PGPASSWORD="YourPostgreSQLPassword"
```

then run:
```powershell
python .\main.py
```

What does this do?
1. It parses the original Eindhoven zip file into baseline CSV files.
2. It loads the baseline schema into PostgreSQL.
3. It creates and loads the Option 1 schema.
4. It creates and loads the Option 2 schema.
5. It runs the benchmark queries, which should take rougly 55 minutes for the current settings. 
6. It creates the benchmark and figures.

`main.py` can only be run from the project root

## Experiment settings
The runs are controlled in `main.py`:

```python
BENCHMARK_REPEATS = "2"
BENCHMARK_WARMUPS = "2"
```

These values are useful for quick test runs, always set repeats > 1, otherwise results are very inaccurate. For the actual experiment, use:

```python
BENCHMARK_REPEATS = "100"
BENCHMARK_WARMUPS = "2"
```

A warmup run is executed before the measured runs and is not included in the final median.

## Running parts manually

The parsers can be run individually:

```powershell
python .\parsers\baseline\eindhoven_baseline_parser.py
```

```powershell
python .\parsers\option1\eindhoven_option1_parser.py
```

```powershell
python .\parsers\option2\eindhoven_option2_parser.py
```

and so can the experiment:

```powershell
python .\experiment\run_eindhoven_benchmarks.py --database eindhoven_dataset --user postgres --psql "C:/Program Files/PostgreSQL/18/bin/psql.exe" --repeats 100 --warmups 2
```
change the `C:/Program Files/PostgreSQL/18/bin/psql.exe` path to your PSQL location.

If the experiment fails because the database does not exist, first create `eindhoven_dataset`.

The visualisations can be run separately too:

```powershell
python .\experiment\visualisations\visualise_interpretability_results.py
python .\experiment\visualisations\visualisations.py
```
If the visualisation scripts do not work, check if `experiment/experiment_results/performance_summary.csv` and `experiment/experiment_results/storage_summary.csv` exist, and that the required Python packages are installed.

## Outputs

The parsers write CSV files to:

```text
data/eindhoven_baseline/
data/option1/
data/option2/
```
The SQL loading scripts create or reload the relevant database tables, so existing CSV files are overwritten when parsers are run.

The experiment writes results to:

```text
experiment/experiment_results/
```

The visualisation scripts write figures to:

```text
experiment/visualisations/main_figures/
experiment/visualisations/interpretability_figures/
```

The performance and storage figures are created from `performance_summary.csv` and `storage_summary.csv`, while the interpretability figures are created from the form response file:

```text
experiment/experiment_results/interpretability_results/Formresponses.csv
```