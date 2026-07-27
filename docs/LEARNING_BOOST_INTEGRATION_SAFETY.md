# Learning Boost Integration Safety Procedure

This procedure is mandatory before any integration-related modification.

## Authoritative locations

Original local Learning Boost folder:

```text
/Users/ba/Library/Mobile Documents/com~apple~CloudDocs/Obsidian-Vaults/LLM-Agent-Learning-Boost
```

Original reference repository:

```text
https://github.com/bilalalissa/LLM-Agent-Learning-Boost.git
```

New sole publication repository for integration work:

```text
https://github.com/bilalalissa/Adaptive-Learning-System.git
```

## Non-negotiable rule

The original local folder and original GitHub repository are read-only references once integration work begins. Do not edit or push to them. All approved integration code is published only in the new repository under:

```text
Integrations/LearningBoost/
```

The immutable backup remains local and is never committed.

## Required pre-integration gate

Codex must stop and obtain explicit approval before running this procedure. It must print the resolved paths and current Git state first.

## Step 1 — Inspect without modifying

Record:

```bash
ORIGINAL="/Users/ba/Library/Mobile Documents/com~apple~CloudDocs/Obsidian-Vaults/LLM-Agent-Learning-Boost"
git -C "$ORIGINAL" status --short
git -C "$ORIGINAL" branch --show-current
git -C "$ORIGINAL" rev-parse HEAD
git -C "$ORIGINAL" remote -v
```

If the original tree contains uncommitted work, stop. The developer must decide whether it belongs in the archival backup only, must be committed first, or must be excluded. Do not guess.

## Step 2 — Create an immutable full local backup

Use a timestamped sibling backup directory:

```bash
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_PARENT="/Users/ba/Library/Mobile Documents/com~apple~CloudDocs/Obsidian-Vaults/Learning-Boost-Backups"
BACKUP="$BACKUP_PARENT/LLM-Agent-Learning-Boost-pre-integration-$STAMP"
mkdir -p "$BACKUP_PARENT"
/usr/bin/ditto "$ORIGINAL" "$BACKUP"
```

Do not place the backup inside the Adaptive Learning repository.

## Step 3 — Verify the backup

At minimum:

```bash
test -d "$BACKUP"
test "$(git -C "$ORIGINAL" rev-parse HEAD)" = "$(git -C "$BACKUP" rev-parse HEAD)"
rsync -anic --delete --exclude '.DS_Store' "$ORIGINAL/" "$BACKUP/"
```

The checksum comparison must report no unexplained differences. Create a local manifest containing:

- timestamp;
- original path;
- backup path;
- branch and HEAD;
- `git status --short` output;
- file count;
- verification command results.

Store the manifest next to the backup, not in the public repository if it contains private paths or filenames.

## Step 4 — Create a separate working clone

Create a new local working folder outside the original:

```bash
WORK_PARENT="/Users/ba/Developer/Adaptive-Learning-Integration"
WORK="$WORK_PARENT/LLM-Agent-Learning-Boost-working-$STAMP"
mkdir -p "$WORK_PARENT"
git clone --local "$ORIGINAL" "$WORK"
git -C "$WORK" remote rename origin legacy-origin
git -C "$WORK" remote set-url --push legacy-origin DISABLED
```

Verify the working clone points at the same approved HEAD. Never develop inside `ORIGINAL` or `BACKUP`.

## Step 5 — Import tracked history into the new repository

From a clean checkout of Adaptive Learning System, use a dedicated phase branch. Prefer a Git subtree import so the original history and license are retained without a nested writable Git repository:

```bash
git switch -c phase/16-learning-boost-import
git remote add learning-boost-local "$WORK"
git subtree add --prefix Integrations/LearningBoost learning-boost-local main
git remote remove learning-boost-local
```

If the approved source branch is not `main`, use the explicitly verified branch. Do not import runtime vault data, secrets, generated application support data, private notes, or local build artifacts.

## Step 6 — Change publication boundary

After import:

- all edits happen under `Integrations/LearningBoost/` in the new repository;
- the only writable remote is `bilalalissa/Adaptive-Learning-System`;
- do not push to the original Learning Boost remote;
- preserve the imported license and notices;
- record the imported original commit in `NOTICE.md` and the integration phase report.

## Step 7 — End-to-end integration scope

Only after the import phase is tested and approved may Codex implement:

- `LearningPack` export from the imported Learning Boost code;
- schema validation and evidence preservation;
- idempotent import into the iPad app;
- `PracticeEvent` export from the iPad app;
- optional import of practice summaries into the imported Learning Boost copy;
- explicit local transfer or approved local API integration.
- the Mac Adaptive Learner application as the sole user-facing Mac host, with the development-only
  renewal engine migrated from the transitional Phase 14 target after its pairing/configuration
  migration and rollback plan is verified.

## Required failure behavior

- If backup verification fails, stop.
- If the source tree is dirty, stop.
- If the new repository is not clean, stop.
- If import would copy secrets or personal data, stop and sanitize.
- If the original remote is writable from the working copy, disable its push URL before proceeding.
- Never delete the backup automatically.
