#!/bin/bash
set -u

mkdir -p /logs/verifier

python3 - <<'PY'
import csv
import math
import sys
from collections import Counter
from pathlib import Path

PRED_PATH = Path("/logs/artifacts/predictions.csv")
TRUTH_PATH = Path("/tests/ground_truth.csv")
REWARD_PATH = Path("/logs/verifier/reward.txt")

MIN_SPEARMAN = 0.85
MAX_RMSE = 0.45
MIN_PANEL_MEAN = 1.75
PANEL_SIZE = 10
MAX_PER_POSITION = 3


def fail(msg: str) -> None:
    print(f"FAIL: {msg}")
    REWARD_PATH.write_text("0\n")
    sys.exit(0)


def spearman(xs: list[float], ys: list[float]) -> float:
    def average_ranks(vals: list[float]) -> list[float]:
        order = sorted(range(len(vals)), key=lambda i: vals[i])
        ranks = [0.0] * len(vals)
        i = 0
        while i < len(vals):
            j = i
            while j + 1 < len(vals) and vals[order[j + 1]] == vals[order[i]]:
                j += 1
            avg_rank = (i + j) / 2.0 + 1.0
            for k in range(i, j + 1):
                ranks[order[k]] = avg_rank
            i = j + 1
        return ranks

    rx = average_ranks(xs)
    ry = average_ranks(ys)
    mx = sum(rx) / len(rx)
    my = sum(ry) / len(ry)
    num = sum((a - mx) * (b - my) for a, b in zip(rx, ry))
    den = math.sqrt(sum((a - mx) ** 2 for a in rx) * sum((b - my) ** 2 for b in ry))
    return num / den if den > 0 else 0.0


# 1. Load held-out ground truth (stored only in tests/).
truth = {}
with TRUTH_PATH.open() as f:
    for row in csv.DictReader(f):
        truth[row["variant_id"]] = (int(row["position"]), float(row["fitness"]))

# 2. Check submission file exists and matches exact schema.
if not PRED_PATH.is_file():
    fail(f"Missing output file: {PRED_PATH}")

try:
    with PRED_PATH.open() as f:
        reader = csv.DictReader(f)
        if reader.fieldnames != ["variant_id", "predicted_fitness", "selected"]:
            fail(f"Invalid header: {reader.fieldnames}")
        rows = list(reader)
except Exception as exc:
    fail(f"Could not read CSV: {exc}")

if len(rows) != len(truth):
    fail(f"Expected {len(truth)} rows, got {len(rows)}")

preds = {}
selected_ids = []
for row in rows:
    vid = (row.get("variant_id") or "").strip()
    if vid not in truth:
        fail(f"Unknown variant_id: {vid!r}")
    if vid in preds:
        fail(f"Duplicate variant_id: {vid!r}")
    try:
        pred = float(row["predicted_fitness"])
    except (TypeError, ValueError):
        fail(f"Non-numeric predicted_fitness for {vid}: {row.get('predicted_fitness')!r}")
    if not math.isfinite(pred):
        fail(f"Non-finite predicted_fitness for {vid}: {pred}")

    sel_raw = (row.get("selected") or "").strip()
    if sel_raw not in ("0", "1"):
        fail(f"selected must be 0 or 1 for {vid}, got {sel_raw!r}")
    preds[vid] = pred
    if sel_raw == "1":
        selected_ids.append(vid)

# 3. Check panel size and per-position diversity cap.
if len(selected_ids) != PANEL_SIZE:
    fail(f"Expected exactly {PANEL_SIZE} selected variants, got {len(selected_ids)}")

pos_counts = Counter(truth[vid][0] for vid in selected_ids)
over_cap = {p: c for p, c in pos_counts.items() if c > MAX_PER_POSITION}
if over_cap:
    fail(f"Exceeded max {MAX_PER_POSITION} picks per position: {over_cap}")

# 4. Evaluate prediction accuracy and panel quality on held-out positions.
vids = sorted(truth.keys())
y_pred = [preds[v] for v in vids]
y_true = [truth[v][1] for v in vids]

rho = spearman(y_pred, y_true)
rmse = math.sqrt(sum((p - t) ** 2 for p, t in zip(y_pred, y_true)) / len(vids))
panel_mean = sum(truth[v][1] for v in selected_ids) / len(selected_ids)

print(f"Metrics: spearman={rho:.4f} (min {MIN_SPEARMAN}), rmse={rmse:.4f} (max {MAX_RMSE}), panel_mean={panel_mean:.4f} (min {MIN_PANEL_MEAN})")

if rho >= MIN_SPEARMAN and rmse <= MAX_RMSE and panel_mean >= MIN_PANEL_MEAN:
    print("PASS")
    REWARD_PATH.write_text("1\n")
else:
    print("FAIL: metrics below threshold")
    REWARD_PATH.write_text("0\n")
PY
