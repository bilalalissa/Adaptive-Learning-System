import Foundation
import SQLite3

private let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

enum SQLiteStoreError: Error, Equatable {
  case openFailed(code: Int32, message: String)
  case prepareFailed(code: Int32, message: String)
  case bindFailed(code: Int32, message: String)
  case stepFailed(code: Int32, message: String)
  case backupFailed(code: Int32, message: String)
  case unsupportedSchemaVersion(Int)
  case missingRequiredValue
  case integrityCheckFailed(String)
  case snapshotDestinationExists
}

enum SQLiteBinding {
  case text(String)
  case integer(Int64)
  case real(Double)
  case blob(Data)
  case null
}

struct SQLiteRow {
  fileprivate let statement: OpaquePointer

  func text(at index: Int32) -> String? {
    guard sqlite3_column_type(statement, index) != SQLITE_NULL,
      let value = sqlite3_column_text(statement, index)
    else {
      return nil
    }
    let count = Int(sqlite3_column_bytes(statement, index))
    return String(decoding: UnsafeBufferPointer(start: value, count: count), as: UTF8.self)
  }

  func integer(at index: Int32) -> Int64 {
    sqlite3_column_int64(statement, index)
  }

  func real(at index: Int32) -> Double {
    sqlite3_column_double(statement, index)
  }

  func blob(at index: Int32) -> Data? {
    guard sqlite3_column_type(statement, index) != SQLITE_NULL else {
      return nil
    }
    let count = Int(sqlite3_column_bytes(statement, index))
    guard count > 0, let bytes = sqlite3_column_blob(statement, index) else {
      return Data()
    }
    return Data(bytes: bytes, count: count)
  }
}

final class SQLiteConnection {
  let databaseURL: URL
  private var handle: OpaquePointer?

  init(databaseURL: URL) throws {
    self.databaseURL = databaseURL

    var database: OpaquePointer?
    let flags = SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX
    let result = sqlite3_open_v2(databaseURL.path, &database, flags, nil)
    guard result == SQLITE_OK, let database else {
      let message = database.map { String(cString: sqlite3_errmsg($0)) } ?? "Unknown SQLite error"
      if let database {
        sqlite3_close_v2(database)
      }
      throw SQLiteStoreError.openFailed(code: result, message: message)
    }

    handle = database
    sqlite3_extended_result_codes(database, 1)
    sqlite3_busy_timeout(database, 5_000)
  }

  deinit {
    if let handle {
      sqlite3_close_v2(handle)
    }
  }

  func configureForProtectedLocalStorage() throws {
    try execute("PRAGMA foreign_keys = ON")
    try execute("PRAGMA journal_mode = WAL")
    try execute("PRAGMA synchronous = FULL")
    try execute("PRAGMA secure_delete = ON")
    try execute("PRAGMA temp_store = MEMORY")
    try execute("PRAGMA wal_autocheckpoint = 100")
    try execute("PRAGMA application_id = 1095529285")
  }

  func execute(_ sql: String, bindings: [SQLiteBinding] = []) throws {
    let statement = try prepare(sql)
    defer { sqlite3_finalize(statement) }
    try bind(bindings, to: statement)

    while true {
      let result = sqlite3_step(statement)
      if result == SQLITE_DONE {
        return
      }
      if result == SQLITE_ROW {
        continue
      }
      throw SQLiteStoreError.stepFailed(code: result, message: lastErrorMessage)
    }
  }

  func query(
    _ sql: String,
    bindings: [SQLiteBinding] = [],
    row: (SQLiteRow) throws -> Void
  ) throws {
    let statement = try prepare(sql)
    defer { sqlite3_finalize(statement) }
    try bind(bindings, to: statement)

    while true {
      let result = sqlite3_step(statement)
      switch result {
      case SQLITE_ROW:
        try row(SQLiteRow(statement: statement))
      case SQLITE_DONE:
        return
      default:
        throw SQLiteStoreError.stepFailed(code: result, message: lastErrorMessage)
      }
    }
  }

  func scalarInteger(_ sql: String, bindings: [SQLiteBinding] = []) throws -> Int64 {
    var result: Int64?
    try query(sql, bindings: bindings) { row in
      if result == nil {
        result = row.integer(at: 0)
      }
    }
    guard let result else {
      throw SQLiteStoreError.missingRequiredValue
    }
    return result
  }

  func scalarText(_ sql: String, bindings: [SQLiteBinding] = []) throws -> String {
    var result: String?
    try query(sql, bindings: bindings) { row in
      if result == nil {
        result = row.text(at: 0)
      }
    }
    guard let result else {
      throw SQLiteStoreError.missingRequiredValue
    }
    return result
  }

  func transaction<T>(_ body: () throws -> T) throws -> T {
    try execute("BEGIN IMMEDIATE")
    do {
      let result = try body()
      try execute("COMMIT")
      return result
    } catch {
      try? execute("ROLLBACK")
      throw error
    }
  }

  func checkpoint() throws {
    try execute("PRAGMA wal_checkpoint(FULL)")
  }

  func verifyIntegrity() throws {
    let result = try scalarText("PRAGMA integrity_check")
    guard result == "ok" else {
      throw SQLiteStoreError.integrityCheckFailed(result)
    }
  }

  func tableExists(_ tableName: String) throws -> Bool {
    try scalarInteger(
      "SELECT COUNT(*) FROM sqlite_master WHERE type = 'table' AND name = ?",
      bindings: [.text(tableName)]
    ) == 1
  }

  func backup(to destinationURL: URL) throws {
    try checkpoint()

    var destination: OpaquePointer?
    let openResult = sqlite3_open_v2(
      destinationURL.path,
      &destination,
      SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX,
      nil
    )
    guard openResult == SQLITE_OK, let destination else {
      let message =
        destination.map { String(cString: sqlite3_errmsg($0)) }
        ?? "Unknown SQLite backup destination error"
      if let destination {
        sqlite3_close_v2(destination)
      }
      throw SQLiteStoreError.backupFailed(code: openResult, message: message)
    }
    defer { sqlite3_close_v2(destination) }

    guard let source = handle,
      let backup = sqlite3_backup_init(destination, "main", source, "main")
    else {
      throw SQLiteStoreError.backupFailed(
        code: sqlite3_errcode(destination),
        message: String(cString: sqlite3_errmsg(destination))
      )
    }

    var stepResult: Int32
    repeat {
      stepResult = sqlite3_backup_step(backup, 64)
      if stepResult == SQLITE_BUSY || stepResult == SQLITE_LOCKED {
        sqlite3_sleep(10)
      }
    } while stepResult == SQLITE_OK || stepResult == SQLITE_BUSY || stepResult == SQLITE_LOCKED

    let finishResult = sqlite3_backup_finish(backup)
    guard stepResult == SQLITE_DONE, finishResult == SQLITE_OK else {
      let code = finishResult == SQLITE_OK ? stepResult : finishResult
      throw SQLiteStoreError.backupFailed(
        code: code,
        message: String(cString: sqlite3_errmsg(destination))
      )
    }
  }

  private func prepare(_ sql: String) throws -> OpaquePointer {
    guard let handle else {
      throw SQLiteStoreError.openFailed(code: SQLITE_MISUSE, message: "Database is closed")
    }

    var statement: OpaquePointer?
    let result = sqlite3_prepare_v2(handle, sql, -1, &statement, nil)
    guard result == SQLITE_OK, let statement else {
      throw SQLiteStoreError.prepareFailed(code: result, message: lastErrorMessage)
    }
    return statement
  }

  private func bind(_ bindings: [SQLiteBinding], to statement: OpaquePointer) throws {
    for (offset, binding) in bindings.enumerated() {
      let index = Int32(offset + 1)
      let result: Int32
      switch binding {
      case .text(let value):
        result = value.utf8CString.withUnsafeBufferPointer { buffer in
          sqlite3_bind_text(
            statement,
            index,
            buffer.baseAddress,
            Int32(buffer.count - 1),
            sqliteTransient
          )
        }
      case .integer(let value):
        result = sqlite3_bind_int64(statement, index, value)
      case .real(let value):
        result = sqlite3_bind_double(statement, index, value)
      case .blob(let value):
        result = value.withUnsafeBytes { bytes in
          sqlite3_bind_blob(
            statement, index, bytes.baseAddress, Int32(value.count), sqliteTransient)
        }
      case .null:
        result = sqlite3_bind_null(statement, index)
      }

      guard result == SQLITE_OK else {
        throw SQLiteStoreError.bindFailed(code: result, message: lastErrorMessage)
      }
    }
  }

  private var lastErrorMessage: String {
    guard let handle else { return "Database is closed" }
    return String(cString: sqlite3_errmsg(handle))
  }
}
