# Decision 0003 — Phase 06 LearningPack import

Status: implemented, accepted on real iPad, and authorized for publication on 2026-07-20

## Contract

Adopt `Contracts/LearningPack/v1.schema.json` as a strict, versioned JSON contract. A document contains stable identifiers, an immutable positive revision, supported languages, a learning goal, sources, evidence, units, items, relationships, misconceptions, and a lowercase SHA-256 checksum. The checksum covers canonical sorted-key JSON after removal of the top-level `checksum` object.

Runtime validation intentionally repeats the security-relevant schema checks before preview: unknown or missing fields, unsupported versions, invalid identifiers or bounds, oversized files, broken evidence references, unsafe URL schemes, and checksum mismatches are rejected with a field path and repair action. Imported URLs are displayed as explicit links only; the importer performs no network fetch.

## Identity and revisions

The pair `packId` and `revision` is the immutable repository identity. Re-importing the same pair and checksum returns an idempotent duplicate result without a database transaction or write-journal entry. Reusing the pair with a different checksum is a conflict. A higher revision is inserted beside its predecessors.

Unit and item UUIDs are deterministic SHA-256 namespaced values that include pack ID, revision, record kind, and external ID. A newer revision therefore cannot overwrite records belonging to an earlier revision, and attempts linked to prior item UUIDs remain intact.

## Storage and interaction

Preview performs no persistence. Confirmed pack, unit, and item records are committed atomically to the existing encrypted SQLite store. Files/Share import uses the system document-opening route with JSON registration and security-scoped file access. Manual paste and fixed synthetic fixtures provide a deterministic test path. The Library groups immutable revisions by stable pack ID and exposes the latest state, units, sources, evidence, and complete revision history.

## Privacy boundary

The repository contains only schemas, code, documentation, and fixed synthetic fixtures. Personal packs, device databases, snapshots, and evidence are prohibited. Core import and inspection are offline; following a source link is an explicit external action.
