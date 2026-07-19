# Phase 01 — Native iPadOS Shell

Phase: 01

Branch: `phase/01-native-shell`

Scope completed: Added the native SwiftUI iPadOS application, launch identity and version/build metadata, explicit offline-ready status, and navigation shells for Today, Session, Library, Progress, and Settings.

Files changed: Added the XcodeGen specification and generated shared Xcode project, application and core-domain Swift sources, feature shell views, unit and UI smoke tests, and the related bilingual help, status, changelog, manifest, and dependency-notice updates.

Automated checks: Deterministic XcodeGen output, Swift Format lint, Debug and Release iPadOS builds, static analysis, direct target compilation, six unit/UI scheme tests on a matching iPad simulator, manifest hashes, whitespace, repository hygiene, prohibited signing-file checks, and sensitive team/device identifier scans.

Real iPad build/install result: Passed. The application was automatically provisioned with the configured Personal Team, strictly code-signature verified, installed on the real iPad, launched successfully, and confirmed to remain running.

Developer test steps: The developer verified app identity, version/build metadata, offline-ready status, all five navigation destinations, portrait and landscape layouts, offline relaunch, and normal close/reopen behavior; the developer reported `PASS`.

Known limitations: Phase 01 feature destinations intentionally contain placeholders. Learning content, import, persistence, scheduling, progress calculations, settings behavior, and localization arrive only in later approved phases. Personal Team development provisioning requires periodic renewal.

Data/privacy impact: The shell performs no network access and stores no learning or personal data. No Apple credentials, signing keys, certificates, provisioning profiles, team identifiers, or device identifiers are included in Git.

Waiting for: Phase 01 was explicitly approved with `APPROVE AND PUBLISH PHASE 01` on 2026-07-19. After verified publication, stop before Phase 02 and wait for a new instruction.
