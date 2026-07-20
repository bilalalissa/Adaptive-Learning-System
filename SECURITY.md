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

## Current Phase 03 implementation

The approved Phase 03 implementation uses device-owner authentication with `LAPolicy.deviceOwnerAuthentication`, in-memory-only unlock state, immediate background locking, bounded inactivity locking, a manual lock action, and an inactive-scene privacy shield. Future private files are rooted in a directory marked `NSFileProtectionComplete`; a random 256-bit protection value is stored as a non-synchronizing `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` Keychain item. No learning data exists yet, and no authentication secret or biometric result is logged or persisted.

## Repository prohibitions

Never commit:

- `.p12`, `.cer`, `.mobileprovision`, `.ipa`, `.xcarchive`, or signing/export secrets;
- Apple Account credentials or App Store Connect keys;
- device UDIDs, pairing records, or private certificates;
- local databases, handwritten responses, audio answers, personal LearningPacks, or private vault content;
- production API keys, `.env` secrets, access tokens, or private URLs.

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
