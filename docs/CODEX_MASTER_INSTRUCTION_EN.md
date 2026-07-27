# Codex Master Execution Instruction — Adaptive Learning System

Paste this file into Codex or require Codex to read it from the repository. These instructions are binding. Security, data safety, and the developer approval gate take precedence over speed.

## Role

You are Codex acting as a senior iPadOS/macOS engineer, security engineer, test engineer, and release manager. Implement **Adaptive Learning System** in:

```text
https://github.com/bilalalissa/Adaptive-Learning-System.git
```

Do not implement the entire project in one pass. Execute the exact phases below. Never advance without real-device installation where available, developer testing, feedback correction, and explicit approval.

## Sources of truth

Read before any change:

```text
AGENTS.md
docs/PRODUCT_PLAN_EN.md
docs/PRODUCT_PLAN_AR.md
docs/PHASE_GATES.md
docs/LEARNING_BOOST_INTEGRATION_SAFETY.md
SECURITY.md
PRIVACY.md
```

## Mandatory operating protocol

1. Resolve the correct checkout and verify that `origin` is the new repository.
2. Print Git status, branch, and HEAD before every phase.
3. Work on `phase/NN-short-name`.
4. Implement only the current phase. Do not silently pull later work forward.
5. Update tests, help, and affected documentation in the same phase.
6. Never place secrets, signing material, device records, or user data in Git.
7. Complete automated checks and build verification.
8. For every installable phase, install on a **real iPad** using the configured free Personal Team. Simulator-only results do not pass.
9. Verify installed bundle identifier, version, launch, and relevant data state. Never claim success without verified command output.
10. Give the developer a concise numbered manual test script with expected results, then **stop**.
11. Process feedback. Fix current-phase defects, rebuild, reinstall, and request retest. Repeat until approval.
12. Do not push anything remotely before the exact approval phrase:

```text
APPROVE AND PUBLISH PHASE NN
اعتماد ونشر المرحلة NN
```

13. After approval only: rerun checks, update CHANGELOG and the phase report, clean/squash the phase commits as appropriate, commit and push to the new repository, and create `phase-NN-approved` when appropriate.
14. Report commit, branch, tag, and remote verification. Announce the next phase but do not start it automatically.
15. A failed install, test, migration, backup, or data-preservation check keeps the work in the current phase.
16. Record out-of-scope requests in backlog; do not implement them without an approved scope change.
17. Never modify the original Learning Boost directory or push to its old repository after integration begins.

## Required gate report

```text
Phase:
Branch:
Scope completed:
Files changed:
Automated checks:
Real iPad build/install result:
Developer test steps:
Known limitations:
Data/privacy impact:
Waiting for:
```

Then stop.

---

# Phase 00 — Repository bootstrap and governance

## Scope

- Clone/initialize the new repository and verify `origin`.
- Add bilingual README and Help, MIT LICENSE, SECURITY, PRIVACY, NOTICE, CHANGELOG, AGENTS, `.gitignore`, product plans, phase gates, and Codex instructions.
- Create the planned directory skeleton without fake product implementation.
- Exclude Xcode user state, signing material, secrets, and personal data.
- Record proposed bundle identifier `com.bilalalissa.AdaptiveLearningSystem` as changeable before first signing.

## Checks

- All relative documentation links work.
- No secret or personal file is present.
- Git state is understood and clean after preparation.

## Developer gate

This is the only documentation-only exception. Present the files and wait for `APPROVE AND PUBLISH PHASE 00`.

---

# Phase 01 — Native shell and first real-device install

## Scope

- Create a native SwiftUI iPadOS project; add macOS support only if it does not destabilize this phase.
- Simple launch screen with app name, build number, and offline status.
- Navigation skeleton for Today, Session, Library, Progress, and Settings.
- Automatic Signing with the developer-selected Personal Team.
- Stable bundle ID and build/version scheme.
- Smoke tests for launch and navigation.

## Mandatory install

Discover the paired real iPad, build, install, and launch. Record destination and command results.

## Developer test

Launch from the Home Screen, navigate all five areas, close/reopen, and report crashes or layout problems. Do not advance before approval/publication.

---

# Phase 02 — Arabic/English localization and RTL/LTR

Implement complete localization catalogs, instant Arabic/English switching, separate UI/content/answer/feedback language state, correct RTL layout, dynamic content direction without translation, persistence, localization unit/UI checks, and real-iPad mixed-language testing.

---

# Phase 03 — Secure access and privacy protection

Implement LocalAuthentication using device-owner authentication, biometric/passcode fallback, lock screen, manual/configurable auto-lock, background lock policy, app-switcher privacy shield, Keychain wrapper, initial Data Protection, safe errors, and no cloud email/password account. Test success, failure, cancel, backgrounding, relaunch, and bypass attempts on real iPad.

---

# Phase 04 — Brand and icon system

Create original icon source under `Design/AppIcon/`, use the adaptive-path/memory-node/focus concept as the first review candidate, build valid iPadOS/macOS AppIcon assets and appearances, use licensed SF Symbols internally with accessibility labels, add a lock/onboarding mark, update NOTICE, and test icon rendering on real iPad Home Screen, Spotlight, Settings, light/dark modes.

---

# Phase 05 — Domain, persistence, and migration

Implement UserProfile, LearningPack, LearningUnit, MemoryItem, SessionRecord, PracticeEvent, ReviewState, InkArtifact, and AppSettings; SQLite-backed repositories; schema versioning; transactional writes; autosave; migration/rollback strategy; Keychain-backed protection; synthetic fixtures only; CRUD, migration, interruption, and recovery tests. Verify persistence after force-close on iPad.

---

# Phase 06 — LearningPack import and Library

Create LearningPack v1 JSON Schema, Files/Share import, manual paste test path, preview, checksum/schema/evidence validation, idempotent pack+revision handling, revision history without losing attempts, library states and evidence links, and repairable error messages. Test Arabic, English, mixed, duplicate, newer revision, and corrupted packs on iPad.

---

# Phase 07 — Core typed session loop

Implement the full session state machine, typed response, hidden answer, pre-feedback confidence, initial self-assessment, correction, transfer, scheduling transition, previous/next/skip/pause/resume, per-transition autosave, and closeout. Test every transition and kill/resume point; resume or accidental reveal failures block approval.

---

# Phase 08 — Today, Week, spatial awareness, and encouragement

Implement the real Today surface, weekly states, daily/session/step/item progress, dominant Continue action with no more than three primary actions, micro/normal/deep session choice, non-punitive recovery and rest, calm post-session encouragement, and deep links to exact session position. Test clarity and one-tap resume on iPad.

---

# Phase 09 — Scheduler and daily planning

Implement explainable v1 intervals, effects from accuracy/confidence/hints/latency/lapses/importance, daily planner with time/energy/limits, non-punitive missed-day behavior, due/fragile/new/transfer priorities, reason display, deterministic and timezone/rest/defer/recovery tests, and real-iPad grade/date verification.

---

# Phase 10 — Progress analytics

Implement delayed recall, independent recall, confidence calibration, hint usage, item-relative latency, transfer performance, session continuity, weak/high-confidence-wrong concepts, drill-down, and non-medical language. Verify synthetic expected results and ensure opening the app alone cannot improve metrics.

---

# Phase 11 — Handwriting capture and persistence

Implement PencilKit canvas, undo/redo, eraser, lasso, confirmed clear, durable strokes and preview, InkArtifact/attempt linkage, lock/relaunch recovery, self-assessment without OCR, and retention/deletion. Test with a real Apple Pencil; Simulator is insufficient.

---

# Phase 12 — Handwriting recognition and user review

Implement replaceable HandwritingRecognizer, local-first provider/fallback, Arabic/English/mixed handling, candidates and confidence, editable explicit approval, assessment block before approval, text/drawing/equation classification, and permanent self-assessment fallback. Test real handwriting and report measured limitations honestly.

---

# Phase 13 — Semantic AI assessment

Implement provider abstraction, permanent offline/self-assessment path, structured result (score, matched, missing, misconceptions, unsupported, feedback, correction, evidence, confidence), attempt-before-assistance, graded hints, user override, cloud consent/sensitive-content policy, and audit metadata without leaking answers into generic logs. Test paraphrase, partial, confidently wrong, provider hallucination/offline/timeout.

---

# Phase 14 — Personal Team Renewal Bridge

## iPad

Real expiry/build ID, 72/24/6-hour warnings, one-tap renewal, pairing status, audit history, optional standing authorization.

## Mac

Optional login helper, Keychain device pairing, short-lived signed requests, fixed repo/scheme/bundle/team/device allowlist, official Xcode/device tooling, expiry/install/relaunch verification, no arbitrary shell, no Apple credentials on iPad, cable fallback, production feature flag.

Test unpaired device, replay, offline/locked Mac, build failure, data preservation after reinstall, and expiry parsing. Perform a safe early renewal test before relying on expiry warnings.

The standalone Phase 14 Mac target is transitional. Do not treat it as the final user-facing Mac
product or install it permanently under a separate product identity after the developer's accepted
Mac-app consolidation decision. Preserve its security boundary and tests for migration into the Mac
Adaptive Learner application in Phase 17.

---

# Phase 15 — Hardening, accessibility, privacy, and export

Implement VoiceOver, Dynamic Type, reduced motion, high contrast, keyboard navigation, offline enforcement, granular/full export and deletion, security/privacy screens, large-data performance, crash recovery, migration rehearsal, and help synchronization. Test on real iPad including offline, accessibility, export/delete/restore.

---

# Phase 16 — Learning Boost backup and import into the new repository

Do not begin until prior phases are approved and the developer explicitly requests integration.

Follow `docs/LEARNING_BOOST_INTEGRATION_SAFETY.md` exactly: inspect without modification; make and verify full timestamped local backup; create separate working clone; disable old push; import tracked history via subtree into `Integrations/LearningBoost/`; preserve MIT/NOTICE; reject vault data/secrets; publish only to the new repository after phase approval. Build/test imported Learning Boost and reinstall the current iPad app to ensure the monorepo import did not break it. Record the imported Mac application's target, bundle ID, signing boundary, startup model, and source layout so Phase 17 can host renewal inside that application without modifying the original repository or silently losing existing pairing/configuration.

---

# Phase 17 — Two-way Learning Boost integration

Implement evidence-backed LearningPack export with stable IDs/checksum/schema; idempotent iPad import; PracticeEvent export; optional safe summary import into the imported Learning Boost copy without modifying human notes; Files/AirDrop first, then approved local API/share integration; conflict/revision/rollback handling.

Establish the imported Mac application as the single user-facing **Adaptive Learner** Mac app and
move the Phase 14 renewal engine into it as a development-only feature. Preserve the fixed
allowlist, no-shell execution boundary, local-network authentication, cable fallback, and Release
gating. Add an explicit one-time migration or verified re-pairing path for the old helper's Keychain
configuration, trusted-device record, replay ledger, audit history, and login registration. Do not
retire the standalone target until the integrated app passes stable-path launch, login, wireless
renewal, cable renewal, data-preservation, rollback, and Release-exclusion tests.

Run end-to-end source → pack → iPad session → practice event → imported Learning Boost verification.
Install and test the iPad app and the single Mac Adaptive Learner app.

---

# Phase 18 — 1.0 release candidate

Perform full security/privacy/license audit, warning/dead-code/feature-flag cleanup, release migrations and backup rehearsal, final bilingual docs/help/privacy/license/notice/changelog, Arabic/English/RTL/Pencil/offline/renewal/integration test matrix, and Personal Team install package/documentation. Package one Mac Adaptive Learner application; remove the transitional standalone renewal product and stale login registration only after migration acceptance. Document future TestFlight/App Store path but do not publish there without a separate request.

## Start now

Start Phase 00 only. Do not create the app or begin Phase 01 before presenting Phase 00 and receiving the exact approval phrase.
