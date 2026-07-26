# Decision 0010 — Phase 14 Personal Team renewal bridge

## Status

Approved and published after real-MPad acceptance and the exact
`APPROVE AND PUBLISH PHASE 14` authorization.

This document remains the historical record of the approved Phase 14 implementation. Its
standalone Mac-product boundary is superseded for future work by
`0011-mac-adaptive-learner-renewal-host.md`; the protocol and security requirements remain binding.

## Development-only boundary

The bridge exists only in the iOS Debug configuration behind `RENEWAL_BRIDGE_ENABLED`. Debug uses
a separate Info plist for local-network discovery. Release uses the normal Info plist, does not
define the feature flag, and does not compile the iPad bridge UI or controller. The Mac helper is a
separate development target and is not embedded in the iPad application.

## Trust and request protocol

The iPad and Mac each create a Curve25519 signing identity stored as a non-synchronizing,
device-only Keychain item. Initial pairing uses a six-digit five-minute code over an encrypted
MultipeerConnectivity session and requires the developer to compare and manually approve the iPad
key fingerprint on the Mac, then compare and approve the Mac fingerprint on the iPad. The trusted
peer key and pairing identifier are then stored in each device's Keychain.

Both pairing-code entry and the optional app-passcode flow use a fixed SwiftUI numeric keypad.
They do not create a `UITextField`, invoke the system keyboard, or expose long-press text actions.
This avoids the observed iPad floating-keyboard Auto Layout termination during pairing.

Renewal requests have a five-minute maximum lifetime, a random nonce, a fixed application bundle
identifier, a request UUID, the current build, the installed profile expiry and SHA-256
fingerprint, and one-tap or standing-authorization scope. The Mac validates the signature, paired
device key, pairing identifier, lifetime, bundle identifier, profile-evidence shape, local
screen-unlocked state, and persistent replay ledger before acting. Responses are also signed.
Optional standing authorization is rate-limited to one attempt per 24 hours while a 72/24/6-hour
warning remains active, preventing reinstall/relaunch loops.

## Fixed Mac execution boundary

The Mac stores the selected repository, Personal Team identifier, and registered iPad identifier
only in its Keychain. The repository must contain this project's fixed project and specification.
The scheme and bundle identifier are constants. The helper exposes no command string, shell,
script, arguments, path, or environment supplied by the iPad.

The only allowed operations are direct invocations of `/usr/bin/xcrun` for the fixed Xcode build,
device install, inventory, and relaunch, plus `/usr/bin/codesign` verification. Tool output is
discarded. The helper verifies the built bundle identifier, build ID, provisioning expiry,
application identifier, code signature, installed inventory, and relaunch. It installs over the
existing app and never uninstalls it, preserving the app container. A manual cable action runs the
same fixed pipeline. Temporary build and device-result files are removed after each attempt.

An authenticated Xcode build can otherwise reuse a still-valid profile and falsely appear to renew
early. Before building, the helper therefore stages only Xcode-managed cached profiles whose exact
team and bundle identifiers match the fixed allowlist. A mode-0600 manifest and mode-0700 recovery
directory make the move recoverable after failure or interruption. The build is accepted only when
its profile fingerprint differs from every baseline and its expiry advances by more than one
minute. A failed build or unchanged profile restores the staged cache before any signature check or
install; a proven fresh profile commits the cache transition before the non-destructive install.
Manual profiles and profiles for other teams or applications are never staged.

## Expiry, warnings, and recovery

The iPad parses the installed `embedded.mobileprovision` and displays its real expiration and build
ID. Optional local notifications are scheduled at 72, 24, and 6 hours before expiry. No Apple
credential, signing key, team identifier, device identifier, or provisioning profile is sent to or
stored by the iPad bridge.

Because a successful reinstall terminates the requesting process, the iPad keeps bounded pending
evidence in Keychain before requesting renewal. On relaunch it records success only if the installed
profile fingerprint changed or its expiry increased. The recovered audit then moves into the
existing authenticated encrypted settings payload. Audit entries contain time, result,
authorization kind, build IDs, and optional expiry only; they exclude keys, pairing identifiers,
device/team identifiers, repository paths, command output, and learning content.

## Verification boundary

Automated coverage includes signed and tampered requests with current-profile evidence, time
windows, persistent replay
rejection, paired-key binding, signed rejection envelopes, unpaired/offline/locked states, exact
warning boundaries, standing-authorization loop prevention, provisioning parsing and fingerprinting,
fixed allowlist rejection, Xcode-managed cache staging/restoration, stale-profile rejection,
build/install failures, no-uninstall sequencing, encrypted preference and audit recovery, backward
decoding, and the development Settings surface. Real-device acceptance
must include a safe early renewal, app-data preservation after reinstall, verified relaunch,
wireless one-tap operation, helper-offline behavior, and cable fallback.

## App-specific passcode addition

Phase 14 also adds an optional six-digit app passcode alongside, not instead of, Apple
device-owner authentication. Only a salted PBKDF2-HMAC-SHA256 derived value and bounded lockout
state are kept in a non-synchronizing, device-only Keychain item. The current passcode is required
to change or remove it. Five failed attempts trigger an escalating local lockout, while Face ID,
Touch ID, or the Apple device-passcode route remains available.
