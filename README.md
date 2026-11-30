# Bio task assessment

Thanks for your interest in Eval Labs. Your assessment is to build **one original bioinformatics or computational biology task** that a frontier AI model fails most of the time (but not every time), and explain why it fails. We use tasks like this to evaluate and train AI agents on real biological research and data-analysis work.

You'll package the task with [Harbor](https://github.com/harbor-framework/harbor). **You don't need Harbor or Docker experience:** this repo includes a working example task (`example-variant-triage`) and scripts that test and run everything for you.

**New to Harbor?** Watch [How Harbor runs your task](https://youtu.be/2IPaD4fz0go), a 2-minute video on the oracle run and the model run.

---

## Recommended development setup

This is optional, but it makes every step below easier. An AI coding agent in VS Code can explain any file, run the commands in this README and help you package your task (section 2).

1. Download and install [VS Code](https://code.visualstudio.com/download).
2. In VS Code, install one of these extensions, then sign in:
   - [Claude Code](https://marketplace.visualstudio.com/items?itemName=anthropic.claude-code) ([install video](https://youtu.be/pdRpuy8F7Kw))
   - [Codex](https://marketplace.visualstudio.com/items?itemName=openai.chatgpt) ([install video](https://www.youtube.com/watch?v=r_e91PRiFCg))
   - [Antigravity](https://marketplace.visualstudio.com/items?itemName=Google.google-antigravity) ([install video](https://www.youtube.com/watch?v=CXenBUUzURc))

After you clone your repo (section 1), open its folder in VS Code (**File → Open Folder**). Run this README's commands in VS Code's terminal (**Terminal → New Terminal**).

---

## What makes a good Bio task

Pick an area you know well: protein or antibody engineering, structural biology, functional genomics and CRISPR, single-cell and multi-omics, small molecules and ADMET, RNA and gene regulation, bioimaging, clinical and human genetics, or bioinformatics pipelines. For inspiration, see the [sample task ideas](#sample-task-ideas) at the bottom.

### Rules
- **Original work only.** Public datasets are fine (record the source and license in `SUBMISSION.md`), but don't copy an existing benchmark task, such as one from [FrontierBioML](https://www.frontierbioml.com/index.html#coverage) or Kaggle. Anonymize IDs if a model could otherwise recall answers from the published paper.
- **Self-contained and offline.** Tasks run without internet (`network_mode = "no-network"` in `task.toml`), so install every tool, model weight and reference file in `environment/Dockerfile`. Only turn internet on if a live database (such as PDB or UniProt) is truly part of the work and can't reveal the answers. `tests/test.sh` must be self-contained and give the same score every time.
- **Safe and anonymous.** Leave your name and contact details out of every file (`authors = []` in `task.toml`). No private patient data, and no pathogen design or enhancement.

---

## 1. Setup (5 minutes)

1. Install **Docker Desktop** (with Docker 29 and Docker Compose 5) and **[uv](https://docs.astral.sh/uv/getting-started/installation/)**.
2. Install **Harbor 0.25.0** (this exact version):
   ```bash
   uv tool install harbor==0.25.0
   ```
3. Get an **[OpenRouter](https://openrouter.ai) API key**. You'll need it to run Gemini Neon on your task, and those runs cost money on the key.
4. On GitHub, click **Use this template** to create your own **private** repo. Clone it, then test your setup on the example task:
   ```bash
   ./check.sh example-variant-triage
   ```
   The first run takes a few minutes while Docker builds. It should end with `All checks passed`. A `WARN` that `RUN_ANALYSIS.md` isn't filled in is expected for now.

---

## 2. Build your task

### Option 1: Have an AI agent package it (recommended)

Put your notes, data, scripts, held-out answers and solution in a `materials/` folder at the top of your repo. Git ignores it, so it's never submitted. Then open the repo in a coding agent, such as Claude Code, Codex, Antigravity or Cursor, and ask:
```text
Follow .claude/skills/package-harbor-task/SKILL.md to package my task. My materials are in materials/.
```
The agent builds the task folder described below and runs `./check.sh` until it passes. Review everything it writes: the science, the data and the answers are yours.

> [!WARNING]
> **Tell the agent how to grade the model's answer:** the file it hands in, the metric and the score that passes, what simple approaches score, the rules an answer must follow, and how someone could pass without doing the science. The agent writes the grader from what you say. If you leave this out, it has to guess, and a weak grader lets a model pass without solving your task.

### Option 2: Build it by hand

Copy the example to a new folder, then replace its files with your own. The commands below call the folder `my-task`.
```bash
cp -r example-variant-triage my-task
```
The example is deliberately easy and only shows the format. Your task can be any bio work a script can grade, such as a genomics pipeline (`VCF`/`BAM`/`BED`), statistical genetics, a simulation or an R/Bioconductor analysis.

### What goes in a task folder

The model works in a container built from `environment/` and follows `instruction.md`. It never sees `solution/` or `tests/`: when the model finishes, `tests/test.sh` grades its output in a separate container.

| File | What goes in it |
|---|---|
| `instruction.md` | The brief for the model: the goal, the input files, the exact output file and format, and what counts as a pass. Don't give away the trick. |
| `task.toml` | Settings: the task name, time limit, CPU, memory and GPU. The comments in the file explain them. |
| `environment/Dockerfile` | Installs the tools the model can use, at pinned versions, and copies in `environment/data/`. Keep its `ripgrep` line: the model's file search needs it. |
| `environment/data/` | The input files the model sees. **Never put held-out answers here.** |
| `solution/solve.sh` | Your reference solution. It must compute the answer, not hardcode it. |
| `tests/` | The grader. `test.sh` reads the model's output from `/logs/artifacts/`, compares it with the held-out answers stored beside it, and writes `1` or `0` to `/logs/verifier/reward.txt`. |
| `SUBMISSION.md` | Your write-up. Answer its 6 questions. |

**Apple Silicon Mac?** Grading runs on `x86_64` Linux, so your Dockerfile must not download tools built only for ARM (`aarch64`).

---

## 3. Test your task

Run these from the top of the repo. `check.sh` and `run-neon.sh` do the runs from the [Harbor video](https://youtu.be/2IPaD4fz0go) for you.

### Run the checks (required)

Run this whenever you change your task. It should end with `All checks passed`:
```bash
./check.sh my-task
```
It checks your files, then does the **oracle run** 3 times (each must score `1`) and the **do-nothing run** once (it must score `0`). Underneath, those are `harbor run -p my-task -a oracle -k 3` and `harbor run -p my-task -a nop`.

### Run Gemini Neon on your task (required)

`run-neon.sh` does the **model run**, with opencode as the agent and Gemini Neon as the model. Underneath, it's `harbor run -p my-task -a opencode -m openrouter/google/gemini-4-neon -k 5`, plus the opencode settings we test with and network settings that let Neon reach OpenRouter while your task stays offline. Use the script: the command alone lacks those settings.

1. Run this once. It runs Neon on your task 5 times:
   ```bash
   export OPENROUTER_API_KEY=<your-openrouter-key>
   ./run-neon.sh my-task
   ```
   Aim for Neon to pass **1 or 2 of the 5 runs**: hard, but solvable.
2. See what the model did in each run:
   ```bash
   harbor view jobs
   ```
3. Fill in `RUN_ANALYSIS.md` at the top of the repo: about a page on where each run went wrong and why.

### Check your task against our rubric (optional)

We review every submission against `bio-rubric.toml`, so you can skip this. To catch problems early, have Claude Code, Codex or Gemini review your task against it:
```bash
./check-rubric.sh claude my-task   # or codex, or gemini, in place of claude
```
- **Claude Code** runs on your Claude plan. First run `claude setup-token` in a terminal, then `export CLAUDE_CODE_OAUTH_TOKEN=<the token it prints>`. This needs the [Claude Code CLI](https://code.claude.com/docs/en/setup): the VS Code extension doesn't add the `claude` command.
- **Codex** runs on your ChatGPT plan. Sign in with ChatGPT in the Codex panel in VS Code. That's all it needs.
- **Gemini** runs Gemini 4 Hydrogen in opencode, on the OpenRouter key you use for the Neon runs.

To use an API key instead of a Claude or ChatGPT plan, export `ANTHROPIC_API_KEY` or `OPENAI_API_KEY`. API keys and OpenRouter are billed per use. Harbor spends about 6 minutes installing the agent before the review starts, longer on a slow connection. Underneath, this is `harbor check -r bio-rubric.toml` with `-a claude-code -m claude-sonnet-5-5`, `-a codex -m openai/gpt-6.2-sol` or `-a opencode -m openrouter/google/gemini-4-hydrogen`. It isn't a run of your task: the agent reads your task files and marks each criterion. In `jobs/<job>/check_report.json`, each one should be `pass` or `not_applicable`.

---

## 4. How we judge it

1. `./check.sh` passes on a fresh clone: your reference solution scores `1` in all 3 runs, and doing nothing scores `0`.
2. Every criterion in `bio-rubric.toml` is `pass` or `not_applicable`.
3. Our screening model passes roughly 1–2 of 5 runs. Refusals and crashes don't count as capability failures.
4. No shortcuts, data leaks or copied benchmarks, and a computational biology reviewer agrees the task is realistic.
5. `RUN_ANALYSIS.md` clearly identifies a real capability gap, backed by the logs of your Gemini Neon runs.

---

## 5. Submit

1. **Finish the write-ups:** `my-task/SUBMISSION.md` and the top-level `RUN_ANALYSIS.md`.
2. **Check and push.** Delete `example-variant-triage`, run `./check.sh my-task` one last time, then commit and push everything to your repo's default branch. We test a fresh clone, so we won't see anything you haven't pushed.
3. **Share your repo with `aaron-bench`.** Keep it **private**. On GitHub, open **Settings → Collaborators → Add people**, search for `aaron-bench` and send the invitation. If the repo belongs to an organization, give `aaron-bench` at least **Read** access.
4. **Follow any other steps in your invite.**

---

## Optional: task ideas and ways to make a task harder

Nothing in this part is required. Read it if you want help picking a task or making yours harder.

### Sample task ideas

Use these as inspiration for **what to test**—you are welcome (and encouraged) to invent original problems in areas beyond existing benchmarks like [FrontierBioML](https://www.frontierbioml.com/index.html#coverage).

#### Capabilities you can test
1. **Messy-data & assay repair** — batch/plate shifts, swapped labels, duplicates, missingness traps, QC failures, cross-lab calibration.
2. **Hard OOD generalization** — withheld residues, unseen protein/enzyme families, unseen chemical scaffolds, new cancer types/donors/antigens, later evolution rounds.
3. **Constrained panel & experiment design** — picking *k* diverse candidates under per-group caps, multi-objective trade-offs, hard safety/activity floors, or abstention penalties.
4. **Uncertainty & calibration** — 90% prediction intervals, calibrated hit probabilities, zero-data target hit-rate forecasting.
5. **Unsupervised & causal structure** — clonal clustering, unlabeled cell representations, failed-experiment flagging, multi-step gene regulatory networks.
6. **Model, pipeline & tool-chain workflows** — auditing flawed inherited models, debugging broken NGS/bioinformatics pipelines, or chaining local bio tools (alignment, docking, scoring) under compute limits.
7. **Iterative / multi-round active learning** — spending a fixed reveal budget across rounds with planning, hypothesis updates, and backtracking.
8. **Candidate & construct design** — proposing or editing sequences, primers, guides, cloning assemblies, or molecules checked by an automated biophysical/constraint verifier.
9. **Experimental design, biostatistics & mechanistic modeling** — power/plate-layout design avoiding confounding, kinetic/dose-response/PK-PD curve fitting, ODE/FBA metabolic modeling, MD trajectory analysis.
10. **Assay troubleshooting & evidence reconciliation** — diagnosing root causes of failed runs/controls, reconciling conflicting orthogonal assays, and Go/No-Go or multi-assay resource allocation.

#### Categories & example ideas

Each idea is tagged by its primary task type—**any domain below can be built with any approach** (tasks don't have to use ML):
- `BioML` — predictive modeling, representation learning, ranking, calibration, or ML-guided panel selection
- `Bioinformatics` — sequence/genomics pipelines, data/count/ID/coordinate repair, differential expression, phylogenetics, or construct design
- `BioComputation` — biostatistics, experimental/plate design, kinetic/dose-response/PK-PD fitting, physics/docking/MD, or mechanistic ODE/FBA modeling
- `BioResearch` — assay failure troubleshooting, multi-assay reconciliation, evidence synthesis, or Go/No-Go / assay budgeting

| Category | Capabilities to test | Sample task ideas |
|---|---|---|
| **1. Antibodies** | Noisy sequencing-count ranking, affinity vs. developability trade-offs, clonal clustering + count repair, model auditing, format generalization | <ol><li><code>[BioML]</code> Predict nanobody binding to antigen variants and pick a family-diverse panel.</li><li><code>[BioML]</code> Rank antibody variants from raw selection sequencing counts (no binding labels).</li><li><code>[BioML]</code> Rank antibodies by neutralization potency across unseen viral strains.</li><li><code>[BioML]</code> Audit and fix a flawed inherited antibody-affinity model.</li><li><code>[BioML]</code> Pick antibodies balancing tight binding and manufacturability (developability).</li><li><code>[Bioinformatics]</code> Repair leaked/duplicated counts and cluster clonal families adaptively.</li><li><code>[BioML]</code> Predict stickiness (polyreactivity) and stability in new antibody formats.</li></ol> |
| **2. Protein engineering** | Epistasis, withheld-residue generalization, partner selectivity with abstention, multi-floor panel design, few-label transfer, evolution forecasting | <ol><li><code>[BioML]</code> Predict non-additive pairwise mutation interactions (contact epistasis).</li><li><code>[BioML]</code> Forecast later rounds of a directed-evolution experiment.</li><li><code>[BioML]</code> Choose enzyme designs (e.g. amylase) meeting both stability and activity floors.</li><li><code>[BioML]</code> Rank functional variants of unseen enzyme families (few-label transfer).</li><li><code>[BioML]</code> Predict folding and multi-partner binding at withheld residues, picking variants that keep one partner and drop another.</li></ol> |
| **3. Structural biology** | Docking & co-folding ensemble triage, epitope mapping on unseen antigens, TCR–peptide matching, pose scoring, interface QC | <ol><li><code>[BioML]</code> Predict antibody epitopes on new antigens.</li><li><code>[BioComputation / BioML]</code> Score antibody–antigen docking poses so the top pick is near-native.</li><li><code>[BioComputation / BioML]</code> Rank docked 3D poses of small molecules on a target protein.</li><li><code>[BioML]</code> Pick trustworthy poses from noisy co-folding ensembles (AlphaFold/Boltz/Chai).</li><li><code>[BioML]</code> Match T-cell receptors (TCRs) to unseen peptides.</li></ol> |
| **4. Designed binders** | Cellular screen triage, zero-data lab-slot budgeting, cross-lab raw-trace modeling, multi-round active learning | <ol><li><code>[BioML]</code> Triage de novo CAR binders in a T-cell activation screen.</li><li><code>[BioML / BioResearch]</code> Allocate 100 lab test slots across unseen targets with calibrated hit-rate forecasts.</li><li><code>[BioComputation / BioML]</code> Predict a second lab's binding outcome directly from raw binding curves.</li><li><code>[BioML / BioResearch]</code> Run a 3-round budgeted screening campaign (e.g. 700 reveals), then select a final passing panel.</li></ol> |
| **5. Functional genomics & CRISPR** | Planted-fault repair, pairwise perturbation interactions, unsupervised cell encoders + QC flagging, multi-step network inference, missingness-aware shortlists | <ol><li><code>[BioML]</code> Repair planted data faults and predict single + pairwise gene perturbation responses.</li><li><code>[BioML]</code> Freeze unlabeled cell encoders, fix swapped labels, flag failed guides, and pick follow-ups.</li><li><code>[BioComputation / BioML]</code> Infer multi-step gene regulatory networks from knock-down experiments.</li><li><code>[BioML]</code> Forecast cancer gene dependencies in unseen cancer types while avoiding sparsely measured genes.</li></ol> |
| **6. Small-molecule chemistry & ADMET** | Scaffold-split generalization, multi-parameter optimization (MPO), activity-cliff & PAINS detection, cross-assay calibration, synthesis budgeting | <ol><li><code>[BioML]</code> Predict potency + ADMET (solubility, permeability, hERG) across unseen chemical scaffolds and pick a diverse lead panel.</li><li><code>[BioComputation / BioML]</code> Detect assay-interference artifacts (PAINS/aggregation) and activity cliffs in noisy HTS data.</li><li><code>[BioComputation]</code> Calibrate IC50/Ki measurements across labs/assays.</li><li><code>[BioML / BioResearch]</code> Select a follow-up synthesis batch under toxicity and synthetic-accessibility floors.</li></ol> |
| **7. RNA & gene regulation** | Sequence-to-expression on held-out chromosomes/cell types, on-target vs. off-target trade-offs, splicing & regulatory variant effects | <ol><li><code>[BioML / Bioinformatics]</code> Rank CRISPR guide RNAs or siRNA/ASO candidates balancing on-target efficacy against off-target risk.</li><li><code>[BioML]</code> Predict promoter/enhancer activity or splicing shifts on held-out chromosomes or unseen cell types.</li><li><code>[BioML]</code> Optimize mRNA stability/expression from noisy reporter libraries.</li></ol> |
| **8. Single-cell & spatial multi-omics** | Cross-donor/cross-batch transfer, ambient-RNA/doublet/swap repair, cross-modality alignment, spatial niche & biomarker panel selection | <ol><li><code>[Bioinformatics / BioML]</code> Clean swapped donor IDs, doublets, and ambient RNA before predicting drug/perturbation response on unseen donors.</li><li><code>[BioML]</code> Align scRNA + ATAC or proteomics across held-out batches.</li><li><code>[Bioinformatics / BioML]</code> Select a compact spatial or disease-signature gene panel under a probe budget.</li></ol> |
| **9. Clinical & human genetics** *(de-identified/public only)* | Variant pathogenicity calibration, cross-cohort/ancestry transfer, missing-lab biomarker panels, fine-mapping without leakage | <ol><li><code>[BioML]</code> Calibrate pathogenicity probabilities for variants of uncertain significance (VUS) on held-out genes.</li><li><code>[BioML]</code> Pick a compact biomarker panel predicting treatment response on a held-out cohort with missingness and batch shifts.</li><li><code>[BioComputation]</code> Fine-map causal variants from GWAS summary statistics and LD matrices.</li></ol> |
| **10. Bioimaging, proteomics & bio workflows** | Morphology/image-feature triage, mass-spec QC & normalization, NGS/pipeline debugging, multi-tool workflow orchestration | <ol><li><code>[BioML]</code> Triage microscopy / Cell Painting profiles across unseen plates to identify mechanism of action.</li><li><code>[Bioinformatics]</code> Repair sample swaps and normalization drift in mass-spec proteomics/metabolomics.</li><li><code>[Bioinformatics]</code> Debug a broken RNA-seq or variant-calling pipeline so ground-truth calls recover without breaking clean samples.</li><li><code>[Bioinformatics / BioComputation]</code> Chain local bio tools (homology search → structural scoring → ranking) within a compute budget.</li></ol> |
| **11. Classical bioinformatics & construct design** | Differential expression & enrichment, coordinate/build/ID debugging, homology & phylogenetics, primer/cloning constraint design | <ol><li><code>[Bioinformatics]</code> Run/debug RNA-seq differential expression and enrichment with batch confounding and FDR control.</li><li><code>[Bioinformatics]</code> Fix real-world bio bugs (0-based BED vs. 1-based VCF, <code>hg19</code>/<code>hg38</code> mismatches, PDB-vs-UniProt numbering offsets, Excel-mangled gene symbols).</li><li><code>[Bioinformatics]</code> Perform MSA/HMMER annotation or phylogenetic/recombination QC.</li><li><code>[Bioinformatics / BioComputation]</code> Design PCR primers, Gibson/Golden Gate assemblies, or codon-optimized constructs satisfying exact Tm/GC/hairpin/restriction-site rules.</li></ol> |
| **12. Biostatistics, experimental design & mechanistic modeling** | Power & plate randomization, kinetic/dose-response/PK-PD fitting, ODE & metabolic FBA modeling, MD trajectory analysis, causal control | <ol><li><code>[BioComputation]</code> Design statistically powered, batch-balanced plate layouts and controls under a budget.</li><li><code>[BioComputation]</code> Fit noisy dose-response (IC50/EC50), enzyme (Km/kcat), SPR/BLI binding kinetics, or PK/PD models with outliers and saturation.</li><li><code>[BioComputation]</code> Predict metabolic knockouts via Flux Balance Analysis (FBA) or parameterize pathway ODEs.</li><li><code>[BioComputation]</code> Analyze MD trajectories (RMSD/RMSF, conformational states, pocket stability) or resolve Simpson's paradox/confounders.</li></ol> |
| **13. Assay troubleshooting & research decisions** | Root-cause failure diagnosis, multi-assay reconciliation, evidence synthesis, Go/No-Go & multi-assay budgeting | <ol><li><code>[BioResearch]</code> Diagnose why an experiment failed from raw instrument readouts, control wells, and logs (reagent swap, cross-contamination, hook effect, degraded sample) and flag salvageable samples.</li><li><code>[BioResearch]</code> Reconcile conflicting biochemical, cellular, and toxicity assays to separate real hits from artifacts.</li><li><code>[BioResearch]</code> Prioritize targets by synthesizing literature (PubMed/abstracts) and omics evidence.</li><li><code>[BioResearch]</code> Allocate budget across cheap vs. orthogonal assays (including knowing when to stop or pivot).</li></ol> |

---

### Ideas to make a task harder

If a frontier model solves your first draft too easily, use these six levers to add realistic medium-to-long-horizon difficulty (applicable to any track—`BioML`, `Bioinformatics`, `BioComputation`, or `BioResearch`):

1. **Chain coupled stages** — don't hand the agent a pre-cleaned CSV; require raw QC/repair → modeling or analysis → constrained decision, so an upstream mistake silently poisons downstream results unless caught and fixed.
2. **Add plausible-but-wrong first hypotheses** — structure the data so the obvious naive approach runs cleanly and looks good on surface metrics (e.g. random CV or top-line averages), but fails when checked against controls, subgroups, or orthogonal assays—forcing falsification and backtracking.
3. **Add budgeted multi-round feedback** — instead of giving all labels upfront, provide a reveal tool backed by an isolated service or non-agent-readable store (never a plain file readable by `user = "agent"`) that reveals a limited budget of assay/lab results across 2–3 rounds (or multiple assays with different cost/noise trade-offs), requiring planning and pivoting when a hypothesis fails.
4. **Tighten coupled multi-objective constraints** — design trade-offs where no single greedy pass works (e.g. affinity vs. developability vs. diversity caps, or oligo budget vs. orthogonal overhangs vs. hairpin rules), forcing iterative refinement.
5. **Require multi-source or codebase synthesis** — spread clues across multiple assays, file formats (`FASTQ`/`VCF`/PDB/logs), or a multi-module analysis repo with conflicting IDs/units so systematic investigation is needed.
6. **Test multi-regime OOD robustness** — evaluate held-out performance across more than one shift at once (e.g. both withheld residues *and* unseen double mutations, or low- and high-mutation datasets), forcing the agent to stress-test and adapt its method.

*Avoid "fake" difficulty:* don't add repetitive busywork (repeating one trivial step on 50 identical files), slow CPU wait loops with few real decisions, or vague/undocumented output formats.

---

Questions? Reply to the message that brought you here.
