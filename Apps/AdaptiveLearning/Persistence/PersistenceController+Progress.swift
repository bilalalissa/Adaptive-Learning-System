import Foundation

extension PersistenceController {
  func reloadProgress() async {
    guard let repository, state == .ready else { return }
    isProgressLoading = true
    defer { isProgressLoading = false }

    do {
      let packs = try await repository.allLearningPacks()
        .filter { $0.importedDocument != nil }
      var itemContexts: [ProgressItemContext] = []

      for pack in packs {
        guard let document = pack.importedDocument else { continue }
        for unitDocument in document.units {
          for itemDocument in unitDocument.items {
            let itemID = LearningPackStableIdentifier.uuid(
              packID: pack.packID,
              revision: pack.revision,
              kind: "item",
              externalID: itemDocument.id
            )
            guard let item = try await repository.memoryItem(id: itemID) else { continue }
            itemContexts.append(
              ProgressItemContext(
                item: item,
                packID: pack.packID,
                packRevision: pack.revision,
                packTitle: pack.title,
                unitTitle: unitDocument.title,
                reviewState: try await repository.reviewState(memoryItemID: itemID),
                events: try await repository.practiceEvents(memoryItemID: itemID)
              )
            )
          }
        }
      }

      let sessions = try await repository.sessionRecords(profileID: Self.localLearnerProfileID)
      progressAnalytics = ProgressAnalytics().makeSnapshot(
        items: itemContexts,
        sessions: sessions,
        calendar: .autoupdatingCurrent
      )
      progressLoadFailed = false
    } catch {
      progressLoadFailed = true
    }
  }
}
