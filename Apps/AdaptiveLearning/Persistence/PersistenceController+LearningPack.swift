import Foundation

extension PersistenceController {
  func previewLearningPackText(_ text: String) async {
    await previewLearningPackData(Data(text.utf8))
  }

  func previewLearningPackData(_ data: Data) async {
    learningPackNotice = nil
    do {
      pendingLearningPack = try LearningPackContractValidator.makePreview(from: data)
    } catch let issue as LearningPackImportIssue {
      pendingLearningPack = nil
      learningPackNotice = .failed(issue)
    } catch {
      pendingLearningPack = nil
      learningPackNotice = .failed(
        LearningPackImportIssue(
          code: .invalidJSON,
          path: "$",
          detail: "The LearningPack could not be validated."
        )
      )
    }
  }

  func previewLearningPackFile(at url: URL) async {
    learningPackNotice = nil
    let hasSecurityScope = url.startAccessingSecurityScopedResource()
    defer {
      if hasSecurityScope {
        url.stopAccessingSecurityScopedResource()
      }
    }

    do {
      let values = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
      guard values.isRegularFile != false else {
        throw LearningPackImportIssue(
          code: .cannotReadFile,
          path: "$",
          detail: "Select a regular JSON file."
        )
      }
      if let fileSize = values.fileSize,
        fileSize > LearningPackContractValidator.maximumByteCount
      {
        throw LearningPackImportIssue(
          code: .fileTooLarge,
          path: "$",
          detail: "LearningPack files are limited to 5 MB."
        )
      }
      let data = try Data(contentsOf: url, options: [.mappedIfSafe])
      await previewLearningPackData(data)
    } catch let issue as LearningPackImportIssue {
      pendingLearningPack = nil
      learningPackNotice = .failed(issue)
    } catch {
      pendingLearningPack = nil
      learningPackNotice = .failed(
        LearningPackImportIssue(
          code: .cannotReadFile,
          path: "$",
          detail: "The selected file could not be read."
        )
      )
    }
  }

  func reportLearningPackFileSelectionFailure() {
    pendingLearningPack = nil
    learningPackNotice = .failed(
      LearningPackImportIssue(
        code: .cannotReadFile,
        path: "$",
        detail: "The Files picker did not provide a readable JSON file."
      )
    )
  }

  func importPendingLearningPack() async {
    guard let repository, let preview = pendingLearningPack, state == .ready else { return }
    isLearningPackImporting = true
    defer { isLearningPackImporting = false }

    do {
      let outcome = try await repository.importLearningPackRevision(preview.aggregate)
      pendingLearningPack = nil
      writeGeneration = try await repository.writeGeneration()
      await reloadLibrary()
      switch outcome {
      case .imported:
        learningPackNotice = .imported(
          title: preview.aggregate.pack.title,
          revision: preview.aggregate.pack.revision
        )
      case .duplicate:
        learningPackNotice = .duplicate(
          title: preview.aggregate.pack.title,
          revision: preview.aggregate.pack.revision
        )
      }
    } catch LearningRepositoryError.learningPackRevisionConflict(let packID, let revision) {
      learningPackNotice = .failed(
        LearningPackImportIssue(
          code: .revisionConflict,
          path: "$.revision",
          detail: "Pack \(packID) revision \(revision) already exists with different content."
        )
      )
    } catch {
      learningPackNotice = .failed(
        LearningPackImportIssue(
          code: .invalidValue,
          path: "$",
          detail: "The validated pack could not be committed atomically."
        )
      )
    }
  }

  func discardPendingLearningPack() {
    pendingLearningPack = nil
  }

  func dismissLearningPackNotice() {
    learningPackNotice = nil
  }

  func reloadLibrary() async {
    guard let repository, state == .ready else { return }
    do {
      let packs = try await repository.allLearningPacks().filter { $0.importedDocument != nil }
      let grouped = Dictionary(grouping: packs, by: \.packID)
      var summaries: [LibraryPackSummary] = []
      summaries.reserveCapacity(grouped.count)

      for revisions in grouped.values {
        let ordered = revisions.sorted { $0.revision > $1.revision }
        guard let latest = ordered.first, let document = latest.importedDocument else {
          continue
        }
        let storedUnitIDs = Set(
          try await repository.learningUnits(
            packID: latest.packID,
            revision: latest.revision
          ).map(\.id)
        )
        let activeUnits = document.units.filter { unit in
          storedUnitIDs.contains(
            LearningPackStableIdentifier.uuid(
              packID: latest.packID,
              revision: latest.revision,
              kind: "unit",
              externalID: unit.id
            )
          )
        }
        guard !activeUnits.isEmpty else {
          continue
        }
        summaries.append(
          LibraryPackSummary(
            latest: latest,
            document: document,
            activeUnits: activeUnits,
            revisions: ordered,
            unitCount: activeUnits.count,
            itemCount: activeUnits.reduce(0) { $0 + $1.items.count },
            evidenceCount: document.evidence.count,
            sourceCount: document.sources.count
          )
        )
      }

      libraryPacks = summaries.sorted { left, right in
        left.latest.title.localizedStandardCompare(right.latest.title) == .orderedAscending
      }
    } catch {
      learningPackNotice = .failed(
        LearningPackImportIssue(
          code: .invalidValue,
          path: "$",
          detail: "The encrypted Library could not be loaded."
        )
      )
    }
  }
}
