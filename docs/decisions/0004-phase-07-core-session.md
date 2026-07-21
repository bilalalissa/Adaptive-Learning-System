# Decision 0004 — Phase 07 core session

Status: accepted and approved for publication on 2026-07-20

## State and reveal boundary

The core session is a typed state machine: prepare, activation, learning, attempt, confidence, feedback, correction, transfer, scheduling, and closeout, with active, paused, completed, and abandoned statuses. One item and one task are shown at a time with a persistent item/step indicator.

The reference answer is available to the view only in post-confidence feedback, correction, transfer, and scheduling states, and only when the stored event contains a non-empty attempt, bounded pre-feedback confidence, and the reveal flag. Previous navigation cannot cross from revealed feedback back into attempt or confidence. Skip records no answer or confidence, never reveals the reference, and schedules a one-day retry.

Phase 07 labels this surface as manual comparison and self-assessment. It does not claim to infer correctness, detect gibberish, or overrule the learner. Structured semantic assessment belongs to Phase 13; adding keyword or exact-string matching here would create false confidence and misclassify valid paraphrases.

## Checkpoint and recovery contract

Each accepted action rotates the resume token, increments the checkpoint sequence, and atomically persists the session, practice events, review states, and autosave in the existing encrypted SQLite transaction. The in-memory UI state is published only after that commit succeeds. A failed or interrupted write leaves the prior checkpoint intact.

Text changes in activation, recall, correction, and transfer are coalesced into encrypted draft checkpoints without advancing the state. A transition may safely overtake a queued draft because the accepted transition persists its final field value atomically. Draft checkpoints retain the reveal boundary: an unsubmitted recall draft remains in attempt state and never makes the reference answer available. Software-keyboard text notifications reset the inactivity timer, while backgrounding continues to lock immediately.

Recovery reconstructs content from the immutable imported pack revision and verifies the exact planned item order, current index and state, session/event ownership, reveal prerequisites, correction and transfer dependencies, and review-event linkage. Inconsistent data fails closed. The Phase 05 synthetic verifier checkpoint is explicitly excluded from real-session selection. Completed and abandoned sessions clear the autosave and cannot resume.

The current UI admits one active or paused session at a time. Completed session records and practice events remain encrypted for the Phase 10 history/analytics surface. Phase 08 owns multiple planned sessions and one-tap continuation; concurrent resumable-session selection is not claimed by Phase 07.

## Scheduling boundary

Phase 07 provides a deliberately fixed, explainable scheduling handoff: incorrect returns in 1 day, partial in 3 days, and correct in 7 days. This records valid review state without claiming adaptivity. Phase 09 owns the adaptive scheduler and may replace this policy using accumulated attempt history.

## Privacy and language

Prior knowledge, recall text, confidence, corrections, transfer examples, and session position remain in authenticated encrypted local records. The core session performs no network operation and emits no telemetry. Interface language can change independently; pack content, answer language, and exact session position do not mutate, translate, or reorder.

The app uses the platform's native top destination control without a duplicate bottom bar. Session previous/skip actions live in a 44-point in-content strip, so navigation cannot overlap or cover the active task.
