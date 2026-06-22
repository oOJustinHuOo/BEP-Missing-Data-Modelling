# Visualise interpretability evaluation results.
# Output: visualisations/interpretability_figures

from pathlib import Path
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd

INPUT_CSV = Path("experiment/experiment_results/interpretability_results/Formresponses.csv")
OUTDIR = Path("experiment/visualisations/interpretability_figures")
OUTDIR.mkdir(exist_ok=True)

# Schema labels and colours
schema_ids = ["A", "B", "C"]
schema_label_map = {
    "A": "Baseline",
    "B": "Option 1",
    "C": "Option 2",
}
schema_order = ["Baseline", "Option 1", "Option 2"]
schema_colors = {
    "Baseline": "#5ECCF6",
    "Option 1": "#d2f272",
    "Option 2": "#BB78BB",
}
queries = ["Q1", "Q2", "Q3", "Q4", "Q5"]
query_display_labels = {
    "Q1": "I1",
    "Q2": "I2",
    "Q3": "I3",
    "Q4": "I4",
    "Q5": "I5",
}

# Manually judged query correctness labels
# 1 = correct and 0 = incorrect
# Participants are assigned according to row order in the CSV.

manual_correctness = {
    "P1": {
        "A": {"Q1": 1, "Q2": 1, "Q3": 1, "Q4": 1, "Q5": 1},
        "B": {"Q1": 1, "Q2": 1, "Q3": 1, "Q4": 1, "Q5": 1},
        "C": {"Q1": 0, "Q2": 1, "Q3": 1, "Q4": 1, "Q5": 1},
    },
    "P2": {
        "A": {"Q1": 0, "Q2": 1, "Q3": 0, "Q4": 1, "Q5": 0},
        "B": {"Q1": 1, "Q2": 1, "Q3": 0, "Q4": 1, "Q5": 0},
        "C": {"Q1": 1, "Q2": 1, "Q3": 1, "Q4": 1, "Q5": 0},
    },
    "P3": {
        "A": {"Q1": 1, "Q2": 1, "Q3": 1, "Q4": 1, "Q5": 1},
        "B": {"Q1": 0, "Q2": 1, "Q3": 1, "Q4": 1, "Q5": 1},
        "C": {"Q1": 1, "Q2": 1, "Q3": 1, "Q4": 1, "Q5": 1},
    },
    "P4": {
        "A": {"Q1": 0, "Q2": 1, "Q3": 1, "Q4": 0, "Q5": 1},
        "B": {"Q1": 1, "Q2": 1, "Q3": 1, "Q4": 1, "Q5": 0},
        "C": {"Q1": 0, "Q2": 1, "Q3": 1, "Q4": 1, "Q5": 0},
    },
    "P5": {
        "A": {"Q1": 1, "Q2": 1, "Q3": 1, "Q4": 0, "Q5": 1}, 
        "B": {"Q1": 0, "Q2": 1, "Q3": 1, "Q4": 1, "Q5": 1}, 
        "C": {"Q1": 1, "Q2": 1, "Q3": 0, "Q4": 1, "Q5": 1}, 
    },
        "P6": { 
        "A": {"Q1": 1, "Q2": 1, "Q3": 1, "Q4": 1, "Q5": 0},  
        "B": {"Q1": 1, "Q2": 1, "Q3": 1, "Q4": 1, "Q5": 1},  
        "C": {"Q1": 1, "Q2": 1, "Q3": 1, "Q4": 1, "Q5": 1},  
    },
}

def get_rating_column(schema_id: str, query: str) -> str:
    """Forms column name for an ease rating."""
    return f"How easy was it to determine {query} using Schema {schema_id}?"


def add_participant_ids(df: pd.DataFrame) -> pd.DataFrame:
    """Add participant ids"""
    df = df.copy()
    df["participant"] = [f"P{i + 1}" for i in range(len(df))]
    return df


def build_full_results(df: pd.DataFrame) -> pd.DataFrame:
    rows = []

    for _, response in df.iterrows():
        participant = response["participant"]
        timestamp = response.get("Timestamp", np.nan)

        for schema_id in schema_ids:
            schema_label = schema_label_map[schema_id]

            for query in queries:
                rating_col = get_rating_column(schema_id, query)

                if rating_col not in df.columns:
                    raise ValueError(
                        f"Missing rating column: {rating_col}\n"
                        "Check whether the form column names changed."
                    )

                rating = pd.to_numeric(response[rating_col], errors="coerce")

                correct = np.nan
                if participant in manual_correctness:
                    correct = manual_correctness[participant][schema_id][query]

                rows.append(
                    {
                        "participant": participant,
                        "timestamp": timestamp,
                        "schema_id": schema_id,
                        "schema": schema_label,
                        "query": query,
                        "rating": rating,
                        "correct": correct,
                    }
                )

    full_results = pd.DataFrame(rows)
    full_results["schema"] = pd.Categorical(
        full_results["schema"],
        categories=schema_order,
        ordered=True,
    )
    full_results["query"] = pd.Categorical(
        full_results["query"],
        categories=queries,
        ordered=True,
    )

    return full_results

def summarise(judged, group_cols, sort_cols):
    return (
        judged
        .groupby(group_cols, observed=True)
        .agg(
            correct_queries=("correct", "sum"),
            total_queries=("correct", "count"),
            correctness_pct=("correct", lambda x: 100 * x.mean()),
            mean_rating=("rating", "mean"),
        )
        .reset_index()
        .sort_values(sort_cols)
    )

def main() -> None:
    df = pd.read_csv(INPUT_CSV)
    df = add_participant_ids(df)

    full_results = build_full_results(df)

    judged = full_results.dropna(subset=["correct"]).copy()
    schema_summary = summarise(judged, "schema", "schema")
    participant_schema_summary = summarise(judged, ["participant", "schema"], ["participant", "schema"])
    task_summary = summarise(judged, "query", "query")

    # easiest and most difficult schema overall

    def find_column_by_keywords(df, keywords):
        """
        Find a form column by keywords.
        """
        matches = []
        for col in df.columns:
            col_lower = col.lower()
            if all(keyword.lower() in col_lower for keyword in keywords):
                matches.append(col)
        return matches[0]


    # Find the relevant Form columns
    overall_easiest_col = find_column_by_keywords(
        df,
        ["easiest", "schema"]
    )

    overall_difficult_col = find_column_by_keywords(
        df,
        ["difficult", "schema"]
    )


    schema_response_map = {
        "schema a": "Baseline",
        "schema b": "Option 1",
        "schema c": "Option 2",
        "a": "Baseline",
        "b": "Option 1",
        "c": "Option 2",
        "baseline": "Baseline",
        "option 1": "Option 1",
        "option1": "Option 1",
        "option 2": "Option 2",
        "option2": "Option 2",
    }



    def normalise_schema_response(value):
        if pd.isna(value):
            return np.nan

        value = str(value).strip().lower()
        return schema_response_map.get(value, np.nan)


    df["overall_easiest_schema"] = df[overall_easiest_col].apply(normalise_schema_response)
    df["overall_most_difficult_schema"] = df[overall_difficult_col].apply(normalise_schema_response)

    # Convert participant rankings
    overall_rank_rows = []

    for _, row in df.iterrows():
        participant = row["participant"]

        overall_rank_rows.append({
            "participant": participant,
            "rank": "Easiest",
            "schema": row["overall_easiest_schema"],
        })

        overall_rank_rows.append({
            "participant": participant,
            "rank": "Most difficult",
            "schema": row["overall_most_difficult_schema"],
        })

    overall_rank_full_results = pd.DataFrame(overall_rank_rows).dropna(subset=["schema"])


    rank_order = ["Easiest", "Most difficult"]

    overall_rank_summary = (
        overall_rank_full_results
        .groupby(["rank", "schema"])
        .size()
        .reset_index(name="count")
    )


    # Mean ease rating by task and schema
    ease_task_schema = (
        full_results
        .groupby(["query", "schema"], observed=True)
        .agg(mean_rating=("rating", "mean"))
        .reset_index()
    )

    fig, ax = plt.subplots(figsize=(10, 5.5))

    for schema in schema_order:
        subset = (
            ease_task_schema[ease_task_schema["schema"].astype(str) == schema]
            .set_index("query")
            .reindex(queries)
            .reset_index()
        )

        ax.plot(
            subset["query"],
            subset["mean_rating"],
            marker="o",
            markersize=9,
            linewidth=2.5,
            label=schema,
            color=schema_colors[schema]
        )

    ax.set_ylim(1, 7)
    ax.set_xlabel("Query Interpretability task", fontsize=17)
    ax.set_ylabel("Mean ease rating", fontsize=17)

    ax.set_xticks(queries)
    ax.set_xticklabels([query_display_labels[q] for q in queries], fontsize=14)

    ax.grid(axis="y", alpha=0.3)
    ax.legend(title="Schema", fontsize=15, title_fontsize=16)
    fig.tight_layout()
    fig.savefig(OUTDIR / "mean_ease_by_task_and_schema.png", dpi=300)
    plt.close(fig)

    # Overall schema rankings
    fig, ax = plt.subplots(figsize=(8, 5))

    x = np.arange(len(rank_order))
    width = 0.24

    offsets = {
        "Baseline": -width,
        "Option 1": 0,
        "Option 2": width,
    }

    for schema in schema_order:
        subset = (
            overall_rank_summary[overall_rank_summary["schema"] == schema]
            .set_index("rank")
            .reindex(rank_order)
            .reset_index()
        )

        bar_positions = x + offsets[schema]

        ax.bar(
            bar_positions,
            subset["count"],
            width,
            label=schema,
            color=schema_colors[schema]
        )

        for xpos, count in zip(bar_positions, subset["count"]):
            ax.text(
                xpos,
                count + 0.05,
                str(int(count)),
                ha="center",
                va="bottom",
                fontsize=9,
            )

    ax.set_xticks(x)
    ax.set_xticklabels(rank_order, fontsize=14)
    ax.set_xlabel("Overall rank", fontsize=15)
    ax.set_ylabel("Number of participants", fontsize=15)

    max_count = overall_rank_summary["count"].max()
    ax.set_ylim(0, max(max_count +.5, 3))

    ax.grid(False, axis="y")
    ax.legend(title="Schema", title_fontsize=14, fontsize=13)

    fig.tight_layout()
    fig.savefig(OUTDIR / "overall_schema_ease_ranking.png", dpi=300)
    plt.close(fig)

    # correctness by schema
    fig, ax = plt.subplots(figsize=(6, 4))

    x_labels = schema_summary["schema"].astype(str)
    colours = [schema_colors[schema] for schema in x_labels]

    ax.bar(x_labels, schema_summary["correctness_pct"], color=colours)
    ax.set_ylim(0, 100)
    ax.set_xlabel("Schema", fontsize=15)
    ax.set_ylabel("Correct query logic (%)", fontsize=15)

    for i, value in enumerate(schema_summary["correctness_pct"]):
        ax.text(i, value + 2, f"{value:.0f}%", ha="center")

    fig.tight_layout()
    fig.savefig(OUTDIR / "correctness_by_schema.png", dpi=300)
    plt.close(fig)


    # ease by schema
    fig, ax = plt.subplots(figsize=(6, 4))

    x_labels = schema_summary["schema"].astype(str)
    colours = [schema_colors[schema] for schema in x_labels]

    ax.bar(x_labels, schema_summary["mean_rating"], color=colours)
    ax.set_ylim(1, 7)
    ax.set_xlabel("Schema", fontsize=15)
    ax.set_ylabel("Average ease rating", fontsize=15)

    for i, value in enumerate(schema_summary["mean_rating"]):
        ax.text(i, value + 0.12, f"{value:.2f}", ha="center")
    fig.tight_layout()
    fig.savefig(OUTDIR / "ease_by_schema.png", dpi=300)
    plt.close(fig)


    # correctness by participant schema
    pivot = (
        participant_schema_summary
        .pivot(index="participant", columns="schema", values="correct_queries")
        .reindex(columns=schema_order)
    )

    participants = list(pivot.index)
    x = np.arange(len(participants))
    width = 0.24

    fig, ax = plt.subplots(figsize=(7, 4))

    for i, schema in enumerate(schema_order):
        offset = (i - 1) * width
        ax.bar(
            x + offset,
            pivot[schema],
            width=width,
            label=schema,
            color=schema_colors[schema]
        )

    ax.set_xticks(x)
    ax.set_xticklabels(participants)
    ax.set_ylim(0, 5.3)
    ax.set_xlabel("Participant", fontsize=15)
    ax.set_ylabel("Correct queries out of 5", fontsize=15)
    ax.legend(title="Schema")
    fig.tight_layout()
    fig.savefig(OUTDIR / "correctness_by_participant_schema.png", dpi=300)
    plt.close(fig)

    print(f"\nSaved figures and summary tables in: {OUTDIR.resolve()}")

    print("\nCorrectness and ratings by schema")
    print(schema_summary.to_string(index=False))

    print("\nCorrectness and ratings by participant/schema")
    print(participant_schema_summary.to_string(index=False))

    print("\nCorrectness and ratings by task")
    print(task_summary.to_string(index=False))


if __name__ == "__main__":
    main()
