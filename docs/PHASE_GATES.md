# Phase Gates

## Purpose

Each phase must produce an independently testable increment. The developer controls progress. Codex cannot treat a successful build, a positive comment, or silence as approval.

## Standard workflow

1. **Preflight**
   - read the product plan and this gate;
   - verify the active repository and branch;
   - confirm the working tree state;
   - verify that no secrets or personal data are staged;
   - list the exact phase scope and acceptance checks.

2. **Implementation**
   - create or use `phase/NN-short-name`;
   - implement only the current phase;
   - update tests and relevant help/documentation;
   - maintain migration and rollback safety.

3. **Automated verification**
   - build all affected targets;
   - run unit, integration, localization, and schema checks applicable to the phase;
   - inspect warnings and failures;
   - never suppress a failing test to pass the gate.

4. **Real-device installation**
   - for every installable phase, build and install on the registered real iPad using the free Personal Team;
   - verify the installed bundle identifier, version, and launch;
   - Simulator-only verification is insufficient.

5. **Developer test handoff**
   - provide a numbered manual test script no longer than necessary;
   - state expected results and known limitations;
   - stop and wait.

6. **Feedback loop**
   - classify each developer observation as defect, requirement clarification, or later-scope request;
   - fix current-phase defects;
   - reinstall and request retest;
   - do not add later-phase work silently.

7. **Formal approval**

Only these phrases authorize publication:

```text
APPROVE AND PUBLISH PHASE NN
اعتماد ونشر المرحلة NN
```

8. **Publication**
   - run final checks again;
   - update `CHANGELOG.md` and phase report;
   - create an intentional commit, preferably squashed by phase;
   - push only to `https://github.com/bilalalissa/Adaptive-Learning-System.git`;
   - create tag `phase-NN-approved` when appropriate;
   - report commit, branch, tag, and remote verification;
   - then announce the next phase but do not start it without the next instruction.

## Documentation-only exception

Phase 00 may not have an installable app. It still requires explicit approval before Phase 01. After Phase 01, every phase that affects the app must include a real-iPad installation and developer test.

## Rejection and rollback

- `REJECT PHASE NN: ...` keeps work in the same phase.
- A failed install or data migration blocks approval.
- If a phase corrupts or loses test data, restore from the phase backup and document the root cause before retrying.
- Never delete user data, reset the device, revoke certificates, or rewrite Git history without explicit developer permission.
