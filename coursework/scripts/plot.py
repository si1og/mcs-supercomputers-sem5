import argparse
import csv
from collections import defaultdict
from pathlib import Path
from statistics import median

import matplotlib

matplotlib.use("Agg")

import matplotlib.pyplot as plt
from matplotlib.patches import Patch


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


def chart(title, ylabel, modes=MODES):
    fig, ax = plt.subplots(figsize=(10.5, 5), layout="constrained")
    format_axis(ax, title, ylabel, modes)
    return fig, ax


def format_axis(ax, title, ylabel, modes):
    ax.set(title=title, ylabel=ylabel, xlabel="Узлы × процессы на узел × потоки на процесс")
    ax.set_xticks(range(len(modes)), [MODES[mode] for mode in modes])
    ax.grid(axis="y", alpha=0.25)
    ax.set_axisbelow(True)
    ax.spines[["top", "right"]].set_visible(False)


def metrics(trials, key):
    values = [[float(row[key]) for row in trials[mode]] for mode in MODES]
    center = [median(group) for group in values]
    errors = [
        [mid - min(group) for mid, group in zip(center, values)],
        [max(group) - mid for mid, group in zip(center, values)],
    ]
    return center, errors


def read_timings(path):
    trials = defaultdict(list)
    with path.open(newline="") as source:
        for row in csv.DictReader(source):
            mode = row["mode"]
            if None in row or mode not in LAYOUT or (row["ranks"], row["threads"]) != tuple(map(str, LAYOUT[mode])):
                raise ValueError(f"Invalid timing row for {mode} in {path}.")
            trials[mode].append(row)
    if set(trials) != set(MODES) or len({len(group) for group in trials.values()}) != 1:
        raise ValueError(f"Expected equally many trials for all six configurations in {path}.")
    return trials


def plot_before_after(before, after, output):
    positions = range(len(MODES))
    for speedup in (False, True):
        kind = "Ускорение" if speedup else "Время обработки"
        fig, ax = chart(f"{kind} до и после оптимизации",
                        "Ускорение, ×" if speedup else "Медианное время, с")
        series = (
            ("Полное время", "total_s", TOTAL_COLOR, -0.21),
            ("Матрица Грама", "compute_s", COMPUTE_COLOR, 0.21),
        )
        for label, field, color, offset in series:
            centers = [x + offset for x in positions]
            previous, previous_errors = metrics(before, field)
            current, current_errors = metrics(after, field)
            if speedup:
                previous = [previous[0] / value for value in previous]
                current = [current[0] / value for value in current]
            ax.bar(centers, previous, width=0.38, color="white", edgecolor=color,
                   hatch="//", linewidth=1, label=f"{label}, до")
            ax.bar(centers, current, width=0.23, color=color, label=f"{label}, после")
            if not speedup:
                ax.errorbar([x - 0.11 for x in centers], previous, yerr=previous_errors,
                            fmt="none", ecolor="#303030", linewidth=1, capsize=2, zorder=3)
                ax.errorbar([x + 0.05 for x in centers], current, yerr=current_errors,
                            fmt="none", ecolor="#303030", linewidth=1, capsize=2, zorder=3)
        if speedup:
            ax.axhline(1, color="#666", linewidth=1, linestyle="--")
        ax.set_ylim(bottom=0)
        handles, labels = ax.get_legend_handles_labels()
        fig.legend(handles, labels, loc="outside lower center", ncols=2, frameon=False)
        name = "before-after-speedup.png" if speedup else "before-after-runtime.png"
        fig.savefig(output / name, dpi=180)
        plt.close(fig)

    fig, ax = chart("Время по этапам до и после оптимизации", "Медианное время, с")
    for offset, trials, hatch in ((-0.18, before, "//"), (0.18, after, "")):
        base = [0.0] * len(MODES)
        for field, (_, color) in STAGES.items():
            values, _ = metrics(trials, field)
            ax.bar([x + offset for x in positions], values, bottom=base, width=0.36,
                   color=color, edgecolor="#404040", linewidth=0.25, hatch=hatch)
            base = [a + b for a, b in zip(base, values)]
    handles = [Patch(facecolor=color, label=label) for label, color in STAGES.values()]
    handles += [
        Patch(facecolor="white", edgecolor="#404040", hatch="//", label="До оптимизации"),
        Patch(facecolor="white", edgecolor="#404040", label="После оптимизации"),
    ]
    fig.legend(handles=handles, loc="outside lower center", ncols=3, frameon=False)
    fig.savefig(output / "before-after-stages.png", dpi=180)
    plt.close(fig)


def plot_locality(path, output):
    rows = defaultdict(list)
    with path.open(newline="") as source:
        for row in csv.DictReader(source):
            rows[row["version"], row["mode"]].append(row)
    modes = ("seq", "omp2")
    versions = (
        ("users", "Обход по пользователям", TOTAL_COLOR),
        ("rows", "Обход по строкам", COMPUTE_COLOR),
    )
    trial_sets = [
        {row["trial"] for row in rows[version, mode]}
        for version, _, _ in versions for mode in modes
    ]
    if not trial_sets[0] or any(trials != trial_sets[0] for trials in trial_sets):
        raise ValueError("Expected matched trials for both accumulation orders.")
    fig, axes = plt.subplots(1, 2, figsize=(10.5, 5), layout="constrained")
    fig.suptitle("Влияние порядка накопления на время")
    for ax, title, field in zip(axes, ("Матрица Грама", "Полное время"), ("compute_s", "total_s")):
        format_axis(ax, title, "Медианное время, с", modes)
        ax.set_xlabel("")
        for offset, (version, label, color) in zip((-0.18, 0.18), versions):
            values = [median(float(row[field]) for row in rows[version, mode]) for mode in modes]
            bars = ax.bar([i + offset for i in range(len(modes))], values,
                          width=0.36, label=label, color=color)
            ax.bar_label(bars, fmt="%.3f", padding=3, fontsize=9)
        ax.margins(y=0.2)
    handles, labels = axes[0].get_legend_handles_labels()
    fig.legend(handles, labels, loc="outside lower center", ncols=2, frameon=False)
    fig.savefig(output / "locality.png", dpi=180)
    plt.close(fig)


def main():
    parser = argparse.ArgumentParser(description="Build benchmark plots from timings.csv.")
    parser.add_argument("timings", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--comparison", type=Path)
    parser.add_argument("--baseline", type=Path)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    try:
        trials = read_timings(args.timings)
        baseline = read_timings(args.baseline) if args.baseline else None
    except ValueError as error:
        parser.error(str(error))

    total, total_errors = metrics(trials, "total_s")
    compute, compute_errors = metrics(trials, "compute_s")
    total_speedup = [total[0] / value for value in total]
    compute_speedup = [compute[0] / value for value in compute]
    workers = [ranks * threads for ranks, threads in LAYOUT.values()]
    total_efficiency = [100 * value / count for value, count in zip(total_speedup, workers)]
    compute_efficiency = [100 * value / count for value, count in zip(compute_speedup, workers)]
    mpi_times = [
        [float(row["distribute_s"]) + float(row["reduce_s"]) for row in trials[mode]]
        for mode in MODES
    ]
    mpi_overhead = [median(group) for group in mpi_times]
    mpi_share = [
        median(100 * elapsed / float(row["total_s"]) for elapsed, row in zip(group, trials[mode]))
        for mode, group in zip(MODES, mpi_times)
    ]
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

    mpi_modes = [mode for mode, (ranks, _) in LAYOUT.items() if ranks > 1]
    mpi_indices = [i for i, mode in enumerate(MODES) if mode in mpi_modes]
    fig, (ax, share) = plt.subplots(1, 2, figsize=(10.5, 5), layout="constrained")
    fig.suptitle("Накладные расходы MPI")
    format_axis(ax, "Раздача и редукция", "Медианное время, с", mpi_modes)
    format_axis(share, "Доля полного времени", "Медианная доля, %", mpi_modes)
    ax.set_xlabel("")
    share.set_xlabel("")
    fig.supxlabel("Узлы × процессы на узел × потоки на процесс")
    distribute, _ = metrics(trials, "distribute_s")
    reduce, _ = metrics(trials, "reduce_s")
    for offset, values, label, color in (
        (-0.25, distribute, "Раздача", STAGES["distribute_s"][1]),
        (0.0, reduce, "Редукция", STAGES["reduce_s"][1]),
        (0.25, mpi_overhead, "Сумма за прогон", TOTAL_COLOR),
    ):
        ax.bar([i + offset for i in range(len(mpi_modes))],
               [values[i] for i in mpi_indices], width=0.23, label=label, color=color)
    ax.legend(frameon=False, loc="upper left")
    ax.margins(y=0.20)
    bars = share.bar(range(len(mpi_modes)), [mpi_share[i] for i in mpi_indices],
                     width=0.55, color=TOTAL_COLOR)
    share.bar_label(bars, fmt="%.1f%%", padding=3)
    share.margins(y=0.18)
    fig.savefig(args.output / "mpi-overhead.png", dpi=180)
    plt.close(fig)

    parallel_indices = [i for i, count in enumerate(workers) if count > 1]
    parallel_modes = [mode for mode, count in zip(MODES, workers) if count > 1]
    fig, ax = chart("Эффективность на один вычислительный поток", "Эффективность, %", parallel_modes)
    for offset, values, label, color in (
        (-0.18, total_efficiency, "Полное время", TOTAL_COLOR),
        (0.18, compute_efficiency, "Вычисление матрицы", COMPUTE_COLOR),
    ):
        bars = ax.bar([i + offset for i in range(len(parallel_modes))],
                      [values[i] for i in parallel_indices], width=0.36, label=label, color=color)
        ax.bar_label(bars, fmt="%.1f", padding=3, fontsize=9)
    ax.margins(y=0.2)
    ax.legend(frameon=False)
    fig.savefig(args.output / "efficiency.png", dpi=180)
    plt.close(fig)

    fig, ax = chart("Повторяемость полного времени", "Время, с")
    for i, mode in enumerate(MODES):
        samples = [float(row["total_s"]) for row in trials[mode]]
        middle = (len(samples) - 1) / 2
        positions = [i + 0.06 * (j - middle) for j in range(len(samples))]
        ax.scatter(positions, samples, s=28, color=TOTAL_COLOR, zorder=3,
                   label="Отдельный прогон" if i == 0 else None)
        ax.hlines(total[i], i - 0.24, i + 0.24, color=COMPUTE_COLOR, linewidth=2,
                  label="Медиана" if i == 0 else None)
    ax.axhline(total[0], color="#5a5a5a", linewidth=1, linestyle="--", label="Медиана эталона")
    ax.legend(frameon=False, loc="upper left")
    fig.savefig(args.output / "variability.png", dpi=180)
    plt.close(fig)

    if args.comparison is not None:
        plot_locality(args.comparison, args.output)

    if baseline is not None:
        plot_before_after(baseline, trials, args.output)

    with (args.output / "summary.csv").open("w", newline="") as output:
        writer = csv.writer(output, lineterminator="\n")
        writer.writerow([
            "mode", "trials", "total_s", "compute_s", "total_speedup", "compute_speedup",
            "mpi_overhead_s", "mpi_share_pct", "total_efficiency_pct", "compute_efficiency_pct",
        ])
        for i, mode in enumerate(MODES):
            writer.writerow(
                [mode, len(trials[mode]), *(f"{value:.6f}" for value in (
                    total[i], compute[i], total_speedup[i], compute_speedup[i],
                    mpi_overhead[i], mpi_share[i], total_efficiency[i], compute_efficiency[i],
                ))]
            )


if __name__ == "__main__":
    main()
