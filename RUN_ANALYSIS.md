# Run analysis

Keep this to about a page, grounded in the actual run logs (quote short commands, metrics, or outputs that support each point).

Keep this file at the top of your repo, outside your task folder. Fill it in after your Gemini Neon runs (see section 3 of the README).

**Model:**

**Runs passed:** of 5

## Where the model fails

Add one row per failed run (use the run folder name under `jobs/<job>/`).

| Run | How far it got | Where it went wrong | Key metric / output |
|---|---|---|---|
| | | | |

## Why it fails

What actually caused each failure? Look past "RMSE was too high" to the root cause: missed data corruption or batch shift, random instead of group-aware validation, wrong biological/modeling assumption, poor calibration or panel trade-off, or stopping early.

Do the failures share one cause or several?

## The capability gap

In 1–2 sentences, what specific scientific or modeling capability is the model missing? What would an experienced computational biologist have done at that step?

Does this match what you predicted under "Why it's hard" in `SUBMISSION.md`?

## Runs that passed

What did passing runs do differently? Did the model solve it legitimately or find a shortcut?

## Non-capability failures

Did any run fail due to a biosafety refusal, timeout, OOM/crash, or ambiguous instruction? Fix any task issue that caused it, rerun, and note what you changed.
