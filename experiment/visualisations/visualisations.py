# Visualise main evaluation results.
# Output: visualisations/main_figures

from pathlib import Path
import pandas as pd
import matplotlib.pyplot as plt
from matplotlib.patches import Patch
from matplotlib.colors import to_rgb
import numpy as np

SCHEMA_COLOURS = {
    "baseline_naive": "#5ECCF6",
    "baseline_aware": "#2C7FB8",
    "baseline": "#5ECCF6",
    "option1": "#d2f272",
    "option2": "#BB78BB",
}

RESULT_DIR = Path("experiment/experiment_results")
OUT_DIR = Path("experiment/visualisations/main_figures")
OUT_DIR.mkdir(exist_ok=True)

VARIANT_ORDER = ["baseline_naive", "baseline_aware", "option1", "option2"]
STORAGE_SCHEMA_ORDER = ["baseline", "option1", "option2"]
DISPLAY_NAMES = {"baseline_naive": "Naive Baseline","baseline_aware": "Corrected Baseline",
    "baseline": "Baseline", "option1": "Option 1","option2": "Option 2"}
QID_ORDER = [f"Q{i}" for i in range(1, 11)]


def require_file(path: Path) -> Path:
    if not path.exists():
        raise FileNotFoundError(f"Could not find {path}")
    return path


def read_performance() -> pd.DataFrame:
    performance = pd.read_csv(require_file(RESULT_DIR / "performance_summary.csv"))
    performance = performance.copy()
    performance["qid_num"] = performance["qid"].str.extract(r"Q(\d+)").astype(int)
    return performance.sort_values(["qid_num", "variant"])

def read_storage() -> pd.DataFrame:
    storage = pd.read_csv(require_file(RESULT_DIR / "storage_summary.csv"))
    storage = storage.copy()
    storage["total_mb"] = storage["total_bytes"] / (1024 * 1024)
    storage["schema_label"] = storage["schema_name"].str.replace("eindhoven_", "", regex=False)
    return storage

# median execution time by query and variant
performance = read_performance()
pivot = performance.pivot(index="qid", columns="variant", values="median_execution_time_ms")
pivot = pivot.reindex(QID_ORDER)

ax = pivot[VARIANT_ORDER].plot(
    kind="bar",
    figsize=(10, 5.1),
    color=[SCHEMA_COLOURS[schema] for schema in VARIANT_ORDER],
)
ax.set_yscale("log")
ax.set_xlabel("Query", fontsize=17)
ax.set_ylabel("Median execution time (ms, log scale)", fontsize=16.5)
ax.tick_params(axis="both", labelsize=14)
ax.legend(
    labels=[DISPLAY_NAMES[schema] for schema in VARIANT_ORDER],
    title="Variant",
    fontsize=15,
    title_fontsize=16,
)
plt.tight_layout()
plt.savefig(OUT_DIR / "median_execution_time_by_query.png", dpi=300)
plt.close()


# total storage size by schema
storage = read_storage()
storage = storage.set_index("schema_label").reindex(STORAGE_SCHEMA_ORDER)

fig, ax = plt.subplots(figsize=(6, 4))

bars = ax.bar(
    STORAGE_SCHEMA_ORDER, 
    storage["total_mb"], 
    color=[SCHEMA_COLOURS[schema] for schema in STORAGE_SCHEMA_ORDER]
)

ax.bar_label(bars, fmt="%.1f", padding=3)
ax.set_xticks([])

ax.legend(
    [Patch(color=SCHEMA_COLOURS[s]) for s in STORAGE_SCHEMA_ORDER], 
        [DISPLAY_NAMES[schema] for schema in STORAGE_SCHEMA_ORDER], 
        title="Schema",
        fontsize=15, 
        title_fontsize=16,
)

ax.set_ylabel("Total size (MB)", fontsize=15)
ax.margins(y=0.15)

plt.tight_layout()
plt.savefig(OUT_DIR / "storage_by_schema.png", dpi=300)
plt.close()


# Overall rankings
# 3 = strongest, 2 = moderate, 1 = weakest
scores = {
    "Baseline": [1, 2, 1, 3],
    "Option 1": [3, 3, 2, 2],
    "Option 2": [3, 1, 3, 1],
}

criteria = [
    "Semantic\ncorrectness",
    "Interpretability",
    "Query\nspeed",
    "Storage\nsize",
]

colors = {
    "Baseline": "#5ECCF6",
    "Option 1": "#d2f272",
    "Option 2": "#BB78BB",
}

# Radar setup
num_vars = len(criteria)
angles = np.linspace(0, 2 * np.pi, num_vars, endpoint=False).tolist()
angles += angles[:1]

fig, ax = plt.subplots(figsize=(7, 6), subplot_kw=dict(polar=True))

for schema, values in scores.items():
    values = values + values[:1]
    ax.plot(
        angles,
        values,
        linewidth=2.5,
        marker="o",
        label=schema,
        color=colors[schema],
        zorder=1,
    )
    ax.fill(angles, values, alpha=0.15, color=colors[schema])

ax.set_xticks(angles[:-1])
ax.set_xticklabels(criteria, fontsize=15)
ax.tick_params(axis="x", pad=35)

# Radial scale
ax.set_ylim(0, 3.1)
ax.set_yticks([1, 2, 3])
ax.set_yticklabels(["Worst", "Moderate", "Best"], fontsize=15)

# Move labels
ax.set_rlabel_position(88)

ax.legend(
    loc="upper right",
    bbox_to_anchor=(1.30, 1.12),
    frameon=True,    
    fontsize=14,
    markerscale=1.4,
    handlelength=2.5,
)

plt.tight_layout()
plt.savefig(OUT_DIR / "overall_schema_radar.png", dpi=300, bbox_inches="tight")
plt.close()

print(f"Saved figures to: {OUT_DIR.resolve()}")
