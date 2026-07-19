# Phase 02 — Arabic/English Localization and RTL/LTR

Phase: 02

Branch: `phase/02-localization-rtl`

Scope completed: Added complete Arabic/English application and display-name localization, instant in-app interface switching, independent persisted interface/content/answer/feedback language preferences, logical RTL/LTR layout, and direction-preserving mixed-language content. Corrected stale live-direction view reuse and physical mixed-content alignment after real-iPad feedback.

Files changed: Added language-state, localization, and direction-aware Swift sources; English/Arabic string catalogs; localized the application shell and Settings interface; expanded unit/UI regression coverage; regenerated the Xcode project; and updated bilingual status, help, changelog, privacy, and manifest documentation.

Automated checks: Deterministic XcodeGen output, Swift Format lint, Debug and Release iPadOS builds, static analysis, fifteen unit/UI tests on a matching iPad simulator, localization completeness, repeated mid-screen switching, physical RTL/LTR coordinate assertions, persistence, manifest hashes, whitespace, prohibited signing-file checks, and sensitive deployment-identifier scans.

Real iPad build/install result: Passed. The corrected application was signed with the configured Personal Team, strictly code-signature verified, installed on the real iPad, launched successfully, confirmed running, and manually accepted after the developer verified live switching, mixed-content alignment, tab direction, and relaunch persistence.

Developer test steps: The developer switched repeatedly between English and Arabic without closing the app, verified readable non-mirrored interface text, correct tab order, English content on the left, Arabic content on the right, independent language preferences, offline persistence, navigation, rotation, force-close, and relaunch behavior; the developer reported `PASS`.

Known limitations: Today, Session, Library, and Progress remain intentional placeholders. Learning content, secure access, import, session navigation, scheduling, and progress calculations arrive only in later approved phases. Personal Team development provisioning requires periodic renewal.

Data/privacy impact: The app stores only four non-content language codes locally in `UserDefaults`. It performs no network access and stores no learning or personal data. No Apple credentials, signing keys, certificates, provisioning profiles, team identifiers, or device identifiers are included in Git.

Waiting for: Phase 02 was explicitly approved with `APPROVE AND PUBLISH PHASE 02` on 2026-07-19. After verified publication, stop before Phase 03 and wait for a new instruction.
