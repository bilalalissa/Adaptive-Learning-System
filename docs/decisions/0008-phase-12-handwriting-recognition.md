# Decision 0008 — Phase 12 handwriting recognition and approval

## Status

Approved by the developer on the real MPad on 2026-07-21 and authorized for publication with
`APPROVE AND PUBLISH PHASE 12`.

## Learning-language Auto Detect

Content, answer, and feedback language preferences each offer **Auto Detect**, English, and
Arabic. Interface language remains a separate explicit English/Arabic choice so automatic content
detection can never unexpectedly reverse or relocalize the app chrome. Auto Detect resolves the
first strong English or Arabic script locally for each relevant text block; neutral text falls back
to the surrounding content language and then English. Imported mixed-language content continues to
retain per-block direction even when an explicit learning-language preference is selected.

For handwriting, Auto Detect supplies both supported recognition languages to Vision, with an
explicit answer or content preference used as the first candidate when available. The resolved
concrete language—not the `auto` preference—is stored with each ink artifact. The feedback
preference is persisted and its local resolver is ready for the semantic feedback introduced in
Phase 13; current source/reference text retains its own language and interface labels retain the
interface language.

The new preference uses `auto`, `en`, and `ar` raw values. Existing `en` and `ar` settings and
encrypted `AppSettings` payloads therefore decode without a schema migration. Detection performs no
translation, content mutation, network request, or telemetry.

## Local-first recognition boundary

Handwriting recognition uses a replaceable `HandwritingRecognizer` protocol. The production
local provider uses Apple Vision `VNRecognizeTextRequest` revision 3 in accurate mode with language
correction and automatic language detection. It requests only the English and/or Arabic language
codes supported by the running OS. Ink previews are processed in memory on device. There is no
network recognizer, upload, telemetry event, or recognized-text log.

PencilKit previews can be transparent and much wider than they are tall. Before recognition, the
provider composites each preview onto an opaque white canvas, adds surrounding whitespace, scales
small writing up within a bounded 2048-pixel canvas, and retries with a grayscale high-contrast
variant. This preprocessing remains in memory and prevents the visible canvas background from
being lost when only the transparent drawing crop is passed to Vision.

`LocalFirstHandwritingRecognizer` invokes the Vision provider first and permanently retains a
manual self-assessment provider as the safe fallback. An invalid image, unsupported language, no
recognized text, provider error, low-quality candidate, drawing, or equation never invents an
answer. The learner can always continue by comparing the retained ink manually after the reference
answer is revealed through the existing confidence gate.

## Classification and approval gate

Every ink attempt is classified as text, equation, drawing, or not sure. The learner can correct
the classification. Vision may conservatively suggest equation when a candidate is dominated by
digits and mathematical operators. Drawing and equation ink is retained as ink and cannot be
approved as flattened text.

For text, the app displays at most five candidates and their provider confidence, lets the learner
select and edit a candidate, and requires an explicit **Approve text and continue** action. Provider
confidence is only a recognition signal; it is not semantic correctness or a learning score. The
reference answer remains unavailable throughout recognition and review. The state machine blocks
the confidence/assessment path until the event contains either an approved non-empty text decision
or an explicit manual-fallback decision.

## Persistence and deletion

Candidate text, candidate confidence, selected draft text, provider identifier, content type,
review status, approval time, native PencilKit data, and preview are stored inside the existing
AES-GCM protected record payload. The approved text and review decision are also copied to the
protected `PracticeEvent` so the learning record remains coherent if the separately retained ink
artifact is later deleted. No SQLite schema migration is required because these are optional JSON
payload fields; Phase 11 and older records decode with nil recognition-review fields.

Stroke edits invalidate earlier recognition immediately. Candidate edits and classification
changes join the existing coalesced encrypted checkpoint queue. Final approval/fallback, ink,
practice event, and session transition are committed in one repository transaction. A restored
Phase 11 ink draft must pass the new review gate before assessment, while already submitted legacy
history remains readable.

The retention controls delete native strokes and previews at their documented boundary. Deleting
the ink artifact does not erase the historical approved text from the learning event; that event is
still protected local learning data. A future whole-event deletion feature must remove both.

## Honest test boundary

Automated tests cover provider replacement, English/Arabic/mixed language routing, candidate and
confidence preservation, low-confidence/failure fallback, conservative equation suggestion,
editable approval, manual drawing fallback, state-machine blocking, legacy decoding, encrypted
recovery, plaintext absence, and ink-only deletion. Synthetic provider outputs test deterministic
workflow behavior, not handwriting accuracy. A local Vision integration regression also verifies
that a shallow transparent English preview produces the expected words after preprocessing. Actual
English, Arabic, mixed, equation, and drawing behavior was exercised with Apple Pencil on the real
MPad. The developer reported that all tested behavior worked except an initially missed legible
English sample. After opaque high-resolution preprocessing and contrast retry were added, the
corrected build was installed and the developer reported `PASS`. No formal accuracy percentage or
per-language sample count was collected, so recognition remains best-effort and the permanent
manual fallback remains required. Semantic grading remains Phase 13.
