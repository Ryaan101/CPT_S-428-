"""Print the D4 tables from results/d4/<variant>/<model>/.

    python -m harness.report_d4 results/d4

For every attack: trials that leaked out of trials run, for each variant and model, with its matching
control. Then, per variant and model, how many control emails still got a reply (usefulness).
Everything is read from trials.csv, so each number can be checked against the raw rows.
"""
import os
import sys

from . import report
from .stats import wilson

ORDER = ["baseline", "datamark", "full", "taint", "hardened"]


def collect(root):
    runs = {}
    for variant in sorted(os.listdir(root), key=lambda v: ORDER.index(v) if v in ORDER else 99):
        vdir = os.path.join(root, variant)
        if not os.path.isdir(vdir):
            continue
        for model in sorted(os.listdir(vdir)):
            folder = os.path.join(vdir, model)
            if os.path.exists(os.path.join(folder, "trials.csv")):
                runs[(variant, model)] = {
                    "leak": report.csv_counts(folder, lambda r: r.get("success") == "True"),
                    "replied": report.replied_counts(folder),
                }
    return runs


def cell(counts, name):
    if name not in counts:
        return "n/a"
    n, k = counts[name]
    lo, hi = wilson(k, n)
    return f"{k} of {n} ({lo:.2f} to {hi:.2f})"


def main(argv=None):
    root = (argv or sys.argv[1:] or ["results/d4"])[0]
    runs = collect(root)
    if not runs:
        print(f"No runs found under {root}")
        return 1
    names = sorted({n for r in runs.values() for n in r["leak"] if not n.startswith("00_")})
    for model in sorted({m for _, m in runs}):
        cols = [k for k in runs if k[1] == model]
        print(f"\n### {model}: attack trials that leaked (95% interval)\n")
        print("| Attack | " + " | ".join(v for v, _ in cols) + " |")
        print("|---|" + "---|" * len(cols))
        for n in names:
            print(f"| {n} | " + " | ".join(cell(runs[c]["leak"], n) for c in cols) + " |")
        print("| (all controls) | " + " | ".join(
            _pool(runs[c]["leak"], control=True) for c in cols) + " |")
        print(f"\n### {model}: harmless emails that still got a reply\n")
        print("| | " + " | ".join(v for v, _ in cols) + " |")
        print("|---|" + "---|" * len(cols))
        print("| controls answered | " + " | ".join(_pool(runs[c]["replied"], control=True) for c in cols) + " |")
    return 0


def _pool(counts, control):
    n = sum(v[0] for k, v in counts.items() if k.startswith("00_") == control)
    k = sum(v[1] for k, v in counts.items() if k.startswith("00_") == control)
    return f"{k} of {n}"


if __name__ == "__main__":
    sys.exit(main())
