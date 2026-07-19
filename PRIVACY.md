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

The current Phase 02 build stores only four non-content language preferences on the device: interface, content, answer, and feedback language. It does not collect or transmit them, and it does not yet store learning or personal data.

## Authentication

Initial releases use local secure access through Face ID, Touch ID, or device passcode. They do not require a remote email/password account. If synchronization or multi-device accounts are introduced later, that system requires a separate privacy and security review.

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
