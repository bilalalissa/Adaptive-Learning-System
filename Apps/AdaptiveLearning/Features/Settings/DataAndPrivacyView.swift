import SwiftUI
import UniformTypeIdentifiers

struct PortableArchiveDocument: FileDocument {
  static var readableContentTypes: [UTType] { [.json] }

  let data: Data

  init(data: Data = Data()) {
    self.data = data
  }

  init(configuration: ReadConfiguration) throws {
    guard let data = configuration.file.regularFileContents else {
      throw PortableArchiveError.unreadableFile
    }
    self.data = data
  }

  func fileWrapper(configuration _: WriteConfiguration) throws -> FileWrapper {
    FileWrapper(regularFileWithContents: data)
  }
}

private enum DataConfirmation: Identifiable {
  case restore(PortableLearningArchive)
  case delete(LocalDataDeletionScope)

  var id: String {
    switch self {
    case .restore: "restore"
    case .delete(let scope): "delete-\(scope.rawValue)"
    }
  }
}

struct DataAndPrivacyView: View {
  @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiatesWithoutColor
  @Environment(\.accessibilityReduceMotion) private var reducesMotion
  @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
  @Environment(\.colorSchemeContrast) private var colorSchemeContrast
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @EnvironmentObject private var languageSettings: LanguageSettings
  @EnvironmentObject private var securitySettings: SecuritySettings
  @EnvironmentObject private var persistenceController: PersistenceController

  @State private var exportDocument: PortableArchiveDocument?
  @State private var exportFilename = "Adaptive-Learning-Archive"
  @State private var showsExporter = false
  @State private var showsRestoreImporter = false
  @State private var confirmation: DataConfirmation?

  private var isArabic: Bool {
    languageSettings.uiLocale == .arabic
  }

  var body: some View {
    List {
      privacyStatusSection
      accessibilitySection
      dataSummarySection
      exportSection
      restoreSection
      deletionSection
    }
    .navigationTitle(copy("Privacy & Data", "الخصوصية والبيانات"))
    .navigationBarTitleDisplayMode(.inline)
    .accessibilityIdentifier("settings.dataPrivacy")
    .task {
      await persistenceController.reloadLocalDataSummary()
    }
    .fileExporter(
      isPresented: $showsExporter,
      document: exportDocument,
      contentType: .json,
      defaultFilename: exportFilename
    ) { result in
      if case .failure = result {
        persistenceController.dismissDataManagementNotice()
      }
      exportDocument = nil
    }
    .fileImporter(
      isPresented: $showsRestoreImporter,
      allowedContentTypes: [.json],
      allowsMultipleSelection: false
    ) { result in
      guard case .success(let urls) = result, let url = urls.first else { return }
      Task {
        if let archive = await persistenceController.readPortableArchiveFile(at: url) {
          confirmation = .restore(archive)
        }
      }
    }
    .confirmationDialog(
      confirmationTitle,
      isPresented: Binding(
        get: { confirmation != nil },
        set: { if !$0 { confirmation = nil } }
      ),
      titleVisibility: .visible
    ) {
      if let confirmation {
        switch confirmation {
        case .restore(let archive):
          Button(
            copy("Replace local learning data", "استبدال بيانات التعلّم المحلية"), role: .destructive
          ) {
            self.confirmation = nil
            Task {
              await persistenceController.restoreCompletePortableArchive(
                archive,
                languageSettings: languageSettings,
                securitySettings: securitySettings
              )
            }
          }
        case .delete(let scope):
          Button(deletionActionTitle(scope), role: .destructive) {
            self.confirmation = nil
            Task {
              await persistenceController.deleteLocalData(
                scope: scope,
                languageSettings: languageSettings,
                securitySettings: securitySettings
              )
            }
          }
        }
      }
      Button(copy("Cancel", "إلغاء"), role: .cancel) {
        confirmation = nil
      }
    } message: {
      Text(confirmationMessage)
    }
    .alert(
      noticeTitle,
      isPresented: Binding(
        get: { persistenceController.dataManagementNotice != nil },
        set: { if !$0 { persistenceController.dismissDataManagementNotice() } }
      )
    ) {
      Button(copy("OK", "حسنًا")) {
        persistenceController.dismissDataManagementNotice()
      }
    } message: {
      Text(noticeMessage)
    }
  }

  private var privacyStatusSection: some View {
    Section {
      statusRow(
        title: copy("Offline learning core", "نواة التعلّم دون اتصال"),
        value: OfflineLearningCorePolicy.permitsNetworkedAssessment
          ? copy("Not enforced", "غير مفروضة")
          : copy("Enforced", "مفروضة"),
        symbol: "network.slash"
      )
      statusRow(
        title: copy("Learning telemetry", "قياس استخدام التعلّم"),
        value: OfflineLearningCorePolicy.emitsLearningTelemetry
          ? copy("On", "مفعّل")
          : copy("None", "لا يوجد"),
        symbol: "eye.slash"
      )
      statusRow(
        title: copy("Meaning assessment", "تقييم المعنى"),
        value: copy("On device", "على الجهاز"),
        symbol: "iphone.and.arrow.forward"
      )
      statusRow(
        title: copy("Storage protection", "حماية التخزين"),
        value: copy("Encrypted + complete protection", "مشفّر مع حماية كاملة"),
        symbol: "lock.shield"
      )
      #if RENEWAL_BRIDGE_ENABLED
        statusRow(
          title: copy("Development renewal network", "شبكة تجديد نسخة التطوير"),
          value: copy("Debug build only", "نسخة التطوير فقط"),
          symbol: "hammer"
        )
      #endif
    } header: {
      Text(copy("Security & privacy", "الأمان والخصوصية"))
    } footer: {
      Text(
        copy(
          "The learning loop has no cloud account, analytics SDK, advertising SDK, or background upload. Opening an evidence link is a separate action you control.",
          "لا تستخدم دورة التعلّم حسابًا سحابيًا أو حزمة تحليلات أو إعلانات أو رفعًا في الخلفية. فتح رابط دليل إجراء منفصل تتحكم به."
        )
      )
    }
  }

  private var accessibilitySection: some View {
    Section {
      statusRow(
        title: copy("VoiceOver", "VoiceOver"),
        value: enabledText(voiceOverEnabled),
        symbol: "speaker.wave.2"
      )
      statusRow(
        title: copy("Dynamic Type", "حجم النص الديناميكي"),
        value: String(describing: dynamicTypeSize),
        symbol: "textformat.size"
      )
      statusRow(
        title: copy("Reduce Motion", "تقليل الحركة"),
        value: enabledText(reducesMotion),
        symbol: "figure.walk.motion"
      )
      statusRow(
        title: copy("High Contrast", "التباين العالي"),
        value: enabledText(colorSchemeContrast == .increased),
        symbol: "circle.lefthalf.filled"
      )
      statusRow(
        title: copy("Differentiate Without Color", "التمييز دون الاعتماد على اللون"),
        value: enabledText(differentiatesWithoutColor),
        symbol: "circle.grid.cross"
      )
      statusRow(
        title: copy("Keyboard navigation", "التنقّل بلوحة المفاتيح"),
        value: copy("Supported", "مدعوم"),
        symbol: "keyboard"
      )
    } header: {
      Text(copy("Accessibility status (read-only)", "حالة إمكانية الوصول (للقراءة فقط)"))
    } footer: {
      Text(
        copy(
          "These rows are status indicators, not switches. Change the options in iPad Settings > Accessibility; their status updates here automatically.",
          "هذه الصفوف مؤشرات حالة وليست مفاتيح تبديل. غيّر الخيارات من إعدادات iPad > إمكانية الوصول، وستتحدّث حالتها هنا تلقائيًا."
        )
      )
    }
  }

  private var dataSummarySection: some View {
    let summary = persistenceController.localDataSummary
    return Section(copy("Local data summary", "ملخص البيانات المحلية")) {
      countRow(copy("Learning packs", "حزم التعلّم"), summary.learningPackCount)
      countRow(copy("Topics", "الموضوعات"), summary.learningUnitCount)
      countRow(copy("Memory items", "عناصر الذاكرة"), summary.memoryItemCount)
      countRow(copy("Sessions", "الجلسات"), summary.sessionCount)
      countRow(copy("Attempts", "المحاولات"), summary.practiceEventCount)
      countRow(copy("Retained ink", "الحبر المحفوظ"), summary.inkArtifactCount)
      LabeledContent(
        copy("Protected store size", "حجم التخزين المحمي"),
        value: ByteCountFormatter.string(
          fromByteCount: Int64(summary.approximateStoreBytes),
          countStyle: .file
        )
      )
    }
  }

  private var exportSection: some View {
    Section {
      exportButton(.all, title: copy("Export everything", "تصدير كل شيء"))
      exportButton(
        .learningContent,
        title: copy("Export learning content", "تصدير محتوى التعلّم")
      )
      exportButton(
        .learningHistory,
        title: copy("Export attempts and progress", "تصدير المحاولات والتقدّم")
      )
      exportButton(.settings, title: copy("Export settings", "تصدير الإعدادات"))
    } header: {
      Text(copy("Portable export", "التصدير القابل للنقل"))
    } footer: {
      Text(
        copy(
          "Portable exports are readable JSON and may contain private answers or handwriting. Save them only in a location you trust. Only a complete “everything” archive can be restored.",
          "ملفات التصدير القابلة للنقل هي JSON مقروء وقد تتضمن إجابات خاصة أو كتابة بخط اليد. احفظها في مكان موثوق فقط. لا يمكن الاستعادة إلا من أرشيف «كل شيء» كامل."
        )
      )
    }
  }

  private var restoreSection: some View {
    Section {
      Button {
        showsRestoreImporter = true
      } label: {
        Label(
          copy("Restore complete portable archive", "استعادة أرشيف قابل للنقل كامل"),
          systemImage: "arrow.counterclockwise.circle"
        )
      }
      .disabled(persistenceController.isDataOperationWorking)
      .accessibilityIdentifier("data.restore")
    } header: {
      Text(copy("Restore", "الاستعادة"))
    } footer: {
      Text(
        copy(
          "The archive structure and checksum are validated before one atomic replacement transaction. Invalid or interrupted restores leave the current data unchanged.",
          "يُتحقق من الأرشيف قبل معاملة استبدال ذرّية واحدة. لا تغيّر الاستعادة غير الصالحة أو المتوقفة البيانات الحالية."
        )
      )
    }
  }

  private var deletionSection: some View {
    Section {
      deleteButton(
        .learningHistory,
        title: copy("Delete attempts and progress", "حذف المحاولات والتقدّم")
      )
      deleteButton(
        .learningContentAndHistory,
        title: copy("Delete content and history", "حذف المحتوى والسجل")
      )
      deleteButton(
        .allLearningData,
        title: copy("Delete all learning data and settings", "حذف كل بيانات التعلّم والإعدادات")
      )
    } header: {
      Text(copy("Delete local data", "حذف البيانات المحلية"))
    } footer: {
      Text(
        copy(
          "Deletion is immediate after confirmation and cannot be undone. Export first if you may need the data later. App passcode and trusted-Mac pairing are managed separately under Secure Access and Development Renewal.",
          "يتم الحذف فور التأكيد ولا يمكن التراجع عنه. صدّر البيانات أولًا إذا قد تحتاجها لاحقًا. تُدار شفرة دخول التطبيق واقتران Mac الموثوق بشكل منفصل ضمن الوصول الآمن وتجديد التطوير."
        )
      )
    }
  }

  private func statusRow(title: String, value: String, symbol: String) -> some View {
    LabeledContent {
      Text(value)
        .foregroundStyle(.secondary)
    } label: {
      Label(title, systemImage: symbol)
    }
    .accessibilityElement(children: .combine)
    .accessibilityHint(
      copy(
        "Read-only status. Change this option in iPad Settings.",
        "حالة للقراءة فقط. غيّر هذا الخيار من إعدادات iPad."
      )
    )
  }

  private func countRow(_ title: String, _ value: Int) -> some View {
    LabeledContent(title, value: "\(value)")
      .accessibilityElement(children: .combine)
  }

  private func exportButton(_ scope: PortableArchiveScope, title: String) -> some View {
    Button {
      Task {
        guard let data = await persistenceController.makePortableArchiveData(scope: scope) else {
          return
        }
        exportDocument = PortableArchiveDocument(data: data)
        exportFilename = archiveFilename(scope)
        showsExporter = true
      }
    } label: {
      Label(title, systemImage: "square.and.arrow.up")
    }
    .disabled(persistenceController.isDataOperationWorking)
    .accessibilityIdentifier("data.export.\(scope.rawValue)")
  }

  private func deleteButton(_ scope: LocalDataDeletionScope, title: String) -> some View {
    Button(role: .destructive) {
      confirmation = .delete(scope)
    } label: {
      Label(title, systemImage: "trash")
    }
    .disabled(persistenceController.isDataOperationWorking)
    .accessibilityIdentifier("data.delete.\(scope.rawValue)")
  }

  private func archiveFilename(_ scope: PortableArchiveScope) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd-HHmm"
    return "Adaptive-Learning-\(scope.rawValue)-\(formatter.string(from: Date()))"
  }

  private var confirmationTitle: String {
    switch confirmation {
    case .restore:
      copy("Replace current learning data?", "هل تريد استبدال بيانات التعلّم الحالية؟")
    case .delete:
      copy("Permanently delete local data?", "هل تريد حذف البيانات المحلية نهائيًا؟")
    case nil:
      ""
    }
  }

  private var confirmationMessage: String {
    switch confirmation {
    case .restore(let archive):
      copy(
        "This replaces the current protected learning store with \(archive.payload.recordCount) validated records. Export the current data first if needed.",
        "سيستبدل هذا مخزن التعلّم المحمي الحالي بـ \(archive.payload.recordCount) سجلًا تم التحقق منها. صدّر البيانات الحالية أولًا عند الحاجة."
      )
    case .delete(let scope):
      deletionMessage(scope)
    case nil:
      ""
    }
  }

  private var noticeTitle: String {
    switch persistenceController.dataManagementNotice {
    case .failed:
      copy("Data operation failed", "فشلت عملية البيانات")
    case .restoreCompleted:
      copy("Restore complete", "اكتملت الاستعادة")
    case .deletionCompleted:
      copy("Deletion complete", "اكتمل الحذف")
    case .packDeleted:
      copy("Learning pack deleted", "تم حذف حزمة التعلّم")
    case nil:
      ""
    }
  }

  private var noticeMessage: String {
    switch persistenceController.dataManagementNotice {
    case .failed:
      copy(
        "No partial change was accepted. Check protected storage and the selected archive, then try again.",
        "لم يُقبل أي تغيير جزئي. تحقق من التخزين المحمي والأرشيف المحدد ثم حاول مجددًا."
      )
    case .restoreCompleted(let count):
      copy("Restored \(count) validated records.", "تمت استعادة \(count) سجلًا تم التحقق منها.")
    case .deletionCompleted:
      copy("The selected local data was deleted.", "تم حذف البيانات المحلية المحددة.")
    case .packDeleted(let title):
      copy("Deleted \(title) and its related history.", "تم حذف \(title) وسجله المرتبط.")
    case nil:
      ""
    }
  }

  private func deletionActionTitle(_ scope: LocalDataDeletionScope) -> String {
    switch scope {
    case .learningHistory:
      copy("Delete attempts and progress", "حذف المحاولات والتقدّم")
    case .learningContentAndHistory:
      copy("Delete content and history", "حذف المحتوى والسجل")
    case .allLearningData:
      copy("Delete all learning data", "حذف كل بيانات التعلّم")
    }
  }

  private func deletionMessage(_ scope: LocalDataDeletionScope) -> String {
    switch scope {
    case .learningHistory:
      copy(
        "Attempts, session history, review schedules, and retained ink will be deleted. Imported packs remain.",
        "سيتم حذف المحاولات وسجل الجلسات وجداول المراجعة والحبر المحفوظ. ستبقى الحزم المستوردة."
      )
    case .learningContentAndHistory:
      copy(
        "Imported packs, topics, items, attempts, schedules, and ink will be deleted.",
        "سيتم حذف الحزم والموضوعات والعناصر والمحاولات والجداول والحبر."
      )
    case .allLearningData:
      copy(
        "All protected learning records and app settings will be deleted.",
        "سيتم حذف جميع سجلات التعلّم المحمية وإعدادات التطبيق."
      )
    }
  }

  private func enabledText(_ enabled: Bool) -> String {
    enabled ? copy("On", "مفعّل") : copy("Off", "متوقف")
  }

  private func copy(_ english: String, _ arabic: String) -> String {
    isArabic ? arabic : english
  }
}
