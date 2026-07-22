# Phase 11 — Handwriting capture and persistence

Phase: 11

Branch: `phase/11-handwriting-capture`

Scope completed: Added a bilingual PencilKit recall mode with pen, vector eraser, lasso, undo, redo, confirmed clear, native-stroke persistence, rendered preview, deterministic `InkArtifact`/practice-event linkage, encrypted lock/relaunch recovery, manual self-assessment without OCR, three retention policies, explicit saved-artifact deletion, and bounded ink/preview handling.

Automated checks: Deterministic Xcode project generation, strict Swift Format lint, JSON string-catalog parsing, generic iOS Simulator build, all 120 unit tests, and the focused end-to-end handwriting UI test passed. The tests cover handwriting-as-attempt state transitions, reference-answer gating, confirmed clear, all three retention policies, exact encrypted deletion with historical input-mode preservation, exact ink/preview size boundaries, a large encrypted round-trip, atomic encrypted ink/session recovery, plaintext sentinel absence, simulated drawing, autosave followed by undo/redo, force-close restoration, submission, preview, and the explicit no-OCR manual-comparison disclosure. All final automated tests completed with zero failures.

Real iPad build/install result: Passed. The approved app code was built for MPad, signed with the existing Xcode-managed Personal Team development assets, signature-verified, installed over the existing application without resetting its container, verified in device application inventory, and launched successfully. The developer completed the real Apple Pencil acceptance checklist and reported `PASS` before explicitly authorizing publication.

Developer test steps: On the real iPad, the developer tested natural Apple Pencil input; pen, vector eraser, lasso, undo, and redo after autosave; confirmed clear; lock and force-close recovery; submission, preview, reference answer, and manual no-OCR assessment; retention and deletion behavior; English/Arabic layout; and the prior keyboard-answer path, then reported `PASS`.

Known limitations: Phase 11 deliberately performs no OCR, handwriting recognition, candidate generation, semantic comparison, or automatic scoring. Recognition and explicit user review belong to Phase 12; semantic AI assessment belongs to Phase 13. PencilKit undo history remains an in-memory editing facility, while the durable native drawing—not the undo stack—is restored after process relaunch.

Data/privacy impact: Native PencilKit bytes and local PNG previews remain inside AES-GCM protected record payloads under complete file protection. Ink and preview payloads have explicit byte limits, preview rendering has a bounded maximum dimension, and oversized ink fails closed with actionable bilingual guidance without a partial write. New optional domain fields remain backward-compatible with older records. The checkpoint transaction validates session, item, event, and artifact ownership. Recognition fields remain empty. No OCR, semantic assessment, network request, telemetry, personal fixture, device identifier, credential, certificate, provisioning file, or signing material was added to Git.

Waiting for: Phase 11 was explicitly approved with `APPROVE AND PUBLISH PHASE 11` on 2026-07-21. After verified publication, stop before Phase 12 and wait for `START PHASE 12`.
