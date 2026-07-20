# Changelog

All notable approved changes will be documented here.

The project uses phase-gated development. Unapproved local work is not an official release.

## Unreleased

## Phase 03 — 2026-07-19

- Added Apple device-owner authentication with biometric and system-passcode support, safe retryable errors, and no cloud account.
- Added launch, manual, inactivity, and immediate background locking with stale-authentication bypass protection.
- Added an app-switcher privacy shield and non-interfering user-activity monitoring.
- Added persisted bounded auto-lock settings in English and Arabic.
- Added a device-only, non-synchronizing Keychain wrapper and an `NSFileProtectionComplete` directory for future private local data.
- Added unit and UI coverage for success, failure, cancellation, storage failure, inactivity, backgrounding, relaunch, manual lock, and stale-result bypass attempts.
- Built, signed, installed, launched, and manually accepted the application on a real iPad.

## Phase 02 — 2026-07-19

- Added complete English and Arabic string catalogs for the application shell and display name.
- Added instant in-app interface-language switching with persisted, independent interface, content, answer, and feedback language preferences.
- Added logical RTL/LTR layout and direction-preserving English/Arabic mixed-content previews.
- Added unit and UI coverage for language state, localization completeness, mid-screen switching, content invariance, and relaunch persistence.
- Fixed stale live-direction view reuse that could mirror text after switching languages, and anchored mixed English/Arabic previews to their correct physical edges.

## Phase 01 — 2026-07-19

- Added the native iPadOS SwiftUI application target.
- Added a launch overview with app name, version/build number, and offline-ready status.
- Added navigation shells for Today, Session, Library, Progress, and Settings.
- Added unit and UI smoke tests for launch metadata and navigation.
- Verified all six unit and UI tests on a matching iPad simulator.
- Built, signed, installed, launched, and manually accepted the application on a real iPad.

## Phase 00 — 2026-07-18

### Added

- Repository governance and phase-gated development rules.
- Product plans, README, and Help documentation in Arabic and English.
- Security, privacy, licensing, notice, and contribution safeguards.
- Planned repository structure with placeholders only; no product implementation.
- Protected Learning Boost backup and integration procedure.
- Proposed bundle identifier decision for review before Phase 01 signing.
