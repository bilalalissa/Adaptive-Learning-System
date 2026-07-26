# Decision 0005 — Phase 08 Today and Week

Status: approved; automated and real-iPad acceptance passed

## Presentation, not adaptive scheduling

Phase 08 derives a seven-day presentation from committed local `SessionRecord` state and explicit day choices. A completed session is complete, an active or paused session is partial, an abandoned or explicitly deferred day is deferred, an explicit rest choice is planned rest, an earlier day without a meaningful session is recovery, and today or a future day without activity is upcoming. There is no streak, lost-progress penalty, debt, or completion credit for opening the app. Phase 09 remains the sole owner of due-item priority and adaptive daily planning.

The week begins on Monday independently of interface language. SwiftUI may mirror the visual row for Arabic, but changing the UI locale does not change date keys, state, session identity, or progress.

## Session sizing and continuation

Micro selects one available item, normal selects up to three, and deep selects every item in the chosen immutable LearningPack revision. The chosen depth is stored on the encrypted session record before work begins. These fixed options are transparent capacity choices and do not inspect scores, due dates, importance, or user behavior.

Only one active or paused session remains recoverable at a time. Multiple sessions can be completed sequentially in a day and remain visible in aggregate day/session progress. When a session is active, Today removes the three start actions and presents one dominant Continue action. For a paused session, that action commits the normal resume transition and then opens Session; for an active session, it opens the already recovered runtime. In both cases the item, step, draft, content language, and answer-reveal boundary remain unchanged.

## Local preference boundary

Planned-rest and defer-without-penalty choices are reversible date-keyed values in the existing authenticated encrypted `AppSettings` payload, so no schema migration is required. They create no session, practice event, review state, or completion. Calm encouragement is shown only when a committed session reached completed status that day.

## Protected-store launch ordering

The encrypted repository opens only after device-owner authentication and protected-data preparation succeed. A transient unavailable state may be retried without deleting the database. The key provider may recover only the same fixed database-key account from the one historical application service name; it does not enumerate unrelated Keychain records. If an existing database still has no accessible record-protection key, preparation fails closed and never generates a replacement key. The Settings verifier reports only a bilingual safe category—protected data, protection key, or encrypted store—and never exposes paths, identifiers, key material, or record contents. These constraints preserve the only recoverable copy across device lock and signing renewal boundaries.

When the accessible key exists but cannot open the existing store, no retry may silently reset it. Settings offers an archive-and-start-fresh action only for this exact store-unavailable category and places it behind an explicit destructive confirmation. The action releases all active repository state, moves the complete protected-data directory into a sibling `NSFileProtectionComplete` recovery directory, and then initializes a new active store. It never copies individual records, deletes the archive, or claims that the archived records are readable. A regression test opens the archive with its original key and proves its original encrypted setting survives before accepting creation of the fresh store.
