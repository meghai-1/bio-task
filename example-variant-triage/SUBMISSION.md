# Submission

Keep this file at the top of your task folder, beside `instruction.md` (never inside `environment/`). It goes out with the task, so leave out your name and contact details.

## 1. The task

What is the biological problem, what data does the agent get, and what must it produce to pass?

## 2. What it tests

Which domain and ML/bioinformatics skills does this measure (e.g., data/QC repair, out-of-distribution generalization, calibration, panel selection, pipeline debugging)? What real-world work is it based on?

## 3. Data & split

Where did the data come from (synthetic or public source + license)? How is the held-out test set split to prevent biological leakage (e.g., withheld residues, sequence clusters, unseen targets/batches/donors), and how did you prevent cheating (e.g., `network_mode = "no-network"`, ID anonymization against online lookup/memorization, read-only inputs, and isolated reveal storage if multi-round)?

## 4. How it's solved

Walk through the intended approach step by step (as `solution/solve.sh` implements it). What is the key scientific or modeling insight?

## 5. How it's checked

What metrics, baselines, and constraints does `tests/test.sh` enforce, and why would a naive or shortcut approach fail?

## 6. Why it's hard

Where do you expect a frontier model to go wrong, and why is that a real capability gap rather than unclear instructions or tight limits? How long would an experienced computational biologist take?
