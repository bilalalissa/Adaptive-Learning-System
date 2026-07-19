# Planned Repository Structure

```text
Adaptive-Learning-System/
├── AGENTS.md
├── Apps/
│   ├── AdaptiveLearning/
│   │   ├── App/
│   │   ├── CoreDomain/
│   │   ├── Persistence/
│   │   ├── Localization/
│   │   ├── Security/
│   │   ├── SessionEngine/
│   │   ├── Scheduler/
│   │   ├── Handwriting/
│   │   ├── AI/
│   │   ├── ImportExport/
│   │   ├── Features/
│   │   │   ├── Onboarding/
│   │   │   ├── Today/
│   │   │   ├── Session/
│   │   │   ├── Library/
│   │   │   ├── Progress/
│   │   │   └── Settings/
│   │   └── Resources/
│   └── RenewalBridgeMac/
├── Contracts/
│   ├── LearningPack/
│   └── PracticeEvent/
├── Design/
│   └── AppIcon/
├── Integrations/
│   └── LearningBoost/
├── Tests/
│   ├── Unit/
│   ├── Integration/
│   ├── UI/
│   ├── Localization/
│   ├── Security/
│   └── Fixtures/
├── docs/
│   ├── development-log/
│   └── decisions/
├── README.md
├── README.ar.md
├── HELP.md
├── HELP.ar.md
├── SECURITY.md
├── PRIVACY.md
├── NOTICE.md
├── CHANGELOG.md
└── LICENSE
```

The actual Xcode grouping may differ, but domain, persistence, security, UI features, AI, and integration must remain separated enough to test and replace independently.
