# Phase 16 — Learning Boost backup and import

Phase: 16

Branch: `phase/16-learning-boost-import`

Scope completed: Inspected the original Learning Boost repository without modifying it; created and
verified a timestamped, self-contained local recovery backup outside this repository; created a
separate working clone whose legacy remote cannot accept pushes; audited the tracked source and
history for secrets, private vault data, runtime databases, signing material, credentials, and
generated artifacts; and imported the public tracked history into
`Integrations/LearningBoost/` through Git subtree. Preserved the imported MIT license, attribution,
and source history. Recorded the imported native Mac application's target, executable, bundle ID,
signing boundary, startup model, source layout, and the Phase 17 boundary for moving development
renewal into the single Mac Adaptive Learner application.

Files changed: Added the complete tracked Learning Boost subtree and its history; import provenance
and notice records; a project-local Mac build/run entry point; a local Codex environment
configuration; unambiguous certificate-hash signing selection; and normalized public documentation
and test examples that previously contained developer-specific absolute paths. No original
Learning Boost file, private vault content, local runtime state, generated build product, Apple
credential, certificate, provisioning profile, device identifier, or private database is included.

Automated checks: The imported Learning Boost suite passed all 189 tests, its repository and
learning checks, shell syntax validation, Mac application build, strict bundle-signature
verification, bundle metadata inspection, launch, and process verification. The existing renewal
Mac target passed its macOS test suite. The iPad application and unit-test targets passed
build-for-testing, and the signed physical-device application build passed strict signature
verification. The timestamped backup passed self-contained Git object, ref, branch, status, and
tracked-tree verification after its inherited object-alternates dependency was removed safely.
Generated build and audit artifacts were deleted after validation without using Simulator.

Real iPad build/install result: Passed. The Phase 16 candidate was built for MPad with the existing
Xcode-managed Personal Team profile and matching Apple Development identity, installed over the
existing application without uninstalling or resetting its protected container, verified in the
device application inventory as version 0.1.0 build 1, and launched successfully. A later optional
physical XCTest attempt was stopped after repeated Keychain authorization dialogs; it did not
invalidate the already completed build, signature, installation, launch, or automated target
checks. The developer completed the manual real-iPad acceptance and reported `PASS` on 2026-07-27.

Developer test steps: Unlock the installed app using the configured secure-access method; confirm
existing Library topics and history remain present; inspect Today and Progress; confirm Settings
reports healthy protected local storage; open an existing topic and session path; and verify normal
navigation and relaunch behavior. The developer completed this check and reported `PASS`.

Known limitations: Phase 16 imports and documents Learning Boost but intentionally does not yet
implement the two-way `LearningPack`/`PracticeEvent` exchange or merge the transitional renewal
helper into the imported Mac host; those are Phase 17 requirements. The local recovery backup and
its verification manifest remain outside the public repository. Physical XCTest execution was not
completed because repeated signing-key authorization prompts were stopped to avoid changing the
private-key access policy without explicit authorization.

Data/privacy impact: The original Learning Boost folder and repository remain unchanged. Only
tracked public source and history were imported. The new repository contains no private vault
content, learning records, handwritten answers, runtime databases, Apple credentials, signing
assets, provisioning profiles, device identifiers, or generated application bundles. Legacy
Learning Boost pushes are disabled in the isolated working clone, and publication is restricted to
the new Adaptive Learning System repository after explicit approval.

Waiting for: Phase 16 was explicitly approved with `APPROVE AND PUBLISH PHASE 16` on 2026-07-27.
After verified publication, stop before Phase 17 and wait for `START PHASE 17`.
