#!/bin/bash
set -euo pipefail

python3 - <<'PY'
import pandas as pd
from sklearn.linear_model import Ridge

train = pd.read_csv("/home/agent/data/train.csv")
test = pd.read_csv("/home/agent/data/test_features.csv")

# 1. Remove QC-failed measurements before modeling.
clean = train[train["qc_flag"] == "PASS"].copy()

# 2. Account for the systematic plate_B assay offset while fitting on shared features.
clean["is_plate_B"] = (clean["batch"] == "plate_B").astype(float)
test["is_plate_B"] = (test["batch"] == "plate_B").astype(float)

features = ["plm_llr", "inv_fold_ddg", "dist_active_site", "is_plate_B"]
model = Ridge(alpha=1.0)
model.fit(clean[features], clean["fitness"])

test["predicted_fitness"] = model.predict(test[features])

# 3. Greedily pick top 10 variants while respecting the cap of <= 3 picks per position.
pos_counts = {}
selected_ids = set()
for row in test.sort_values("predicted_fitness", ascending=False).itertuples(index=False):
    if pos_counts.get(row.position, 0) < 3:
        selected_ids.add(row.variant_id)
        pos_counts[row.position] = pos_counts.get(row.position, 0) + 1
        if len(selected_ids) == 10:
            break

out = pd.DataFrame({
    "variant_id": test["variant_id"],
    "predicted_fitness": test["predicted_fitness"].round(6),
    "selected": test["variant_id"].isin(selected_ids).astype(int),
})
out.to_csv("/logs/artifacts/predictions.csv", index=False)
PY
