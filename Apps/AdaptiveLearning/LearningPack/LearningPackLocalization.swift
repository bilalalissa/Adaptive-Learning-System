import Foundation

extension LibraryLearningState {
  func title(language: AppLanguage) -> String {
    let key: LocalizedCopy
    switch self {
    case .new: key = .libraryStateNew
    case .learning: key = .libraryStateLearning
    case .fragile: key = .libraryStateFragile
    case .stable: key = .libraryStateStable
    case .transferNeeded: key = .libraryStateTransferNeeded
    case .paused: key = .libraryStatePaused
    case .temporarilyComplete: key = .libraryStateTemporarilyComplete
    }
    return L10n.string(key, language: language)
  }
}

extension LearningPackImportIssue {
  func title(language: AppLanguage) -> String {
    let key: LocalizedCopy
    switch code {
    case .checksumMismatch:
      key = .libraryErrorChecksum
    case .brokenEvidence:
      key = .libraryErrorEvidence
    case .revisionConflict:
      key = .libraryErrorConflict
    case .fileTooLarge:
      key = .libraryErrorTooLarge
    case .cannotReadFile:
      key = .libraryErrorCannotRead
    default:
      key = .libraryErrorTitle
    }
    return L10n.string(key, language: language)
  }

  func recovery(language: AppLanguage) -> String {
    let key: LocalizedCopy
    switch code {
    case .checksumMismatch:
      key = .libraryRecoveryChecksum
    case .brokenEvidence:
      key = .libraryRecoveryEvidence
    case .revisionConflict:
      key = .libraryRecoveryConflict
    case .fileTooLarge:
      key = .libraryRecoveryTooLarge
    case .cannotReadFile:
      key = .libraryRecoveryCannotRead
    default:
      key = .libraryRecoveryGeneric
    }
    return L10n.string(key, language: language)
  }
}

extension LearningPackImportNotice {
  func title(language: AppLanguage) -> String {
    switch self {
    case .imported:
      return L10n.string(.libraryImported, language: language)
    case .duplicate:
      return L10n.string(.libraryDuplicate, language: language)
    case .failed(let issue):
      return issue.title(language: language)
    }
  }

  func message(language: AppLanguage) -> String {
    switch self {
    case .imported(let title, let revision), .duplicate(let title, let revision):
      return "\(title) • "
        + String(
          format: L10n.string(.libraryPackRevision, language: language),
          revision
        )
    case .failed(let issue):
      return "\(issue.recovery(language: language))\n\n\(issue.path)"
    }
  }
}
