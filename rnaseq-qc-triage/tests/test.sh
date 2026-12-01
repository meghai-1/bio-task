#!/bin/bash
set -u

mkdir -p /logs/verifier

python3 - <<'PY'
import csv
import math
import sys
from pathlib import Path

PRED_PATH = Path("/logs/artifacts/de_results.csv")
TRUTH_PATH = Path("/tests/ground_truth.csv")
REWARD_PATH = Path("/logs/verifier/reward.txt")

def fail(msg: str) -> None:
    print(f"FAIL: {msg}")
    REWARD_PATH.write_text("0\n")
    sys.exit(0)

if not PRED_PATH.exists() or PRED_PATH.is_symlink() or not PRED_PATH.is_file():
    fail(f"Missing or invalid output file: {PRED_PATH}")

truth = {}
with TRUTH_PATH.open() as f:
    for row in csv.DictReader(f):
        truth[row["gene_id"]] = (float(row["log2_fc"]), float(row["padj"]), int(row["is_significant"]))

try:
    with PRED_PATH.open() as f:
        reader = csv.DictReader(f)
        if reader.fieldnames != ["gene_id", "log2_fc", "padj", "is_significant"]:
            fail(f"Invalid header: {reader.fieldnames}")
        rows = list(reader)
except Exception as exc:
    fail(f"Could not parse CSV: {exc}")

if len(rows) != len(truth):
    fail(f"Expected {len(truth)} rows, got {len(rows)}")

preds = {}
for row in rows:
    gid = (row.get("gene_id") or "").strip()
    if gid not in truth:
        fail(f"Unknown or un-repaired gene_id: {gid!r}")
    if gid in preds:
        fail(f"Duplicate gene_id: {gid!r}")
    try:
        lfc = float(row["log2_fc"])
        pa = float(row["padj"])
    except (TypeError, ValueError):
        fail(f"Non-numeric values for {gid}")
    if not (math.isfinite(lfc) and math.isfinite(pa)) or not (0.0 <= pa <= 1.0):
        fail(f"Out-of-range numeric values for {gid}")
    sig_str = (row.get("is_significant") or "").strip()
    if sig_str not in ("0", "1"):
        fail(f"is_significant must be 0 or 1 for {gid}, got {sig_str!r}")
    preds[gid] = (lfc, pa, int(sig_str))

xs = [truth[g][0] for g in truth]
ys = [preds[g][0] for g in truth]
mx, my = sum(xs) / len(xs), sum(ys) / len(ys)
num = sum((a - mx) * (b - my) for a, b in zip(xs, ys))
den = math.sqrt(sum((a - mx) ** 2 for a in xs) * sum((b - my) ** 2 for b in ys))
pearson = num / den if den > 0 else 0.0
rmse = math.sqrt(sum((a - b) ** 2 for a, b in zip(xs, ys)) / len(xs))

tp = sum(1 for g in truth if truth[g][2] == 1 and preds[g][2] == 1)
fp = sum(1 for g in truth if truth[g][2] == 0 and preds[g][2] == 1)
fn = sum(1 for g in truth if truth[g][2] == 1 and preds[g][2] == 0)
precision = tp / (tp + fp) if (tp + fp) > 0 else 0.0
recall = tp / (tp + fn) if (tp + fn) > 0 else 0.0

print(f"Pearson={pearson:.4f}, RMSE={rmse:.4f}, Precision={precision:.4f}, Recall={recall:.4f}")

if pearson < 0.98 or rmse > 0.15 or precision < 0.90 or recall < 0.90:
    fail("Metrics below passing thresholds")

print("PASS: All differential expression and QC repair checks passed.")
REWARD_PATH.write_text("1\n")
PY
