# Adaptive Learning System

[العربية](README.ar.md) · [Product Plan — English](docs/PRODUCT_PLAN_EN.md) · [خطة المنتج — العربية](docs/PRODUCT_PLAN_AR.md) · [Help](HELP.md) · [المساعدة](HELP.ar.md)

Adaptive Learning System is a local-first, native iPadOS learning coach designed to improve active recall, delayed retention, confidence calibration, and practical application of knowledge. It imports structured `LearningPack` files produced manually or by Learning Boost, then turns them into short, guided learning sessions.

## Current implementation status

Phases 00 through 05 are approved and published. Phase 05 adds the versioned domain model and an offline SQLite repository whose record payloads are authenticated and encrypted with a device-only Keychain key. Transactional writes, resumable session checkpoints, migration rollback, protected synthetic snapshots, and interruption/recovery tests are included. The in-app verification controls use synthetic data only; import and the full learning workflow remain later phases.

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
- **Companion:** native macOS app or tools where required for content management and Personal Team renewal during development.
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
│   └── RenewalBridgeMac/              # development-only Personal Team renewal helper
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
