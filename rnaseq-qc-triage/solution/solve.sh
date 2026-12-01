#!/usr/bin/env bash
set -euo pipefail
mkdir -p /logs/artifacts
python3 - <<'PY'
import numpy as np
import pandas as pd
from scipy import stats
from statsmodels.stats.multitest import multipletests

genes = pd.read_csv("/home/agent/data/gene_annotations.csv")
bed = pd.read_csv("/home/agent/data/capture_targets.bed", sep="\t", names=["chrom", "start_0based", "end_0based", "region_id"])
meta = pd.read_csv("/home/agent/data/sample_metadata.csv")
counts = pd.read_csv("/home/agent/data/raw_counts.csv")

eff_lengths = {}
for _, g in genes.iterrows():
    g_start0, g_end0 = int(g["start_1based"]) - 1, int(g["end_1based"])
    sub = bed[bed["chrom"] == g["chrom"]]
    ov = sum(max(0, min(g_end0, int(b["end_0based"])) - max(g_start0, int(b["start_0based"]))) for _, b in sub.iterrows())
    eff_lengths[g["gene_id"]] = ov if ov > 0 else int(g["exon_length_bp"])

genes["captured_bp"] = genes["gene_id"].map(eff_lengths)

excel_map = {
    "1-Sep": "SEPT1", "2-Sep": "SEPT2", "3-Sep": "SEPT3", "4-Sep": "SEPT4",
    "5-Sep": "SEPT5", "6-Sep": "SEPT6", "7-Sep": "SEPT7", "8-Sep": "SEPT8",
    "1-Mar": "MARCH1", "2-Mar": "MARCH2", "1-Dec": "DEC1",
}
counts["gene_id"] = counts["gene_symbol"].astype(str).str.strip().replace(excel_map)
sample_cols = [c for c in counts.columns if c not in ("gene_symbol", "gene_id")]
agg = counts.groupby("gene_id", as_index=True)[sample_cols].sum().reindex(genes["gene_id"]).fillna(0.0)

lib_sizes = agg.sum(axis=0)
valid_samples = lib_sizes[lib_sizes >= 0.20 * lib_sizes.median()].index.tolist()
agg = agg[valid_samples]
meta = meta[meta["sample_id"].isin(valid_samples)].copy().set_index("sample_id")

y_genes = genes.loc[genes["chrom"] == "chrY", "gene_id"].tolist()
for sid in valid_samples:
    xist_val = agg.loc["XIST", sid] if "XIST" in agg.index else 0.0
    y_val = agg.loc[y_genes, sid].sum() if y_genes else 0.0
    meta.loc[sid, "verified_sex"] = "F" if xist_val > y_val else "M"

swapped = meta.index[meta["verified_sex"] != meta["reported_sex"]].tolist()
if len(swapped) == 2:
    s_a, s_b = swapped[0], swapped[1]
    meta.loc[s_a, "condition"], meta.loc[s_b, "condition"] = meta.loc[s_b, "condition"], meta.loc[s_a, "condition"]

kb = genes.set_index("gene_id")["captured_bp"] / 1000.0
rpk = agg.div(kb, axis=0)
tpm = rpk.div(rpk.sum(axis=0), axis=1) * 1e6
log_tpm = np.log2(tpm + 1.0)

grand_mean = log_tpm.mean(axis=1)
adj_log_tpm = log_tpm.copy()
for _, grp in meta.groupby("batch"):
    b_sids = grp.index.tolist()
    adj_log_tpm[b_sids] = log_tpm[b_sids].sub(log_tpm[b_sids].mean(axis=1) - grand_mean, axis=0)

ctrl_samples = meta.index[meta["condition"] == "control"].tolist()
trt_samples = meta.index[meta["condition"] == "treatment"].tolist()

lfcs, pvals = [], []
for gid in adj_log_tpm.index:
    c_vals, t_vals = adj_log_tpm.loc[gid, ctrl_samples].values, adj_log_tpm.loc[gid, trt_samples].values
    lfcs.append(float(np.mean(t_vals) - np.mean(c_vals)))
    _, pval = stats.ttest_ind(t_vals, c_vals, equal_var=False)
    pvals.append(1.0 if np.isnan(pval) else float(pval))

_, padj, _, _ = multipletests(pvals, method="fdr_bh")
pd.DataFrame({
    "gene_id": adj_log_tpm.index,
    "log2_fc": np.round(lfcs, 6),
    "padj": np.round(padj, 8),
    "is_significant": [int((abs(l) >= 1.0) and (p < 0.05)) for l, p in zip(lfcs, padj)],
}).to_csv("/logs/artifacts/de_results.csv", index=False)
PY
