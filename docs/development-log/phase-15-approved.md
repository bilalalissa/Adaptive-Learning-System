# Phase 15 — Hardening, accessibility, privacy, and export

Phase: 15

Branch: `phase/15-hardening-accessibility-privacy`

Scope completed: Added bilingual privacy and data status; VoiceOver, Dynamic Type, reduced-motion,
increased-contrast, non-color, keyboard, and session-layout hardening; explicit offline-core and
no-learning-telemetry enforcement; bounded portable JSON exports; validated transactional complete
restore; granular and full deletion; encrypted-only language preferences; stale-write, migration,
recovery, handwriting, SQLite text-binding, and renewal-helper hardening; and synchronized English
and Arabic help, privacy, security, README, and changelog documentation. Library deletion now
distinguishes one-topic removal from whole-latest-revision removal: sibling topics and older
revisions survive granular deletion, the final empty revision is removed, and deleted topic content
is redacted from retained portable data.

Files changed: Approved application, Mac helper, shared renewal protocol, Xcode project, unit/UI
tests, bilingual README/help, changelog, security/privacy, ignore rules, and this development-log
record. No generated build product, personal export, answer, database, ink, signing material,
provisioning profile, device record, credential, or private LearningPack is part of the snapshot.

Automated checks: Xcode project generation/build validation, Debug and Release build checks, Mac
helper checks, whitespace and repository-boundary inspection, the focused privacy UI test, and all
195 unit tests passed with zero failures. Coverage includes archive bounds/checksum/relationships,
atomic restore rollback, granular/full deletion, last-topic pack removal, retained-document
redaction, sibling preservation, large data, migration, stale checkpoint rejection, offline
enforcement, accessibility state, embedded-NUL text, recognition invalidation, and renewal gating.

Real iPad build/install result: Passed. The final Phase 15 source was built for MPad, signed with
the existing Xcode-managed Personal Team development assets, signature-verified, installed over the
existing app without uninstalling or resetting its protected container, launched successfully, and
accepted by the developer. Airplane-mode, accessibility, export, complete delete/restore, record
replacement, topic/revision deletion, and preserved-data behaviors were exercised. The corrected
topic deletion was reinstalled and passed focused real-device retesting.

Developer test steps: On MPad in airplane mode, inspect Privacy & Data and accessibility behavior;
export all data to a trusted location; delete and transactionally restore the complete store;
verify record counts and retained content; exercise confirmed granular/full deletion; delete one
topic and confirm sibling topics remain; delete the last topic and confirm the empty latest
revision disappears; force-close/reopen to verify durable state; and confirm the app remains usable
offline. The developer completed the matrix, reported `PASS`, and explicitly authorized
publication with `APPROVE AND PUBLISH PHASE 15`.

Known limitations: Portable exports are readable JSON after leaving the protected app container and
must be stored securely. Only a complete **Export everything** archive can replace the full store.
Checksums detect modification but do not authenticate an archive's source. Topic deletion targets
the latest displayed revision; deleting the latest revision preserves older revisions. With one
topic in the latest revision, both deletion actions have the same content result. Development
renewal remains development-only, and the production learning core remains offline-only.

Data/privacy impact: Protected records remain authenticated and encrypted locally. Export occurs
only through an explicit system save action, and the app performs no upload. Restore and deletion
are bounded, relationship-validated, and atomic. Topic deletion removes its linked attempts,
reviews, sessions, checkpoints, and ink and redacts the deleted content from retained pack data;
whole-revision deletion preserves older revisions. App passcode, trusted-Mac pairing, and protected
recovery archives remain separate security records. The public snapshot contains code,
documentation, and synthetic fixtures only.

Waiting for: Phase 15 was explicitly approved with `APPROVE AND PUBLISH PHASE 15` on 2026-07-26.
After verified publication, stop before Phase 16 and wait for `START PHASE 16`.
