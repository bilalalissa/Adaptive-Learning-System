# Final Product Specification and Plan — Adaptive Learning System

**Status:** implementation baseline<br>
**Repository:** `bilalalissa/Adaptive-Learning-System`<br>
**Primary platform:** native iPadOS<br>
**Development mode:** free Apple Account + Personal Team + real-iPad testing<br>
**Planned license:** MIT

## 1. Product definition

Adaptive Learning System is an independent, secure, local-first application that turns structured knowledge into short cycles of attempt, recall, confidence, correction, transfer, and spaced review. It does not rebuild Learning Boost's source-understanding engine. At the approved integration stage it imports evidence-backed `LearningPack` files and can optionally return `PracticeEvent` results.

```text
Learning Boost
source extraction, organization, and evidence
        │
        ▼
LearningPack
        │
        ▼
Adaptive Learning System on iPad
attempt → confidence → correction → transfer → scheduling
        │
        ▼
PracticeEvent
```

## 2. Non-negotiable decisions

1. The iPad product is a native, independently runnable iPadOS app after installation. It does not require a Mac or Simulator at runtime.
2. Swift and Xcode are build tools only.
3. Development uses a free Personal Team with periodic re-signing.
4. Core learning works offline.
5. UI locale is independent from content, answer, and feedback language.
6. Arabic and English are first-class from the first usable build.
7. An attempt must precede answer reveal or AI assistance.
8. Codex cannot advance between phases without installation, developer testing, feedback correction, and explicit approval.
9. Personal data, credentials, and signing files never enter Git.
10. The original Learning Boost application is not modified before the protected backup/import phase.

## 3. Product goals

- Improve independent recall and delayed retention.
- Reduce working-memory load.
- Improve metacognitive calibration by comparing confidence with accuracy.
- Turn summaries into practice and transfer rather than passive reading.
- Keep the user's location in the day, week, session, step, and item visible.
- Support keyboard and handwriting responses, followed later by semantic assessment and voice.
- Report interpretable learning indicators rather than vague intelligence or focus scores.

## 4. Claims the product does not make

It does not diagnose a medical condition, measure brain activity, or promise increased general intelligence or raw working-memory capacity. It reports educational behavior and performance only.

## 5. Platforms and architecture

### Platforms

- **iPadOS:** primary product, study sessions, and Apple Pencil input.
- **macOS:** one Mac Adaptive Learner companion application for content management and, in
  development builds only, Personal Team renewal.
- **Later iPhone companion:** short reviews and notifications.

### Technical foundation

- SwiftUI.
- An Xcode project that can be signed and installed on a real device.
- SQLite-backed persistence behind testable repository interfaces and explicit migrations.
- PencilKit for ink.
- LocalAuthentication for secure access.
- Keychain for secrets and encryption keys.
- CryptoKit and Apple Data Protection for sensitive files.
- Apple localization catalogs and full RTL support.
- JSON Schema for LearningPack and PracticeEvent contracts.
- Replaceable AI provider layer isolated from the session state machine.

## 6. Secure access and data protection

### Authentication

The first release does not require a cloud email/password account. It uses **local secure access**:

- Face ID or Touch ID;
- system device-passcode fallback;
- immediate manual lock;
- automatic lock at launch, after backgrounding, and after a configurable timeout;
- unlocked state held in memory only.

### UI privacy

- Blur/privacy shield in the app switcher.
- No sensitive content before authentication.
- Optional redacted notification details.

### Storage protection

- Appropriate Data Protection class for databases, files, and ink.
- Keychain access control for protection keys.
- No Apple or AI secrets in plaintext files.
- Generic behavior logs do not contain full answers or ink.
- User-controlled export and deletion.

### Future accounts

Any future sync or multi-user account system is a separate project requiring a threat model, privacy design, and new approval. It is not silently included in v1.

## 7. Brand and icons

### App icon

- Original source asset under `Design/AppIcon/`.
- Simple symbol without text; proposed concept: an adaptive path connecting memory nodes to a focus point.
- Legible at small and large sizes.
- Light, dark, and tinted appearances where supported.
- Valid iPadOS/macOS Asset Catalog.
- Tested on the real iPad Home Screen, Spotlight, and Settings.

### Interface icons

- Prefer SF Symbols where appropriate.
- Stable semantic icons for Today, Session, Library, Progress, Settings, Lock, Handwriting, Import, and Export.
- Accessibility label for every icon-only control.
- State never depends on icon or color alone.
- Every external asset must have a recorded license in `NOTICE.md`.

## 8. Main application areas

### 8.1 Onboarding

Collects UI locale, first/content/answer/feedback languages, preferred session length, planned rest days, coaching tone, accessibility, AI policy, and secure access settings.

### 8.2 Today

Shows weekly path, today's status, current session and location, due work, expected time, and one dominant continuation action. No more than three primary actions are visible.

### 8.3 Session

One task per screen with a persistent location bar:

```text
Today 63% • Session 2/3 • Step 3/6 • Item 4/8
Prepare — Attempt — Confidence — Correct — Transfer — Close
```

Supports previous, next, skip, pause, resume, autosave, and protection from accidental answer reveal.

### 8.4 Library

Shows packs and topics as new, learning, fragile, stable, transfer-needed, paused, or temporarily complete. Preserves pack revisions and evidence while preventing duplicate import.

### 8.5 Progress

Reports delayed recall at one, seven, and thirty days; independent recall; confidence calibration; hints; item-relative latency; transfer performance; session continuity; weak concepts; and high-confidence errors.

### 8.6 Settings

Languages, secure lock, accessibility, study limits, rest days, privacy, AI, export/deletion, and trusted Mac renewal pairing.

## 9. Weekly encouragement

Daily states: complete, partial, planned rest, deferred, recovery, upcoming. A missed day does not erase progress. Opening the app is not completion; a meaningful recall-and-correction action is required.

## 10. Language model

Separate fields:

```text
uiLocale
contentLanguage
answerLanguage
feedbackLanguage
```

Switching the UI locale changes labels, direction, dates, and formatting only. It must not translate or mutate imported content, user answers, identifiers, or session position. Mixed RTL/LTR content is supported, while code and equations remain LTR.

## 11. Session engine

```text
idle → preparing → activation → learning → recall → confidence
→ feedback → correction → transfer → scheduling → completed
```

Additional `paused` and `abandoned` states. Every transition persists. The session performs preparation, prior-knowledge activation, microlearning, source hiding, recall, confidence, feedback, correction, transfer, scheduling, and closeout.

## 12. Exercise types

Facts/definitions, concepts, procedures, causal relationships, comparisons, misconceptions, applied skills, and synthesis. Content is not reduced to one generic flashcard type.

## 13. Handwriting

### Capture

PencilKit canvas, eraser, lasso, undo, persisted strokes, preview, and attempt linkage. Self-assessment works before OCR exists.

### Recognition

A replaceable `HandwritingRecognizer` abstraction. Prefer on-device recognition, test Arabic/English/mixed text, show the candidate text, and block assessment until the user approves it. Drawings and equations remain ink artifacts rather than being flattened into unreliable text.

## 14. Artificial intelligence

AI may classify knowledge, assess meaning against a rubric, identify matched/missing points, misconceptions, unsupported claims, evidence, and confidence. It must not reveal the answer before an attempt, send content to cloud services without policy consent, or prevent user override.

## 15. Spaced review

v1 begins with explainable intervals such as 1, 3, 7, 14, and 30 days, modified by accuracy, confidence, hints, latency, lapses, and importance. Adaptive scheduling comes after reliable history exists and remains explainable and overridable.

## 16. Data contracts

### LearningPack v1

Includes schema version, stable pack/revision identifiers, languages, learning goal, sources, units, items, relationships, misconceptions, evidence, and checksum.

### PracticeEvent v1

Includes attempt/session/item identifiers, input mode, timing, score, pre-feedback confidence, hints, response latency, ink, approved recognition text, assessment, override, and next review.

### SessionRecord

Persists plan, step, item, completion, pause, resume, and close state.

### InkArtifact

Persists drawing, preview, recognition candidates, selected text, confidence, languages, and retention policy.

## 17. Personal Team Renewal

Development-only:

- display signature expiry and schedule warnings;
- one-tap renewal request from iPad;
- signed request to the paired Mac Adaptive Learner application;
- fixed repository/scheme/bundle/team/device build using Xcode automatic signing;
- verified install and relaunch attempt;
- no signing or Apple credentials on iPad;
- optional standing authorization before expiry;
- excluded or disabled in production builds.

Phase 14's standalone `RenewalBridgeMac` target is a transitional implementation. After the
protected Learning Boost import, Phase 17 moves the same bounded renewal engine, pairing UI, menu
status, and cable fallback into the single Mac Adaptive Learner application. The migration must
preserve or explicitly migrate existing Keychain configuration, trusted pairing, replay state, and
audit history. The old target and login item may be retired only after the integrated Mac
application passes wireless and cable renewal tests and no longer depends on a temporary path.

## 18. Learning Boost integration

Before any modification:

1. inspect the original folder without changing it;
2. make a full timestamped local backup;
3. verify Git HEAD/status and file equality;
4. create a separate working clone and disable pushes to the old repository;
5. import tracked history into `Integrations/LearningBoost/` in the new repository, preferably using Git subtree;
6. make and publish all integration changes only in the new repository;
7. preserve license and notices.

During the import phase, identify the imported Mac application target, bundle/signing boundary, and
the safest host point for the renewal feature without modifying the original repository. Then
implement LearningPack/PracticeEvent contracts and local integration. Follow
`LEARNING_BOOST_INTEGRATION_SAFETY.md`.

## 19. Privacy, accessibility, and quality

Offline core, no hidden telemetry, VoiceOver, Dynamic Type, reduced motion, contrast, keyboard navigation, crash-safe session recovery, database migrations/rollback tests, idempotent import, verified export/install success, and full export/deletion controls.

## 20. Release scope

### 0.1

App shell, Arabic/English, secure access, persistence, LearningPack, library, typed session loop, confidence/correction, Today/Week, basic scheduling, and basic progress.

### 0.2

Semantic assessment, evidence, hints, misconceptions, and transfer questions.

### 0.3

PencilKit, ink persistence, recognition/review, and initial drawing/equation handling.

### 1.0

Adaptive scheduling, complete progress indicators, Learning Boost integration, one Mac Adaptive
Learner application with an integrated development-renewal feature, accessibility, privacy,
hardening, and complete export.

## 21. Execution phases

The binding implementation sequence is in `CODEX_MASTER_INSTRUCTION_EN.md`: 00 governance; 01 first real-device app; 02 localization; 03 secure access; 04 brand/icons; 05 domain/persistence; 06 import/library; 07 core session; 08 Today/Week; 09 scheduler; 10 analytics; 11 ink capture; 12 recognition; 13 AI; 14 renewal; 15 hardening/accessibility; 16 Learning Boost backup/import; 17 two-way integration; 18 release candidate.

## 22. Final acceptance

UI language can switch mid-session without content mutation; secure lock and background privacy work; data survives reinstall/renewal/migration; answer reveal follows attempt; exact session resume works; imports are idempotent; OCR requires user approval; metrics derive from attempts; core works offline; data can be exported/deleted; original Learning Boost is not modified or pushed after integration starts; and every phase passes real-iPad developer testing and formal approval before publication.
