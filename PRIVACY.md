# Privacy Principles

## Local-first default

The application is designed so that the core learning loop works without a network connection. Imported content, sessions, attempts, review schedules, progress metrics, and handwriting remain on the device unless the user explicitly exports or enables an external service.

## Data categories

The app may store:

- local user profile and preferences;
- imported LearningPacks and evidence references;
- session state and review schedule;
- typed answers, confidence ratings, hints, and assessment results;
- PencilKit ink and user-approved recognition text;
- progress aggregates;
- optional AI request metadata and user overrides.

The approved Phase 05 implementation can persist the local domain categories listed above in SQLite. Record payloads are authenticated and encrypted with a separate random 256-bit device-only Keychain key; the key is not synchronized, contains no user content, and is never transmitted. Stable relationship identifiers, status, sort order, and timestamps remain queryable locally. Answer text is a protected event field and cannot be placed in the typed behavior metadata structure. The current in-app persistence controls create only fixed synthetic profile, session, and settings records. They do not import or generate personal learning content.

Approved Phase 06 lets the user explicitly select, share, or paste a `LearningPack`. Validation and preview happen locally, and a confirmed pack is stored inside the same protected encrypted database. The application does not download evidence links or upload pack content. Opening an evidence link is a separate visible user action that leaves the offline app and may disclose the request to the selected browser and destination site. Exact duplicate imports do not create another record or database write; newer revisions remain alongside older revisions so existing attempt history is not deleted.

Approved Phase 07 stores optional prior-knowledge text, typed recall answers, pre-feedback confidence, self-assessment, corrections, transfer examples, fixed review handoffs, and exact session position in the protected encrypted database. Unsubmitted activation, recall, correction, and transfer drafts are also encrypted locally so auto-lock or force-close does not discard writing; a draft never advances the session or permits reference-answer reveal. These fields are used only for the local guided session and recovery. No session content is transmitted or added to telemetry. Skipping an item records the skip and next local review date without revealing or synthesizing an answer. Completing or abandoning a session clears its resumable autosave while retaining its committed local attempt history for later progress and scheduling phases.

Approved Phase 08 reads those local session records to present the current day/week state and exact resume position. A selected micro, normal, or deep depth is stored with the session record; planned-rest and deferred choices are stored as optional date-keyed entries inside the encrypted settings payload. These choices contain no answer or learning content. Opening the app, viewing Today, resting, or deferring cannot create an attempt or completion. Today performs no network request and adds no telemetry.

Approved Phase 09 derives explainable review dates and a bounded daily queue from local encrypted items, attempts, review state, settings, and session records. Scheduler version, grade, prior-state snapshot, resulting date, reason codes, and the optional genuine-completion timestamp remain inside the encrypted practice-event payload. Daily minutes, new/review caps, and date-keyed energy choices remain inside the encrypted settings payload. A missed, rested, deferred, started, or abandoned day/session creates no debt, score change, lapse, synthetic attempt, or consumed plan capacity. No planning or scheduling data is transmitted or added to telemetry.

Approved Phase 10 computes progress views in memory from those same encrypted records only when Progress is selected or explicitly refreshed. It does not persist a second analytics profile or transmit learning history. The future-review queue reads each item's latest encrypted due date separately from completed delayed-recall outcomes. Drafts, skips, and events without a genuine completion marker do not enter performance indicators. Drill-down exposes local concept and session history only after device-owner authentication; it does not create a generic log containing answers. Delayed recall, confidence, hints, response time, transfer-linked recall, continuity, and concepts needing practice are described as educational indicators. Current scores are learner self-assessments, not medical findings or automatic semantic judgments.

Phase 11 stores native PencilKit drawing bytes and a locally rendered, size-bounded preview as one authenticated encrypted `InkArtifact` linked to the exact session, item, and practice event. Live canvas saves and the session checkpoint share one database transaction. Explicit payload limits reject unusually large artifacts without a partial write. The user selects retention, can confirm clearing an unsubmitted canvas, and can explicitly delete a saved artifact. The discard-after-assessment option removes strokes and preview while retaining only the practice event's fact that handwriting was used. No handwriting is recognized, converted to text, semantically assessed, logged, or transmitted in Phase 11.

Approved Phase 12 performs optional handwriting recognition with Apple Vision on the device. The app retains bounded candidates and confidence only inside the authenticated encrypted ink record and requires the learner to select, edit, and explicitly approve text before assessment. Recognition confidence is not a correctness score. Drawings, equations, unsupported language, unreliable text, and provider failure retain a permanent manual self-assessment path. Approved recognition text remains in the encrypted practice event if the user later deletes only the associated strokes; whole-event deletion remains part of the later granular/full deletion work. Recognition and Auto Detect language routing do not transmit, translate, log, or add telemetry for content, answers, or ink.

Approved Phase 13 can optionally compare a committed typed or learner-approved recognized answer with the imported local rubric after pre-feedback confidence is saved. Its structured score, matched/missing points, misconceptions, unsupported claims, feedback, correction, permitted evidence references, provider confidence, hint level, and learner override remain inside the authenticated encrypted practice-event payload. The learner may always skip automatic assessment and use manual self-assessment, and the learner's chosen rating remains authoritative.

This build includes only an on-device deterministic provider and makes no assessment network request. Cloud policy controls describe a future extension but do not activate a provider. Any future cloud assessment requires an explicit provider/data disclosure and fresh per-assessment consent; sensitive content defaults to local-only. Assessment audit metadata excludes prompt, response, reference answer, feedback, correction, and evidence text. It stores only linkage identifiers, provider/version/route, sensitivity, timestamps, validation version, optional consent-receipt identifier, and an identifier-only fingerprint. No assessment content enters telemetry or generic behavior logs.

Approved Phase 14 adds an optional development-only local connection between the iPad and a
trusted Mac for Personal Team renewal. The iPad stores only its local signing identity, the trusted
helper's public pairing record, bounded pending-renewal evidence, and safe audit history. It does not
store or receive an Apple Account credential, signing private key, Personal Team identifier,
registered device identifier, repository path, provisioning-profile copy, or tool output. The Mac
keeps its fixed allowlist and paired-device material in Keychain and retains a local mode-0600 audit
containing only time, result, authorization kind, build, and optional expiry.

The signed request includes only the installed profile's expiry and a one-way SHA-256 fingerprint,
not the profile itself. During safe early renewal, the Mac may temporarily move only the matching
Xcode-managed cached profile into a mode-0700 local recovery directory with a mode-0600 manifest.
It restores that cache after failure or interruption and removes the recovery copy after a proven
newer profile is produced. This process remains on the trusted Mac and does not expose profile
contents or local paths to the iPad or audit log.

Local notification permission is optional and is used only for 72-, 24-, and 6-hour signing-expiry
warnings. Renewal audit preferences remain inside the existing authenticated encrypted settings
payload. The bridge does not read, transmit, duplicate, or log profile names, LearningPacks,
answers, ink, assessment results, or progress. Removing the Mac pairing deletes the trusted pairing
record; disabling warnings removes pending expiry notifications. Release builds do not compile the
iPad bridge client or include its local-network discovery declaration.

An explicit synthetic-test action can create a protected local SQLite snapshot for recovery verification. The snapshot remains encrypted with the same device key, stays inside the protected app container, is never uploaded, and can be removed from Settings with its synthetic checkpoint.

Approved Phase 15 adds user-controlled portable export, complete restore, and granular/full
deletion. Exported archives are readable JSON and are not protected by the app's device-only
database key after the user saves them. Depending on scope, they may contain learning content,
typed answers, progress, recognition text, or retained handwriting. The app never uploads these
files; the user chooses their destination through the system file interface. A full restore accepts
only a complete bounded archive whose structure, checksum, identifiers, and relationships validate,
then replaces the protected store in one transaction. A checksum detects accidental modification;
it is not proof that an archive from another person is trustworthy.

Deletion can remove history while retaining imported content, remove content and its related
history, or remove all learning data and encrypted app settings. Deleting one topic removes only
that topic from the latest revision plus its directly related events, review state, checkpoints,
and ink; a session containing sibling items is retained with deleted items removed. Sibling topics
and older revisions remain. If it was the final topic, the empty latest revision is removed.
Deleting the latest revision removes every topic and linked history in that revision, while older
revisions remain and may become the displayed revision. Neither action silently deletes every
revision of a pack. The two actions therefore have the same content result only when the latest
revision contains one topic.

The optional app passcode, trusted-Mac pairing, and protected recovery archives are separate
security records and are not silently deleted by learning-data actions.

## Authentication

Initial releases use local secure access through Face ID, Touch ID, or device passcode. The Phase
14 candidate also permits an optional six-digit app passcode as an additional local unlock route.
It does not require a remote email/password account. If synchronization or multi-device accounts
are introduced later, that system requires a separate privacy and security review.

Authentication is performed by the operating system. The application receives only success or a safe failure category; it does not receive, store, or transmit biometric data or the device passcode. The unlocked state exists only in memory and is discarded on backgrounding or relaunch. An app-switcher privacy shield hides application content while the app is inactive.

The optional app passcode is never stored in plaintext. The app stores only a random salt, a
bounded-work PBKDF2-HMAC-SHA256 derived value, and retry/lockout state in a non-synchronizing,
device-only Keychain item. The passcode and derived record are never transmitted, synchronized,
logged, or included in exports. Removing the app passcode deletes that Keychain record.

## AI policy

- Self-assessment and offline study must remain available.
- Cloud AI is optional.
- The selected provider, data sent, reason, and retention implications must be visible before consent.
- Sensitive or critical content defaults to local-only processing.
- Full user answers must not be copied into generic telemetry or behavior logs.

## User control

The user must be able to:

- inspect stored topics and attempts;
- export portable data;
- delete individual ink artifacts, answers, topics, or all local data;
- disable AI and network use;
- disable or change auto-lock settings within safe limits;
- remove the Mac renewal pairing;
- see when an external provider was used.

## Public repository boundary

The public source repository contains code, schemas, documentation, and synthetic fixtures only. It must not contain real user content or device-specific deployment data.
