import Foundation

enum LearningRepositoryError: Error, Equatable {
  case invalidRelationship
  case checkpointEventBelongsToAnotherSession
  case checkpointReviewBelongsToAnotherItem
  case checkpointInkBelongsToAnotherAttempt
  case staleSessionCheckpoint
  case learningPackRevisionConflict(packID: String, revision: Int)
}

actor SQLiteLearningRepository: LearningRepository {
  private enum Table: String {
    case userProfiles = "user_profiles"
    case learningPacks = "learning_packs"
    case learningUnits = "learning_units"
    case memoryItems = "memory_items"
    case sessionRecords = "session_records"
    case practiceEvents = "practice_events"
    case reviewStates = "review_states"
    case inkArtifacts = "ink_artifacts"
    case appSettings = "app_settings"
    case sessionAutosaves = "session_autosaves"
  }

  let databaseURL: URL
  private let connection: SQLiteConnection
  private let codec: EncryptedRecordCodec
  private let schemaVersionAtOpen: Int
  private let fileManager: FileManager

  init(
    databaseURL: URL,
    keyData: Data,
    schemaTargetVersion: Int = SQLiteSchema.currentVersion,
    migrationHook: SQLiteMigrationHook? = nil,
    fileManager: FileManager = .default
  ) throws {
    self.databaseURL = databaseURL
    self.fileManager = fileManager

    try fileManager.createDirectory(
      at: databaseURL.deletingLastPathComponent(),
      withIntermediateDirectories: true
    )

    let connection = try SQLiteConnection(databaseURL: databaseURL)
    try connection.configureForProtectedLocalStorage()
    try SQLiteSchema.migrate(
      connection,
      through: schemaTargetVersion,
      afterApplyingStep: migrationHook
    )
    try connection.verifyIntegrity()

    self.connection = connection
    codec = try EncryptedRecordCodec(keyData: keyData)
    schemaVersionAtOpen = Int(try connection.scalarInteger("PRAGMA user_version"))

    try Self.applyCompleteFileProtection(to: databaseURL, fileManager: fileManager)
  }

  func schemaVersion() -> Int {
    schemaVersionAtOpen
  }

  func verifyDatabaseIntegrity() throws {
    try connection.verifyIntegrity()
  }

  func writeGeneration() throws -> Int {
    guard schemaVersionAtOpen >= 2 else { return 0 }
    return Int(try connection.scalarInteger("SELECT COUNT(*) FROM write_journal"))
  }

  // MARK: - User profiles

  func saveUserProfile(_ profile: UserProfile) async throws {
    try write(operation: "save_user_profile") {
      try upsert(
        table: .userProfiles,
        recordKey: profile.id.uuidString,
        updatedAt: profile.updatedAt,
        value: profile,
        sql: """
          INSERT INTO user_profiles(record_key, updated_at, payload)
          VALUES(?, ?, ?)
          ON CONFLICT(record_key) DO UPDATE SET
            updated_at = excluded.updated_at,
            payload = excluded.payload
          """
      )
    }
  }

  func userProfile(id: UUID) async throws -> UserProfile? {
    try fetchOne(
      UserProfile.self,
      table: .userProfiles,
      sql: "SELECT record_key, payload FROM user_profiles WHERE record_key = ?",
      bindings: [.text(id.uuidString)]
    )
  }

  func allUserProfiles() async throws -> [UserProfile] {
    try fetchMany(
      UserProfile.self,
      table: .userProfiles,
      sql: "SELECT record_key, payload FROM user_profiles ORDER BY updated_at DESC"
    )
  }

  func deleteUserProfile(id: UUID) async throws {
    try delete(table: .userProfiles, recordKey: id.uuidString, operation: "delete_user_profile")
  }

  // MARK: - Learning packs

  func saveLearningPack(_ pack: LearningPack) async throws {
    try pack.validate()
    try write(operation: "save_learning_pack") {
      try upsertLearningPack(pack)
    }
  }

  func learningPack(packID: String, revision: Int) async throws -> LearningPack? {
    let key = LearningPackRevisionID(packID: packID, revision: revision).persistenceKey
    return try fetchOne(
      LearningPack.self,
      table: .learningPacks,
      sql: "SELECT record_key, payload FROM learning_packs WHERE record_key = ?",
      bindings: [.text(key)]
    )
  }

  func allLearningPacks() async throws -> [LearningPack] {
    try fetchMany(
      LearningPack.self,
      table: .learningPacks,
      sql: "SELECT record_key, payload FROM learning_packs ORDER BY pack_id, revision DESC"
    )
  }

  func learningPackRevisions(packID: String) async throws -> [LearningPack] {
    try fetchMany(
      LearningPack.self,
      table: .learningPacks,
      sql: "SELECT record_key, payload FROM learning_packs WHERE pack_id = ? ORDER BY revision",
      bindings: [.text(packID)]
    )
  }

  func importLearningPackRevision(
    _ aggregate: LearningPackImportAggregate
  ) async throws -> LearningPackStoredImportOutcome {
    try aggregate.pack.validate()
    let unitIDs = Set(aggregate.units.map(\.id))
    guard
      aggregate.units.allSatisfy({
        $0.packID == aggregate.pack.packID && $0.packRevision == aggregate.pack.revision
      }), aggregate.items.allSatisfy({ unitIDs.contains($0.unitID) })
    else {
      throw LearningRepositoryError.invalidRelationship
    }
    for unit in aggregate.units {
      try unit.validate()
    }
    for item in aggregate.items {
      try item.validate()
    }

    if let existing = try fetchOne(
      LearningPack.self,
      table: .learningPacks,
      sql: "SELECT record_key, payload FROM learning_packs WHERE record_key = ?",
      bindings: [.text(aggregate.pack.id.persistenceKey)]
    ) {
      if existing.importedDocument?.checksum == aggregate.pack.importedDocument?.checksum {
        return .duplicate
      }
      throw LearningRepositoryError.learningPackRevisionConflict(
        packID: aggregate.pack.packID,
        revision: aggregate.pack.revision
      )
    }

    return try write(operation: "import_learning_pack") {
      try upsertLearningPack(aggregate.pack)
      for unit in aggregate.units {
        try upsertLearningUnit(unit)
      }
      for item in aggregate.items {
        try upsertMemoryItem(item)
      }
      return .imported
    }
  }

  func deleteLearningPack(packID: String, revision: Int) async throws {
    let key = LearningPackRevisionID(packID: packID, revision: revision).persistenceKey
    try delete(table: .learningPacks, recordKey: key, operation: "delete_learning_pack")
  }

  // MARK: - Learning units

  func saveLearningUnit(_ unit: LearningUnit) async throws {
    try unit.validate()
    try write(operation: "save_learning_unit") {
      try upsertLearningUnit(unit)
    }
  }

  func learningUnit(id: UUID) async throws -> LearningUnit? {
    try fetchOne(
      LearningUnit.self,
      table: .learningUnits,
      sql: "SELECT record_key, payload FROM learning_units WHERE record_key = ?",
      bindings: [.text(id.uuidString)]
    )
  }

  func learningUnits(packID: String, revision: Int) async throws -> [LearningUnit] {
    let packKey = LearningPackRevisionID(packID: packID, revision: revision).persistenceKey
    return try fetchMany(
      LearningUnit.self,
      table: .learningUnits,
      sql: "SELECT record_key, payload FROM learning_units WHERE pack_key = ? ORDER BY sort_order",
      bindings: [.text(packKey)]
    )
  }

  func deleteLearningUnit(id: UUID) async throws {
    try delete(table: .learningUnits, recordKey: id.uuidString, operation: "delete_learning_unit")
  }

  // MARK: - Memory items

  func saveMemoryItem(_ item: MemoryItem) async throws {
    try item.validate()
    try write(operation: "save_memory_item") {
      try upsertMemoryItem(item)
    }
  }

  func memoryItem(id: UUID) async throws -> MemoryItem? {
    try fetchOne(
      MemoryItem.self,
      table: .memoryItems,
      sql: "SELECT record_key, payload FROM memory_items WHERE record_key = ?",
      bindings: [.text(id.uuidString)]
    )
  }

  func memoryItems(unitID: UUID) async throws -> [MemoryItem] {
    try fetchMany(
      MemoryItem.self,
      table: .memoryItems,
      sql: "SELECT record_key, payload FROM memory_items WHERE unit_key = ? ORDER BY updated_at",
      bindings: [.text(unitID.uuidString)]
    )
  }

  func deleteMemoryItem(id: UUID) async throws {
    try delete(table: .memoryItems, recordKey: id.uuidString, operation: "delete_memory_item")
  }

  // MARK: - Sessions

  func saveSessionRecord(_ session: SessionRecord) async throws {
    try session.validate()
    try write(operation: "save_session_record") {
      try upsertSessionRecord(session)
    }
  }

  func sessionRecord(id: UUID) async throws -> SessionRecord? {
    return try fetchOne(
      SessionRecord.self,
      table: .sessionRecords,
      sql: "SELECT record_key, payload FROM session_records WHERE record_key = ?",
      bindings: [.text(id.uuidString)]
    )
  }

  func sessionRecords(profileID: UUID) async throws -> [SessionRecord] {
    try fetchMany(
      SessionRecord.self,
      table: .sessionRecords,
      sql:
        "SELECT record_key, payload FROM session_records WHERE profile_key = ? ORDER BY updated_at DESC",
      bindings: [.text(profileID.uuidString)]
    )
  }

  func deleteSessionRecord(id: UUID) async throws {
    try delete(table: .sessionRecords, recordKey: id.uuidString, operation: "delete_session_record")
  }

  // MARK: - Practice events

  func savePracticeEvent(_ event: PracticeEvent) async throws {
    try event.validate()
    try write(operation: "save_practice_event") {
      try upsertPracticeEvent(event)
    }
  }

  func practiceEvent(id: UUID) async throws -> PracticeEvent? {
    try fetchOne(
      PracticeEvent.self,
      table: .practiceEvents,
      sql: "SELECT record_key, payload FROM practice_events WHERE record_key = ?",
      bindings: [.text(id.uuidString)]
    )
  }

  func practiceEvents(sessionID: UUID) async throws -> [PracticeEvent] {
    try fetchMany(
      PracticeEvent.self,
      table: .practiceEvents,
      sql:
        "SELECT record_key, payload FROM practice_events WHERE session_key = ? ORDER BY occurred_at",
      bindings: [.text(sessionID.uuidString)]
    )
  }

  func practiceEvents(memoryItemID: UUID) async throws -> [PracticeEvent] {
    try fetchMany(
      PracticeEvent.self,
      table: .practiceEvents,
      sql:
        "SELECT record_key, payload FROM practice_events WHERE item_key = ? ORDER BY occurred_at",
      bindings: [.text(memoryItemID.uuidString)]
    )
  }

  func deletePracticeEvent(id: UUID) async throws {
    try delete(table: .practiceEvents, recordKey: id.uuidString, operation: "delete_practice_event")
  }

  // MARK: - Review state

  func saveReviewState(_ state: ReviewState) async throws {
    try state.validate()
    try write(operation: "save_review_state") {
      try upsertReviewState(state)
    }
  }

  func reviewState(id: UUID) async throws -> ReviewState? {
    try fetchOne(
      ReviewState.self,
      table: .reviewStates,
      sql: "SELECT record_key, payload FROM review_states WHERE record_key = ?",
      bindings: [.text(id.uuidString)]
    )
  }

  func reviewState(memoryItemID: UUID) async throws -> ReviewState? {
    try fetchOne(
      ReviewState.self,
      table: .reviewStates,
      sql: "SELECT record_key, payload FROM review_states WHERE item_key = ?",
      bindings: [.text(memoryItemID.uuidString)]
    )
  }

  func reviewStates(dueBefore date: Date) async throws -> [ReviewState] {
    try fetchMany(
      ReviewState.self,
      table: .reviewStates,
      sql: "SELECT record_key, payload FROM review_states WHERE due_at <= ? ORDER BY due_at",
      bindings: [.real(date.timeIntervalSince1970)]
    )
  }

  func deleteReviewState(id: UUID) async throws {
    try delete(table: .reviewStates, recordKey: id.uuidString, operation: "delete_review_state")
  }

  // MARK: - Ink artifacts

  func saveInkArtifact(_ artifact: InkArtifact) async throws {
    try artifact.validate()
    try write(operation: "save_ink_artifact") {
      try upsertInkArtifact(artifact)
    }
  }

  func inkArtifact(id: UUID) async throws -> InkArtifact? {
    try fetchOne(
      InkArtifact.self,
      table: .inkArtifacts,
      sql: "SELECT record_key, payload FROM ink_artifacts WHERE record_key = ?",
      bindings: [.text(id.uuidString)]
    )
  }

  func inkArtifacts(memoryItemID: UUID) async throws -> [InkArtifact] {
    try fetchMany(
      InkArtifact.self,
      table: .inkArtifacts,
      sql: "SELECT record_key, payload FROM ink_artifacts WHERE item_key = ? ORDER BY updated_at",
      bindings: [.text(memoryItemID.uuidString)]
    )
  }

  func inkArtifacts(sessionID: UUID) async throws -> [InkArtifact] {
    try fetchMany(
      InkArtifact.self,
      table: .inkArtifacts,
      sql:
        "SELECT record_key, payload FROM ink_artifacts WHERE session_key = ? ORDER BY updated_at",
      bindings: [.text(sessionID.uuidString)]
    )
  }

  func deleteInkArtifact(id: UUID) async throws {
    try delete(table: .inkArtifacts, recordKey: id.uuidString, operation: "delete_ink_artifact")
  }

  // MARK: - App settings

  func saveAppSettings(_ settings: AppSettings) async throws {
    try settings.validate()
    try write(operation: "save_app_settings") {
      try upsert(
        table: .appSettings,
        recordKey: settings.id,
        updatedAt: settings.updatedAt,
        value: settings,
        sql: """
          INSERT INTO app_settings(record_key, updated_at, payload)
          VALUES(?, ?, ?)
          ON CONFLICT(record_key) DO UPDATE SET
            updated_at = excluded.updated_at,
            payload = excluded.payload
          """
      )
    }
  }

  func appSettings(id: String) async throws -> AppSettings? {
    try fetchOne(
      AppSettings.self,
      table: .appSettings,
      sql: "SELECT record_key, payload FROM app_settings WHERE record_key = ?",
      bindings: [.text(id)]
    )
  }

  func deleteAppSettings(id: String) async throws {
    try delete(table: .appSettings, recordKey: id, operation: "delete_app_settings")
  }

  // MARK: - Transactional autosave and recovery

  func saveSessionCheckpoint(
    _ session: SessionRecord,
    events: [PracticeEvent]
  ) async throws {
    try saveSessionCheckpoint(
      session,
      events: events,
      reviewStates: [],
      inkArtifacts: [],
      deletingInkArtifactIDs: [],
      beforeCommit: nil
    )
  }

  func saveSessionCheckpoint(
    _ session: SessionRecord,
    events: [PracticeEvent],
    reviewStates: [ReviewState]
  ) async throws {
    try saveSessionCheckpoint(
      session,
      events: events,
      reviewStates: reviewStates,
      inkArtifacts: [],
      deletingInkArtifactIDs: [],
      beforeCommit: nil
    )
  }

  func saveSessionCheckpoint(
    _ session: SessionRecord,
    events: [PracticeEvent],
    reviewStates: [ReviewState],
    inkArtifacts: [InkArtifact],
    deletingInkArtifactIDs: [UUID]
  ) async throws {
    try saveSessionCheckpoint(
      session,
      events: events,
      reviewStates: reviewStates,
      inkArtifacts: inkArtifacts,
      deletingInkArtifactIDs: deletingInkArtifactIDs,
      beforeCommit: nil
    )
  }

  func saveSessionCheckpointForTesting(
    _ session: SessionRecord,
    events: [PracticeEvent],
    beforeCommit: @escaping @Sendable () throws -> Void
  ) throws {
    try saveSessionCheckpoint(
      session,
      events: events,
      reviewStates: [],
      inkArtifacts: [],
      deletingInkArtifactIDs: [],
      beforeCommit: beforeCommit
    )
  }

  func saveSessionCheckpointForTesting(
    _ session: SessionRecord,
    events: [PracticeEvent],
    reviewStates: [ReviewState],
    beforeCommit: @escaping @Sendable () throws -> Void
  ) throws {
    try saveSessionCheckpoint(
      session,
      events: events,
      reviewStates: reviewStates,
      inkArtifacts: [],
      deletingInkArtifactIDs: [],
      beforeCommit: beforeCommit
    )
  }

  func recoverMostRecentSession() async throws -> SessionRecord? {
    try await recoverMostRecentSession(excludingSessionID: nil)
  }

  func recoverMostRecentSession(excludingSessionID: UUID?) async throws -> SessionRecord? {
    if let excludingSessionID {
      return try fetchOne(
        SessionRecord.self,
        table: .sessionAutosaves,
        sql:
          "SELECT session_key, payload FROM session_autosaves WHERE session_key != ? ORDER BY updated_at DESC LIMIT 1",
        bindings: [.text(excludingSessionID.uuidString)]
      )
    }
    return try fetchOne(
      SessionRecord.self,
      table: .sessionAutosaves,
      sql: "SELECT session_key, payload FROM session_autosaves ORDER BY updated_at DESC LIMIT 1"
    )
  }

  func clearSessionCheckpoint(sessionID: UUID) async throws {
    try write(operation: "clear_session_checkpoint") {
      try connection.execute(
        "DELETE FROM session_autosaves WHERE session_key = ?",
        bindings: [.text(sessionID.uuidString)]
      )
    }
  }

  // MARK: - Snapshot export

  func exportSnapshot(to destinationURL: URL) async throws {
    guard !fileManager.fileExists(atPath: destinationURL.path) else {
      throw SQLiteStoreError.snapshotDestinationExists
    }
    try fileManager.createDirectory(
      at: destinationURL.deletingLastPathComponent(),
      withIntermediateDirectories: true
    )
    try connection.backup(to: destinationURL)
    try Self.applyCompleteFileProtection(to: destinationURL, fileManager: fileManager)
  }

  // MARK: - Portable user data

  func makePortableArchive(scope: PortableArchiveScope) async throws -> PortableLearningArchive {
    let syntheticProfileID = UUID(
      uuidString: "05050000-0000-4000-8000-000000000001"
    )!
    let syntheticSessionID = UUID(
      uuidString: "05050000-0000-4000-8000-000000000002"
    )!
    let allProfiles = try fetchMany(
      UserProfile.self,
      table: .userProfiles,
      sql: "SELECT record_key, payload FROM user_profiles ORDER BY updated_at"
    ).filter { $0.id != syntheticProfileID }
    let allPacks = try await allLearningPacks()
    let allUnits = try fetchMany(
      LearningUnit.self,
      table: .learningUnits,
      sql: "SELECT record_key, payload FROM learning_units ORDER BY pack_key, sort_order"
    )
    let allItems = try fetchMany(
      MemoryItem.self,
      table: .memoryItems,
      sql: "SELECT record_key, payload FROM memory_items ORDER BY unit_key, updated_at"
    )
    let allSessions = try fetchMany(
      SessionRecord.self,
      table: .sessionRecords,
      sql: "SELECT record_key, payload FROM session_records ORDER BY updated_at"
    ).filter { $0.id != syntheticSessionID }
    let exportedSessionIDs = Set(allSessions.map(\.id))
    let allEvents = try fetchMany(
      PracticeEvent.self,
      table: .practiceEvents,
      sql: "SELECT record_key, payload FROM practice_events ORDER BY occurred_at"
    ).filter { exportedSessionIDs.contains($0.sessionID) }
    let exportedEventIDs = Set(allEvents.map(\.id))
    let allReviews = try fetchMany(
      ReviewState.self,
      table: .reviewStates,
      sql: "SELECT record_key, payload FROM review_states ORDER BY due_at"
    ).filter {
      $0.lastPracticeEventID == nil || exportedEventIDs.contains($0.lastPracticeEventID!)
    }
    let allInk = try fetchMany(
      InkArtifact.self,
      table: .inkArtifacts,
      sql: "SELECT record_key, payload FROM ink_artifacts ORDER BY updated_at"
    ).filter { exportedSessionIDs.contains($0.sessionID) }
    let allSettings = try fetchMany(
      AppSettings.self,
      table: .appSettings,
      sql: "SELECT record_key, payload FROM app_settings ORDER BY updated_at"
    ).filter { $0.id == "current" }
    let allCheckpoints = try fetchMany(
      SessionRecord.self,
      table: .sessionAutosaves,
      sql: "SELECT session_key, payload FROM session_autosaves ORDER BY updated_at"
    ).filter { exportedSessionIDs.contains($0.id) }

    let contentPayload = PortableLearningArchivePayload(
      userProfiles: [],
      learningPacks: allPacks,
      learningUnits: allUnits,
      memoryItems: allItems,
      sessionRecords: [],
      practiceEvents: [],
      reviewStates: [],
      inkArtifacts: [],
      appSettings: [],
      sessionCheckpoints: []
    )
    let payload: PortableLearningArchivePayload
    switch scope {
    case .all:
      payload = PortableLearningArchivePayload(
        userProfiles: allProfiles,
        learningPacks: allPacks,
        learningUnits: allUnits,
        memoryItems: allItems,
        sessionRecords: allSessions,
        practiceEvents: allEvents,
        reviewStates: allReviews,
        inkArtifacts: allInk,
        appSettings: allSettings,
        sessionCheckpoints: allCheckpoints
      )
    case .learningContent:
      payload = contentPayload
    case .learningHistory:
      // Prompts and local reference answers are included so exported attempts
      // remain intelligible without consulting a separate pack file.
      payload = PortableLearningArchivePayload(
        userProfiles: allProfiles,
        learningPacks: allPacks,
        learningUnits: allUnits,
        memoryItems: allItems,
        sessionRecords: allSessions,
        practiceEvents: allEvents,
        reviewStates: allReviews,
        inkArtifacts: allInk,
        appSettings: [],
        sessionCheckpoints: allCheckpoints
      )
    case .settings:
      payload = PortableLearningArchivePayload(
        userProfiles: [],
        learningPacks: [],
        learningUnits: [],
        memoryItems: [],
        sessionRecords: [],
        practiceEvents: [],
        reviewStates: [],
        inkArtifacts: [],
        appSettings: allSettings,
        sessionCheckpoints: []
      )
    }

    return try PortableLearningArchive(
      sourceSchemaVersion: schemaVersionAtOpen,
      scope: scope,
      payload: payload
    )
  }

  func restoreCompletePortableArchive(_ archive: PortableLearningArchive) async throws {
    try restoreCompletePortableArchive(archive, beforeCommit: nil)
  }

  func restoreCompletePortableArchiveForTesting(
    _ archive: PortableLearningArchive,
    beforeCommit: @escaping @Sendable () throws -> Void
  ) throws {
    try restoreCompletePortableArchive(archive, beforeCommit: beforeCommit)
  }

  func localDataSummary() async throws -> LocalDataSummary {
    func count(_ table: String) throws -> Int {
      Int(try connection.scalarInteger("SELECT COUNT(*) FROM \(table)"))
    }
    let relatedURLs = [
      databaseURL,
      URL(fileURLWithPath: databaseURL.path + "-wal"),
      URL(fileURLWithPath: databaseURL.path + "-shm"),
    ]
    let approximateStoreBytes = relatedURLs.reduce(into: 0) { total, url in
      guard
        let attributes = try? fileManager.attributesOfItem(atPath: url.path),
        let size = attributes[.size] as? NSNumber
      else {
        return
      }
      total += size.intValue
    }
    return try LocalDataSummary(
      userProfileCount: count(Table.userProfiles.rawValue),
      learningPackCount: count(Table.learningPacks.rawValue),
      learningUnitCount: count(Table.learningUnits.rawValue),
      memoryItemCount: count(Table.memoryItems.rawValue),
      sessionCount: count(Table.sessionRecords.rawValue),
      practiceEventCount: count(Table.practiceEvents.rawValue),
      reviewStateCount: count(Table.reviewStates.rawValue),
      inkArtifactCount: count(Table.inkArtifacts.rawValue),
      appSettingsCount: count(Table.appSettings.rawValue),
      sessionCheckpointCount: count(Table.sessionAutosaves.rawValue),
      approximateStoreBytes: approximateStoreBytes
    )
  }

  func deleteLocalData(scope: LocalDataDeletionScope) async throws {
    try write(operation: "delete_local_data") {
      switch scope {
      case .learningHistory:
        try connection.execute("DELETE FROM session_records")
        try connection.execute("DELETE FROM review_states")
      case .learningContentAndHistory:
        try connection.execute("DELETE FROM session_records")
        try connection.execute("DELETE FROM learning_packs")
      case .allLearningData:
        try connection.execute("DELETE FROM user_profiles")
        try connection.execute("DELETE FROM learning_packs")
        try connection.execute("DELETE FROM app_settings")
      }
    }
  }

  func deleteLearningPackAndHistory(packID: String, revision: Int) async throws {
    let packKey = LearningPackRevisionID(packID: packID, revision: revision).persistenceKey
    let sessions = try fetchMany(
      SessionRecord.self,
      table: .sessionRecords,
      sql: "SELECT record_key, payload FROM session_records"
    ).filter { $0.packID == packID && $0.packRevision == revision }

    try write(operation: "delete_pack_and_history") {
      for session in sessions {
        try connection.execute(
          "DELETE FROM session_records WHERE record_key = ?",
          bindings: [.text(session.id.uuidString)]
        )
      }
      try connection.execute(
        "DELETE FROM learning_packs WHERE record_key = ?",
        bindings: [.text(packKey)]
      )
    }
  }

  func deleteLearningUnitAndHistory(
    unitID: UUID,
    packID: String,
    revision: Int
  ) async throws {
    let packKey = LearningPackRevisionID(packID: packID, revision: revision).persistenceKey
    guard
      var pack = try fetchOne(
        LearningPack.self,
        table: .learningPacks,
        sql: "SELECT record_key, payload FROM learning_packs WHERE record_key = ?",
        bindings: [.text(packKey)]
      )
    else {
      throw SQLiteStoreError.missingRequiredValue
    }
    guard
      try connection.scalarInteger(
        "SELECT COUNT(*) FROM learning_units WHERE record_key = ? AND pack_key = ?",
        bindings: [.text(unitID.uuidString), .text(packKey)]
      ) == 1
    else {
      throw SQLiteStoreError.missingRequiredValue
    }
    let remainingUnitCount = try connection.scalarInteger(
      "SELECT COUNT(*) FROM learning_units WHERE pack_key = ? AND record_key != ?",
      bindings: [.text(packKey), .text(unitID.uuidString)]
    )
    if let document = pack.importedDocument {
      guard
        let externalUnitID = document.units.first(where: {
          LearningPackStableIdentifier.uuid(
            packID: packID,
            revision: revision,
            kind: "unit",
            externalID: $0.id
          ) == unitID
        })?.id
      else {
        throw LearningRepositoryError.invalidRelationship
      }
      pack.importedDocument = try document.removingUnit(withID: externalUnitID)
      pack.updatedAt = Date()
      try pack.validate()
    }
    let removedItemIDs = Set(
      try fetchMany(
        MemoryItem.self,
        table: .memoryItems,
        sql: "SELECT record_key, payload FROM memory_items WHERE unit_key = ?",
        bindings: [.text(unitID.uuidString)]
      ).map(\.id)
    )
    let sessions = try fetchMany(
      SessionRecord.self,
      table: .sessionRecords,
      sql: "SELECT record_key, payload FROM session_records"
    ).filter { session in
      session.plannedItemIDs.contains { removedItemIDs.contains($0) }
    }

    try write(operation: "delete_topic_and_history") {
      for var session in sessions {
        let boundedIndex = min(session.currentItemIndex, session.plannedItemIDs.count)
        let retainedCompletedPrefixCount = session.plannedItemIDs
          .prefix(boundedIndex)
          .filter { !removedItemIDs.contains($0) }
          .count
        session.plannedItemIDs.removeAll { removedItemIDs.contains($0) }
        if session.plannedItemIDs.isEmpty {
          try connection.execute(
            "DELETE FROM session_records WHERE record_key = ?",
            bindings: [.text(session.id.uuidString)]
          )
        } else {
          session.currentItemIndex = retainedCompletedPrefixCount
          session.resumeToken = UUID()
          session.updatedAt = Date()
          try session.validate()
          try upsertSessionRecord(session)
          try connection.execute(
            "DELETE FROM session_autosaves WHERE session_key = ?",
            bindings: [.text(session.id.uuidString)]
          )
        }
      }
      try connection.execute(
        "DELETE FROM learning_units WHERE record_key = ?",
        bindings: [.text(unitID.uuidString)]
      )
      if remainingUnitCount == 0 {
        try connection.execute(
          "DELETE FROM learning_packs WHERE record_key = ?",
          bindings: [.text(packKey)]
        )
      } else if pack.importedDocument != nil {
        try upsertLearningPack(pack)
      }
    }
  }

  // MARK: - Private helpers

  private func restoreCompletePortableArchive(
    _ archive: PortableLearningArchive,
    beforeCommit: (@Sendable () throws -> Void)?
  ) throws {
    try archive.validate()
    guard archive.scope == .all else {
      throw PortableArchiveError.fullRestoreRequiresCompleteArchive
    }

    try write(operation: "restore_portable_archive") {
      try connection.execute("DELETE FROM user_profiles")
      try connection.execute("DELETE FROM learning_packs")
      try connection.execute("DELETE FROM app_settings")

      for profile in archive.payload.userProfiles {
        try upsertUserProfile(profile)
      }
      for pack in archive.payload.learningPacks {
        try upsertLearningPack(pack)
      }
      for unit in archive.payload.learningUnits {
        try upsertLearningUnit(unit)
      }
      for item in archive.payload.memoryItems {
        try upsertMemoryItem(item)
      }
      for session in archive.payload.sessionRecords {
        try upsertSessionRecord(session)
      }
      for event in archive.payload.practiceEvents {
        try upsertPracticeEvent(event)
      }
      for review in archive.payload.reviewStates {
        try upsertReviewState(review)
      }
      for artifact in archive.payload.inkArtifacts {
        try upsertInkArtifact(artifact)
      }
      for settings in archive.payload.appSettings {
        try upsertAppSettings(settings)
      }
      for checkpoint in archive.payload.sessionCheckpoints {
        let key = checkpoint.id.uuidString
        let payload = try codec.seal(
          checkpoint,
          table: Table.sessionAutosaves.rawValue,
          recordKey: key
        )
        try connection.execute(
          """
          INSERT INTO session_autosaves(session_key, updated_at, payload)
          VALUES(?, ?, ?)
          """,
          bindings: [
            .text(key),
            .real(checkpoint.updatedAt.timeIntervalSince1970),
            .blob(payload),
          ]
        )
      }
      try beforeCommit?()
    }
  }

  private func upsertUserProfile(_ profile: UserProfile) throws {
    try upsert(
      table: .userProfiles,
      recordKey: profile.id.uuidString,
      updatedAt: profile.updatedAt,
      value: profile,
      sql: """
        INSERT INTO user_profiles(record_key, updated_at, payload)
        VALUES(?, ?, ?)
        ON CONFLICT(record_key) DO UPDATE SET
          updated_at = excluded.updated_at,
          payload = excluded.payload
        """
    )
  }

  private func upsertAppSettings(_ settings: AppSettings) throws {
    try upsert(
      table: .appSettings,
      recordKey: settings.id,
      updatedAt: settings.updatedAt,
      value: settings,
      sql: """
        INSERT INTO app_settings(record_key, updated_at, payload)
        VALUES(?, ?, ?)
        ON CONFLICT(record_key) DO UPDATE SET
          updated_at = excluded.updated_at,
          payload = excluded.payload
        """
    )
  }

  private func upsertLearningPack(_ pack: LearningPack) throws {
    let key = pack.id.persistenceKey
    let payload = try codec.seal(pack, table: Table.learningPacks.rawValue, recordKey: key)
    try connection.execute(
      """
      INSERT INTO learning_packs(record_key, pack_id, revision, updated_at, payload)
      VALUES(?, ?, ?, ?, ?)
      ON CONFLICT(record_key) DO UPDATE SET
        pack_id = excluded.pack_id,
        revision = excluded.revision,
        updated_at = excluded.updated_at,
        payload = excluded.payload
      """,
      bindings: [
        .text(key),
        .text(pack.packID),
        .integer(Int64(pack.revision)),
        .real(pack.updatedAt.timeIntervalSince1970),
        .blob(payload),
      ]
    )
  }

  private func upsertLearningUnit(_ unit: LearningUnit) throws {
    let key = unit.id.uuidString
    let payload = try codec.seal(unit, table: Table.learningUnits.rawValue, recordKey: key)
    try connection.execute(
      """
      INSERT INTO learning_units(record_key, pack_key, sort_order, updated_at, payload)
      VALUES(?, ?, ?, ?, ?)
      ON CONFLICT(record_key) DO UPDATE SET
        pack_key = excluded.pack_key,
        sort_order = excluded.sort_order,
        updated_at = excluded.updated_at,
        payload = excluded.payload
      """,
      bindings: [
        .text(key),
        .text(unit.packPersistenceKey),
        .integer(Int64(unit.order)),
        .real(unit.updatedAt.timeIntervalSince1970),
        .blob(payload),
      ]
    )
  }

  private func upsertMemoryItem(_ item: MemoryItem) throws {
    let key = item.id.uuidString
    let payload = try codec.seal(item, table: Table.memoryItems.rawValue, recordKey: key)
    try connection.execute(
      """
      INSERT INTO memory_items(record_key, unit_key, updated_at, payload)
      VALUES(?, ?, ?, ?)
      ON CONFLICT(record_key) DO UPDATE SET
        unit_key = excluded.unit_key,
        updated_at = excluded.updated_at,
        payload = excluded.payload
      """,
      bindings: [
        .text(key),
        .text(item.unitID.uuidString),
        .real(item.updatedAt.timeIntervalSince1970),
        .blob(payload),
      ]
    )
  }

  private func saveSessionCheckpoint(
    _ session: SessionRecord,
    events: [PracticeEvent],
    reviewStates: [ReviewState],
    inkArtifacts: [InkArtifact],
    deletingInkArtifactIDs: [UUID],
    beforeCommit: (@Sendable () throws -> Void)?
  ) throws {
    try session.validate()
    if let existing = try fetchOne(
      SessionRecord.self,
      table: .sessionRecords,
      sql: "SELECT record_key, payload FROM session_records WHERE record_key = ?",
      bindings: [.text(session.id.uuidString)]
    ) {
      guard existing.checkpointSequence <= session.checkpointSequence else {
        throw LearningRepositoryError.staleSessionCheckpoint
      }
      guard
        existing.checkpointSequence != session.checkpointSequence
          || existing.resumeToken == session.resumeToken
      else {
        throw LearningRepositoryError.staleSessionCheckpoint
      }
    }
    for event in events {
      try event.validate()
      guard event.sessionID == session.id else {
        throw LearningRepositoryError.checkpointEventBelongsToAnotherSession
      }
    }
    let plannedItemIDs = Set(session.plannedItemIDs)
    for reviewState in reviewStates {
      try reviewState.validate()
      guard plannedItemIDs.contains(reviewState.memoryItemID) else {
        throw LearningRepositoryError.checkpointReviewBelongsToAnotherItem
      }
    }
    let eventsByID = Dictionary(uniqueKeysWithValues: events.map { ($0.id, $0) })
    for artifact in inkArtifacts {
      try artifact.validate()
      guard artifact.sessionID == session.id,
        plannedItemIDs.contains(artifact.memoryItemID),
        let eventID = artifact.practiceEventID,
        let event = eventsByID[eventID],
        event.memoryItemID == artifact.memoryItemID,
        event.inkArtifactID == artifact.id
      else {
        throw LearningRepositoryError.checkpointInkBelongsToAnotherAttempt
      }
    }

    try write(operation: "save_session_checkpoint") {
      try upsertSessionRecord(session)
      for event in events {
        try upsertPracticeEvent(event)
      }
      for reviewState in reviewStates {
        try upsertReviewState(reviewState)
      }
      for artifact in inkArtifacts {
        try upsertInkArtifact(artifact)
      }
      for artifactID in deletingInkArtifactIDs {
        try connection.execute(
          "DELETE FROM ink_artifacts WHERE record_key = ? AND session_key = ?",
          bindings: [.text(artifactID.uuidString), .text(session.id.uuidString)]
        )
      }

      if session.status == .completed || session.status == .abandoned {
        try connection.execute(
          "DELETE FROM session_autosaves WHERE session_key = ?",
          bindings: [.text(session.id.uuidString)]
        )
      } else {
        let key = session.id.uuidString
        let payload = try codec.seal(
          session,
          table: Table.sessionAutosaves.rawValue,
          recordKey: key
        )
        try connection.execute(
          """
          INSERT INTO session_autosaves(session_key, updated_at, payload)
          VALUES(?, ?, ?)
          ON CONFLICT(session_key) DO UPDATE SET
            updated_at = excluded.updated_at,
            payload = excluded.payload
          """,
          bindings: [
            .text(key),
            .real(session.updatedAt.timeIntervalSince1970),
            .blob(payload),
          ]
        )
      }

      try beforeCommit?()
    }
  }

  private func upsertSessionRecord(_ session: SessionRecord) throws {
    let key = session.id.uuidString
    let payload = try codec.seal(session, table: Table.sessionRecords.rawValue, recordKey: key)
    try connection.execute(
      """
      INSERT INTO session_records(record_key, profile_key, status, updated_at, payload)
      VALUES(?, ?, ?, ?, ?)
      ON CONFLICT(record_key) DO UPDATE SET
        profile_key = excluded.profile_key,
        status = excluded.status,
        updated_at = excluded.updated_at,
        payload = excluded.payload
      """,
      bindings: [
        .text(key),
        .text(session.profileID.uuidString),
        .text(session.status.rawValue),
        .real(session.updatedAt.timeIntervalSince1970),
        .blob(payload),
      ]
    )
  }

  private func upsertPracticeEvent(_ event: PracticeEvent) throws {
    let key = event.id.uuidString
    let payload = try codec.seal(event, table: Table.practiceEvents.rawValue, recordKey: key)
    try connection.execute(
      """
      INSERT INTO practice_events(record_key, session_key, item_key, occurred_at, payload)
      VALUES(?, ?, ?, ?, ?)
      ON CONFLICT(record_key) DO UPDATE SET
        session_key = excluded.session_key,
        item_key = excluded.item_key,
        occurred_at = excluded.occurred_at,
        payload = excluded.payload
      """,
      bindings: [
        .text(key),
        .text(event.sessionID.uuidString),
        .text(event.memoryItemID.uuidString),
        .real(event.occurredAt.timeIntervalSince1970),
        .blob(payload),
      ]
    )
  }

  private func upsertInkArtifact(_ artifact: InkArtifact) throws {
    let key = artifact.id.uuidString
    let payload = try codec.seal(
      artifact,
      table: Table.inkArtifacts.rawValue,
      recordKey: key
    )
    try connection.execute(
      """
      INSERT INTO ink_artifacts(record_key, item_key, session_key, updated_at, payload)
      VALUES(?, ?, ?, ?, ?)
      ON CONFLICT(record_key) DO UPDATE SET
        item_key = excluded.item_key,
        session_key = excluded.session_key,
        updated_at = excluded.updated_at,
        payload = excluded.payload
      """,
      bindings: [
        .text(key),
        .text(artifact.memoryItemID.uuidString),
        .text(artifact.sessionID.uuidString),
        .real(artifact.updatedAt.timeIntervalSince1970),
        .blob(payload),
      ]
    )
  }

  private func upsertReviewState(_ state: ReviewState) throws {
    let key = state.id.uuidString
    let payload = try codec.seal(state, table: Table.reviewStates.rawValue, recordKey: key)
    try connection.execute(
      """
      INSERT INTO review_states(record_key, item_key, due_at, updated_at, payload)
      VALUES(?, ?, ?, ?, ?)
      ON CONFLICT(record_key) DO UPDATE SET
        item_key = excluded.item_key,
        due_at = excluded.due_at,
        updated_at = excluded.updated_at,
        payload = excluded.payload
      """,
      bindings: [
        .text(key),
        .text(state.memoryItemID.uuidString),
        .real(state.dueAt.timeIntervalSince1970),
        .real(state.updatedAt.timeIntervalSince1970),
        .blob(payload),
      ]
    )
  }

  private func upsert<T: Encodable>(
    table: Table,
    recordKey: String,
    updatedAt: Date,
    value: T,
    sql: String
  ) throws {
    let payload = try codec.seal(value, table: table.rawValue, recordKey: recordKey)
    try connection.execute(
      sql,
      bindings: [
        .text(recordKey),
        .real(updatedAt.timeIntervalSince1970),
        .blob(payload),
      ]
    )
  }

  private func fetchOne<T: Decodable>(
    _ type: T.Type,
    table: Table,
    sql: String,
    bindings: [SQLiteBinding] = []
  ) throws -> T? {
    var result: T?
    try connection.query(sql, bindings: bindings) { row in
      guard result == nil,
        let recordKey = row.text(at: 0),
        let payload = row.blob(at: 1)
      else {
        return
      }
      result = try codec.open(type, from: payload, table: table.rawValue, recordKey: recordKey)
    }
    return result
  }

  private func fetchMany<T: Decodable>(
    _ type: T.Type,
    table: Table,
    sql: String,
    bindings: [SQLiteBinding] = []
  ) throws -> [T] {
    var results: [T] = []
    try connection.query(sql, bindings: bindings) { row in
      guard let recordKey = row.text(at: 0),
        let payload = row.blob(at: 1)
      else {
        throw SQLiteStoreError.missingRequiredValue
      }
      results.append(
        try codec.open(type, from: payload, table: table.rawValue, recordKey: recordKey)
      )
    }
    return results
  }

  private func delete(table: Table, recordKey: String, operation: String) throws {
    try write(operation: operation) {
      try connection.execute(
        "DELETE FROM \(table.rawValue) WHERE record_key = ?",
        bindings: [.text(recordKey)]
      )
    }
  }

  private func write<T>(operation: String, body: () throws -> T) throws -> T {
    try connection.transaction {
      let result = try body()
      if schemaVersionAtOpen >= 2 {
        try connection.execute(
          "INSERT INTO write_journal(committed_at, operation) VALUES(?, ?)",
          bindings: [.real(Date().timeIntervalSince1970), .text(operation)]
        )
      }
      return result
    }
  }

  private static func applyCompleteFileProtection(
    to fileURL: URL,
    fileManager: FileManager
  ) throws {
    try fileManager.setAttributes(
      [.protectionKey: FileProtectionType.complete],
      ofItemAtPath: fileURL.path
    )
  }
}
