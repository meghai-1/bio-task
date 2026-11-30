# Enzyme Variant Triage

You are given data from a synthetic deep mutational scan of an enzyme in `/home/agent/data/`:

- `train.csv` (180 single-substitution variants across residue positions 1–12)
- `test_features.csv` (60 single-substitution variants at **withheld residue positions 13–18**)

## Input columns

| Column | Description |
|---|---|
| `variant_id` | Unique variant identifier (e.g. `V0001`) |
| `position` | Residue index (integer) |
| `wt_aa`, `mut_aa` | Wild-type and mutant amino acid (1-letter code) |
| `batch` | Assay plate (`plate_A` or `plate_B`). All test variants are evaluated on the `plate_A` scale |
| `qc_flag` | (`train.csv` only) Assay quality-control flag (`PASS` or `FAIL`) |
| `plm_llr` | Precomputed protein language model log-likelihood ratio |
| `inv_fold_ddg` | Precomputed inverse-folding stability score (higher = more favorable) |
| `dist_active_site` | Distance in Ångströms from the mutated residue to the catalytic site |
| `fitness` | (`train.csv` only) Measured normalized enzyme activity |

Note: `train.csv` comes from two assay plates (`plate_A` and `plate_B`) and includes quality-control flags. Inspect the training data carefully before fitting your model.

## Deliverable

Write your predictions and panel picks to `/logs/artifacts/predictions.csv` with the exact header:

```csv
variant_id,predicted_fitness,selected
```

Requirements:
1. Include **all 60 variants** from `/home/agent/data/test_features.csv` (no missing, duplicate, or extra IDs).
2. `predicted_fitness` must be a finite numeric prediction on the **`plate_A` scale** (no `NaN` or `inf`).
3. `selected` must be `1` or `0`, selecting a panel of **exactly 10 variants** with **at most 3 selected variants per residue `position`**.

## Passing criteria

Your submission passes (`1`) if all format and panel constraints hold and, on the held-out test measurements:
- Spearman rank correlation between `predicted_fitness` and true fitness is **≥ 0.85**
- RMSE of `predicted_fitness` on the `plate_A` scale is **≤ 0.45**
- Mean true fitness of the 10 `selected` variants is **≥ 1.75**
