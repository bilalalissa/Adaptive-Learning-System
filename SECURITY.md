# Security Policy

## Scope

Adaptive Learning System stores potentially sensitive learning content, handwritten answers, progress history, and behavioral learning metrics. Security is a product requirement, not a later add-on.

## Required controls

- Secure app access through Apple's `LocalAuthentication` device-owner policy.
- Face ID or Touch ID where available, with system passcode fallback.
- Optional six-digit app passcode stored only as a salted derived value in device-only Keychain.
- Configurable auto-lock and immediate manual lock.
- Privacy shield while backgrounded so personal content is not exposed in the app switcher.
- Keychain storage for cryptographic keys and secrets.
- Apple Data Protection for database, files, and ink artifacts.
- No plaintext Apple credentials, signing keys, provisioning profiles, or cloud API secrets in the app bundle or repository.
- No hidden analytics or telemetry. Any future diagnostics must be explicit, minimal, and redact content.
- Network access disabled by default for core learning. Cloud AI requires an explicit policy and visible consent.
- Structured audit metadata for AI assessments without copying full answers into generic behavior logs.
- Export and deletion controls for all personal data.

## Approved Phase 05 controls

The approved secure-access layer uses `LAPolicy.deviceOwnerAuthentication`, in-memory-only unlock state, immediate background locking, bounded inactivity locking, a manual lock action, and an inactive-scene privacy shield. Phase 05 adds a versioned SQLite store under the `NSFileProtectionComplete` directory. Every domain record payload is sealed independently with CryptoKit AES-GCM and table/key associated data; the independent random 256-bit record key is stored as a non-synchronizing `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` Keychain item.

SQLite relationship keys, ordering, state, and timestamps remain normalized for local queries. Profile names, learning text, answers, settings, recognition candidates, and ink bytes remain inside authenticated encrypted payloads. The store enables foreign keys, WAL, `synchronous=FULL`, secure deletion, integrity checks, transactional writes, atomic session autosave, and transactional schema migration. Failed migrations and interrupted checkpoints roll back. Snapshot export uses SQLite's backup API and complete file protection; snapshots remain encrypted with the original device key. The current user-facing verification surface creates synthetic fixtures only. No authentication secret, biometric result, answer text, or learning content is logged or transmitted.

## Repository prohibitions

Never commit:

- `.p12`, `.cer`, `.mobileprovision`, `.ipa`, `.xcarchive`, or signing/export secrets;
- Apple Account credentials or App Store Connect keys;
- device UDIDs, pairing records, or private certificates;
- local databases, handwritten responses, audio answers, personal LearningPacks, or private vault content;
- production API keys, `.env` secrets, access tokens, or private URLs.

## Approved Phase 06 import boundary

The approved importer accepts JSON documents up to 5 MB and validates strict v1 keys, types, bounds, identifiers, source/evidence references, and a canonical SHA-256 checksum before preview or persistence. Import is a single encrypted database transaction. The importer never fetches evidence URLs, executes imported content, or treats local file paths as evidence links. Exact duplicates perform no write; changed content cannot reuse an existing pack revision. Public tests and sample buttons contain fixed synthetic content only.

## Phase 07 session boundary

The approved Phase 07 implementation provides the core session as a typed state machine. Reference answers are not exposed to the view before a non-empty attempt and bounded pre-feedback confidence are committed. Back navigation cannot cross the reveal boundary, and skip schedules a retry without revealing or inventing an answer. Every accepted transition atomically commits the session record, typed practice event, review state, and autosave; an interrupted transaction rolls back all four. In-progress activation, recall, correction, and transfer drafts use the same authenticated encrypted checkpoint boundary without advancing the state or enabling answer reveal. Software-keyboard text changes count as activity, while backgrounding still locks immediately. Recovery validates item order, event ownership, reveal prerequisites, correction/transfer dependencies, and review linkage and fails closed when they disagree. Completed and abandoned sessions remove their autosave. Session content remains offline, encrypted, and absent from logs and telemetry.

## Approved Phase 08 Today boundary

The approved Phase 08 derives Today and Week presentation from encrypted `SessionRecord` state and explicit encrypted day preferences. One-tap Continue can resume only the already recovered active or paused session; it cannot select another record, cross the answer-reveal boundary, or synthesize progress. Session-depth choices restrict the existing immutable item plan to one, up to three, or all available items before the first checkpoint is created. Opening Today, choosing rest, or deferring a day never creates a session, attempt, review state, or completion. No Today or Week content is logged, transmitted, or placed in notifications.

Protected-store recovery remains fail closed. A transient retry never replaces a key, removes a file, or resets a store. If the accessible device-only key cannot open an existing encrypted store, Settings may offer a separate destructive-styled action only for that failure category. The action requires explicit confirmation, releases the repository, moves the entire `NSFileProtectionComplete` directory to a sibling protected recovery archive, and only then initializes an empty active store. The archive is not automatically deleted or treated as readable; it remains recoverable only if its matching former key can later be restored.

## Approved Phase 09 scheduling boundary

The approved scheduler and daily planner execute entirely on device. Scheduler inputs, prior-state snapshots, interval/date results, reason codes, daily minutes, item caps, and date-keyed energy choices are stored only inside existing authenticated encrypted record payloads. Stable SQLite relationship keys remain unchanged, so no destructive migration or plaintext planning table is introduced. Viewing or refreshing a plan never creates an attempt, review state, lapse, or completion. Starting or abandoning a session does not consume plan capacity; only an encrypted persisted study/review completion paired with a scheduling decision does.

Planning preference updates are fail-closed: if the encrypted settings transaction fails, the in-memory selection is rolled back and the safe Today failure is shown. Rest and defer do not mutate review history or create debt. Calendar-day calculations use the local calendar rather than fixed seconds. The planner performs no network request, opens no imported evidence URL, and emits no telemetry or answer text.

## Approved Phase 10 progress boundary

The approved Phase 10 implementation derives progress entirely on device from authenticated encrypted records, and calculates it only while Progress is selected or explicitly refreshed. Opening or refreshing Progress is read-only, creates no aggregate table, and cannot create an attempt, score, lapse, completion, or database write. The scheduled-review queue reads only each item's latest saved due date and never fabricates an outcome. Only a non-skipped event with a persisted score and genuine `learningCompletedAt` contributes to performance indicators; drafts and incomplete answer-reveal states are excluded. Session history remains inside the authenticated app and displays status and counts without copying full answer text into a separate analytics record. There is no network request, telemetry, medical inference, or semantic correctness claim.

## Phase 11 handwriting boundary

Phase 11 keeps PencilKit's native drawing representation and its rendered preview inside an authenticated encrypted `InkArtifact`. New records carry a deterministic artifact identifier plus explicit session, item, and practice-event linkage. The repository validates those relationships, explicit ink/preview byte limits, and atomically writes the artifact, practice event, session record, review state, and resumable checkpoint; invalid cross-session, cross-attempt, or oversized payloads fail closed before a partial write. Preview rendering also has a bounded maximum dimension. Clearing and deletion target one resolved artifact identifier, while retention-based deletion leaves no strokes or preview. Recognition candidates remain empty, no OCR or semantic assessment executes, no network request occurs, and no ink or preview is written to logs or public fixtures.

## Approved Phase 12 recognition boundary

Phase 12 adds a replaceable recognizer whose production provider uses Apple Vision entirely on device and whose permanent fallback is explicit manual self-assessment. Transparent PencilKit previews are composited, padded, scaled within a 2048-pixel bound, and optionally contrast-adjusted in memory. The recognizer makes no network request and writes no ink, preview, candidate, or approved text to logs or telemetry.

Recognition candidates, bounded text, confidence, provider identifier, classification, review status, and approval time remain inside the existing authenticated encrypted `InkArtifact` payload. Approved text and the review decision are copied to the linked encrypted practice event so deleting only the retained strokes does not falsify history. Stroke edits invalidate candidates. Final approval or manual fallback, the ink artifact, event, review state, session transition, and resumable checkpoint use the existing atomic transaction. Recovery and domain validation fail closed if an approved response lacks non-empty text, text classification, or exact ink/event linkage. Equations and drawings cannot be approved as recognized text. Provider confidence is never treated as semantic correctness.

Content, answer, and feedback preferences may use local Auto Detect while interface language remains explicit. Existing `en` and `ar` payloads remain backward-compatible; no destructive migration or plaintext language table is introduced. Detection performs no translation, content mutation, upload, or telemetry.

## Approved Phase 13 semantic-assessment boundary

Approved Phase 13 adds a replaceable assessment protocol after the committed attempt and confidence gate. Production contains only a deterministic on-device provider and no cloud endpoint, client, key, or network request. Every provider result is bounded and validated before storage; unknown evidence identifiers, contradictory rubric points, invalid score/confidence ranges, missing correction/feedback, timeout, offline failure, and malformed output fail closed while permanent manual self-assessment remains available.

The learner's final rating remains authoritative. Sequential hint use and any learner/provider disagreement are stored with the protected practice event. Result, audit, and active checkpoint persistence is atomic and uses the existing authenticated encrypted payload boundary. Audit metadata contains identifiers, provider/version/route, sensitivity policy, timestamps, validation version, and an identifier-only SHA-256 fingerprint; it excludes prompts, learner responses, reference answers, feedback, correction, and evidence text.

Future cloud routing is disabled unless a provider is intentionally added. Its policy requires a visible provider/data disclosure and a fresh provider-specific, expiring consent receipt for each assessment. Sensitive content defaults to local-only and cannot use a cloud provider under that policy. No consent receipt grants general background upload authority.

## Development Renewal Bridge

The renewal bridge must:

- keep signing credentials only on the trusted Mac;
- pair the iPad and Mac using device-specific keys stored in Keychain;
- accept only short-lived signed renewal requests;
- build a fixed repository, scheme, bundle identifier, team, and registered device;
- reject arbitrary shell commands and unpaired devices;
- verify build, signature expiry, installation, and relaunch status;
- keep a local audit log;
- be excluded or disabled in production/App Store builds.

## Approved Phase 14 renewal-bridge boundary

The candidate implements the bridge only in the iOS Debug configuration behind
`RENEWAL_BRIDGE_ENABLED`; Release uses a separate Info plist and does not compile the iPad bridge
surface or local-network client. The Mac helper is a separate development target. Each side keeps
its Curve25519 signing identity, paired public key, and pairing state in a non-synchronizing,
device-only Keychain item. Pairing uses an encrypted local session, an expiring code, two-way
fingerprint comparison, explicit approval on the unlocked Mac, and final Mac-key confirmation on
the iPad.

The Mac accepts only five-minute signed requests from the paired device, validates a persistent
replay ledger, and fails closed while the screen is locked. Optional standing authorization is
limited to one attempt per 24 hours while a warning is active. The fixed pipeline directly invokes
only official Xcode, codesign, and device-control tools for the repository/project, scheme, bundle,
team, and device stored in the Mac Keychain. It accepts no shell text or execution parameter from
the iPad, discards tool output, never uninstalls the application, and verifies built signature and
profile, installed build inventory, and relaunch.

The signed request binds the renewal to the iPad's current profile expiry and SHA-256 fingerprint.
For safe early renewal, the helper temporarily stages only exact-team-and-bundle Xcode-managed
cached profiles in a private recovery directory. It restores them after a build failure,
interruption, or unchanged-profile result and never moves manual or unrelated profiles. No install
can begin unless the replacement fingerprint differs and its expiry advances by more than one
minute.

The iPad contains no Apple credential, signing private key, Personal Team identifier, registered
device identifier, or provisioning profile copy. Relaunch recovery records success only after the
newly installed profile fingerprint or expiry proves that the signed app changed. Safe audit
records exclude key material, pairing/device/team identifiers, repository paths, command output,
and learning content.

Approved Phase 14 also supports an optional app-specific six-digit passcode without replacing
Apple device-owner authentication. It uses a random 128-bit salt and PBKDF2-HMAC-SHA256 with
80,000 iterations; only the salt, derived value, and bounded failure/lockout state are stored in a
non-synchronizing `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` Keychain item. Comparison is
constant-time. Five failed attempts trigger an escalating local lockout. The pairing and passcode
surfaces use an in-app numeric keypad and never open the iPad system keyboard.

## Approved Phase 15 hardening boundary

Approved Phase 15 makes the production learning core explicitly offline-only: no production
assessment route may select a network provider, and learning telemetry is disabled. The
development-only renewal bridge remains separately feature-gated and Release builds omit its iPad
local-network surface.

Portable archives are bounded to 64 MB and 200,000 records. Before restore, the app validates the
archive format and schema version, checksum, typed domain invariants, unique keys, identifier
controls, and all cross-record relationships. Restore deletes and inserts only inside one SQLite
transaction; interruption or validation failure rolls back to the prior store. Explicit UTF-8 byte
lengths are used for SQLite text binding, preventing embedded-NUL truncation from changing record
identity. A checksum is an integrity check, not source authentication.

Granular and full deletion use the same transactional boundary and refresh in-memory session,
Today, Progress, Library, language, and security settings only after commit. Topic deletion removes
the selected latest-revision unit, its items, attempts, reviews, checkpoints, and ink. A mixed
session is retained with the removed items excised; sibling units and older revisions remain. The
transaction redacts the unit from the retained imported document and removes the latest revision if
no unit remains. Revision deletion removes the whole selected latest revision and its linked
history while preserving older revisions. Session draft/ink writes are drained before state
transitions and stale sequence or resume tokens cannot overwrite a newer accepted checkpoint.
Handwriting edits invalidate any in-flight recognition result before it can be approved.

Language preferences no longer mirror into plaintext defaults; legacy plaintext keys are removed
and ignored, then authenticated settings are applied after unlock. Restore also rejects malformed
or duplicate day overrides and cross-linked ink/event ownership. The trusted-Mac helper cancels
unpaired resource transfers, counts pending renewal attempts toward its gate, and retains its
no-shell, signed-request boundary.

VoiceOver, Dynamic Type, Reduce Motion, Increased Contrast, Differentiate Without Color, and
hardware keyboard support use system semantics and do not weaken the secure-root or privacy-shield
boundary. Accessibility status is informational and contains no learning content.

## Learning Boost integration

The original Learning Boost directory must remain untouched until the approved integration phase. Before modification, create a verified local backup and a separate working copy. Imported integration code must be sanitized and published only to the new Adaptive Learning System repository.

## Reporting a vulnerability

Do not open a public issue containing secrets or personal data. Provide a minimal reproduction, affected version, impact, and suggested mitigation through a private channel selected by the repository owner. Until a private channel is configured, create a GitHub Security Advisory draft rather than a public issue.
