# Changelog

All notable approved changes will be documented here.

The project uses phase-gated development. Unapproved local work is not an official release.

## Unreleased

## Phase 16 — 2026-07-27

- Created and verified a timestamped, self-contained recovery backup of the original Learning Boost
  repository without modifying it, then created an isolated working clone whose legacy remote
  cannot accept pushes.
- Audited tracked source and history for secrets, private vault/runtime data, databases, signing
  material, credentials, and generated artifacts; imported only public tracked history into
  `Integrations/LearningBoost/` through Git subtree.
- Preserved the imported MIT license, attribution, authorship, and source history; added provenance
  and notice records and normalized developer-specific public path examples.
- Recorded the imported native Mac application's target, executable, bundle identifier, signing
  boundary, startup model, source layout, and the Phase 17 migration boundary for integrating
  development renewal into the single Mac Adaptive Learner application.
- Passed all 189 imported Learning Boost tests, repository/learning checks, Mac build/signature/
  launch verification, renewal-helper tests, iPad target builds, backup integrity verification, and
  real-MPad install, launch, and manual acceptance.
- Removed generated verification artifacts after testing, preserved the installed iPad data
  container, and received explicit Phase 16 publication approval.

## Phase 15 — 2026-07-26

- Added a bilingual Privacy & Data screen with offline/telemetry/storage and live accessibility
  status, plus VoiceOver, Dynamic Type, Reduce Motion, Increased Contrast, non-color, keyboard, and
  session-layout hardening.
- Added explicit JSON exports for all data, learning content, history, or settings; bounded complete
  archive validation; and one-transaction full-store restore with rollback on interruption.
- Added confirmed deletion for history, content with related history, all learning data/settings,
  individual topics, and pack revisions, with relational cleanup, deleted-topic redaction from
  retained documents, empty-pack removal, post-commit state refresh, and bilingual scope guidance.
- Hardened session draft/ink ordering, stale checkpoint rejection, in-flight handwriting
  invalidation, encrypted-only language settings, SQLite embedded-NUL handling, restore ownership
  checks, duplicate planning override validation, renewal gating, and unpaired Mac-resource denial.
- Added offline-core enforcement and no-learning-telemetry status, portable archive/deletion/
  rollback/migration/large-data tests, bilingual help, and privacy/security documentation.
- Built, signed, installed over the existing MPad app without resetting its protected data, and
  received successful developer testing plus explicit publication approval.

## Phase 14 — 2026-07-26

- Added the approved Phase 14 development-only Personal Team renewal bridge: real installed
  profile expiry/build display, optional 72/24/6-hour local warnings, encrypted device-specific
  pairing, signed short-lived requests, one-tap renewal, bounded standing authorization, and safe
  encrypted iPad audit history.
- Added a native Mac menu helper with optional login registration, Keychain-only allowlist and
  pairing state, manual fingerprint approval, persistent replay rejection, unlocked-screen checks,
  a fixed no-shell Xcode/codesign/devicectl pipeline, install/signature/inventory/relaunch
  verification, and a cable fallback that never uninstalls the app.
- Added reinstall/relaunch proof using the installed provisioning-profile fingerprint or increased
  expiry, backward-compatible settings fields, encrypted persistence tests, request/pairing/replay/
  warning/failure tests, and a focused development UI test. Release keeps the bridge disabled.
- Made safe early renewal verifiable instead of accepting Xcode's reuse of a valid cached profile:
  signed requests bind the current expiry/fingerprint, matching Xcode-managed profiles are staged
  with interruption-safe rollback, and install is blocked until a different profile advances the
  expiry. Manual and unrelated profiles remain untouched.
- Replaced the renewal pairing `TextField` with a fixed in-app numeric keypad, avoiding the iPad
  floating-keyboard Auto Layout crash on entry and long press.
- Added an optional six-digit app passcode alongside Apple device-owner authentication, including
  device-only Keychain storage, salted PBKDF2 derivation, bounded retry lockout, and set/change/
  remove controls. Face ID, Touch ID, and Apple device-passcode authentication remain available.

## Phase 13 — 2026-07-22

- Added a replaceable local-first semantic-assessment protocol and deterministic on-device English/Arabic rubric matcher, with permanent manual self-assessment and no production cloud provider, endpoint, credential, or network request.
- Added bounded structured results containing an advisory score, matched and missing points, misconceptions, unsupported claims, feedback, correction, permitted evidence references, and provider confidence.
- Preserved attempt-before-assistance: assessment is unavailable until a non-empty recall attempt and pre-feedback confidence are committed, and the learner's final incorrect, partial, or correct rating remains authoritative.
- Added three sequential graded hints, transparent learner/provider disagreement recording, timeout and malformed-result rejection, and fail-closed cloud/sensitive-content policies for any future provider.
- Persisted results, hint level, learner override, and privacy policies atomically inside the existing authenticated encrypted payloads, with backward-compatible Phase 12 decoding and content-free audit metadata.
- Added English/Arabic meaning, paraphrase, partial-answer, misconception, unsupported-claim, evidence, offline, timeout, consent, hint, override, compatibility, encrypted-persistence, and focused UI coverage.
- Built, signed, installed, launched, and received explicit developer acceptance and publication approval on MPad.

## Phase 12 — 2026-07-21

- Added a replaceable, local-first handwriting recognizer using Apple Vision with a permanent manual self-assessment fallback and no network provider.
- Added English, Arabic, and mixed-language recognition routing, bounded candidate/confidence presentation, editable recognized text, and explicit learner approval before assessment.
- Added text, equation, drawing, and not-sure classification; drawings and equations remain native ink rather than being silently flattened into unreliable text.
- Enforced the attempt-before-reveal boundary in the session state machine so handwriting cannot reach confidence or reference-answer feedback until recognized text is approved or manual fallback is explicitly selected.
- Persisted recognition candidates, confidence, provider, classification, approval state, and approved text inside the existing authenticated encrypted records with backward-compatible decoding and atomic ink/session recovery.
- Improved transparent and shallow PencilKit preview recognition by compositing onto white, padding and scaling within a bounded canvas, and retrying with a local high-contrast image.
- Added **Auto Detect** to content, answer, and feedback language preferences while keeping interface language explicit; detection and text direction remain local and existing English/Arabic preferences require no migration.
- Added recognition, approval-gate, encryption, legacy-decoding, language-direction, Auto Detect, and real Vision preprocessing coverage; built, installed, launched, and received explicit developer approval on MPad.

## Phase 11 — 2026-07-21

- Added a bilingual PencilKit recall mode with pen, vector eraser, lasso, undo/redo, confirmed clear, keyboard fallback, and independent answer-language direction.
- Persisted native drawing bytes and bounded local previews as authenticated encrypted `InkArtifact` records linked to the exact session, item, and practice event.
- Added atomic live-stroke checkpoints plus lock, background, force-close, and relaunch recovery without revealing the reference answer.
- Added manual self-assessment without OCR, recognition, semantic-comparison, or automatic-scoring claims; Phase 12 remains responsible for recognition and user review.
- Added retain-until-delete, retain-with-attempt, and discard-after-assessment policies with confirmation-gated clear and saved-artifact deletion.
- Added explicit ink/preview size limits, dimension-bounded preview rendering, bilingual oversized-canvas guidance, and fail-closed writes without partial persistence.
- Added state-machine, encrypted recovery/deletion, payload-boundary, large-artifact, retention-policy, plaintext-leakage, compatibility, and focused end-to-end UI coverage.
- Built, signed, installed, launched, and manually accepted the final candidate with a real Apple Pencil on MPad.

## Phase 10 — 2026-07-21

- Replaced the Progress placeholder with a bilingual, read-only dashboard derived from encrypted local practice and session records.
- Added cumulative 1/7/30-calendar-day delayed recall, successful independent recall, confidence calibration, hint use, item-relative response time, transfer-linked recall, and session continuity.
- Combined due/next-1/7/30-day scheduling workload and completed 1/7/30-day recall outcomes in one Delayed Recall card, and surfaced the self-assessment basis beside the overview instead of only at the end of the page.
- Renamed the app dashboard type and explicitly qualified native loading indicators so Session saves cannot render the full Progress destination in place of a spinner; progress calculation also remains restricted to the selected Progress destination.
- Added drill-down for concepts needing practice, high-confidence errors, every practiced concept, individual attempt indicators, and completed/abandoned/active/paused session history.
- Excluded drafts, skips, and events without persisted learning completion from performance indicators; verified that repeated Progress reloads do not increment the encrypted store's write generation.
- Added fixed synthetic expected-result, scheduled-queue, destination-refresh-policy, DST/calendar-day, incomplete-record, encrypted read-only, localization, build, and focused UI coverage.

## Phase 09 — 2026-07-21

- Added the explainable local `adaptive-v1` scheduler with a 1/3/7/14/30 calendar-day ladder and explicit effects from accuracy, confidence, hints, latency, lapses, and importance.
- Added encrypted scheduler audit fields and bilingual reason display for every review decision, including non-punitive next-day skip behavior and idempotent rescheduling from an immutable prior-state snapshot.
- Added a deterministic daily planner that prioritizes fragile, due, transfer, and new items within persisted study-minute, energy, new-item, and review limits.
- Updated Today so Micro, Normal, and Deep use the planner's exact priority order; rest/defer pause planning without debt, and only a persisted study/review completion consumes today's capacity.
- Added bilingual Daily planning settings plus encrypted persistence for limits and date-keyed energy choices with rollback on failed writes.
- Added deterministic scheduler/planner, daylight-saving/timezone, limits, rest/defer/recovery, compatibility, encrypted reopen, repository relationship, and focused UI coverage.
- Prevented a started or abandoned session from marking its planned items complete; added persisted completion evidence and end-to-end Deep-session cancellation coverage.
- Built, signed, installed, launched, and manually accepted the final Phase 09 candidate on the real iPad.

## Phase 08 — 2026-07-21

- Replaced the Today placeholder with a real offline day and week surface whose complete, partial,
  planned-rest, deferred, recovery, and upcoming states derive from committed session activity and
  explicit local day choices rather than a punitive streak.
- Added persistent day/session/step/item location, a dominant one-tap Continue action that resumes
  the exact encrypted checkpoint, and a maximum of three visible primary actions.
- Added transparent micro, normal, and deep session choices that plan 1, up to 3, or all available
  items respectively without claiming Phase 09 adaptive scheduling.
- Added calm encouragement only after a completed session, plus reversible planned-rest and
  defer-without-penalty controls stored in the existing encrypted settings record.
- Added deterministic weekly-state, spatial-progress, legacy-decoding, session-depth, and focused
  one-tap-resume coverage.
- Deferred encrypted-store opening until device-owner unlock, added a safe retry after transient
  protected-data failures, prohibited generating a replacement key for an existing store, and
  added a narrowly scoped legacy-service key recovery plus bilingual safe failure categories.
- Added an explicit, confirmation-gated recovery for an existing encrypted store that can no
  longer open: the complete protected directory is moved intact to a protected recovery archive
  before a fresh store is created, and no automatic deletion or silent reset is allowed.

## Phase 07 — 2026-07-20

- Added the Phase 07 guided session state machine: preparation, activation, learning, recall,
  pre-feedback confidence, feedback, self-assessment, correction, transfer, fixed scheduling
  handoff, and closeout.
- Added strict attempt-before-reveal enforcement, pause/resume, previous, skip, abandon, and
  exact item/transition recovery after force-close.
- Added atomic encrypted checkpoints containing the session, typed practice event, and review
  state after every accepted transition; invalid or inconsistent recovery state fails closed.
- Added encrypted in-progress draft checkpoints for activation, recall, correction, and transfer
  text so an auto-lock or force-close does not discard unsubmitted writing. Software-keyboard
  edits now count as activity for the bounded inactivity timer.
- Added a bilingual one-task-per-screen Session interface with a persistent item/step location
  indicator, independent content/answer direction, the native top destination control only,
  and non-overlapping in-content previous/skip controls.
- Labeled Phase 07 feedback as manual comparison and self-assessment so it cannot be mistaken
  for semantic grading; structured intelligent assessment remains explicitly assigned to Phase 13.
- Added exhaustive state-machine, encrypted repository reopen, rollback, compatibility, and
  focused end-to-end UI coverage. Phase 09 remains responsible for adaptive scheduling; Phase 07
  uses the documented fixed 1/3/7-day handoff.

## Phase 06 — 2026-07-20

- Added the strict public `LearningPack` v1 JSON Schema and canonical SHA-256 checksum contract.
- Added Files/Share and manual-paste import paths with a pre-write preview and repairable schema, size, checksum, evidence, and revision-conflict errors.
- Added atomic encrypted import, exact-duplicate no-op behavior, immutable revision history, and deterministic per-revision unit/item identifiers so prior attempts remain linked.
- Added a bilingual Library with learning-state badges, unit/source/evidence inspection, links, and revision history.
- Added fixed English, Arabic, mixed, newer-revision, and corrupted synthetic fixtures plus contract, repository, privacy, and end-to-end UI coverage.
- Built, signed, installed, launched, and manually accepted the candidate on the real iPad after English, Arabic, mixed-direction, duplicate, revision-history, corrupted-pack, Files import, and force-close persistence checks passed.

## Phase 05 — 2026-07-20

- Added validated, codable domain models and repository contracts for `UserProfile`, `LearningPack`, `LearningUnit`, `MemoryItem`, `SessionRecord`, `PracticeEvent`, `ReviewState`, `InkArtifact`, and `AppSettings`.
- Added a normalized, versioned SQLite store with foreign-key integrity, WAL journaling, full synchronous commits, transactional CRUD, and committed-write generations.
- Protected record payloads with AES-GCM using a separate random 256-bit, device-only, non-synchronizing Keychain key and complete file protection.
- Added atomic session checkpoints, force-close recovery, completed-session cleanup, protected local snapshot export, forward-only transactional migrations, and failed-step rollback.
- Kept answer text outside typed behavior metadata and added privacy tests proving synthetic profile, prompt, answer, and ink sentinels are absent from database plaintext.
- Added a bilingual Settings verification surface that creates, restores, exports, and deletes only fixed synthetic Phase 05 data.
- Added CRUD, validation, migration, rollback, interruption, corruption, snapshot-key, recovery, Keychain, and force-close/relaunch coverage.
- Built, signed, installed, and manually accepted the candidate on a real iPad after the developer verified schema 2 readiness, synthetic checkpoint and snapshot creation, unchanged state after force-close/reopen, and complete synthetic-data deletion.

## Phase 04 — 2026-07-19

- Selected the original Memory Mosaic identity after comparing seven design directions, and added iPadOS Light, Dark, and Tinted appearances with a matching accent color.
- Added complete default, dark-review, and tinted-review macOS AppIcon catalogs for future companion-target use.
- Added a matching circular Memory Mosaic lock mark to the secure launch experience.
- Centralized stable SF Symbols for Today, Session, Library, Progress, Settings, Lock, Handwriting, Import, and Export with English and Arabic accessibility copy.
- Added deterministic SVG production masters, generated-concept provenance, asset licensing notices, and asset-compiler validation coverage.
- Regenerated and asset-compiler validated the selected production artwork, then built, signed, installed, launched, and manually accepted it on the real iPad across Home Screen, Spotlight, Settings, light/dark/tinted, and lock-screen appearance.

## Phase 03 — 2026-07-19

- Added Apple device-owner authentication with biometric and system-passcode support, safe retryable errors, and no cloud account.
- Added launch, manual, inactivity, and immediate background locking with stale-authentication bypass protection.
- Added an app-switcher privacy shield and non-interfering user-activity monitoring.
- Added persisted bounded auto-lock settings in English and Arabic.
- Added a device-only, non-synchronizing Keychain wrapper and an `NSFileProtectionComplete` directory for future private local data.
- Added unit and UI coverage for success, failure, cancellation, storage failure, inactivity, backgrounding, relaunch, manual lock, and stale-result bypass attempts.
- Built, signed, installed, launched, and manually accepted the application on a real iPad.

## Phase 02 — 2026-07-19

- Added complete English and Arabic string catalogs for the application shell and display name.
- Added instant in-app interface-language switching with persisted, independent interface, content, answer, and feedback language preferences.
- Added logical RTL/LTR layout and direction-preserving English/Arabic mixed-content previews.
- Added unit and UI coverage for language state, localization completeness, mid-screen switching, content invariance, and relaunch persistence.
- Fixed stale live-direction view reuse that could mirror text after switching languages, and anchored mixed English/Arabic previews to their correct physical edges.

## Phase 01 — 2026-07-19

- Added the native iPadOS SwiftUI application target.
- Added a launch overview with app name, version/build number, and offline-ready status.
- Added navigation shells for Today, Session, Library, Progress, and Settings.
- Added unit and UI smoke tests for launch metadata and navigation.
- Verified all six unit and UI tests on a matching iPad simulator.
- Built, signed, installed, launched, and manually accepted the application on a real iPad.

## Phase 00 — 2026-07-18

### Added

- Repository governance and phase-gated development rules.
- Product plans, README, and Help documentation in Arabic and English.
- Security, privacy, licensing, notice, and contribution safeguards.
- Planned repository structure with placeholders only; no product implementation.
- Protected Learning Boost backup and integration procedure.
- Proposed bundle identifier decision for review before Phase 01 signing.
