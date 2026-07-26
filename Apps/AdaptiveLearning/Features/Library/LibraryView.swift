import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
  @EnvironmentObject private var languageSettings: LanguageSettings
  @EnvironmentObject private var persistenceController: PersistenceController
  @State private var showsFileImporter = false
  @State private var showsPasteSheet = false
  @State private var pastedJSON = ""

  var body: some View {
    NavigationStack {
      Group {
        if persistenceController.libraryPacks.isEmpty {
          ContentUnavailableView(
            L10n.string(.libraryEmptyTitle, language: languageSettings.uiLocale),
            systemImage: "books.vertical",
            description: Text(
              L10n.string(.libraryEmptyMessage, language: languageSettings.uiLocale)
            )
          )
          .accessibilityIdentifier("library.empty")
        } else {
          List(persistenceController.libraryPacks) { summary in
            NavigationLink {
              LibraryPackDetailView(summary: summary)
            } label: {
              LibraryPackRow(summary: summary)
            }
            .accessibilityIdentifier("library.pack.\(summary.id)")
          }
          .listStyle(.insetGrouped)
          .refreshable {
            await persistenceController.reloadLibrary()
          }
        }
      }
      .navigationTitle(AppSection.library.title(language: languageSettings.uiLocale))
      .accessibilityIdentifier(AppSection.library.screenIdentifier)
      .toolbar {
        ToolbarItem(placement: .primaryAction) {
          Menu {
            Button {
              showsFileImporter = true
            } label: {
              Label(
                L10n.string(.libraryImportFiles, language: languageSettings.uiLocale),
                systemImage: "folder"
              )
            }
            .accessibilityIdentifier("library.import.files")

            Button {
              showsPasteSheet = true
            } label: {
              Label(
                L10n.string(.libraryImportPaste, language: languageSettings.uiLocale),
                systemImage: "doc.on.clipboard"
              )
            }
            .accessibilityIdentifier("library.import.paste")
          } label: {
            Label(
              L10n.string(.libraryImportAction, language: languageSettings.uiLocale),
              systemImage: SemanticIcon.importAction.systemName
            )
          }
          .accessibilityIdentifier("library.import.menu")
        }
      }
    }
    .fileImporter(
      isPresented: $showsFileImporter,
      allowedContentTypes: [.json],
      allowsMultipleSelection: false
    ) { result in
      switch result {
      case .success(let urls):
        guard let url = urls.first else { return }
        Task {
          await persistenceController.previewLearningPackFile(at: url)
        }
      case .failure:
        persistenceController.reportLearningPackFileSelectionFailure()
      }
    }
    .sheet(isPresented: $showsPasteSheet) {
      LearningPackPasteView(json: $pastedJSON) {
        let data = Data(pastedJSON.utf8)
        showsPasteSheet = false
        Task {
          await persistenceController.previewLearningPackData(data)
        }
      }
      .environmentObject(languageSettings)
    }
    .sheet(item: pendingPreviewBinding) { preview in
      LearningPackPreviewView(preview: preview) {
        Task {
          await persistenceController.importPendingLearningPack()
        }
      } onCancel: {
        persistenceController.discardPendingLearningPack()
      }
      .environmentObject(languageSettings)
    }
    .alert(
      noticeBinding.wrappedValue?.title(language: languageSettings.uiLocale) ?? "",
      isPresented: Binding(
        get: { noticeBinding.wrappedValue != nil },
        set: { presented in
          if !presented {
            persistenceController.dismissLearningPackNotice()
          }
        }
      )
    ) {
      Button(L10n.string(.libraryCancel, language: languageSettings.uiLocale)) {
        persistenceController.dismissLearningPackNotice()
      }
      .accessibilityIdentifier("library.notice.dismiss")
    } message: {
      if let notice = noticeBinding.wrappedValue {
        Text(notice.message(language: languageSettings.uiLocale))
      }
    }
  }

  private var pendingPreviewBinding: Binding<LearningPackImportPreview?> {
    Binding(
      get: { persistenceController.pendingLearningPack },
      set: { preview in
        if preview == nil {
          persistenceController.discardPendingLearningPack()
        }
      }
    )
  }

  private var noticeBinding: Binding<LearningPackImportNotice?> {
    Binding(
      get: { persistenceController.learningPackNotice },
      set: { notice in
        if notice == nil {
          persistenceController.dismissLearningPackNotice()
        }
      }
    )
  }
}

private struct LibraryPackRow: View {
  @EnvironmentObject private var languageSettings: LanguageSettings
  let summary: LibraryPackSummary

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(alignment: .firstTextBaseline) {
        DirectionalText(
          text: summary.latest.title,
          language: contentLanguage(for: summary.latest.title),
          identifier: "library.pack.title.\(summary.id)"
        )
        .font(.headline)
        Spacer()
        Text(summary.state.title(language: languageSettings.uiLocale))
          .font(.caption.weight(.semibold))
          .padding(.horizontal, 8)
          .padding(.vertical, 4)
          .background(.tint.opacity(0.12), in: Capsule())
      }

      Text(
        String(
          format: L10n.string(.libraryPackRevision, language: languageSettings.uiLocale),
          summary.latest.revision
        )
      )
      .font(.subheadline)

      Text(
        String(
          format: L10n.string(.libraryPackCounts, language: languageSettings.uiLocale),
          summary.itemCount,
          summary.revisions.count
        )
      )
      .font(.footnote)
      .foregroundStyle(.secondary)
    }
    .padding(.vertical, 4)
  }

  private func contentLanguage(for text: String) -> AppLanguage {
    AppLanguage.inferredContentLanguage(
      for: text,
      fallback: summary.latest.languages.first ?? .english
    )
  }
}

private struct LearningPackPasteView: View {
  @Environment(\.dismiss) private var dismiss
  @EnvironmentObject private var languageSettings: LanguageSettings
  @Binding var json: String
  let onPreview: () -> Void

  var body: some View {
    NavigationStack {
      Form {
        Section {
          Text(L10n.string(.libraryPasteInstructions, language: languageSettings.uiLocale))
            .foregroundStyle(.secondary)

          TextEditor(text: $json)
            .font(.system(.footnote, design: .monospaced))
            .frame(minHeight: 260)
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityLabel(
              L10n.string(.libraryPastePlaceholder, language: languageSettings.uiLocale)
            )
            .accessibilityIdentifier("library.paste.editor")

        }

        Section(
          L10n.string(.librarySamplesSection, language: languageSettings.uiLocale)
        ) {
          sampleButton(.english, label: .librarySampleEnglish)
          sampleButton(.arabic, label: .librarySampleArabic)
          sampleButton(.mixed, label: .librarySampleMixed)
          sampleButton(.mixedRevision2, label: .librarySampleRevision)
          sampleButton(.corrupted, label: .librarySampleCorrupted)
        }
      }
      .navigationTitle(L10n.string(.libraryPasteTitle, language: languageSettings.uiLocale))
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(L10n.string(.libraryCancel, language: languageSettings.uiLocale)) {
            dismiss()
          }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button {
            onPreview()
          } label: {
            Label(
              L10n.string(.libraryPreviewAction, language: languageSettings.uiLocale),
              systemImage: "checkmark.shield"
            )
          }
          .disabled(json.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
          .accessibilityIdentifier("library.paste.preview")
        }
      }
    }
  }

  private func sampleButton(
    _ sample: Phase06SyntheticLearningPack,
    label: LocalizedCopy
  ) -> some View {
    Button(L10n.string(label, language: languageSettings.uiLocale)) {
      json = (try? sample.json()) ?? ""
    }
    .accessibilityIdentifier("library.sample.\(sample.rawValue)")
  }
}

private struct LearningPackPreviewView: View {
  @EnvironmentObject private var languageSettings: LanguageSettings
  let preview: LearningPackImportPreview
  let onConfirm: () -> Void
  let onCancel: () -> Void

  var body: some View {
    NavigationStack {
      List {
        Section {
          DirectionalText(
            text: preview.document.title,
            language: contentLanguage(for: preview.document.title),
            identifier: "library.preview.packTitle"
          )
          .font(.title2.bold())
          DirectionalText(
            text: preview.document.learningGoal,
            language: contentLanguage(for: preview.document.learningGoal),
            identifier: "library.preview.goal"
          )
          Text(
            String(
              format: L10n.string(.libraryPackRevision, language: languageSettings.uiLocale),
              preview.document.revision
            )
          )
          Text(
            String(
              format: L10n.string(.libraryPreviewCounts, language: languageSettings.uiLocale),
              preview.unitCount,
              preview.itemCount,
              preview.sourceCount,
              preview.evidenceCount
            )
          )
          .foregroundStyle(.secondary)
          Text(
            String(
              format: L10n.string(.libraryPreviewChecksum, language: languageSettings.uiLocale),
              String(preview.document.checksum.value.prefix(12))
            )
          )
          .font(.caption.monospaced())
          .textSelection(.enabled)
        }

        Section(L10n.string(.libraryDetailUnits, language: languageSettings.uiLocale)) {
          ForEach(preview.document.units) { unit in
            VStack(alignment: .leading) {
              DirectionalText(
                text: unit.title,
                language: contentLanguage(for: unit.title),
                identifier: "library.preview.unit.\(unit.id)"
              )
              .font(.headline)
              Text("\(unit.items.count)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            }
          }
        }
      }
      .navigationTitle(L10n.string(.libraryPreviewTitle, language: languageSettings.uiLocale))
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(L10n.string(.libraryCancel, language: languageSettings.uiLocale)) {
            onCancel()
          }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button(L10n.string(.libraryConfirmImport, language: languageSettings.uiLocale)) {
            onConfirm()
          }
          .accessibilityIdentifier("library.preview.confirm")
        }
      }
    }
    .interactiveDismissDisabled()
  }

  private func contentLanguage(for text: String) -> AppLanguage {
    AppLanguage.inferredContentLanguage(
      for: text,
      fallback: preview.document.languages.first ?? .english
    )
  }
}

private struct LibraryPackDetailView: View {
  @Environment(\.dismiss) private var dismiss
  @EnvironmentObject private var languageSettings: LanguageSettings
  @EnvironmentObject private var persistenceController: PersistenceController
  let summary: LibraryPackSummary
  @State private var pendingTopicDeletion: LearningPackUnitDocument?
  @State private var showsPackDeletion = false

  private var document: LearningPackDocument {
    summary.document
  }

  var body: some View {
    List {
      Section(L10n.string(.libraryDetailGoal, language: languageSettings.uiLocale)) {
        contentText(document.learningGoal, identifier: "library.detail.goal")
      }

      Section(L10n.string(.libraryDetailUnits, language: languageSettings.uiLocale)) {
        ForEach(summary.activeUnits) { unit in
          topicRow(unit)
        }
      }

      Section(L10n.string(.libraryDetailSources, language: languageSettings.uiLocale)) {
        ForEach(document.sources) { source in
          VStack(alignment: .leading, spacing: 4) {
            contentText(source.title, identifier: "library.detail.source.\(source.id)")
              .font(.headline)
            if let locator = source.locator {
              contentText(locator, identifier: "library.detail.source.locator.\(source.id)")
                .foregroundStyle(.secondary)
            }
            if let urlString = source.url, let url = URL(string: urlString) {
              Link(destination: url) {
                Label(
                  L10n.string(.libraryOpenSource, language: languageSettings.uiLocale),
                  systemImage: "link"
                )
              }
            }
          }
        }
      }

      Section(L10n.string(.libraryDetailEvidence, language: languageSettings.uiLocale)) {
        ForEach(document.evidence) { evidence in
          VStack(alignment: .leading, spacing: 4) {
            contentText(evidence.locator, identifier: "library.detail.evidence.\(evidence.id)")
              .font(.headline)
            if let excerpt = evidence.excerpt {
              contentText(excerpt, identifier: "library.detail.evidence.excerpt.\(evidence.id)")
                .foregroundStyle(.secondary)
            }
            Text(evidence.sourceID)
              .font(.caption.monospaced())
              .foregroundStyle(.tertiary)
          }
        }
      }

      Section(L10n.string(.libraryDetailRevisions, language: languageSettings.uiLocale)) {
        ForEach(summary.revisions, id: \.id) { revision in
          HStack {
            Text(
              String(
                format: L10n.string(.libraryPackRevision, language: languageSettings.uiLocale),
                revision.revision
              )
            )
            Spacer()
            if let checksum = revision.importedDocument?.checksum.value {
              Text(String(checksum.prefix(10)))
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
            }
          }
        }
      }

      dataControlsSection
    }
    .navigationTitle(summary.latest.title)
    .navigationBarTitleDisplayMode(.inline)
    .accessibilityIdentifier("library.detail.\(summary.id)")
    .confirmationDialog(
      languageSettings.uiLocale == .arabic
        ? "هل تريد حذف هذا الموضوع نهائيًا؟"
        : "Permanently delete this topic?",
      isPresented: Binding(
        get: { pendingTopicDeletion != nil },
        set: { if !$0 { pendingTopicDeletion = nil } }
      ),
      titleVisibility: .visible
    ) {
      if let unit = pendingTopicDeletion {
        Button(
          languageSettings.uiLocale == .arabic
            ? "حذف الموضوع وسجله"
            : "Delete topic and history",
          role: .destructive
        ) {
          pendingTopicDeletion = nil
          Task {
            await persistenceController.deleteLearningTopicAndHistory(unit, from: summary)
            dismiss()
          }
        }
      }
      Button(
        languageSettings.uiLocale == .arabic ? "إلغاء" : "Cancel",
        role: .cancel
      ) {}
    } message: {
      Text(
        languageSettings.uiLocale == .arabic
          ? "سيتم حذف عناصر الموضوع ومحاولاته ومراجعاته والحبر المرتبط به. لا يمكن التراجع عن ذلك."
          : "Its items, attempts, reviews, and related ink will be deleted. This cannot be undone."
      )
    }
    .confirmationDialog(
      languageSettings.uiLocale == .arabic
        ? "هل تريد حذف أحدث نسخة نهائيًا؟"
        : "Permanently delete the latest revision?",
      isPresented: $showsPackDeletion,
      titleVisibility: .visible
    ) {
      Button(
        languageSettings.uiLocale == .arabic
          ? "حذف النسخة وسجلها"
          : "Delete revision and history",
        role: .destructive
      ) {
        Task {
          await persistenceController.deleteLearningPackAndHistory(summary)
          dismiss()
        }
      }
      Button(
        languageSettings.uiLocale == .arabic ? "إلغاء" : "Cancel",
        role: .cancel
      ) {}
    } message: {
      Text(
        languageSettings.uiLocale == .arabic
          ? "سيتم حذف النسخة الأحدث ومحاولاتها ومراجعاتها والحبر المرتبط بها. لا يمكن التراجع عن ذلك."
          : "The latest revision, its attempts, reviews, and related ink will be deleted. This cannot be undone."
      )
    }
  }

  private func topicRow(_ unit: LearningPackUnitDocument) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      contentText(unit.title, identifier: "library.detail.unit.title.\(unit.id)")
        .font(.headline)
      contentText(unit.summary, identifier: "library.detail.unit.summary.\(unit.id)")
        .foregroundStyle(.secondary)
      Text("\(unit.items.count)")
        .font(.caption.monospacedDigit())
        .foregroundStyle(.secondary)
      Button(role: .destructive) {
        pendingTopicDeletion = unit
      } label: {
        Label(
          languageSettings.uiLocale == .arabic
            ? "حذف هذا الموضوع وسجله"
            : "Delete this topic and its history",
          systemImage: "trash"
        )
        .font(.footnote)
      }
      .padding(.top, 4)
      .accessibilityIdentifier("library.topic.delete.\(unit.id)")
    }
  }

  private var dataControlsSection: some View {
    Section {
      Button(role: .destructive) {
        showsPackDeletion = true
      } label: {
        Label(
          languageSettings.uiLocale == .arabic
            ? "حذف أحدث نسخة وسجلها"
            : "Delete latest revision and its history",
          systemImage: "trash"
        )
      }
      .accessibilityIdentifier("library.pack.delete")
    } header: {
      Text(languageSettings.uiLocale == .arabic ? "التحكم بالبيانات" : "Data controls")
    } footer: {
      Text(
        languageSettings.uiLocale == .arabic
          ? "يؤدي حذف المحتوى إلى حذف المحاولات والمراجعات والحبر المرتبط به أيضًا. صدّر بياناتك أولًا عند الحاجة."
          : "Deleting content also deletes its linked attempts, reviews, and ink. Export first if needed."
      )
    }
  }

  private func contentText(_ text: String, identifier: String) -> some View {
    DirectionalText(
      text: text,
      language: AppLanguage.inferredContentLanguage(
        for: text,
        fallback: document.languages.first ?? .english
      ),
      identifier: identifier
    )
  }
}
