# Adaptive Learning System

[العربية](README.ar.md) · [Product Plan — English](docs/PRODUCT_PLAN_EN.md) · [خطة المنتج — العربية](docs/PRODUCT_PLAN_AR.md) · [Help](HELP.md) · [المساعدة](HELP.ar.md)

Adaptive Learning System is a local-first, native iPadOS learning coach designed to improve active recall, delayed retention, confidence calibration, and practical application of knowledge. It imports structured `LearningPack` files produced manually or by Learning Boost, then turns them into short, guided learning sessions.

## Current implementation status

Phases 00 through 16 are approved and published. Phase 13 adds optional local-first semantic assessment after a committed recall attempt and confidence: bounded English/Arabic rubric matching, structured feedback, three graded hints, and transparent learner override. The shipped build has no cloud provider or assessment network request, and permanent manual self-assessment remains available.

Approved Phase 14 adds a development-only trusted-Mac renewal bridge for
Personal Team installs, while keeping credentials and device configuration on the Mac and compiling
the iPad bridge out of Release builds.

The approved Phase 14 Mac helper is a transitional target. After the protected Learning Boost
import, its renewal engine and UI will move into the single Mac Adaptive Learner application. The
standalone helper will be retired only after pairing/configuration migration and renewal testing
pass; it is not the permanent user-facing Mac product.

Approved Phase 15 adds accessibility hardening, explicit offline enforcement, security/privacy
status, bounded portable export and atomic complete restore, granular/full deletion, stale-write
and recovery protection, migration rehearsal, and large-data verification.

Approved Phase 16 adds the protected, full-history Learning Boost subtree import after a verified
self-contained recovery backup and source/privacy audit. It preserves the original repository,
license, attribution, and history, and records the imported native Mac host boundary required for
Phase 17 without yet implementing two-way exchange or renewal migration.

## Core principles

- Attempt before assistance.
- One clear task at a time.
- Active recall before answer reveal.
- Spaced review based on real attempts.
- UI language is independent from content language.
- Arabic and English are first-class from the beginning.
- Secure local access using Face ID, Touch ID, or the device passcode.
- Local storage and offline core functionality.
- User-controlled AI with explicit privacy boundaries.
- Real-device testing on iPad after every approved development stage.

## Target platforms

- **Primary:** native iPadOS app, independently installable and usable after signing and installation.
- **Companion:** one native Mac Adaptive Learner application for content management and, in
  development builds only, Personal Team renewal.
- **Later:** an iPhone companion for short reviews and notifications.

Swift and Xcode are development tools only. The installed iPad app does not require Swift, Xcode, or Simulator to run.

## Repository workflow

Development is phase-gated. Codex must not move to the next phase until:

1. the current phase is implemented;
2. automated checks pass;
3. the current build is installed on a real iPad when an installable build exists;
4. the developer tests it and reports feedback;
5. issues are corrected and retested;
6. the developer explicitly writes `APPROVE AND PUBLISH PHASE NN` or `اعتماد ونشر المرحلة NN`;
7. only then may Codex publish the approved phase to this repository.

See [AGENTS.md](AGENTS.md), [Phase Gates](docs/PHASE_GATES.md), and the [Codex master instruction](docs/CODEX_MASTER_INSTRUCTION_EN.md).

## Planned repository layout

```text
Adaptive-Learning-System/
├── AGENTS.md
├── Apps/
│   ├── AdaptiveLearning/              # iPadOS/macOS SwiftUI application
│   └── RenewalBridgeMac/              # transitional Phase 14 renewal source; migrated in Phase 17
├── Contracts/
│   ├── LearningPack/
│   └── PracticeEvent/
├── Design/
│   └── AppIcon/
├── Integrations/
│   └── LearningBoost/                 # imported only at the approved integration phase
├── docs/
├── Tests/
├── HELP.md
├── HELP.ar.md
├── PRIVACY.md
├── SECURITY.md
└── LICENSE
```

## Security and privacy

Do not commit personal learning data, handwritten responses, databases, Apple credentials, signing certificates, provisioning profiles, API keys, device identifiers, or private vault content. Review [SECURITY.md](SECURITY.md), [PRIVACY.md](PRIVACY.md), and `.gitignore` before development begins.

## License

This repository is prepared under the [MIT License](LICENSE). Imported Learning Boost code must retain its original license and notices.
