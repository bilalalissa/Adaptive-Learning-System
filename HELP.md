# Adaptive Learning System — Help

This help file describes the planned user workflow. It will be updated after every approved phase so that it always matches the currently installable build.

## Approved Phase 05

Phases 00 through 05 are approved and published. Phase 05 adds the local domain and persistence foundation: encrypted SQLite records, transactional writes, schema migrations, session checkpoints, recovery, and protected synthetic snapshots. Its Settings verification controls use only fixed synthetic data. The phase passed automated coverage and real-iPad build, installation, force-close/relaunch recovery, snapshot, and deletion acceptance. Feature areas remain placeholders; import and the complete learning workflow arrive later.

## Local persistence verification

Open **Settings → Local persistence** after unlocking the app:

1. Confirm that the protected encrypted store reports schema version 2.
2. Choose **Save synthetic checkpoint** and note the short resume token and save number.
3. Force-close the app from the iPad app switcher, reopen it, and authenticate.
4. Return to **Settings → Local persistence** and confirm that the same token and save number remain.
5. Choose **Export encrypted test snapshot** and confirm the protected snapshot filename appears.
6. Choose **Delete synthetic checkpoint** and confirm that the checkpoint disappears.

These controls never create personal content. A persistence-unavailable warning, a changed token after force-close without another save, lost settings, or a failure to delete is a Phase 05 release blocker.

## Brand and icons

- The app icon is text-free and represents five learning tiles arranged around open space, with a saffron recall tile providing focus.
- iPadOS chooses the committed Light, Dark, or Tinted icon input based on the Home Screen appearance.
- Apple applies the icon mask; the source artwork intentionally has square corners.
- In-app semantic symbols appear with text labels. Any future icon-only control must use the localized label provided by the semantic-icon registry.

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

The approved secure-access layer supports:

- Face ID or Touch ID where available;
- device passcode fallback through Apple system authentication;
- automatic locking after 30 seconds, 1 minute, 5 minutes, or 15 minutes of inactivity;
- immediate manual lock from Settings;
- immediate lock after the app enters the background;
- a privacy shield while the app is inactive or visible in the app switcher;
- an `NSFileProtectionComplete` local data directory and a random, non-synchronizing, device-only Keychain protection key.

The first release does not require an email/password cloud account. A local learning profile and secure device-owner authentication are used instead.

To use secure access:

1. Open the app and complete the Apple authentication prompt.
2. If the prompt is cancelled or fails, use **Unlock** on the lock screen to try again.
3. Open **Settings → Secure access** to select the inactivity interval.
4. Choose **Lock now** to hide the app immediately.

Authentication results and the unlocked state are not persisted. Closing and reopening the app always begins locked.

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

Arabic and English are supported as interface languages. Open Settings to select the interface language and separate content, answer, and feedback languages. Switching the interface takes effect immediately and persists after relaunch. English content remains left-to-right and Arabic content remains right-to-left; the switch does not translate, rewrite, or lose learning content.

## Handwriting

The handwriting workflow is planned in two stages:

1. capture and preserve PencilKit ink with self-assessment;
2. optional on-device recognition, followed by mandatory user review before assessment.

Drawings and equations are preserved as ink artifacts and are not flattened into unreliable plain text automatically.

## Privacy

Core sessions work offline. Cloud AI is optional and must follow the user's selected policy. Personal learning content, handwritten answers, and databases must never be committed to the public repository.

## Troubleshooting during development

- **App will not open:** the Personal Team signature may have expired. Use the trusted Mac renewal helper or reinstall from Xcode.
- **Secure access is unavailable:** verify that the iPad has a device passcode. Enroll Face ID or Touch ID if desired; the Apple prompt provides the system passcode fallback.
- **Authentication was cancelled:** select **Unlock** and retry. The app does not expose its feature screens after cancellation or failure.
- **The app locked while in use:** unlock it, then choose a longer bounded inactivity interval under **Settings → Secure access** if appropriate.
- **Imported pack duplicates:** do not delete data manually; report the pack ID and revision. Import is required to be idempotent.
- **Session did not resume:** stop testing, preserve the database, and report the last visible phase/item. Resume failures are release blockers.
- **Local persistence is unavailable:** do not reinstall or clear the app container; record the last action and report the warning so the protected store can be inspected.
- **Synthetic checkpoint changed after force-close:** report both displayed tokens and save numbers. Do not press Save again before reporting.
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
