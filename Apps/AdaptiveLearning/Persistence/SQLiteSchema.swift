import Foundation

typealias SQLiteMigrationHook = @Sendable (Int) throws -> Void

enum SQLiteSchema {
  static let currentVersion = 2

  static func migrate(
    _ connection: SQLiteConnection,
    through targetVersion: Int = currentVersion,
    afterApplyingStep: SQLiteMigrationHook? = nil
  ) throws {
    let startingVersion = Int(try connection.scalarInteger("PRAGMA user_version"))
    guard startingVersion <= currentVersion,
      targetVersion >= startingVersion,
      targetVersion <= currentVersion
    else {
      throw SQLiteStoreError.unsupportedSchemaVersion(startingVersion)
    }

    guard startingVersion < targetVersion else { return }

    for version in (startingVersion + 1)...targetVersion {
      try connection.transaction {
        try apply(version: version, to: connection)
        try afterApplyingStep?(version)
        try connection.execute("PRAGMA user_version = \(version)")
      }
    }
  }

  private static func apply(version: Int, to connection: SQLiteConnection) throws {
    switch version {
    case 1:
      try createDomainTables(in: connection)
    case 2:
      try createWriteJournal(in: connection)
    default:
      throw SQLiteStoreError.unsupportedSchemaVersion(version)
    }
  }

  private static func createDomainTables(in connection: SQLiteConnection) throws {
    let statements = [
      """
      CREATE TABLE user_profiles (
        record_key TEXT PRIMARY KEY NOT NULL,
        updated_at REAL NOT NULL,
        payload BLOB NOT NULL
      )
      """,
      """
      CREATE TABLE learning_packs (
        record_key TEXT PRIMARY KEY NOT NULL,
        pack_id TEXT NOT NULL,
        revision INTEGER NOT NULL CHECK(revision > 0),
        updated_at REAL NOT NULL,
        payload BLOB NOT NULL,
        UNIQUE(pack_id, revision)
      )
      """,
      """
      CREATE TABLE learning_units (
        record_key TEXT PRIMARY KEY NOT NULL,
        pack_key TEXT NOT NULL,
        sort_order INTEGER NOT NULL CHECK(sort_order >= 0),
        updated_at REAL NOT NULL,
        payload BLOB NOT NULL,
        FOREIGN KEY(pack_key) REFERENCES learning_packs(record_key) ON DELETE CASCADE
      )
      """,
      "CREATE INDEX learning_units_pack_index ON learning_units(pack_key, sort_order)",
      """
      CREATE TABLE memory_items (
        record_key TEXT PRIMARY KEY NOT NULL,
        unit_key TEXT NOT NULL,
        updated_at REAL NOT NULL,
        payload BLOB NOT NULL,
        FOREIGN KEY(unit_key) REFERENCES learning_units(record_key) ON DELETE CASCADE
      )
      """,
      "CREATE INDEX memory_items_unit_index ON memory_items(unit_key, updated_at)",
      """
      CREATE TABLE session_records (
        record_key TEXT PRIMARY KEY NOT NULL,
        profile_key TEXT NOT NULL,
        status TEXT NOT NULL,
        updated_at REAL NOT NULL,
        payload BLOB NOT NULL,
        FOREIGN KEY(profile_key) REFERENCES user_profiles(record_key) ON DELETE CASCADE
      )
      """,
      "CREATE INDEX session_records_profile_index ON session_records(profile_key, updated_at)",
      """
      CREATE TABLE practice_events (
        record_key TEXT PRIMARY KEY NOT NULL,
        session_key TEXT NOT NULL,
        item_key TEXT NOT NULL,
        occurred_at REAL NOT NULL,
        payload BLOB NOT NULL,
        FOREIGN KEY(session_key) REFERENCES session_records(record_key) ON DELETE CASCADE,
        FOREIGN KEY(item_key) REFERENCES memory_items(record_key) ON DELETE CASCADE
      )
      """,
      "CREATE INDEX practice_events_session_index ON practice_events(session_key, occurred_at)",
      "CREATE INDEX practice_events_item_index ON practice_events(item_key, occurred_at)",
      """
      CREATE TABLE review_states (
        record_key TEXT PRIMARY KEY NOT NULL,
        item_key TEXT NOT NULL UNIQUE,
        due_at REAL NOT NULL,
        updated_at REAL NOT NULL,
        payload BLOB NOT NULL,
        FOREIGN KEY(item_key) REFERENCES memory_items(record_key) ON DELETE CASCADE
      )
      """,
      "CREATE INDEX review_states_due_index ON review_states(due_at)",
      """
      CREATE TABLE ink_artifacts (
        record_key TEXT PRIMARY KEY NOT NULL,
        item_key TEXT NOT NULL,
        session_key TEXT NOT NULL,
        updated_at REAL NOT NULL,
        payload BLOB NOT NULL,
        FOREIGN KEY(item_key) REFERENCES memory_items(record_key) ON DELETE CASCADE,
        FOREIGN KEY(session_key) REFERENCES session_records(record_key) ON DELETE CASCADE
      )
      """,
      "CREATE INDEX ink_artifacts_item_index ON ink_artifacts(item_key, updated_at)",
      """
      CREATE TABLE app_settings (
        record_key TEXT PRIMARY KEY NOT NULL,
        updated_at REAL NOT NULL,
        payload BLOB NOT NULL
      )
      """,
      """
      CREATE TABLE session_autosaves (
        session_key TEXT PRIMARY KEY NOT NULL,
        updated_at REAL NOT NULL,
        payload BLOB NOT NULL,
        FOREIGN KEY(session_key) REFERENCES session_records(record_key) ON DELETE CASCADE
      )
      """,
      "CREATE INDEX session_autosaves_updated_index ON session_autosaves(updated_at DESC)",
    ]

    for statement in statements {
      try connection.execute(statement)
    }
  }

  private static func createWriteJournal(in connection: SQLiteConnection) throws {
    try connection.execute(
      """
      CREATE TABLE write_journal (
        generation INTEGER PRIMARY KEY AUTOINCREMENT,
        committed_at REAL NOT NULL,
        operation TEXT NOT NULL CHECK(length(operation) BETWEEN 1 AND 64)
      )
      """
    )
    try connection.execute(
      """
      CREATE TABLE store_metadata (
        key TEXT PRIMARY KEY NOT NULL,
        value TEXT NOT NULL
      )
      """
    )
    try connection.execute(
      "INSERT INTO store_metadata(key, value) VALUES('schema_strategy', 'forward-only-transactional-v1')"
    )
  }
}
