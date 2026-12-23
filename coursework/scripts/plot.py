import argparse
import csv
from collections import defaultdict
from pathlib import Path
from statistics import median

import matplotlib

matplotlib.use("Agg")

import matplotlib.pyplot as plt


MODES = {
    "seq": "Послед.\n1 × 1 × 1",
    "omp1": "OpenMP\n1 × 1 × 1",
    "omp2": "OpenMP\n1 × 1 × 2",
    "mpi2": "MPI\n2 × 1 × 1",
    "mpi4": "MPI\n2 × 2 × 1",
    "hybrid": "MPI + OMP\n2 × 1 × 2",
}
LAYOUT = {
    "seq": (1, 1),
    "omp1": (1, 1),
    "omp2": (1, 2),
    "mpi2": (2, 1),
    "mpi4": (4, 1),
    "hybrid": (2, 2),
}
STAGES = {
    "prepare_s": ("Чтение и подготовка CSV", "#7085a8"),
    "distribute_s": ("Раздача MPI", "#dc9545"),
    "compute_s": ("Матрица Грама", "#247b74"),
    "reduce_s": ("Редукция MPI", "#bb596b"),
    "result_s": ("Расчёт top-10", "#8b77b0"),
}
TOTAL_COLOR, COMPUTE_COLOR = "#436997", "#247b74"


def chart(title, ylabel):
    fig, ax = plt.subplots(figsize=(10.5, 5), layout="constrained")
    ax.set(title=title, ylabel=ylabel, xlabel="Узлы × процессы на узел × потоки на процесс")
    ax.set_xticks(range(len(MODES)), MODES.values())
    ax.grid(axis="y", alpha=0.25)
    ax.set_axisbelow(True)
    ax.spines[["top", "right"]].set_visible(False)
    return fig, ax


def metrics(trials, key):
    values = [[float(row[key]) for row in trials[mode]] for mode in MODES]
    center = [median(group) for group in values]
    errors = [
        [mid - min(group) for mid, group in zip(center, values)],
        [max(group) - mid for mid, group in zip(center, values)],
    ]
    return center, errors


def main():
    parser = argparse.ArgumentParser(description="Build benchmark plots from timings.csv.")
    parser.add_argument("timings", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    trials = defaultdict(list)
    with args.timings.open(newline="") as source:
        for row in csv.DictReader(source):
            mode = row["mode"]
            if None in row or mode not in LAYOUT or (row["ranks"], row["threads"]) != tuple(map(str, LAYOUT[mode])):
                parser.error(f"Invalid timing row for {mode}.")
            trials[row["mode"]].append(row)
    if set(trials) != set(MODES) or len({len(group) for group in trials.values()}) != 1:
        parser.error("Expected equally many trials for all six configurations.")

    total, total_errors = metrics(trials, "total_s")
    compute, compute_errors = metrics(trials, "compute_s")
    total_speedup = [total[0] / value for value in total]
    compute_speedup = [compute[0] / value for value in compute]
    left = [i - 0.18 for i in range(len(MODES))]
    right = [i + 0.18 for i in range(len(MODES))]

    fig, ax = chart("Время обработки по конфигурациям", "Время, с")
    ax.bar(left, total, width=0.36, label="Полное время", color=TOTAL_COLOR,
           yerr=total_errors, capsize=3)
    ax.bar(right, compute, width=0.36, label="Вычисление матрицы",
           color=COMPUTE_COLOR, yerr=compute_errors, capsize=3)
    ax.legend(frameon=False)
    fig.savefig(args.output / "runtime.png", dpi=180)
    plt.close(fig)

    fig, ax = chart("Ускорение относительно последовательной версии", "Ускорение, ×")
    for x, values, label, color in (
        (left, total_speedup, "Полное время", TOTAL_COLOR),
        (right, compute_speedup, "Вычисление матрицы", COMPUTE_COLOR),
    ):
        bars = ax.bar(x, values, width=0.36, label=label, color=color)
        ax.bar_label(bars, fmt="%.2f", padding=3, fontsize=8)
    ax.axhline(1, color="#303030", linewidth=1, linestyle="--")
    ax.margins(y=0.16)
    ax.legend(frameon=False)
    fig.savefig(args.output / "speedup.png", dpi=180)
    plt.close(fig)

    fig, ax = chart("Медианное время по этапам", "Время, с")
    bottom = [0.0] * len(MODES)
    for key, (label, color) in STAGES.items():
        values, _ = metrics(trials, key)
        ax.bar(range(len(MODES)), values, bottom=bottom, label=label, color=color)
        bottom = [base + value for base, value in zip(bottom, values)]
    ax.set_title("Медианное время по этапам", pad=55)
    ax.legend(frameon=False, loc="lower center", bbox_to_anchor=(0.5, 1.02), ncols=3)
    fig.savefig(args.output / "stages.png", dpi=180)
    plt.close(fig)

    with (args.output / "summary.csv").open("w", newline="") as output:
        writer = csv.writer(output)
        writer.writerow(["mode", "trials", "total_s", "compute_s", "total_speedup", "compute_speedup"])
        for i, mode in enumerate(MODES):
            writer.writerow(
                [mode, len(trials[mode]), *(f"{value:.6f}" for value in (
                    total[i], compute[i], total_speedup[i], compute_speedup[i]
                ))]
            )


if __name__ == "__main__":
    main()
