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

Phase 03 stores five non-content preferences on the device: interface, content, answer, feedback, and auto-lock interval. It also creates an empty Data Protection directory and a random 256-bit device-only Keychain protection value for future local data. The Keychain item is not synchronized, contains no user content, and is never transmitted. The app does not yet store learning or personal data.

## Authentication

Initial releases use local secure access through Face ID, Touch ID, or device passcode. They do not require a remote email/password account. If synchronization or multi-device accounts are introduced later, that system requires a separate privacy and security review.

Authentication is performed by the operating system. The application receives only success or a safe failure category; it does not receive, store, or transmit biometric data or the device passcode. The unlocked state exists only in memory and is discarded on backgrounding or relaunch. An app-switcher privacy shield hides application content while the app is inactive.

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
