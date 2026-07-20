import Foundation

enum LocalizedCopy: String, CaseIterable {
  case appName = "app.name"
  case buildInformation = "app.build_information"
  case offlineStatus = "app.offline_status"
  case tabToday = "tab.today"
  case tabSession = "tab.session"
  case tabLibrary = "tab.library"
  case tabProgress = "tab.progress"
  case tabSettings = "tab.settings"
  case iconHandwriting = "icon.handwriting"
  case iconImport = "icon.import"
  case iconExport = "icon.export"
  case todayPlaceholder = "placeholder.today"
  case sessionPlaceholder = "placeholder.session"
  case libraryPlaceholder = "placeholder.library"
  case progressPlaceholder = "placeholder.progress"
  case libraryEmptyTitle = "library.empty.title"
  case libraryEmptyMessage = "library.empty.message"
  case libraryImportAction = "library.import.action"
  case libraryImportFiles = "library.import.files"
  case libraryImportPaste = "library.import.paste"
  case libraryPasteTitle = "library.paste.title"
  case libraryPasteInstructions = "library.paste.instructions"
  case libraryPastePlaceholder = "library.paste.placeholder"
  case libraryPreviewAction = "library.preview.action"
  case libraryPreviewTitle = "library.preview.title"
  case libraryPreviewCounts = "library.preview.counts"
  case libraryPreviewChecksum = "library.preview.checksum"
  case libraryConfirmImport = "library.preview.confirm"
  case libraryCancel = "library.cancel"
  case librarySamplesSection = "library.samples.section"
  case librarySampleEnglish = "library.samples.english"
  case librarySampleArabic = "library.samples.arabic"
  case librarySampleMixed = "library.samples.mixed"
  case librarySampleRevision = "library.samples.revision"
  case librarySampleCorrupted = "library.samples.corrupted"
  case libraryPackRevision = "library.pack.revision"
  case libraryPackCounts = "library.pack.counts"
  case libraryDetailGoal = "library.detail.goal"
  case libraryDetailUnits = "library.detail.units"
  case libraryDetailSources = "library.detail.sources"
  case libraryDetailEvidence = "library.detail.evidence"
  case libraryDetailRevisions = "library.detail.revisions"
  case libraryOpenSource = "library.detail.open_source"
  case libraryImported = "library.notice.imported"
  case libraryDuplicate = "library.notice.duplicate"
  case libraryErrorTitle = "library.error.title"
  case libraryErrorChecksum = "library.error.checksum"
  case libraryErrorEvidence = "library.error.evidence"
  case libraryErrorConflict = "library.error.conflict"
  case libraryErrorTooLarge = "library.error.too_large"
  case libraryErrorCannotRead = "library.error.cannot_read"
  case libraryRecoveryGeneric = "library.recovery.generic"
  case libraryRecoveryChecksum = "library.recovery.checksum"
  case libraryRecoveryEvidence = "library.recovery.evidence"
  case libraryRecoveryConflict = "library.recovery.conflict"
  case libraryRecoveryTooLarge = "library.recovery.too_large"
  case libraryRecoveryCannotRead = "library.recovery.cannot_read"
  case libraryStateNew = "library.state.new"
  case libraryStateLearning = "library.state.learning"
  case libraryStateFragile = "library.state.fragile"
  case libraryStateStable = "library.state.stable"
  case libraryStateTransferNeeded = "library.state.transfer_needed"
  case libraryStatePaused = "library.state.paused"
  case libraryStateTemporarilyComplete = "library.state.temporarily_complete"
  case interfaceSection = "settings.interface.section"
  case interfaceFooter = "settings.interface.footer"
  case uiLanguage = "settings.ui_language"
  case learningLanguagesSection = "settings.learning_languages.section"
  case learningLanguagesFooter = "settings.learning_languages.footer"
  case contentLanguage = "settings.content_language"
  case answerLanguage = "settings.answer_language"
  case feedbackLanguage = "settings.feedback_language"
  case languageEnglish = "language.english"
  case languageArabic = "language.arabic"
  case mixedContentPreview = "settings.mixed_content_preview"
  case mixedContentFooter = "settings.mixed_content_footer"
  case sampleEnglishContent = "sample.content.english"
  case sampleArabicContent = "sample.content.arabic"
  case appLockedTitle = "security.locked.title"
  case appLockedMessage = "security.locked.message"
  case authenticationReason = "security.authentication.reason"
  case unlockAction = "security.unlock.action"
  case authenticationCancelled = "security.error.cancelled"
  case authenticationInterrupted = "security.error.interrupted"
  case authenticationFailed = "security.error.failed"
  case authenticationUnavailable = "security.error.unavailable"
  case passcodeRequired = "security.error.passcode_required"
  case secureStorageUnavailable = "security.error.storage_unavailable"
  case privacyShieldMessage = "security.privacy_shield"
  case secureAccessSection = "settings.security.section"
  case secureAccessFooter = "settings.security.footer"
  case autoLockPicker = "settings.security.auto_lock"
  case lockNowAction = "settings.security.lock_now"
  case autoLockThirtySeconds = "settings.security.interval.30_seconds"
  case autoLockOneMinute = "settings.security.interval.1_minute"
  case autoLockFiveMinutes = "settings.security.interval.5_minutes"
  case autoLockFifteenMinutes = "settings.security.interval.15_minutes"
  case persistenceSection = "settings.persistence.section"
  case persistenceFooter = "settings.persistence.footer"
  case persistencePreparing = "settings.persistence.preparing"
  case persistenceUnavailable = "settings.persistence.unavailable"
  case persistenceReady = "settings.persistence.ready"
  case persistenceNoCheckpoint = "settings.persistence.no_checkpoint"
  case persistenceCheckpoint = "settings.persistence.checkpoint"
  case persistenceGeneration = "settings.persistence.generation"
  case persistenceSave = "settings.persistence.save"
  case persistenceExport = "settings.persistence.export"
  case persistenceSnapshot = "settings.persistence.snapshot"
  case persistenceReset = "settings.persistence.reset"
}

enum L10n {
  static func string(
    _ key: LocalizedCopy,
    language: AppLanguage,
    bundle: Bundle = .main
  ) -> String {
    guard
      let localizationPath = bundle.path(forResource: language.rawValue, ofType: "lproj"),
      let localizationBundle = Bundle(path: localizationPath)
    else {
      return bundle.localizedString(
        forKey: key.rawValue,
        value: key.rawValue,
        table: "Localizable"
      )
    }

    return localizationBundle.localizedString(
      forKey: key.rawValue,
      value: key.rawValue,
      table: "Localizable"
    )
  }
}
