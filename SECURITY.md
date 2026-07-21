# Security Policy

## Scope

Adaptive Learning System stores potentially sensitive learning content, handwritten answers, progress history, and behavioral learning metrics. Security is a product requirement, not a later add-on.

## Required controls

- Secure app access through Apple's `LocalAuthentication` device-owner policy.
- Face ID or Touch ID where available, with system passcode fallback.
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

## Learning Boost integration

The original Learning Boost directory must remain untouched until the approved integration phase. Before modification, create a verified local backup and a separate working copy. Imported integration code must be sanitized and published only to the new Adaptive Learning System repository.

## Reporting a vulnerability

Do not open a public issue containing secrets or personal data. Provide a minimal reproduction, affected version, impact, and suggested mitigation through a private channel selected by the repository owner. Until a private channel is configured, create a GitHub Security Advisory draft rather than a public issue.
