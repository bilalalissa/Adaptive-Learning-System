# Adaptive Learning System — Help

This help file describes the planned user workflow. It will be updated after every approved phase so that it always matches the currently installable build.

## Approved Phase 14 — development renewal

This surface exists only in development builds. First open the `RenewalBridgeMac` scheme on the
trusted Mac. Choose this repository, enter the Personal Team and registered iPad identifiers, and
save the fixed allowlist in Keychain. The helper never asks for an Apple password and never sends
those identifiers to the iPad. Optionally enable **Open helper at login**.

On MPad, open **Settings → Development renewal**. Compare the iPad fingerprint with the pending
fingerprint shown on the Mac, enter the Mac's six-digit code, and approve the match on the Mac.
Then compare the Mac fingerprint shown on both devices and confirm the trusted Mac on the iPad.
After pairing, the iPad shows its real installed build and signing expiry. **Renew now** asks the Mac
to build, verify, install over the current app, verify the installed build, and relaunch it. The Mac
must be awake, unlocked, on the same local network, and able to reach the paired iPad. The cable
button on the Mac runs the same fixed pipeline when wireless renewal is unavailable.

Safe early renewal does not accept Xcode merely reusing the current profile. The helper privately
stages only this app's matching Xcode-managed cached profile, restores it if refresh fails, and
installs only after both the profile fingerprint changes and the expiry moves later. Manual and
unrelated provisioning profiles are left untouched.

Expiry warnings at 72, 24, and 6 hours are optional local notifications. Standing authorization is
also optional and attempts at most once per 24 hours while a warning remains active. After any
renewal, confirm the app relaunches, the signing expiry or profile changes, the safe audit appears,
and imported packs, settings, session history, and an in-progress draft remain intact. Remove the
pairing at any time from iPad Settings. Do not rely on warnings until one safe early renewal has
passed on the real device.

## Approved Phase 12 handwriting recognition

Choose **Handwriting** in recall to use PencilKit pen, vector eraser, lasso, undo, redo, and confirmed clear. Native ink and a bounded preview remain inside the authenticated encrypted checkpoint and recover after lock, force-close, or relaunch without revealing the reference answer.

Classify the ink as **Text**, **Equation**, **Drawing**, or **Not sure**. For text, choose **Recognize text on device**. The app runs Apple Vision locally, displays up to five English/Arabic candidates with recognition confidence, and lets you select and edit the intended text. Recognition confidence describes OCR certainty only; it is not a correctness score. Select **Approve text and continue** before the session can advance. Equations, drawings, unreliable recognition, and unsupported cases use **Continue with self-assessment** and never invent an answer.

Choose whether to retain handwriting until manual deletion, with the attempt, or only until assessment. Editing strokes invalidates an earlier candidate. Recognition review and ink save atomically with the session; the reference answer remains hidden until the approved text or explicit fallback and the learner's confidence are committed. Semantic answer comparison remains Phase 13.

## Approved Phase 10

Open **Progress** after scheduling or completing recall. The single **Delayed recall** card has two clearly labeled parts: **Next scheduled reviews** counts each item's latest saved review date as due now, within the next cumulative 1/7/30 calendar days, or later; **Completed recall results** reports later attempts using cumulative 1-, 7-, and 30-calendar-day gaps between consecutive attempts on the same item. Merely scheduling a future review cannot create a completed recall result.

The overview reports completed assessed attempts, practiced concepts, and session continuity. The behavior card reports successful no-hint recall, confidence calibration, hint use, the latest response time relative to each item's own earlier median, and recall scores for attempts that included a transfer example. Scores and accuracy currently use the learner's saved **Incorrect**, **Partial**, or **Correct** self-assessment; the app does not yet semantically judge answer text.

Open a concept to inspect its attempt dates, self-assessed scores, confidence, hints, item-relative response time, and transfer participation. Separate lists identify concepts whose recent self-assessed recall is below 75 percent or whose review history contains repeated lapses, plus high-confidence errors. Open **Session history** to revisit completed, ended-early, active, and paused sessions with their dates, depth, last step, and completed/planned item counts.

These are transparent educational indicators, not a diagnosis. Intelligent semantic comparison remains Phase 13. Progress is calculated only when its destination is selected or explicitly refreshed; moving through Session does not load the hidden dashboard. Opening or refreshing Progress is read-only. A draft, skip, app launch, or merely started session cannot improve performance indicators.

## Approved Phase 09

The approved Phase 09 replaces the fixed scheduling handoff with an explainable local scheduler. Its base ladder is 1, 3, 7, 14, and 30 calendar days. Accuracy and prior interval establish the starting rung; confidence, hints, answer latency, repeated lapses, and item importance may move it. The Scheduling step shows the selected date and every factor used. A skipped item returns the next calendar day without adding a lapse.

Today now builds a deterministic queue from encrypted local history. **Fragile** work comes first, followed by **Due**, **Transfer**, and **New** items. Choose Low, Steady, or High energy to use 50%, 75%, or 100% of the configured study minutes. Open **Settings → Daily planning** to set study minutes and the new-item/review caps. These limits bound the planner; missed days never expand today's capacity or create debt.

Micro, Normal, and Deep now take 1, up to 3, or all available items from the selected pack's prioritized daily queue. Planned rest and defer pause the queue without changing review history. Energy, limits, and day choices are stored inside the authenticated encrypted settings record and survive relaunch. The planner remains offline and creates no attempt merely by being viewed.

Starting or abandoning a session before completing an item does not consume that item or mark the plan complete. Capacity is consumed only after the app persistently records a genuine study/review completion and its scheduling decision, including an explicit skip.

## Approved Phase 08

The approved Phase 08 adds a real **Today** surface. Its seven-day path uses six explicit states: complete, partial, planned rest, deferred, recovery, and upcoming. Only a completed guided session marks meaningful completion; opening the app does not. A missed day becomes a calm recovery state and never erases progress or creates a debt.

When a session is active or paused, Today shows the exact day, session, step, and item location and replaces all session-start choices with one dominant **Continue exactly where you stopped** action. Selecting it resumes a paused session and opens the existing encrypted checkpoint in one tap without changing the item, step, draft, content language, or answer-reveal boundary.

When no session is resumable, Today offers exactly three primary choices:

- **Micro:** one item, approximately 3 minutes.
- **Normal:** up to three items, approximately 10 minutes.
- **Deep:** every item in the selected LearningPack revision, approximately 20 minutes.

In approved Phase 09 these remain transparent size choices, but they take the highest-priority items from the daily plan rather than the original pack order. If more than one planned pack exists, select it from the secondary menu before choosing a depth. Multiple sessions may be completed sequentially on the same day, while the secure one-active-session checkpoint invariant remains unchanged.

Use **Day options** to mark today as planned rest or deferred without penalty, and use the same menu to return to learning. The choice is stored in the encrypted settings record and survives relaunch. Completing a real session shows calm encouragement; rest, deferral, recovery, app launch, or navigation alone never fabricates completion.

If Settings reports that an existing encrypted store cannot be opened, **Retry protected storage** is safe and does not alter it. Only the separately confirmed **Archive unreadable store and start fresh** action moves the complete protected-data directory into a protected recovery archive and creates an empty active store. It does not delete the archive, but its records remain unavailable unless the matching former key can later be recovered. Re-import a LearningPack only after Settings reports **Encrypted SQLite ready**.

## Approved Phase 07

Phases 00 through 07 are approved and published. Phase 07 adds the complete offline guided session. It checkpoints every accepted transition and each in-progress text draft into the encrypted local store, then resumes at the exact item, step, and draft after auto-lock or force-close. Software-keyboard edits count as user activity. The reference answer is unavailable until both a typed attempt and a confidence rating are saved. Approved Phase 09 replaces Phase 07's fixed handoff with the explainable adaptive ladder described above.

## Core session workflow

Import a fixed synthetic LearningPack in **Library**, then open **Session** and select it:

1. Review the goal, record optional prior knowledge, and read the short learning summary.
2. Answer the prompt from memory. The reference answer must remain hidden.
3. Submit confidence from 0 to 100. Only then compare the response with the reference answer.
4. Mark the response incorrect, partial, or correct; write a correction and a transfer example.
5. Review the scheduled date and its explicit factors, continue to the next item, or use **Skip** before revealing an answer.
6. Use **Pause** and **Resume** at any step. Type an answer without submitting it, then allow auto-lock or force-close and reopen; the exact item, step, and partial text must return without an early answer reveal.
7. Confirm there is no duplicate bottom destination bar and the in-content **Previous**/**Skip** strip does not cover the session task, then finish closeout. Completed and abandoned sessions are terminal and no longer offered as resumable autosaves.

**Previous** may revisit valid nearby steps but never crosses from revealed feedback back into recall or confidence. A missing attempt after restart, a changed item/step, an answer visible before saved confidence, or a resumed completed/abandoned session blocks Phase 07 acceptance.

Phase 07 feedback is a **manual comparison**: it displays the learner's response and the imported reference answer, then records the learner's own assessment. It does not automatically judge correctness or overrule an inaccurate self-rating. Structured semantic feedback—matched and missing points, misconceptions, unsupported claims, score, evidence, and confidence—is Phase 13 work.

The implementation allows one active or paused session at a time. Completed sessions and their attempts remain encrypted in the database. Approved Phase 10 provides browsable session history and analytics drill-down; it does not make a completed session resumable.

## Approved Phase 06

Phases 00 through 06 are approved and published. Phase 06 adds the strict `LearningPack` v1 contract, offline Files/Share and manual-paste import, pre-write preview and validation, idempotent encrypted storage, immutable revision history, and the bilingual Library. It passed automated coverage and real-iPad English, Arabic, mixed-direction, duplicate, revision, corrupted-pack, Files-import, and force-close persistence acceptance. The complete guided learning workflow arrives later.

## LearningPack import

The approved Phase 06 Library implements `LearningPack` v1 import. The accepted synthetic verification path uses no personal data:

1. Open **Library**, choose **Import**, then **Paste JSON**.
2. Select each fixed sample—English, Arabic, mixed, and corrupted—and choose **Preview LearningPack**.
3. For a valid sample, inspect its title, goal, counts, checksum prefix, and units, then choose **Import**.
4. Import the same English sample again. The app must report an existing duplicate and must show only one English pack.
5. Import mixed revision 1 followed by mixed revision 2. Open the mixed pack and confirm both revisions remain visible.
6. Preview the corrupted sample. It must be rejected before import with a checksum repair message.
7. Force-close and reopen the app, authenticate, and confirm all imported packs and both mixed revisions remain.

To test a file, choose **Import → Files** and select a JSON document matching [LearningPack v1](Contracts/LearningPack/README.md). Opening or sharing a registered JSON document to the app follows the same validation and preview path. Do not use a personal pack for development acceptance.

An invalid field path, unsupported schema, file larger than 5 MB, broken evidence reference, checksum mismatch, or reused revision with changed content is rejected without a partial database write. The message identifies a repair action. Evidence URLs are never fetched during import; choosing **Open source** is an explicit external action.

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
- an optional six-digit app passcode that can be set, changed, or removed independently;
- automatic locking after 30 seconds, 1 minute, 5 minutes, or 15 minutes of inactivity;
- immediate manual lock from Settings;
- immediate lock after the app enters the background;
- a privacy shield while the app is inactive or visible in the app switcher;
- an `NSFileProtectionComplete` local data directory and a random, non-synchronizing, device-only Keychain protection key.

The first release does not require an email/password cloud account. A local learning profile and secure device-owner authentication are used instead.

To use secure access:

1. Open the app and complete the Apple authentication prompt.
2. If the prompt is cancelled or fails, use **Unlock** on the lock screen to try again.
3. Optionally open **Settings → Secure access → Set app passcode**, enter six digits, and confirm
   them. The lock screen then offers both the app passcode and Face ID/Touch ID/device passcode.
4. Use **Change app passcode** or **Remove app passcode** only after entering the current code.
5. Open **Settings → Secure access** to select the inactivity interval.
6. Choose **Lock now** to hide the app immediately.

Authentication results and the unlocked state are not persisted. Closing and reopening the app
always begins locked. Five incorrect app-passcode attempts temporarily disable that route; Apple
device-owner authentication remains available.

## Main areas

### Today

Shows the current daily plan, weekly adherence, remaining reviews, expected time, and one clear next action.

### Session

Guides the learner through activation, learning, recall, confidence, feedback, self-assessment, correction, transfer, scheduling handoff, and closeout. The answer remains hidden until both an attempt and pre-feedback confidence are saved.

### Library

Imports validated LearningPacks, groups immutable revisions, and displays the latest learning state, units, evidence sources, evidence excerpts, and source links. Phase 09 uses the latest revision's items in the local daily plan while preserving older revisions and their attempt history.

### Progress

Shows delayed recall, independent recall, confidence calibration, hint use, item-relative response time, session continuity, transfer-linked recall, concepts needing practice, high-confidence errors, and browsable concept/session history. Values are derived locally from completed encrypted practice records.

### Settings

Controls interface language, answer and feedback languages, secure access, auto-lock, accessibility, study limits, privacy, AI policy, data export, and deletion.

## Approved Phase 15 — privacy, data, and accessibility

Open **Settings → Privacy & Data** to see the current offline, telemetry, on-device assessment,
storage-protection, and accessibility status. The app follows VoiceOver, Dynamic Type, Reduce
Motion, Increased Contrast, Differentiate Without Color, and hardware-keyboard navigation settings.

Portable exports are explicit user actions:

- **Export everything** creates the only archive that can later replace the complete local store.
- **Export learning content**, **Export attempts and progress**, and **Export settings** create
  inspection or transfer subsets; they cannot be restored as a complete store.
- Portable archives are readable JSON, not encrypted database snapshots. They can contain private
  answers or handwriting and must be saved only to a trusted location.

Before replacing the local store, the app validates the archive version, bounds, checksum, record
relationships, and identifiers. The replacement is one transaction, so an invalid archive or
interruption leaves the current protected store unchanged. Export the current store first whenever
you may need to return to it.

Deletion requires a destructive confirmation. You can delete attempts/progress only, delete
content with its related history, or delete all learning data and encrypted settings. Library
deletion offers two intentionally different scopes:

- **Delete this topic and its history** removes only the selected topic from the displayed latest
  revision, including its items and linked attempts, reviews, checkpoints, and ink. A session that
  also contains sibling-topic items is retained with the deleted items removed. Sibling topics and
  older revisions remain. If it was the last topic, the now-empty latest revision is also removed.
- **Delete latest revision and its history** removes the entire displayed latest revision, all of
  its topics, and their linked history and ink. Older revisions remain; the newest surviving
  revision may become the one displayed in Library. It does not delete every revision of the pack.

Both actions remain available because one supports granular topic cleanup and the other removes an
entire imported revision. When the latest revision contains only one topic, they produce the same
content result. Export everything first if you may need to reverse either deletion; after granular
deletion, restoring the original content requires a complete archive restore or a newer valid pack
revision. App passcode and trusted-Mac pairing are separate device-security records managed under
**Secure access** and **Development renewal**.

The shipping learning loop enforces offline processing: it has no learning telemetry, analytics
upload, cloud-assessment endpoint, or background content transfer. Opening an evidence link and
using the development-only trusted-Mac renewal bridge are separate, visible user actions.

## Languages

Arabic and English are supported as interface languages. Open Settings to select the explicit interface language and separate content, answer, and feedback preferences. The three learning-language preferences also offer **Auto Detect**, which determines each text block's English/Arabic direction locally and persists after relaunch. Switching the interface takes effect immediately. It never translates, rewrites, or loses learning content.

## Handwriting

Phase 11 capture and Phase 12 recognition are both approved. PencilKit ink has encrypted recovery, preview, retention/deletion, and manual self-assessment. Optional local recognition proposes editable English/Arabic text, but the learner must explicitly approve it before assessment. Drawings and equations remain ink artifacts and are never automatically flattened into unreliable plain text.

## Approved Phase 13 semantic assessment

Approved Phase 13 adds an optional on-device meaning check after a recall attempt and confidence are saved. In the feedback step, choose **Assess meaning on this device** to see an advisory score, matched and missing ideas, misconceptions, unsupported claims, feedback, and provider confidence. Reveal the three hints in order: matched points, gaps/misconceptions, then correction/evidence. You can always ignore the suggestion and select your own **Incorrect**, **Partial**, or **Correct** rating; the app records that transparent override and uses your selection.

Manual self-assessment remains available offline even if assessment fails or times out. This build ships no cloud AI provider, endpoint, account, or API key. Settings contains the future cloud-consent and sensitive-content policies; sensitive content defaults to local-only and no cloud route may run without a fresh per-assessment disclosure and consent.

The approved verification path imports the English synthetic pack, starts a session, enters a paraphrase, saves confidence, runs the local assessment, reveals hints 1–3, and deliberately selects a rating different from the suggestion. It confirms the override notice and encrypted recovery after force-close/reopen, then repeats with a partial answer, a confidently wrong misconception, and manual self-assessment in airplane mode.

## Privacy

Core sessions work offline. Cloud AI is optional and must follow the user's selected policy. Personal learning content, handwritten answers, and databases must never be committed to the public repository.

## Troubleshooting during development

- **App will not open:** the Personal Team signature may have expired. Use the trusted Mac renewal helper or reinstall from Xcode.
- **Secure access is unavailable:** verify that the iPad has a device passcode. Enroll Face ID or Touch ID if desired; the Apple prompt provides the system passcode fallback.
- **Authentication was cancelled:** select **Unlock** and retry. The app does not expose its feature screens after cancellation or failure.
- **The app locked while in use:** unlock it, then choose a longer bounded inactivity interval under **Settings → Secure access** if appropriate.
- **A partial session answer disappeared:** stop testing and report the field and last visible text. Activation, recall, correction, and transfer drafts must survive auto-lock, backgrounding, force-close, and relaunch.
- **Navigation covers session content:** stop testing and attach a screenshot with the iPad orientation. Only the native top destination control should appear; session controls must stay inside content and never overlay the active task.
- **Imported pack duplicates:** do not delete data manually; report the pack ID and revision. Import is required to be idempotent.
- **Pack rejected before preview:** follow the displayed JSON path and repair guidance, regenerate the checksum, then import again. Do not bypass validation or edit the encrypted database.
- **Revision conflict:** assign a new positive revision to changed content and regenerate its checksum. An existing pack ID and revision are immutable.
- **Session did not resume:** stop testing, preserve the database, and report the last visible phase/item. Resume failures are release blockers.
- **Local persistence is unavailable:** do not reinstall or clear the app container; record the last action and report the warning so the protected store can be inspected.
- **Synthetic checkpoint changed after force-close:** report both displayed tokens and save numbers. Do not press Save again before reporting.
- **Handwriting recognition is wrong:** correct the proposed text before assessment, or choose self-assessment.
- **A portable archive will not restore:** confirm that it came from **Export everything** and was
  not edited or truncated. A checksum verifies accidental change; it does not make an archive from
  an untrusted person safe or authoritative.
- **A data operation fails:** the app accepts no partial restore or deletion. Preserve the current
  app container, record the action and message, and retry only after protected storage is ready.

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
