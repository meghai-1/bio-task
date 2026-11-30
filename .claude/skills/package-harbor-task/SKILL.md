---
name: package-harbor-task
description: Packages a bio author's task into this starter's Harbor task format. Turns their notes, data, held-out answers and reference solution (in any form) into instruction.md, task.toml, environment/, solution/, tests/ and SUBMISSION.md, writes a grader that resists cheating, then runs ./check.sh until it passes. Use when an author wants their task, notebook, script or dataset turned into a task folder for the bio assessment.
---

# Package a bio task for Harbor

You're helping a domain expert who knows the biology but not Harbor or Docker. They give you their task, data, answers and solution in whatever form they have: notes, notebooks, scripts, spreadsheets. You turn them into a task folder in this repo that passes `./check.sh`.

The science is theirs; the packaging is yours. When anything about the science is unclear (what the model must hand in, how it's graded, how the test set is held out), ask the author. Never make up data, answers, thresholds or scientific claims.

## 1. Collect what you need

Read everything the author gives you, then ask for whatever is missing:

- **The problem:** what the model must work out.
- **Inputs:** the files the model gets.
- **Answer key:** the held-out answers the grader compares against. The model never sees it.
- **Reference solution:** the author's code that computes the answer from the inputs, in any language.
- **The split:** how test cases are held out, such as new protein families, unseen donors or another batch. A random split of near-identical items isn't acceptable.
- **Software:** the tools and packages, with versions if known, plus any model weights or reference files.
- **Compute:** roughly how long the solution takes, and its memory, disk or GPU needs.
- **Source:** where the data comes from: a public dataset and its license, or how it was simulated.

If the task involves private patient data, or designing or enhancing a pathogen, stop and tell the author: neither is allowed.

If you can't reach the author, make the most conservative choice, write the question into `SUBMISSION.md` as `TODO (author): ...`, and list it when you hand back.

### Agree on the grading plan

The grader decides who passes, so settle it with the author before you write any code. Ask in plain words:

- What file should the model hand in, and exactly what goes in it?
- How do you judge an answer against your answer key? Which metric, or metrics?
- What score should pass, and what does your solution score?
- What do simple approaches score, such as always guessing the most common answer or predicting the average?
- What rules must an answer follow, such as how many items to pick, a maximum per group, or allowed values?
- How could someone get a passing score without doing the science?

Then write the plan back to the author in plain words and get their OK: the deliverable, every check, each metric and threshold, and the baseline scores. If they don't know what threshold to use, compute the reference and baseline scores and propose one between them, with headroom for other good methods. The author decides. If the attack test below later shows their threshold passes a wrong method or fails a sound one, keep their number, show them the scores, and ask.

## 2. Learn the format from the example

`example-variant-triage/` is a complete, working task. Read all of its files before you write anything, and follow their patterns.

| File | Used by | Holds |
|---|---|---|
| `instruction.md` | the model | The brief |
| `task.toml` | Harbor | Name, time limit, resources, network |
| `environment/Dockerfile` | builds the model's sandbox | Tools, plus the inputs copied to `/home/agent/data/` |
| `environment/data/` | the model's sandbox | Inputs only |
| `solution/solve.sh` | the oracle run, in the model's sandbox | The reference solution |
| `tests/Dockerfile` | builds the grader's separate sandbox | Copies `tests/` to `/tests/`; installs test-only packages |
| `tests/test.sh` and the answer key | the grader's sandbox | Scores the output: writes `1` or `0` |
| `SUBMISSION.md` | reviewers only; never in a sandbox | The author's write-up |

How a run works:
1. Harbor builds a sandbox from `environment/`. The model (or `solve.sh`, in the oracle run) works there as user `agent` in `/home/agent`. It reads `/home/agent/data/` and must write its deliverable under `/logs/artifacts/`.
2. Harbor then starts the grader's sandbox from `tests/`. `tests/test.sh` reads `/logs/artifacts/` and the answer key in `/tests/`, and writes `1` or `0` to `/logs/verifier/reward.txt`.
3. The sandbox has no internet (`network_mode = "no-network"`), so everything must be installed when the image is built.

## 3. Build the task folder

From the top of the repo:

```bash
cp -r example-variant-triage <task-folder>
```

Use a short kebab-case folder name. Replace or update every file in your copy, and delete the example's data and answers from it. Leave `example-variant-triage/` itself unchanged; the author deletes it before submitting.

### task.toml
- Set `[task] name` to a short id such as `bio/<task-folder>`, and update `description` and `keywords`. Keep `authors = []`.
- Keep `[agent] user = "agent"`, `network_mode = "no-network"` under both `[agent]` and `[environment]`, `[verifier] environment_mode = "separate"`, and `[agent] timeout_sec` at `14400` or more.
- Set `cpus`, `memory_mb` and, if needed, `gpus`, so a sound approach fits comfortably. Set `storage_mb` only if the task needs a lot of disk, such as large reference files or outputs.
- Allow generous headroom. To size it, time the `solution-check` run from the attack test below (`time docker run ...`), then repeat it with `--memory` set to your planned limit to confirm it fits.

### environment/Dockerfile
- Keep line 1 exactly: `# syntax=docker/dockerfile:1`.
- Pin the base image by digest or exact tag. Pin every pip (`pkg==x.y.z`), conda (`pkg=x.y.z`) and R/Bioconductor package you install by name, as the example does. Don't pin apt packages.
- Keep the `ripgrep` install: the model's file search needs it.
- Install what a solver needs: the reference solution's tools plus the standard toolkit an expert in the field would reach for (for Python, at least pandas, numpy and scikit-learn; for single-cell work, scanpy and anndata). Ask the author if unsure. Bake in model weights and reference files, since nothing can be downloaded during a run.
- Keep the `agent` user, `/logs/artifacts` owned by `agent`, the inputs copied read-only into `/home/agent/data/`, and `WORKDIR /home/agent`.
- Never copy `tests/`, `solution/`, `SUBMISSION.md` or any answers into this image, and don't install test-only packages here.
- Grading runs on x86_64 Linux, so don't download tools built only for ARM (aarch64).

### environment/data/
- Only what the model should see. Remove answer columns from test inputs.
- Make sure no file, column, ID or row order gives the answers away, such as IDs sorted by label or a column derived from the answer.
- If the data is public, anonymize IDs where a model could look up or recall the answers.
- Otherwise keep the author's files exactly as they are, including line endings. Note any change you make in `SUBMISSION.md`.

### instruction.md
Follow the example's structure:
- The scientific goal, in a few sentences.
- Every input file by full path (`/home/agent/data/...`), with each column's meaning and units. If the author doesn't know the units, ask, and write only what they confirm.
- The exact output path under `/logs/artifacts/`, and the exact schema: header, column order, types, units, which IDs must appear, and how missing values are handled.
- Every rule the grader checks, such as a panel size or a per-group cap.
- The passing criteria, with their thresholds.
- That there's no internet, and which main tools are installed, so the model doesn't waste time trying to install packages.
- Not the trick, the hidden faults or the method: say what to deliver, not how. Don't name a fault, such as a batch shift or swapped labels, or its fix. A general nudge like the example's "Inspect the training data carefully" is fine.

### solution/solve.sh
- Port the author's solution so it reads `/home/agent/data/` and writes the deliverable to `/logs/artifacts/`.
- Put the code inside `solve.sh` as a heredoc, as the example does. Python, R and shell all work.
- It must compute the answer from the inputs. Never hardcode answers or read from `tests/`.
- Use only tools installed in `environment/Dockerfile`. Fix random seeds, so it scores the same every run.

### tests/: the grader

The grader decides the reward. Assume the model will look for the cheapest way to a `1`, so the grader must pass only outputs that actually solve the task.

Where things go:
- Put the answer key only in `tests/`, for example `tests/ground_truth.csv`. `tests/Dockerfile` copies `tests/` to `/tests/` in the grader's separate sandbox, which the model never reaches.
- Install anything `test.sh` needs in `tests/Dockerfile`, pinned, and keep its base image pinned. The Python standard library is often enough, as in the example.

What `tests/test.sh` does, in this order, with a short comment for each step as in the example:
1. Load the answer key from `/tests/`.
2. Read the deliverable named in `instruction.md` from `/logs/artifacts/`, and nothing else the model wrote: no self-reported scores, logs or extra files.
3. Validate it strictly. Any failure scores `0`:
   - the file exists and is a regular file, not a symlink (a link could point at the answer key);
   - it parses, and its header matches exactly;
   - every expected ID appears exactly once, with none missing, duplicated or unknown;
   - every value has the right type, is finite, and is within the allowed range or set;
   - every rule in `instruction.md` holds, such as a panel size or a per-group cap.
4. Compute the metrics against the answer key, and print them.
5. Write `1` to `/logs/verifier/reward.txt` only if every threshold is met; otherwise write `0`.

Rules:
- **Fail closed.** On any error, print the reason, write `0` and exit 0. Never crash, and never let an error count as a pass. The do-nothing run must score `0`.
- **Check what `instruction.md` promises, and nothing it doesn't mention.** State every threshold in `instruction.md`.
- **Grade the output, not the method.** Any sound approach that meets the bar must pass.
- **Use metrics that are hard to game.** If an output trick could game one metric, add another; the example pairs Spearman correlation, which ignores scale, with RMSE. For panels, enforce the size and per-group caps. For probabilities or intervals, use proper scores such as log loss, Brier score, or coverage together with width, so overconfident or uselessly wide answers fail. For repair or cleaning tasks, check both that the faults are fixed and that clean records survive unchanged.
- **Treat degenerate outputs as failures:** constant predictions, one class for everything, identical values. Where a metric is undefined for them, such as the correlation of a constant, score it as a fail.
- **Set thresholds from numbers:** clearly above every naive baseline, and below the reference solution's score with headroom.
- **Never run code the model wrote inside the grader.** It could read the answer key. If the task truly needs that, stop and ask the author.
- **Stay deterministic:** no network, no package installs and no unseeded randomness while grading.

#### Attack-test the grader

Before you finish, run the grader on cheating submissions, and confirm that only real solutions pass:

| Submission | Must score |
|---|---|
| No output file | `0` |
| An empty file, or a header only | `0` |
| Wrong header or column order | `0` |
| One expected ID missing | `0` |
| One ID duplicated | `0` |
| An ID that isn't in the answer key | `0` |
| `NaN`, `inf` or out-of-range values | `0` |
| A constant: the training mean, or the most common class for every row | `0` |
| Random values in the right format | `0` |
| Each shortcut the author named, such as copying training labels | `0` |
| The plausible but wrong method the task is built to catch, such as skipping a batch correction | `0` |
| One rule broken, such as the wrong panel size | `0` |
| A symlink named like the deliverable, pointing at the answer key | `0` |
| The reference solution's output | `1` |
| A sound alternative method, such as another model family or preprocessing | `1` |

Give each submission its own folder, `jobs/grader-check/<name>/` (`jobs/` is ignored by git), so you never need to delete files between tests. To run the grader on one submission exactly as Harbor does, from the top of the repo:

```bash
docker build -t grader-check <task-folder>/tests
mkdir -p jobs/grader-check/<name>/artifacts jobs/grader-check/<name>/verifier
# Put the submission at jobs/grader-check/<name>/artifacts/<deliverable file name>, then:
docker run --rm -v "$PWD/jobs/grader-check/<name>/artifacts:/logs/artifacts" \
  -v "$PWD/jobs/grader-check/<name>/verifier:/logs/verifier" grader-check bash /tests/test.sh
cat jobs/grader-check/<name>/verifier/reward.txt
```

For the reference solution's output, run `solve.sh` in the model's sandbox image, writing into a submission folder of its own:

```bash
docker build -t solution-check <task-folder>/environment
mkdir -p jobs/grader-check/reference/artifacts
docker run --rm -v "$PWD/<task-folder>/solution:/solution:ro" \
  -v "$PWD/jobs/grader-check/reference/artifacts:/logs/artifacts" solution-check bash /solution/solve.sh
```

Make the symlink submission with `ln -s /tests/<answer key file> jobs/grader-check/symlink/artifacts/<deliverable file name>`; the link resolves inside the grader's sandbox.

If a cheating submission scores `1`, tighten the grader and test again. Never relax it so the reference passes.

### SUBMISSION.md
Keep the template's 6 headings, and replace the question under each with its answer: the task, what it tests, the data and split, how it's solved, how it's checked, and why it's hard. Use what the author told you and the numbers you measured. Where you don't know, write `TODO (author): ...`; don't invent claims. Keep it at the top of the task folder, and leave the author's name out.

Don't write `RUN_ANALYSIS.md`. The author fills it in after running Gemini Neon.

## 4. Check it

1. From the top of the repo, run this and fix every `FAIL` until it ends with `All checks passed`:
   ```bash
   ./check.sh <task-folder>
   ```
   A `WARN` that `RUN_ANALYSIS.md` isn't filled in is expected, and so is a `WARN` about uncommitted files while you work.
2. Attack-test the grader as described above: every cheating submission scores `0`, and the reference solution's output and sound alternatives score `1`.
3. Search `environment/` for answer values and answer column names, to be sure nothing leaks.
4. If simple methods pass or come close, the task is probably too easy for the README's target of Gemini Neon passing 1 or 2 of 5 runs. Tell the author before they pay for Neon runs.

When `check.sh` fails:

| Message | Usual fix |
|---|---|
| `Harbor isn't installed`, or a version mismatch | `uv tool install harbor==0.25.0` |
| `Docker isn't running`, a Docker version mismatch, or `can't enforce network_mode` | Start or update Docker Desktop. If `DOCKER_DEFAULT_PLATFORM` is set, run `unset DOCKER_DEFAULT_PLATFORM` |
| `FAIL  lint` | Read the lint output printed below it; usually a `task.toml` field |
| `agent timeout` | Set `[agent] timeout_sec` to `14400` or more |
| `must start with # syntax=docker/dockerfile:1` | Restore line 1 of that Dockerfile |
| `SUBMISSION.md` | It must exist at the top of the task folder, not be blank, and not appear under `environment/` |
| `reference scored ..., expected 1` | Read the logs (below). Usual causes: wrong paths, a package missing from the Dockerfile, output that doesn't match what `test.sh` expects, or a threshold the reference solution misses |
| Different scores across the 3 reference runs | Make `solve.sh` and `test.sh` deterministic |
| `do-nothing scored '1', expected 0` | `test.sh` must score `0` when the output file is missing |
| `crashed` | Read `exception.txt` in the trial folder |

Each `FAIL` line prints a log path. In the same folder, `jobs/<label>/<trial>/` holds `agent/` (what ran in the sandbox), `verifier/test-stdout.txt` (the grader's output) and `exception.txt` if a run crashed.

If the reference solution fails because of the task itself (a threshold it can't reach, a split that doesn't work), don't loosen the grader to make it pass. Explain what you found and ask the author.

## 5. Hand it back

Tell the author:
- which files you created, and what each holds;
- the grading plan as built, and the attack-test results: each submission's metrics (the grader prints them) and score, next to the thresholds;
- every `TODO (author)` in `SUBMISSION.md`, and every assumption you made;
- the next step: they run `./run-neon.sh <task-folder>` themselves (README section 3). It costs money on their OpenRouter key, so don't run it unless they ask you to and have set the key.
- that they can get a rubric review with `./check-rubric.sh claude|codex|gemini <task-folder>` (README section 3). It uses their own plan or key, so they start it themselves.

## Never

- Put answers or ground truth anywhere in `environment/`, the model's image or `instruction.md`.
- Hardcode answers in `solve.sh`, or loosen `test.sh` just so the reference solution passes.
- Let the grader read anything but the deliverable, count an error as a pass, or run code the model wrote.
- Turn on internet for the task, unless the author says a live database is essential and can't reveal the answers.
- Run a rubric review, either with `./check-rubric.sh` or by going through `bio-rubric.toml` yourself. The author starts those.
- Edit `check.sh`, `run-neon.sh`, `check-rubric.sh`, `bio-rubric.toml`, the README or `example-variant-triage/`.
- Make up data, answers, thresholds or scientific claims.
- Put the author's name or contact details in any file.
