# Decision 0011 — Host development renewal inside Mac Adaptive Learner

## Status

Accepted planning amendment after Phase 15 publication. Implementation remains gated by the
explicit start and approval of Phases 16 and 17.

## Decision

The permanent Mac product is one user-facing **Adaptive Learner** application. Personal Team
renewal is a development-only feature inside that application, not a separately branded permanent
helper. The Phase 14 `RenewalBridgeMac` target remains a transitional source and compatibility
boundary until the protected Learning Boost import exposes the real Mac host architecture.

The Mac app may continue to expose a menu-bar status item and optional login launch, but those are
parts of the same installed application. The iPad continues to contain only the development-gated
request/status interface. Xcode, signing identities, provisioning profiles, the Personal Team
identifier, and the registered device identifier remain on the trusted Mac.

## Phase boundaries

Phase 16 imports the tracked Learning Boost history under the mandatory safety procedure without
modifying or pushing to the original repository. It records the imported Mac application's target,
bundle identifier, signing configuration, startup model, source layout, licenses, and data
boundaries. It does not yet move renewal code or retire the Phase 14 target.

Phase 17 establishes the imported Mac application as Adaptive Learner, integrates LearningPack and
PracticeEvent exchange, and moves the renewal engine and UI into that host. The imported copy—not
the original Learning Boost folder—is the only place where integration changes occur.

Phase 18 packages the single Mac app and removes the transitional standalone renewal product only
after the migration and acceptance matrix passes.

## Required migration behavior

- Never silently discard the old helper's Keychain configuration, trusted-device record, replay
  ledger, audit history, or login registration.
- Prefer a one-time authenticated migration when the final bundle/signing boundary permits it.
- If secure migration cannot be proven, provide an explicit guided re-pairing flow and clearly
  report which non-learning renewal metadata will be replaced.
- Preserve the Phase 14 fixed repository/scheme/bundle/team/device allowlist and the prohibition on
  arbitrary commands, paths, arguments, or Apple credentials from the iPad.
- Install the Mac app at one stable Applications path before registering launch at login.
- Keep the old target available for rollback until wireless and cable renewal succeed from the
  integrated app and iPad learning data is verified unchanged.
- Release distributions must compile out or disable the renewal network surface while retaining
  the non-renewal Mac learning/content features.

## Acceptance evidence

1. The stable Mac app builds, signs, installs, launches, and owns the single login registration.
2. Existing renewal configuration and pairing migrate, or the guided re-pairing path is completed
   with explicit developer acceptance.
3. Wireless one-tap and cable renewal both install over the iPad app without uninstalling it.
4. The installed profile/build changes are verified and the iPad app relaunches.
5. Learning packs, settings, history, ink, and in-progress drafts remain unchanged.
6. Failure, interruption, replay, locked-Mac, stale-profile, and rollback tests remain green.
7. The production Mac and iPad builds omit the development-renewal network surface.
8. The transitional helper and stale temporary login item are removed only after all prior checks
   pass and the developer explicitly accepts the migration.
