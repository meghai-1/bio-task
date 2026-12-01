#!/bin/bash
set -euo pipefail

python3 - <<'PY'
import numpy as np
import pandas as pd
from scipy import stats
from statsmodels.stats.multitest import multipletests

counts = pd.read_csv("/home/agent/data/raw_counts.csv")
meta = pd.read_csv("/home/agent/data/sample_metadata.csv")
annot = pd.read_csv("/home/agent/data/gene_annotations.csv")
bed = pd.read_csv(
    "/home/agent/data/capture_targets.bed",
    sep="\t",
    names=["chrom", "start_0based", "end_0based", "region_id"],
)

canonical_set = set(annot["gene_id"])
month_map = {"Sep": "SEPT", "Mar": "MARCH", "Dec": "DEC", "Oct": "OCT"}

def repair_symbol(sym: str) -> str:
    if sym in canonical_set:
        return sym
    parts = sym.split("-")
    if len(parts) == 2 and parts[1] in month_map:
        candidate = f"{month_map[parts[1]]}{parts[0]}"
        if candidate in canonical_set:
            return candidate
    return sym

counts["gene_id"] = counts["gene_symbol"].map(repair_symbol)
counts = counts.drop(columns=["gene_symbol"]).set_index("gene_id").loc[annot["gene_id"]]

merged_coords = annot.merge(bed, left_on=["chrom", "end_1based"], right_on=["chrom", "end_0based"])
assert len(merged_coords) == len(annot), "Coordinate alignment mismatch"
assert ((merged_coords["start_1based"] - 1) == merged_coords["start_0based"]).all()

# Exclude severely degraded libraries (>70% zeros or <20% of median library depth)
lib_sizes = counts.sum(axis=0)
zero_frac = (counts == 0).mean(axis=0)
median_lib = float(lib_sizes.median())
valid_samples = [
    sid for sid in counts.columns
    if (zero_frac[sid] <= 0.70) and (lib_sizes[sid] >= 0.20 * median_lib)
]
counts = counts[valid_samples]
meta = meta[meta["sample_id"].isin(valid_samples)].set_index("sample_id")

# Sex-chromosome marker QC to detect and fix sample metadata swap
inferred_sex = {}
for sid in meta.index:
    xist = counts.loc["XIST", sid]
    ymark = counts.loc["RPS4Y1", sid] + counts.loc["KDM5D", sid]
    inferred_sex[sid] = "F" if xist > ymark else "M"

mismatched = [sid for sid in meta.index if inferred_sex[sid] != meta.loc[sid, "reported_sex"]]
if len(mismatched) == 2:
    s_a, s_b = mismatched[0], mismatched[1]
    meta.loc[s_a, ["condition", "reported_sex"]], meta.loc[s_b, ["condition", "reported_sex"]] = (
        meta.loc[s_b, ["condition", "reported_sex"]].values.copy(),
        meta.loc[s_a, ["condition", "reported_sex"]].values.copy(),
    )

# TPM normalization using exon_length_bp
exon_kb = annot.set_index("gene_id").loc[counts.index, "exon_length_bp"] / 1000.0
rpk = counts.div(exon_kb, axis=0)
tpm = rpk.div(rpk.sum(axis=0), axis=1) * 1e6
log_tpm = np.log2(tpm + 1.0)

ctrl_samples = meta[meta["condition"] == "control"].index.tolist()
trt_samples = meta[meta["condition"] == "treatment"].index.tolist()

lfcs, pvals = [], []
for gid in log_tpm.index:
    c_vals = log_tpm.loc[gid, ctrl_samples].values
    t_vals = log_tpm.loc[gid, trt_samples].values
    lfcs.append(float(np.mean(t_vals) - np.mean(c_vals)))
    _, pval = stats.ttest_ind(t_vals, c_vals, equal_var=False)
    pvals.append(float(pval))

_, padj, _, _ = multipletests(pvals, method="fdr_bh")

out = pd.DataFrame({
    "gene_id": log_tpm.index,
    "log2_fc": np.round(lfcs, 6),
    "padj": np.round(padj, 8),
    "is_significant": [int((abs(l) >= 1.0) and (p < 0.05)) for l, p in zip(lfcs, padj)],
})
out.to_csv("/logs/artifacts/de_results.csv", index=False)
PY
