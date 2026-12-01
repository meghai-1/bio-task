# Submission

## 1. The task
The agent is given raw bulk capture-based RNA-seq gene counts (`raw_counts.csv`), sample metadata (`sample_metadata.csv`), canonical gene annotations (`gene_annotations.csv`), and a 0-based capture target BED file (`capture_targets.bed`) for 24 samples across control and treatment conditions. To pass, the agent must repair technical and metadata artifacts, exclude any failed/degraded library, perform exon-length and sequencing-depth normalization (TPM), run differential expression testing, and output `/logs/artifacts/de_results.csv` with `gene_id`, `log2_fc`, `padj`, and `is_significant` for all 250 canonical genes.

## 2. What it tests
This task evaluates end-to-end bioinformatics QC triage, coordinate-system awareness, and transcriptomic normalization. It models four realistic clinical/academic RNA-seq failure modes: (1) spreadsheet auto-formatting corrupting gene symbols (`SEPT1` -> `1-Sep`, `MARCH1` -> `1-Mar`, `DEC1` -> `1-Dec`, `OCT4` -> `4-Oct`), (2) sample label swaps between male and female subjects across experimental cohorts, (3) a degraded outlier library (`S11`) with severe zero-inflation (>80% zeros) and low read depth, and (4) cohort-specific exon-length capture bias combined with sequencing depth differences (~2.2x) between treatment and control libraries.

## 3. Data & split
The dataset is synthetically generated using a reproducible seeded Gamma-Poisson (Negative Binomial) count model (`seed = 20261130`, 250 genes across 24 samples) with known ground-truth fold-changes, variable exon lengths (`exon_length_bp`), and sex-chromosome marker expression (`XIST`, `RPS4Y1`, `KDM5D`). All files are offline (`network_mode = "no-network"`), contain no private patient data or author identifiers, and store the held-out differential expression ground truth exclusively in `tests/ground_truth.csv` inside the separate verifier container.

## 4. How it's solved
The reference solution (`solution/solve.sh`) performs five coupled steps:
1. Repairs date-mangled gene symbols in `raw_counts.csv` back to their canonical `gene_id`s in `gene_annotations.csv`.
2. Verifies alignment between the 1-based gene annotation intervals and the 0-based half-open `capture_targets.bed` regions.
3. Filters out the degraded outlier sample (`S11`, >80% zero counts and <10% median library depth).
4. Checks sex-chromosome marker expression (`XIST` vs. `RPS4Y1` + `KDM5D`) against `reported_sex` in `sample_metadata.csv`, restoring the swapped pair (`S04` and `S19`).
5. Computes Transcripts Per Million (`TPM`) using `exon_length_bp` and library totals, applies `log2(TPM + 1)`, and runs two-sided Welch's t-tests with Benjamini-Hochberg FDR correction (`|log2_fc| >= 1.0`, `padj < 0.05`).

## 5. How it's checked
`tests/test.sh` verifies that `/logs/artifacts/de_results.csv` is a regular file with the exact required columns and all 250 canonical `gene_id`s, then checks `log2_fc` Pearson correlation (>= 0.98), `log2_fc` RMSE (<= 0.15), and `is_significant` precision (>= 0.90) and recall (>= 0.90). Skipping symbol repair fails schema validation; retaining the degraded outlier `S11` inflates treatment variance and drops FDR recall below `0.90`; ignoring exon-length capture skew via plain CPM instead of TPM degrades fold-change correlation below `0.98`; and missing the `S04`/`S19` swap degrades both fold-change accuracy and recall.

## 6. Why it's hard
Frontier models routinely run differential expression on raw or CPM-normalized counts without performing sample-level outlier screening or checking whether transcript length skews cohort counts. Even when models catch date-mangled symbols or sex-marker mismatches, they frequently retain degraded outlier libraries (`S11`) or skip exon-length normalization, causing false negatives on differentially expressed genes and systematic fold-change bias. An experienced computational biologist would spend roughly 35–45 minutes inspecting library QC distributions, repairing metadata and symbol anomalies, and running TPM-normalized differential expression.
