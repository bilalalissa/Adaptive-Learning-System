# AGENTS.md — Mandatory Codex Operating Rules

Read these files before making any change:

1. `docs/CODEX_MASTER_INSTRUCTION_EN.md`
2. `docs/PRODUCT_PLAN_EN.md`
3. `docs/PHASE_GATES.md`
4. `docs/LEARNING_BOOST_INTEGRATION_SAFETY.md`
5. `SECURITY.md` and `PRIVACY.md`

## Non-negotiable rules

- Work on exactly one approved phase at a time.
- Do not silently broaden scope.
- Do not begin the next phase without the exact developer approval phrase:
  - `APPROVE AND PUBLISH PHASE NN`, or
  - `اعتماد ونشر المرحلة NN`.
- Do not push remote changes before that approval.
- Local work-in-progress commits are allowed, but before publication they must be cleaned, tested, and presented as an intentional approved phase.
- Every installable phase must be built and installed on a **real iPad** using the configured free Apple Personal Team. Simulator results do not satisfy the acceptance gate.
- After installation, stop and give the developer a short, numbered manual test script. Wait for feedback.
- Fix all reported issues within the current phase, reinstall, and request retest. Repeat until explicit approval.
- Never claim a build, install, test, backup, or push succeeded unless the command result was verified.
- Never store Apple credentials, private signing keys, provisioning profiles, device identifiers, API keys, personal databases, ink responses, or private LearningPack content in Git.
- Core learning must remain local-first and usable offline.
- Secure access must use system device-owner authentication. Do not invent weak custom cryptography.
- UI locale and content language are separate states. Changing the UI language must never translate or mutate imported content.
- The original Learning Boost folder and repository are read-only references until the explicitly approved integration phase.
- Before any Learning Boost modification, create and verify the required local backup and working copy. All integration changes are then published only to `bilalalissa/Adaptive-Learning-System`, under the approved integration path/branch.
- The development renewal bridge is development-only and must be compiled out or disabled in production distributions.

## Required phase report

At every gate, report exactly:

```text
Phase:
Branch:
Scope completed:
Files changed:
Automated checks:
Real iPad build/install result:
Developer test steps:
Known limitations:
Data/privacy impact:
Waiting for:
```

Then stop. Do not start unrelated work while waiting.
