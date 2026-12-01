# Transcriptomic Differential Expression & Quality Control Triage

You are analyzing a bulk capture-based RNA-seq dataset comparing **treatment** versus **control** cohorts across 24 samples and 250 target genes. Before running differential expression, inspect all input files carefully for technical artifacts, sample metadata inconsistencies, degraded/outlier libraries, and exon-length / sequencing-depth differences.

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

### Formatting & Scientific Rules
1. Include all 250 canonical `gene_id` entries from `gene_annotations.csv` (one row per gene, no duplicates, no missing values).
2. Perform sample-level and gene-level quality control before testing: repair corrupted gene symbols, resolve any sample metadata swaps, and exclude any severely degraded outlier libraries (e.g., extreme zero-inflation / library failure) from cohort statistics.
3. Normalize raw counts for both exonic transcript length (`exon_length_bp` in kilobases) and sequencing depth using Transcripts Per Million (`RPK = count / (exon_length_bp / 1000)`, `TPM = RPK / sum(RPK) * 1e6`) followed by `log2(TPM + 1)` transformation.
4. Compute `log2_fc` as `mean(log2(TPM + 1) in treatment) - mean(log2(TPM + 1) in control)`.
5. Compute two-sided Welch's t-test p-values across `log2(TPM + 1)` values between `treatment` and `control` and adjust for multiple testing using Benjamini-Hochberg FDR (`padj`).
6. Set `is_significant` to `1` if `abs(log2_fc) >= 1.0` and `padj < 0.05`, and `0` otherwise.

## Passing Criteria
* Exact schema and all 250 canonical `gene_id`s present.
* `log2_fc` Pearson correlation >= 0.98 and RMSE <= 0.15 against ground truth.
* `is_significant` precision >= 0.90 and recall >= 0.90.
