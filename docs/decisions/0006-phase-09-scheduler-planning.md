# Decision 0006 — Phase 09 scheduler and daily planning

Status: approved; automated and real-iPad acceptance passed

## Explainable scheduling policy

The local `adaptive-v1` scheduler uses a closed interval ladder of 1, 3, 7, 14, and 30 calendar days. Incorrect starts at 1 day, partial at 3 days, and correct at 7 days for a first review. Prior history starts from the nearest ladder rung: correct moves forward, partial moves one rung back but not below 3 days, and incorrect returns to 1 day. High-confidence correct recall and fast correct recall may each move one rung later. Low confidence, hints, slow recall, repeated lapses, and high item importance move review earlier. A confident error is explicitly recorded even when the ladder floor prevents a further move. Low-importance correct recall may move one rung later.

Every decision stores the scheduler version, grade, prior interval and lapse snapshot, resulting interval/date, and ordered reason codes on the encrypted `PracticeEvent`. Re-entering Scheduling for the same attempt recalculates from the immutable prior snapshot and the attempt's original occurrence date, so editing a transfer response cannot compound lapses or drift the due date. A skip schedules the next calendar day without adding a lapse. Calendar-day addition uses the selected `Calendar`, so daylight-saving transitions do not become 24-hour arithmetic errors.

## Bounded daily plan

The daily planner derives candidates from the latest imported LearningPack revisions and local encrypted review/event history. Eligible work is ordered fragile, due, transfer, then new; ties use due date, importance, and stable item UUID. Fragile means prior lapses, recent performance below 0.75, or a recorded confident error. Transfer priority requires a due item with a prior transfer response and an interval of at least 14 days.

The configured study minutes are multiplied by the day's explicit Low, Steady, or High energy choice (50%, 75%, or 100%). Only an item whose encrypted event records a genuine completion and scheduling decision for today reserves estimated capacity. Creating, opening, pausing, or abandoning a session does not consume its planned item IDs. New-item and review caps are hard planner limits. Items that do not fit are omitted rather than creating debt or increasing a future day's capacity. Planned rest and defer return an empty paused plan without changing attempts, review state, lapses, or due dates. Micro, Normal, and Deep take the first 1, up to 3, or all items from the selected pack's resulting priority order.

## Persistence and privacy boundary

Daily minutes, new/review caps, date-keyed energy choices, and day overrides stay in the authenticated encrypted `AppSettings` payload. Scheduler audit fields and the optional completion timestamp remain in the authenticated encrypted `PracticeEvent` payload. No SQLite schema migration is required because payload fields are optional for backward decoding. Planning reads local data only, performs no network request, emits no telemetry, and creates no learning event merely by being viewed. A failed preference write rolls the visible in-memory choice back and reports the existing safe Today error.

Phase 10 remains responsible for analytics and history presentation. Phase 13 remains responsible for semantic grading; Phase 09 schedules from the learner's stored self-assessment and behavior without claiming automatic correctness judgment.
