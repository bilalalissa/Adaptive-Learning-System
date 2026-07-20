# Decision 0002 — Phase 05 local persistence

Status: implemented, accepted on real iPad, and authorized for publication on 2026-07-20

## Decision

Use the system SQLite library for a normalized, versioned local store. Keep identifiers and the minimum relationship, ordering, status, and timestamp columns required for offline queries in SQLite. Encode each complete domain record as JSON and seal it independently with AES-GCM. Authenticate the table name and record key as associated data so encrypted payloads cannot be moved between records undetected.

Generate a dedicated 256-bit record key with Apple's secure random API and store it in Keychain as `WhenUnlockedThisDeviceOnly`, non-synchronizing data. Keep the database, WAL sidecars, ink, and test snapshots inside an `NSFileProtectionComplete` directory.

## Transaction and recovery strategy

- Enable foreign keys, WAL, full synchronous commits, secure deletion, integrity checks, and a busy timeout.
- Treat every repository mutation as a transaction and append its committed operation to the write journal in the same transaction.
- Save the session record, its new events, and its resume checkpoint atomically. A simulated interruption before commit must preserve the previous checkpoint and exclude the new event.
- Remove autosave state only when a session completes, is abandoned, or is explicitly deleted.
- Export consistent local recovery snapshots through SQLite's online backup API. Snapshots retain encrypted payloads and complete file protection.

## Migration and rollback strategy

Migrations are forward-only and applied one version at a time inside an immediate transaction. The schema version changes only at the end of a successful step. If a step fails or execution is interrupted, SQLite rolls back its DDL and leaves the preceding version usable. The app does not attempt an in-place downgrade. Recovery from an incompatible future schema requires a compatible app build or an explicitly created protected snapshot; it must never silently discard data.

## Privacy boundary

The behavior metadata type contains input mode, latency, hint count, attempt number, and reveal state only. Answer text is a separate protected field. No generic metadata dictionary is accepted. Public tests and the in-app verification surface use fixed synthetic fixtures only.
