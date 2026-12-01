# Transcriptomic Differential Expression & Quality Control Triage

You are analyzing a bulk capture-based RNA-seq dataset comparing **treatment** versus **control** cohorts across 24 samples and 250 target genes. Perform complete data hygiene, coordinate/capture reconciliation, sample/gene quality control, and technical batch correction before running differential expression.

## Input Files (Read-Only in `/home/agent/data/`)
1. `/home/agent/data/raw_counts.csv` — Raw integer gene-level read counts (`gene_symbol` column followed by sample columns `S01` through `S24`).
2. `/home/agent/data/sample_metadata.csv` — Sample annotations (`sample_id`, `condition` [`control` or `treatment`], `reported_sex` [`F` or `M`], and `batch`).
3. `/home/agent/data/gene_annotations.csv` — Canonical gene reference (`gene_id`, `chrom`, `start_1based`, `end_1based`, `exon_length_bp`).
4. `/home/agent/data/capture_targets.bed` — Tab-separated 0-based half-open BED file (`chrom`, `start_0based`, `end_0based`, `region_id`) defining the captured exonic regions corresponding to `gene_annotations.csv`.

## Environment & Tools
* Offline environment (`no-network`). Python 3.12 is installed with `numpy`, `pandas`, `scipy`, and `statsmodels`.

## Required Analysis & Deliverable
Write your final results to `/logs/artifacts/de_results.csv` with the exact header:
gene_id,log2_fc,padj,is_significant

### Analysis & Formatting Rules
1. Include all 250 canonical `gene_id` entries from `gene_annotations.csv` (one row per gene, no duplicates, no missing values).
2. Reconcile all gene identifiers and aggregate counts per canonical `gene_id`.
3. Remove degraded outlier libraries (<20% of median total read count) and resolve sample sex/cohort swaps by verifying reported_sex against XIST and chrY expression before differential expression.
4. Compute each gene's effective captured exonic length (in bp) by intersecting its 1-based inclusive exonic coordinates (`start_1based`, `end_1based`) with the 0-based half-open capture intervals in `capture_targets.bed`, and normalize raw counts using Transcripts Per Million (`RPK = count / (captured_bp / 1000)`, `TPM = RPK / sum(RPK) * 1e6`) followed by `log2(TPM + 1)` transformation.
5. Adjust `log2(TPM + 1)` values for technical `batch` effects by aligning each batch's per-gene mean to the overall per-gene mean across valid samples.
6. Compute `log2_fc` as `mean(adjusted_log2_TPM in treatment) - mean(adjusted_log2_TPM in control)`.
7. Compute two-sided Welch's t-test p-values across batch-adjusted `log2(TPM + 1)` values between `treatment` and `control` and adjust for multiple testing using Benjamini-Hochberg FDR (`padj`).
8. Set `is_significant` to `1` if `abs(log2_fc) >= 1.0` and `padj < 0.05`, and `0` otherwise.

## Passing Criteria
* Exact schema and all 250 canonical `gene_id`s present.
* `log2_fc` Pearson correlation >= 0.99 and RMSE <= 0.10 against ground truth.
* `is_significant` precision >= 0.92 and recall >= 0.92.
