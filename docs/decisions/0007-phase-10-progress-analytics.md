# Decision 0007 — Phase 10 progress analytics

## Status

Accepted for approved Phase 10.

## Read-only source boundary

Progress is derived on device from the existing authenticated encrypted `LearningPack`,
`MemoryItem`, `PracticeEvent`, `ReviewState`, and `SessionRecord` payloads. It adds no database
table, migration, analytics cache, telemetry, or network dependency. Opening or refreshing
Progress performs repository reads only. A practice event is eligible for performance indicators
only when it has a persisted score and `learningCompletedAt`, and is not a skip. Drafts, revealed
but unfinished attempts, app launches, and merely started sessions cannot improve the indicators.

## Transparent definitions

- **Next scheduled reviews:** each item's latest `ReviewState.dueAt` contributes once to due now,
  a cumulative future 1-, 7-, or 30-calendar-day window, or later than 30 days. These queue counts
  are scheduling state, not recall outcomes, and include no fabricated score.
- **Delayed recall:** for consecutive eligible attempts on the same item, the later score enters
  each cumulative 1-, 7-, and 30-day threshold whose calendar-day gap it reaches. One attempt can
  therefore enter multiple thresholds. Calendar arithmetic is timezone-aware and not based on
  fixed 24-hour seconds.
- **Successful independent recall:** an eligible attempt with no hint and a stored score of at
  least 75 percent.
- **Confidence calibration:** the mean of `1 - abs(confidence / 100 - score)` for attempts that
  have both values. A high-confidence error is confidence of at least 75 with score below 50
  percent.
- **Hint usage:** the share of eligible attempts with at least one hint, plus the total hint count.
- **Item-relative response time:** for each concept with repeated practice, the latest response
  time divided by the median of that item's earlier eligible response times. The overview is the
  median of those item ratios. It is a comparison, not a cognitive-speed claim.
- **Transfer-linked recall:** the mean stored recall score for eligible attempts that include a
  non-empty transfer example. Phase 10 does not semantically grade the transfer text.
- **Session continuity:** completed terminal sessions divided by completed plus abandoned terminal
  sessions. Active and paused sessions are reported separately and do not enter that rate.
- **Concepts needing practice:** the latest three-attempt average is below 75 percent, or the
  current review state contains at least two lapses. These are educational queues, not diagnoses.

## Drill-down and language

The overview links to concept histories and session history. Concept history shows dates, stored
self-assessed scores, confidence, hints, relative response time, and whether a transfer example
was included; it does not copy answer text into a new aggregate. Session history reports status,
depth, dates, last step, and completed/planned item counts. All interface copy is English/Arabic,
mixed prompts retain their content direction, and the UI states explicitly that current accuracy
and transfer indicators use the learner's self-assessment. Semantic grading remains Phase 13.

Progress is loaded only when Progress is selected (or explicitly refreshed). Session transitions
do not publish hidden progress-loading state. The dashboard has a distinct Swift type name and all
native activity indicators are explicitly qualified, preventing a Session save overlay from
resolving to and rendering the full Progress destination. Scheduling workload and completed recall
outcomes remain distinct definitions, but appear together in one Delayed Recall card rather than
as duplicate cards. A visible notice near the overview distinguishes saved self-assessment from
semantic answer-text judgment.
