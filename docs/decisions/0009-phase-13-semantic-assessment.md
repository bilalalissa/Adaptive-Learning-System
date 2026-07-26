# Decision 0009 — Phase 13 semantic assessment

## Status

Approved by the developer on the real MPad on 2026-07-22 and authorized for publication with
`APPROVE AND PUBLISH PHASE 13`.

## Attempt-before-assistance boundary

Semantic assessment is available only after the learner has committed a non-empty recall attempt
and pre-feedback confidence. The reference answer remains hidden until that gate is crossed. The
assessment augments the existing feedback step; it cannot submit an answer, choose the learner's
self-assessment, or advance the session. Manual self-assessment remains permanently available.

## Provider and result contract

Providers implement a replaceable asynchronous protocol and return a bounded structured result:
score, matched points, missing points, misconceptions, unsupported claims, feedback, correction,
evidence references, and provider confidence. The coordinator enforces a timeout and rejects
invalid ranges, contradictory points, oversized values, empty feedback/correction, and evidence
identifiers that were not supplied by the imported LearningPack rubric.

The shipped provider is deterministic and on-device. It compares normalized English or Arabic
concepts, known misconception claims, and the imported reference/evidence rubric. It is
conservative and educational; it does not claim general language-model understanding. Provider
confidence and the suggested rating are advisory. The learner's final incorrect, partial, or
correct selection remains authoritative, and a differing choice is explicitly stored as an
override.

## Graded hints

Hints are requested sequentially after an assessment. Level 1 reveals matched rubric points,
level 2 adds missing points, misconceptions, and unsupported claims, and level 3 reveals the
correction and permitted evidence references. The highest level is encrypted with the attempt and
also increments the existing hint-use behavior signal.

## Cloud and sensitive-content policy

The abstraction supports future cloud providers, but this build contains no cloud provider,
endpoint, credential, or network call. The default and always-available route is local. Settings
let the learner retain local-only behavior or require consent for every future cloud assessment.
Sensitive content defaults to local-only. A future cloud route must present provider and data-use
disclosure and obtain a fresh, provider-specific, expiring consent receipt for the assessment;
without it, routing fails closed to consent-required or local processing.

## Persistence and audit

Structured results, hint level, learner override, and policies use optional fields inside the
existing authenticated encrypted event/settings payloads. Phase 12 payloads decode with these
fields absent, so no destructive database migration is required. The result and active session
checkpoint commit atomically.

Audit metadata contains assessment/session/item/attempt identifiers, provider/version/route,
policy sensitivity, timestamps, validation version, optional consent-receipt identifier, and a
SHA-256 fingerprint derived only from those identifiers and policy values. It deliberately excludes
the prompt, learner response, reference answer, feedback, correction, and evidence text. There is
no telemetry or generic answer log.

## Verification boundary

Automated coverage includes English paraphrase, partial meaning, Arabic meaning, high-confidence
known misconception, unsupported claims, hallucinated evidence rejection, offline provider,
timeout, consent expiry/mismatch, sensitive local routing, attempt-before-assistance, sequential
hints, learner override, backward decoding, encrypted round trip, and permanent manual fallback.
These tests validate deterministic workflow and safety behavior, not broad AI accuracy. The final
candidate passed real-device acceptance on MPad before publication authorization was granted.
