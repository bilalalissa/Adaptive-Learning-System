# Adaptive Learning System — Help

This help file describes the planned user workflow. It will be updated after every approved phase so that it always matches the currently installable build.

## Current Phase 01 build

The current development build is a navigation shell only. On launch it shows the app name, version/build number, and an offline-ready status. The tab bar opens Today, Session, Library, Progress, and Settings. Those areas intentionally contain placeholders until their approved implementation phases; no learning content or personal data is stored yet.

## Installing the development build

The development path uses a free Apple Account and an Xcode Personal Team.

- Generate or refresh `AdaptiveLearningSystem.xcodeproj` with `xcodegen generate --spec project.yml`.
- Open the generated project, select the `AdaptiveLearning` target, and choose the developer's Personal Team under Signing & Capabilities.
- Select the paired real iPad as the run destination; never commit the selected team, device identifier, or provisioning files.
- The developer builds and signs the app on a Mac.
- The build is installed on a real iPad.
- A free Personal Team development profile normally requires periodic renewal.
- The planned Renewal Bridge will warn before expiry and allow a one-click renewal request from the iPad, while the actual signing and installation remain on the trusted Mac.
- No Apple password, signing private key, or provisioning profile is stored in the iPad app.

## Secure access

The app will support:

- Face ID or Touch ID where available;
- device passcode fallback through Apple system authentication;
- automatic locking after a configurable period;
- immediate lock when requested;
- a privacy shield when the app enters the background;
- protected local storage and Keychain-backed encryption keys.

The first release does not require an email/password cloud account. A local learning profile and secure device-owner authentication are used instead.

## Main areas

### Today

Shows the current daily plan, weekly adherence, remaining reviews, expected time, and one clear next action.

### Session

Guides the learner through activation, recall, confidence rating, feedback, correction, transfer, and scheduling. The answer remains hidden until an attempt is made or the learner explicitly asks to reveal it.

### Library

Stores imported LearningPacks, topics, evidence links, progress state, due items, and revision history.

### Progress

Shows delayed retention, independent recall, confidence calibration, hint use, response latency, session continuity, transfer performance, and weak concepts.

### Settings

Controls interface language, answer and feedback languages, secure access, auto-lock, accessibility, study limits, privacy, AI policy, data export, and deletion.

## Languages

Arabic and English are supported as interface languages. The interface language is separate from the imported content language. Switching the interface must not translate, rewrite, or lose the learning content or current session state.

## Handwriting

The handwriting workflow is planned in two stages:

1. capture and preserve PencilKit ink with self-assessment;
2. optional on-device recognition, followed by mandatory user review before assessment.

Drawings and equations are preserved as ink artifacts and are not flattened into unreliable plain text automatically.

## Privacy

Core sessions work offline. Cloud AI is optional and must follow the user's selected policy. Personal learning content, handwritten answers, and databases must never be committed to the public repository.

## Troubleshooting during development

- **App will not open:** the Personal Team signature may have expired. Use the trusted Mac renewal helper or reinstall from Xcode.
- **Face ID is unavailable:** verify device settings and use the device passcode fallback.
- **Imported pack duplicates:** do not delete data manually; report the pack ID and revision. Import is required to be idempotent.
- **Session did not resume:** stop testing, preserve the database, and report the last visible phase/item. Resume failures are release blockers.
- **Handwriting recognition is wrong:** correct the proposed text before assessment, or choose self-assessment.

## Developer feedback format

After testing a phase, report:

```text
Phase NN
Device and iPadOS version:
Passed:
Failed:
Expected:
Observed:
Reproduction steps:
Screenshots/logs available:
Approval decision:
```
