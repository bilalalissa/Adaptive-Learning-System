# Phase 08 — Today and Week

Phase: 08

Branch: `phase/08-today-week`

Scope completed: Replaced the Today placeholder with the real seven-day surface; derived complete, partial, planned-rest, deferred, recovery, and upcoming states from committed local records; added visible day/session/step/item position; added an exact one-tap Continue path; added transparent Micro, Normal, and Deep session depths; added reversible non-punitive rest and defer choices; and limited calm encouragement to real completed sessions. Phase 08 also corrected protected-store launch ordering and added an explicitly confirmed, preservation-first recovery for the pre-existing unreadable encrypted test store encountered during acceptance.

Files changed: 28 Phase 08 implementation, test, localization, project, help, security/privacy, decision, manifest, and approval-report paths in the approved snapshot.

Automated checks: After explicit approval, all 92 unit tests and the focused Today end-to-end UI test passed with 0 failures and 0 skips. The suite includes 7 focused secure-storage tests and proof that the original encrypted records remain readable with their original key after the entire protected directory is moved into the recovery archive. Deterministic Xcode project generation, strict Swift formatting, JSON/localization parsing, manifest verification, whitespace validation, privacy scanning, signature verification, and the final generic-iPad signed build also passed. Temporary build output and Simulator state were removed after verification.

Real iPad build/install result: Passed. The final recovery-enabled candidate was built for iPadOS, signed with the existing Xcode-managed Personal Team development assets, signature-verified, installed over the existing MPad application without resetting its container, and launched successfully. After explicit confirmation in Settings, read-only device metadata verified both the preserved recovery archive and a fresh active encrypted SQLite store. The developer then reported `PASS` for the complete Phase 08 MPad acceptance script.

Developer test steps: The developer confirmed protected storage readiness, imported a fixed synthetic LearningPack, observed Micro/Normal/Deep choices, verified understandable spatial progress, exercised reversible non-punitive rest/defer and weekly states, resumed the exact saved item/step/draft in one tap after pause or lock, and confirmed that calm encouragement appears only after a real completed session. The developer reported `PASS`, then issued `APPROVE AND PUBLISH PHASE 08` on 2026-07-21.

Known limitations: Phase 08 session depths are transparent fixed capacities, not adaptive scheduling. Due-item prioritization, time/energy planning, and explainable adaptive intervals belong to Phase 09. Completed-session history and analytics drill-down belong to Phase 10. Free-form semantic grading and correction of inaccurate self-assessment belong to Phase 13. The archived pre-recovery store remains encrypted and is usable only if its matching former key is recovered; it is not silently deleted or treated as restored.

Data/privacy impact: Today and Week read encrypted local session state and store depth/rest/defer choices in authenticated encrypted records. The feature adds no network request, telemetry, notification content, or completion credit from merely opening the app. Recovery moved the complete unreadable protected directory intact into a sibling `NSFileProtectionComplete` archive only after the developer confirmed the destructive-styled action on MPad, then created a fresh active store. No private database content, device identifier, signing material, or credential was copied into the repository.

Waiting for: Phase 08 was explicitly approved with `APPROVE AND PUBLISH PHASE 08` on 2026-07-21. After verified publication, stop before Phase 09 and wait for `START PHASE 09`.
