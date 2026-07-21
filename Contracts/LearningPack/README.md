# LearningPack v1 contract

`v1.schema.json` is the public, strict contract accepted by the Phase 06 importer. A pack carries stable pack, unit, item, source, evidence, relationship, and misconception identifiers. A revision is immutable after import.

`examples/phase06-english-v1.json` is a fixed synthetic pack for Files/Share acceptance testing. It contains no personal learning data.

## Checksum

The `checksum` object must use `sha256`. To calculate its lowercase hexadecimal `value`:

1. parse the complete JSON object;
2. remove the top-level `checksum` property;
3. serialize the remaining object as UTF-8 JSON with object keys sorted recursively and no insignificant whitespace;
4. calculate SHA-256 over those bytes.

Array order is meaningful and is not changed during canonicalization. Producers should emit only values allowed by the schema. The iPad importer independently validates the strict structure, semantic references, and checksum before showing a preview or writing anything.

## Revision behavior

- Re-importing the same `packId`, `revision`, and checksum is an idempotent duplicate with no database write.
- Reusing a `packId` and `revision` with different content is rejected as a revision conflict.
- A new revision is stored beside prior revisions. Existing items and practice attempts are never replaced or deleted.

## Evidence behavior

Every unit and item must reference at least one valid evidence record. Each evidence record must reference an existing source. Optional evidence URLs must use `http` or `https`; local paths and private file URLs are rejected.
