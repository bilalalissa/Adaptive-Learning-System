import SwiftUI

struct SessionView: View {
  @EnvironmentObject private var languageSettings: LanguageSettings
  @EnvironmentObject private var persistenceController: PersistenceController
  @State private var showsEndConfirmation = false

  var body: some View {
    NavigationStack {
      content
        .navigationTitle(AppSection.session.title(language: languageSettings.uiLocale))
        .toolbar { sessionToolbar }
    }
    .alert(
      L10n.string(.sessionNoticeTitle, language: languageSettings.uiLocale),
      isPresented: noticeIsPresented
    ) {
      Button(L10n.string(.sessionDone, language: languageSettings.uiLocale)) {
        persistenceController.dismissSessionNotice()
      }
    } message: {
      if let notice = persistenceController.sessionNotice {
        Text(noticeMessage(notice))
      }
    }
    .confirmationDialog(
      L10n.string(.sessionEndConfirmTitle, language: languageSettings.uiLocale),
      isPresented: $showsEndConfirmation,
      titleVisibility: .visible
    ) {
      Button(
        L10n.string(.sessionEnd, language: languageSettings.uiLocale),
        role: .destructive
      ) {
        perform(.abandon)
      }
      Button(
        L10n.string(.sessionCancel, language: languageSettings.uiLocale),
        role: .cancel
      ) {}
    } message: {
      Text(L10n.string(.sessionEndConfirmMessage, language: languageSettings.uiLocale))
    }
  }

  @ViewBuilder
  private var content: some View {
    switch persistenceController.state {
    case .idle, .preparing:
      SwiftUI.ProgressView()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    case .failed:
      ContentUnavailableView(
        L10n.string(.sessionNoticeTitle, language: languageSettings.uiLocale),
        systemImage: "exclamationmark.lock",
        description: Text(
          L10n.string(.sessionNoticeSave, language: languageSettings.uiLocale)
        )
      )
    case .ready:
      if let runtime = persistenceController.sessionRuntime {
        switch runtime.record.status {
        case .active:
          SessionActiveView(
            runtime: runtime,
            inkArtifact: runtime.currentItem.flatMap {
              persistenceController.sessionInkArtifactsByItemID[$0.id]
            },
            isWorking: persistenceController.isSessionWorking,
            isSemanticAssessmentWorking: persistenceController.isSemanticAssessmentWorking,
            semanticAssessmentFailure: persistenceController.semanticAssessmentFailure,
            perform: perform,
            assessSemantic: {
              assessSemantic(runtime: runtime)
            },
            dismissSemanticFailure: persistenceController.dismissSemanticAssessmentFailure,
            queueDraft: persistenceController.queueSessionDraft,
            queueInkDraft: persistenceController.queueSessionInkDraft,
            submitInk: { update in
              Task {
                await persistenceController.submitHandwritingAttempt(update)
              }
            },
            deleteInk: { itemID in
              Task {
                await persistenceController.deleteSessionInkArtifact(itemID: itemID)
              }
            }
          )
          .id(
            "\(runtime.record.id)-\(runtime.record.currentItemIndex)-\(runtime.record.currentStep.rawValue)"
          )
        case .paused:
          SessionPausedView(runtime: runtime, perform: perform)
        case .completed, .abandoned:
          SessionTerminalView(runtime: runtime) {
            persistenceController.clearTerminalSession()
          }
        }
      } else {
        SessionChooserView(
          packs: persistenceController.libraryPacks,
          isWorking: persistenceController.isSessionWorking
        ) { packID, revision in
          Task {
            await persistenceController.startSession(packID: packID, revision: revision)
          }
        }
      }
    }
  }

  @ToolbarContentBuilder
  private var sessionToolbar: some ToolbarContent {
    if let runtime = persistenceController.sessionRuntime,
      runtime.record.status == .active || runtime.record.status == .paused
    {
      if runtime.record.status == .active {
        ToolbarItem(placement: .primaryAction) {
          Button {
            perform(.pause)
          } label: {
            Label(
              L10n.string(.sessionPause, language: languageSettings.uiLocale),
              systemImage: "pause.fill"
            )
          }
          .disabled(persistenceController.isSessionWorking)
          .accessibilityIdentifier("session.pause")
        }
      }

      ToolbarItem(placement: .secondaryAction) {
        Button(role: .destructive) {
          showsEndConfirmation = true
        } label: {
          Label(
            L10n.string(.sessionEnd, language: languageSettings.uiLocale),
            systemImage: "xmark.circle"
          )
        }
        .disabled(persistenceController.isSessionWorking)
        .accessibilityIdentifier("session.end")
      }
    }
  }

  private var noticeIsPresented: Binding<Bool> {
    Binding(
      get: { persistenceController.sessionNotice != nil },
      set: { presented in
        if !presented {
          persistenceController.dismissSessionNotice()
        }
      }
    )
  }

  private func noticeMessage(_ notice: SessionNotice) -> String {
    let key: LocalizedCopy
    switch notice {
    case .noLearningPacks: key = .sessionNoticeNoPacks
    case .unavailablePack: key = .sessionNoticeUnavailable
    case .recoveryBlocked: key = .sessionNoticeRecovery
    case .saveFailed: key = .sessionNoticeSave
    case .inkTooLarge: key = .sessionNoticeInkTooLarge
    case .actionBlocked: key = .sessionNoticeAction
    }
    return L10n.string(key, language: languageSettings.uiLocale)
  }

  private func perform(_ action: SessionAction) {
    Task {
      await persistenceController.performSessionAction(action)
    }
  }

  private func assessSemantic(runtime: SessionRuntimeState) {
    let response =
      runtime.currentEvent?.answerText
      ?? runtime.currentEvent?.approvedRecognitionText
      ?? ""
    let content = runtime.currentItem?.prompt ?? runtime.context.learningGoal
    let answerLanguage = languageSettings.resolvedAnswerLanguage(
      for: response,
      contentText: content
    )
    let feedbackLanguage = languageSettings.resolvedFeedbackLanguage(
      answerText: response,
      contentText: content
    )
    Task {
      await persistenceController.assessCurrentResponse(
        answerLanguage: answerLanguage,
        feedbackLanguage: feedbackLanguage
      )
    }
  }
}

private struct SessionChooserView: View {
  @EnvironmentObject private var languageSettings: LanguageSettings
  let packs: [LibraryPackSummary]
  let isWorking: Bool
  let onStart: (String, Int) -> Void

  var body: some View {
    if packs.isEmpty {
      ContentUnavailableView(
        L10n.string(.sessionNoPacksTitle, language: languageSettings.uiLocale),
        systemImage: "books.vertical",
        description: Text(
          L10n.string(.sessionNoPacksMessage, language: languageSettings.uiLocale)
        )
      )
      .accessibilityIdentifier("session.noPacks")
    } else {
      List {
        Section {
          Text(L10n.string(.sessionChooseMessage, language: languageSettings.uiLocale))
            .foregroundStyle(.secondary)
        }

        Section(L10n.string(.sessionChooseTitle, language: languageSettings.uiLocale)) {
          ForEach(packs) { summary in
            Button {
              onStart(summary.latest.packID, summary.latest.revision)
            } label: {
              HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                  DirectionalText(
                    text: summary.latest.title,
                    language: AppLanguage.inferredContentLanguage(
                      for: summary.latest.title,
                      fallback: summary.latest.languages.first ?? .english
                    ),
                    identifier: "session.pack.title.\(summary.id)"
                  )
                  Text(
                    String(
                      format: L10n.string(
                        .libraryPackCounts,
                        language: languageSettings.uiLocale
                      ),
                      summary.itemCount,
                      summary.revisions.count
                    )
                  )
                  .font(.caption)
                  .foregroundStyle(.secondary)
                }
                Spacer()
                Label(
                  L10n.string(.sessionStart, language: languageSettings.uiLocale),
                  systemImage: "play.fill"
                )
                .labelStyle(.iconOnly)
              }
            }
            .disabled(isWorking)
            .accessibilityIdentifier("session.start.\(summary.id)")
          }
        }
      }
      .listStyle(.insetGrouped)
    }
  }
}

private struct SessionActiveView: View {
  @EnvironmentObject private var languageSettings: LanguageSettings
  let runtime: SessionRuntimeState
  let inkArtifact: InkArtifact?
  let isWorking: Bool
  let isSemanticAssessmentWorking: Bool
  let semanticAssessmentFailure: SemanticAssessmentError?
  let perform: (SessionAction) -> Void
  let assessSemantic: () -> Void
  let dismissSemanticFailure: () -> Void
  let queueDraft: (SessionDraftUpdate) -> Void
  let queueInkDraft: (SessionInkDraftUpdate) -> Void
  let submitInk: (SessionInkDraftUpdate) -> Void
  let deleteInk: (UUID) -> Void

  @State private var activationText: String
  @State private var answerText: String
  @State private var correctionText: String
  @State private var transferText: String
  @State private var inputMode: PracticeInputMode
  @State private var retentionPolicy: InkRetentionPolicy
  @State private var showsClearConfirmation = false
  @State private var showsDeleteConfirmation = false
  @StateObject private var handwritingModel: HandwritingCanvasModel
  @StateObject private var recognitionModel: HandwritingRecognitionModel

  init(
    runtime: SessionRuntimeState,
    inkArtifact: InkArtifact?,
    isWorking: Bool,
    isSemanticAssessmentWorking: Bool,
    semanticAssessmentFailure: SemanticAssessmentError?,
    perform: @escaping (SessionAction) -> Void,
    assessSemantic: @escaping () -> Void,
    dismissSemanticFailure: @escaping () -> Void,
    queueDraft: @escaping (SessionDraftUpdate) -> Void,
    queueInkDraft: @escaping (SessionInkDraftUpdate) -> Void,
    submitInk: @escaping (SessionInkDraftUpdate) -> Void,
    deleteInk: @escaping (UUID) -> Void
  ) {
    self.runtime = runtime
    self.inkArtifact = inkArtifact
    self.isWorking = isWorking
    self.isSemanticAssessmentWorking = isSemanticAssessmentWorking
    self.semanticAssessmentFailure = semanticAssessmentFailure
    self.perform = perform
    self.assessSemantic = assessSemantic
    self.dismissSemanticFailure = dismissSemanticFailure
    self.queueDraft = queueDraft
    self.queueInkDraft = queueInkDraft
    self.submitInk = submitInk
    self.deleteInk = deleteInk
    _activationText = State(initialValue: runtime.record.activationText ?? "")
    _answerText = State(initialValue: runtime.currentEvent?.answerText ?? "")
    _correctionText = State(initialValue: runtime.currentEvent?.correctionText ?? "")
    _transferText = State(initialValue: runtime.currentEvent?.transferText ?? "")
    _inputMode = State(
      initialValue: runtime.currentEvent?.behavior.inputMode
        ?? (inkArtifact == nil ? .keyboard : .handwriting)
    )
    _retentionPolicy = State(initialValue: inkArtifact?.retentionPolicy ?? .keepWithAttempt)
    _handwritingModel = StateObject(
      wrappedValue: HandwritingCanvasModel(inkData: inkArtifact?.inkData)
    )
    _recognitionModel = StateObject(
      wrappedValue: HandwritingRecognitionModel(artifact: inkArtifact)
    )
  }

  var body: some View {
    ScrollView {
      VStack(spacing: 20) {
        SessionLocationBar(runtime: runtime)
        stepNavigationBar
        stepCard
      }
      .frame(maxWidth: 820)
      .padding()
      .frame(maxWidth: .infinity)
    }
    .overlay {
      if isWorking {
        SwiftUI.ProgressView()
          .padding(18)
          .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
      }
    }
    .confirmationDialog(
      L10n.string(.sessionInkClearConfirm, language: languageSettings.uiLocale),
      isPresented: $showsClearConfirmation,
      titleVisibility: .visible
    ) {
      Button(
        L10n.string(.sessionInkClear, language: languageSettings.uiLocale),
        role: .destructive
      ) {
        handwritingModel.clear()
      }
      Button(L10n.string(.sessionCancel, language: languageSettings.uiLocale), role: .cancel) {}
    }
    .confirmationDialog(
      L10n.string(.sessionInkDeleteConfirm, language: languageSettings.uiLocale),
      isPresented: $showsDeleteConfirmation,
      titleVisibility: .visible
    ) {
      Button(
        L10n.string(.sessionInkDelete, language: languageSettings.uiLocale),
        role: .destructive
      ) {
        if let itemID = runtime.currentItem?.id {
          deleteInk(itemID)
        }
      }
      Button(L10n.string(.sessionCancel, language: languageSettings.uiLocale), role: .cancel) {}
    }
  }

  private var stepNavigationBar: some View {
    HStack {
      Button {
        perform(.previous)
      } label: {
        Label(
          L10n.string(.sessionPrevious, language: languageSettings.uiLocale),
          systemImage: "chevron.backward"
        )
      }
      .disabled(!runtime.canGoPrevious || isWorking)
      .accessibilityIdentifier("session.previous")

      Spacer()

      if runtime.canSkip {
        Button {
          perform(.skip)
        } label: {
          Label(
            L10n.string(.sessionSkip, language: languageSettings.uiLocale),
            systemImage: "forward.end"
          )
        }
        .disabled(isWorking)
        .accessibilityIdentifier("session.skip")
      }
    }
    .padding(.horizontal)
    .frame(minHeight: 44)
    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
  }

  @ViewBuilder
  private var stepCard: some View {
    VStack(alignment: .leading, spacing: 18) {
      Label(
        stepTitle(runtime.record.currentStep),
        systemImage: stepSymbol(runtime.record.currentStep)
      )
      .font(.title2.bold())
      .accessibilityIdentifier("session.step.\(runtime.record.currentStep.rawValue)")

      Divider()

      switch runtime.record.currentStep {
      case .prepare:
        prepareStep
      case .activation:
        activationStep
      case .learning:
        learningStep
      case .attempt:
        attemptStep
      case .confidence:
        confidenceStep
      case .feedback:
        feedbackStep
      case .correct:
        correctionStep
      case .transfer:
        transferStep
      case .scheduling:
        schedulingStep
      case .close:
        closeStep
      }
    }
    .padding(24)
    .background(.background, in: RoundedRectangle(cornerRadius: 22))
    .shadow(color: .black.opacity(0.06), radius: 12, y: 4)
  }

  private var prepareStep: some View {
    VStack(alignment: .leading, spacing: 16) {
      DirectionalText(
        text: runtime.context.packTitle,
        language: contentLanguage(runtime.context.packTitle),
        identifier: "session.packTitle"
      )
      .font(.title.bold())

      Text(L10n.string(.sessionPrepareMessage, language: languageSettings.uiLocale))
        .foregroundStyle(.secondary)

      Text(L10n.string(.sessionLearningGoal, language: languageSettings.uiLocale))
        .font(.headline)
      DirectionalText(
        text: runtime.context.learningGoal,
        language: contentLanguage(runtime.context.learningGoal),
        identifier: "session.learningGoal"
      )

      primaryButton(.sessionBegin, identifier: "session.begin") {
        perform(.begin)
      }
    }
  }

  private var activationStep: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text(L10n.string(.sessionActivationPrompt, language: languageSettings.uiLocale))
      SessionTextEditor(
        text: $activationText,
        language: answerLanguage(activationText),
        identifier: "session.activation.editor",
        placeholder: L10n.string(
          .sessionActivationPlaceholder,
          language: languageSettings.uiLocale
        ),
        onTextChange: { saveDraft(.activation, text: $0) }
      )
      primaryButton(.sessionBeginRecall, identifier: "session.activation.continue") {
        perform(.submitActivation(activationText))
      }
    }
  }

  private var learningStep: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text(L10n.string(.sessionLearningMessage, language: languageSettings.uiLocale))
        .foregroundStyle(.secondary)
      ForEach(Array(runtime.context.unitSummaries.enumerated()), id: \.offset) { index, summary in
        DirectionalText(
          text: summary,
          language: contentLanguage(summary),
          identifier: "session.learning.summary.\(index)"
        )
        if index + 1 < runtime.context.unitSummaries.count {
          Divider()
        }
      }
      primaryButton(.sessionBeginRecall, identifier: "session.learning.continue") {
        perform(.continueLearning)
      }
    }
  }

  private var attemptStep: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text(L10n.string(.sessionAttemptMessage, language: languageSettings.uiLocale))
        .foregroundStyle(.secondary)
      prompt
      Label(
        L10n.string(.sessionAnswerHidden, language: languageSettings.uiLocale),
        systemImage: "eye.slash"
      )
      .font(.subheadline.weight(.semibold))
      .foregroundStyle(.green)
      .accessibilityIdentifier("session.answer.hidden")

      Picker(
        L10n.string(.sessionInputMode, language: languageSettings.uiLocale),
        selection: $inputMode
      ) {
        Text(L10n.string(.sessionInputKeyboard, language: languageSettings.uiLocale))
          .tag(PracticeInputMode.keyboard)
        Text(L10n.string(.sessionInputHandwriting, language: languageSettings.uiLocale))
          .tag(PracticeInputMode.handwriting)
      }
      .pickerStyle(.segmented)
      .accessibilityIdentifier("session.input.mode")

      if inputMode == .handwriting {
        handwritingAttempt
      } else {
        SessionTextEditor(
          text: $answerText,
          language: answerLanguage(answerText),
          identifier: "session.answer.editor",
          placeholder: L10n.string(.sessionAnswerPlaceholder, language: languageSettings.uiLocale),
          onTextChange: { saveDraft(.answer, text: $0) }
        )
        primaryButton(.sessionSubmitAnswer, identifier: "session.answer.submit") {
          perform(.submitAnswer(answerText))
        }
        .disabled(answerText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      }
    }
  }

  private var handwritingAttempt: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 10) {
        handwritingToolButton(.pen, key: .sessionInkPen, symbol: "pencil.tip")
        handwritingToolButton(.eraser, key: .sessionInkEraser, symbol: "eraser")
        handwritingToolButton(.lasso, key: .sessionInkLasso, symbol: "lasso")
        Spacer()
        Button {
          handwritingModel.undo()
        } label: {
          Label(
            L10n.string(.sessionInkUndo, language: languageSettings.uiLocale),
            systemImage: "arrow.uturn.backward")
        }
        .disabled(!handwritingModel.canUndo)
        .accessibilityIdentifier("session.handwriting.undo")
        Button {
          handwritingModel.redo()
        } label: {
          Label(
            L10n.string(.sessionInkRedo, language: languageSettings.uiLocale),
            systemImage: "arrow.uturn.forward")
        }
        .disabled(!handwritingModel.canRedo)
        .accessibilityIdentifier("session.handwriting.redo")
        Button(role: .destructive) {
          showsClearConfirmation = true
        } label: {
          Label(
            L10n.string(.sessionInkClear, language: languageSettings.uiLocale), systemImage: "trash"
          )
        }
        .disabled(!handwritingModel.hasInk)
        .accessibilityIdentifier("session.handwriting.clear")
      }
      .labelStyle(.iconOnly)

      HandwritingCanvas(
        model: handwritingModel,
        accessibilityLabel: languageSettings.uiLocale == .arabic
          ? "لوحة الكتابة بخط اليد"
          : "Handwriting canvas",
        accessibilityHint: languageSettings.uiLocale == .arabic
          ? "اكتب باستخدام Apple Pencil أو اللمس. استخدم أزرار الأداة والتراجع والإعادة والمسح المسمّاة أعلاه."
          : "Draw with Apple Pencil or touch. Use the labeled tool, undo, redo, and clear controls above."
      )
      .frame(minHeight: 340)
      .clipShape(RoundedRectangle(cornerRadius: 12))
      .overlay {
        RoundedRectangle(cornerRadius: 12)
          .stroke(Color.secondary.opacity(0.25))
      }
      .onAppear {
        handwritingModel.onChange = { snapshot in
          recognitionModel.invalidateForInkChange()
          queueInkDraft(makeInkUpdate(snapshot))
        }
      }

      Picker(
        L10n.string(.sessionInkContentType, language: languageSettings.uiLocale),
        selection: Binding(
          get: { recognitionModel.contentKind },
          set: { kind in
            recognitionModel.changeContentKind(kind)
            let snapshot = handwritingModel.snapshot()
            guard !snapshot.isEmpty else { return }
            queueInkDraft(makeInkUpdate(snapshot))
          }
        )
      ) {
        ForEach(InkContentKind.allCases) { kind in
          Text(contentKindLabel(kind)).tag(kind)
        }
      }
      .pickerStyle(.segmented)
      .accessibilityIdentifier("session.handwriting.contentKind")

      Picker(
        L10n.string(.sessionInkRetention, language: languageSettings.uiLocale),
        selection: $retentionPolicy
      ) {
        ForEach(InkRetentionPolicy.allCases, id: \.rawValue) { policy in
          Text(retentionLabel(policy)).tag(policy)
        }
      }
      .onChange(of: retentionPolicy) { _, _ in
        let snapshot = handwritingModel.snapshot()
        guard !snapshot.isEmpty else { return }
        queueInkDraft(makeInkUpdate(snapshot))
      }
      .accessibilityIdentifier("session.handwriting.retention")

      Text(L10n.string(.sessionInkRecognitionPrivate, language: languageSettings.uiLocale))
        .font(.footnote)
        .foregroundStyle(.secondary)

      if recognitionModel.contentKind == .text || recognitionModel.contentKind == .unknown {
        Button {
          recognizeInk()
        } label: {
          Label(
            L10n.string(.sessionInkRecognize, language: languageSettings.uiLocale),
            systemImage: "text.viewfinder"
          )
          .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .disabled(!handwritingModel.hasInk || recognitionModel.isRecognizing || isWorking)
        .accessibilityIdentifier("session.handwriting.recognize")
      }

      if recognitionModel.isRecognizing {
        HStack {
          SwiftUI.ProgressView()
          Text(L10n.string(.sessionInkRecognizing, language: languageSettings.uiLocale))
        }
        .accessibilityIdentifier("session.handwriting.recognizing")
      }

      if !recognitionModel.candidates.isEmpty {
        VStack(alignment: .leading, spacing: 10) {
          Text(L10n.string(.sessionInkCandidates, language: languageSettings.uiLocale))
            .font(.headline)
          ForEach(Array(recognitionModel.candidates.enumerated()), id: \.offset) {
            index, candidate in
            Button {
              recognitionModel.selectCandidate(candidate)
              queueInkDraft(makeInkUpdate(handwritingModel.snapshot()))
            } label: {
              HStack(alignment: .firstTextBaseline) {
                DirectionalText(
                  text: candidate.text,
                  language: answerLanguage(candidate.text),
                  identifier: "session.handwriting.candidate.\(index)"
                )
                Spacer()
                Text(
                  String(
                    format: L10n.string(
                      .sessionInkConfidence,
                      language: languageSettings.uiLocale
                    ),
                    Int((candidate.confidence * 100).rounded())
                  )
                )
                .font(.caption)
                .foregroundStyle(.secondary)
              }
            }
            .buttonStyle(.bordered)
          }
        }
      }

      if recognitionModel.reviewStatus == .candidate
        || !recognitionModel.editedText.isEmpty
      {
        Text(L10n.string(.sessionInkEditRecognized, language: languageSettings.uiLocale))
          .font(.headline)
        SessionTextEditor(
          text: $recognitionModel.editedText,
          language: answerLanguage(recognitionModel.editedText),
          identifier: "session.handwriting.recognized.editor",
          placeholder: L10n.string(
            .sessionInkRecognizedPlaceholder,
            language: languageSettings.uiLocale
          ),
          onTextChange: { _ in
            queueInkDraft(makeInkUpdate(handwritingModel.snapshot()))
          }
        )
      }

      if recognitionModel.failure != nil {
        Label(
          L10n.string(.sessionInkRecognitionFailed, language: languageSettings.uiLocale),
          systemImage: "exclamationmark.triangle"
        )
        .font(.footnote)
        .foregroundStyle(.secondary)
        .accessibilityIdentifier("session.handwriting.recognitionFailure")
      }

      if recognitionModel.contentKind == .drawing || recognitionModel.contentKind == .equation {
        Text(L10n.string(.sessionInkNonTextMessage, language: languageSettings.uiLocale))
          .font(.footnote)
          .foregroundStyle(.secondary)
      }

      if recognitionModel.canApproveText {
        primaryButton(
          .sessionInkApprove,
          identifier: "session.handwriting.approve"
        ) {
          guard recognitionModel.approveText() else { return }
          submitInk(makeInkUpdate(handwritingModel.snapshot()))
        }
      }

      Button {
        recognitionModel.chooseManualFallback()
        submitInk(makeInkUpdate(handwritingModel.snapshot()))
      } label: {
        Text(L10n.string(.sessionInkManualFallback, language: languageSettings.uiLocale))
          .frame(maxWidth: .infinity)
      }
      .buttonStyle(.bordered)
      .controlSize(.large)
      .disabled(!handwritingModel.hasInk || recognitionModel.isRecognizing || isWorking)
      .accessibilityIdentifier("session.handwriting.manualFallback")
    }
  }

  private var confidenceStep: some View {
    VStack(alignment: .leading, spacing: 16) {
      prompt
      Text(L10n.string(.sessionConfidencePrompt, language: languageSettings.uiLocale))
        .font(.headline)
      Text(L10n.string(.sessionConfidenceScale, language: languageSettings.uiLocale))
        .font(.footnote)
        .foregroundStyle(.secondary)
      HStack(spacing: 12) {
        ForEach([0, 25, 50, 75, 100], id: \.self) { confidence in
          Button("\(confidence)") {
            perform(.submitConfidence(confidence))
          }
          .buttonStyle(.bordered)
          .frame(maxWidth: .infinity)
          .disabled(isWorking)
          .accessibilityIdentifier("session.confidence.\(confidence)")
        }
      }
    }
  }

  private var feedbackStep: some View {
    VStack(alignment: .leading, spacing: 16) {
      VStack(alignment: .leading, spacing: 8) {
        Label(
          L10n.string(.sessionSemanticDisclosureTitle, language: languageSettings.uiLocale),
          systemImage: "brain.head.profile"
        )
        .font(.headline)
        Text(
          L10n.string(.sessionSemanticDisclosureMessage, language: languageSettings.uiLocale)
        )
        .font(.footnote)
        .foregroundStyle(.secondary)
      }
      .padding(14)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(Color.accentColor.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
      .accessibilityElement(children: .combine)
      .accessibilityIdentifier("session.semantic.disclosure")

      responseComparison

      if let assessment = runtime.currentEvent?.semanticAssessment {
        semanticAssessmentCard(assessment)
      } else {
        Button {
          dismissSemanticFailure()
          assessSemantic()
        } label: {
          if isSemanticAssessmentWorking {
            HStack {
              SwiftUI.ProgressView()
              Text(
                L10n.string(.sessionSemanticAssessing, language: languageSettings.uiLocale)
              )
            }
            .frame(maxWidth: .infinity)
          } else {
            Label(
              L10n.string(.sessionSemanticAssess, language: languageSettings.uiLocale),
              systemImage: "sparkles"
            )
            .frame(maxWidth: .infinity)
          }
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(isWorking || isSemanticAssessmentWorking || semanticResponseUnavailable)
        .accessibilityIdentifier("session.semantic.assess")

        if semanticResponseUnavailable {
          Text(L10n.string(.sessionSemanticUnavailable, language: languageSettings.uiLocale))
            .font(.footnote)
            .foregroundStyle(.secondary)
            .accessibilityIdentifier("session.semantic.responseUnavailable")
        }
      }

      if let semanticAssessmentFailure {
        Label(
          semanticFailureText(semanticAssessmentFailure),
          systemImage: "exclamationmark.triangle"
        )
        .font(.footnote)
        .foregroundStyle(.secondary)
        .accessibilityIdentifier("session.semantic.failure")
      }

      VStack(alignment: .leading, spacing: 6) {
        Label(
          L10n.string(.sessionManualComparisonTitle, language: languageSettings.uiLocale),
          systemImage: "person.fill.checkmark"
        )
        .font(.headline)
        Text(L10n.string(.sessionManualComparisonMessage, language: languageSettings.uiLocale))
          .font(.footnote)
          .foregroundStyle(.secondary)
      }
      .accessibilityElement(children: .combine)
      .accessibilityIdentifier("session.feedback.manualDisclosure")

      Text(L10n.string(.sessionSelfAssessmentPrompt, language: languageSettings.uiLocale))
        .font(.headline)
      HStack(spacing: 12) {
        assessmentButton(.incorrect, key: .sessionAssessmentIncorrect)
        assessmentButton(.partial, key: .sessionAssessmentPartial)
        assessmentButton(.correct, key: .sessionAssessmentCorrect)
      }
    }
  }

  private var semanticResponseUnavailable: Bool {
    guard let event = runtime.currentEvent else { return true }
    if let answer = event.answerText,
      !answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    {
      return false
    }
    if let recognized = event.approvedRecognitionText,
      !recognized.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    {
      return false
    }
    return true
  }

  private func semanticAssessmentCard(_ assessment: SemanticAssessmentResult) -> some View {
    let hintLevel = runtime.currentEvent?.semanticHintLevelUsed ?? 0
    return VStack(alignment: .leading, spacing: 14) {
      HStack {
        Label(
          String(
            format: L10n.string(.sessionSemanticScore, language: languageSettings.uiLocale),
            Int((assessment.score * 100).rounded())
          ),
          systemImage: "checkmark.seal"
        )
        .font(.headline)
        Spacer()
        Text(
          String(
            format: L10n.string(
              .sessionSemanticProviderConfidence,
              language: languageSettings.uiLocale
            ),
            Int((assessment.confidence * 100).rounded())
          )
        )
        .font(.caption)
        .foregroundStyle(.secondary)
      }

      DirectionalText(
        text: assessment.feedback,
        language: feedbackLanguage(assessment.feedback),
        identifier: "session.semantic.feedback"
      )

      Text(
        String(
          format: L10n.string(.sessionSemanticSuggested, language: languageSettings.uiLocale),
          assessmentLabel(assessment.suggestedAssessment)
        )
      )
      .font(.subheadline.weight(.semibold))

      if hintLevel >= 1 {
        semanticList(
          title: .sessionSemanticMatched,
          values: assessment.matchedPoints,
          identifier: "session.semantic.matched"
        )
      }
      if hintLevel >= 2 {
        semanticList(
          title: .sessionSemanticMissing,
          values: assessment.missingPoints,
          identifier: "session.semantic.missing"
        )
        semanticList(
          title: .sessionSemanticMisconceptions,
          values: assessment.misconceptions,
          identifier: "session.semantic.misconceptions"
        )
        semanticList(
          title: .sessionSemanticUnsupported,
          values: assessment.unsupportedClaims,
          identifier: "session.semantic.unsupported"
        )
      }
      if hintLevel >= 3 {
        Text(L10n.string(.sessionSemanticCorrection, language: languageSettings.uiLocale))
          .font(.headline)
        DirectionalText(
          text: assessment.correction,
          language: contentLanguage(assessment.correction),
          identifier: "session.semantic.correction"
        )
        semanticList(
          title: .sessionSemanticEvidence,
          values: assessment.evidence.map { "\($0.id): \($0.rationale)" },
          identifier: "session.semantic.evidence"
        )
      }

      if hintLevel < 3 {
        Button {
          perform(.requestSemanticHint(hintLevel + 1))
        } label: {
          Label(semanticHintLabel(hintLevel + 1), systemImage: "lightbulb")
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .disabled(isWorking)
        .accessibilityIdentifier("session.semantic.hint.\(hintLevel + 1)")
      }
    }
    .padding(16)
    .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 14))
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("session.semantic.result")
  }

  @ViewBuilder
  private func semanticList(
    title: LocalizedCopy,
    values: [String],
    identifier: String
  ) -> some View {
    if !values.isEmpty {
      VStack(alignment: .leading, spacing: 6) {
        Text(L10n.string(title, language: languageSettings.uiLocale))
          .font(.headline)
        ForEach(Array(values.enumerated()), id: \.offset) { index, value in
          HStack(alignment: .firstTextBaseline) {
            Image(systemName: "circle.fill")
              .font(.system(size: 5))
            DirectionalText(
              text: value,
              language: feedbackLanguage(value),
              identifier: "\(identifier).\(index)"
            )
          }
        }
      }
      .accessibilityIdentifier(identifier)
    }
  }

  private var correctionStep: some View {
    VStack(alignment: .leading, spacing: 16) {
      responseComparison
      if runtime.currentEvent?.semanticAssessmentOverride != nil {
        Label(
          L10n.string(.sessionSemanticOverrideNotice, language: languageSettings.uiLocale),
          systemImage: "person.crop.circle.badge.checkmark"
        )
        .font(.footnote)
        .foregroundStyle(.secondary)
        .accessibilityIdentifier("session.semantic.override")
      }
      Text(L10n.string(.sessionCorrectionPrompt, language: languageSettings.uiLocale))
        .font(.headline)
      SessionTextEditor(
        text: $correctionText,
        language: answerLanguage(correctionText),
        identifier: "session.correction.editor",
        placeholder: L10n.string(
          .sessionCorrectionPlaceholder,
          language: languageSettings.uiLocale
        ),
        onTextChange: { saveDraft(.correction, text: $0) }
      )
      primaryButton(.sessionSaveCorrection, identifier: "session.correction.submit") {
        perform(.submitCorrection(correctionText))
      }
      .disabled(correctionText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }
  }

  private var transferStep: some View {
    VStack(alignment: .leading, spacing: 16) {
      prompt
      Text(L10n.string(.sessionTransferPrompt, language: languageSettings.uiLocale))
        .font(.headline)
      SessionTextEditor(
        text: $transferText,
        language: answerLanguage(transferText),
        identifier: "session.transfer.editor",
        placeholder: L10n.string(.sessionTransferPlaceholder, language: languageSettings.uiLocale),
        onTextChange: { saveDraft(.transfer, text: $0) }
      )
      primaryButton(.sessionSaveTransfer, identifier: "session.transfer.submit") {
        perform(.submitTransfer(transferText))
      }
      .disabled(transferText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }
  }

  private var schedulingStep: some View {
    VStack(alignment: .leading, spacing: 16) {
      if let event = runtime.currentEvent,
        let days = event.scheduledIntervalDays,
        let dueAt = event.scheduledReviewAt
      {
        Label(
          String(
            format: L10n.string(.sessionScheduleDays, language: languageSettings.uiLocale),
            days
          ),
          systemImage: "calendar.badge.clock"
        )
        .font(.title3.bold())
        .accessibilityIdentifier("session.schedule.interval")

        Text(dueAt.formatted(date: .long, time: .omitted))
          .foregroundStyle(.secondary)
          .accessibilityIdentifier("session.schedule.date")

        Text(L10n.string(.sessionScheduleMessage, language: languageSettings.uiLocale))
          .font(.footnote)
          .foregroundStyle(.secondary)

        if let reasons = event.schedulingReasonCodes {
          VStack(alignment: .leading, spacing: 6) {
            ForEach(reasons, id: \.rawValue) { reason in
              Label(scheduleReason(reason), systemImage: "info.circle")
                .font(.subheadline)
            }
          }
          .accessibilityIdentifier("session.schedule.reasons")
        }

        primaryButton(
          runtime.record.currentItemIndex + 1 < runtime.items.count
            ? .sessionNextItem : .sessionOpenCloseout,
          identifier: "session.schedule.advance"
        ) {
          perform(.advance)
        }
      }
    }
  }

  private var closeStep: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text(L10n.string(.sessionCloseMessage, language: languageSettings.uiLocale))
      Text(closeSummary)
        .font(.title3.bold())
        .accessibilityIdentifier("session.close.summary")
      primaryButton(.sessionFinish, identifier: "session.finish") {
        perform(.finish)
      }
    }
  }

  private var prompt: some View {
    Group {
      if let item = runtime.currentItem {
        DirectionalText(
          text: item.prompt,
          language: contentLanguage(item.prompt),
          identifier: "session.prompt"
        )
        .font(.title3.bold())
      }
    }
  }

  private var responseComparison: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(L10n.string(.sessionYourResponse, language: languageSettings.uiLocale))
        .font(.headline)
      if runtime.currentEvent?.behavior.inputMode == .handwriting {
        if let inkArtifact {
          HandwritingPreview(artifact: inkArtifact)
          Button(role: .destructive) {
            showsDeleteConfirmation = true
          } label: {
            Label(
              L10n.string(.sessionInkDelete, language: languageSettings.uiLocale),
              systemImage: "trash"
            )
          }
          .disabled(isWorking)
          .accessibilityIdentifier("session.handwriting.delete")
        } else {
          Text(L10n.string(.sessionInkDeleted, language: languageSettings.uiLocale))
            .foregroundStyle(.secondary)
            .accessibilityIdentifier("session.handwriting.deleted")
        }
        if let approvedText = runtime.currentEvent?.approvedRecognitionText {
          Text(L10n.string(.sessionInkApprovedText, language: languageSettings.uiLocale))
            .font(.headline)
          DirectionalText(
            text: approvedText,
            language: answerLanguage(approvedText),
            identifier: "session.handwriting.approvedText"
          )
        } else if runtime.currentEvent?.handwritingReviewStatus == .manualFallback {
          Label(
            L10n.string(.sessionInkManualUsed, language: languageSettings.uiLocale),
            systemImage: "person.fill.checkmark"
          )
          .font(.footnote)
          .foregroundStyle(.secondary)
        }
      } else {
        let response = runtime.currentEvent?.answerText ?? ""
        DirectionalText(
          text: response,
          language: answerLanguage(response),
          identifier: "session.response"
        )
      }
      Divider()
      Text(L10n.string(.sessionReferenceAnswer, language: languageSettings.uiLocale))
        .font(.headline)
      if let answer = runtime.referenceAnswer {
        DirectionalText(
          text: answer,
          language: contentLanguage(answer),
          identifier: "session.answer.reference"
        )
      }
    }
  }

  private func assessmentButton(
    _ assessment: SessionSelfAssessment,
    key: LocalizedCopy
  ) -> some View {
    Button(L10n.string(key, language: languageSettings.uiLocale)) {
      perform(.submitSelfAssessment(assessment))
    }
    .buttonStyle(.borderedProminent)
    .frame(maxWidth: .infinity)
    .disabled(isWorking)
    .accessibilityIdentifier("session.assessment.\(assessment.rawValue)")
  }

  private func primaryButton(
    _ key: LocalizedCopy,
    identifier: String,
    action: @escaping () -> Void
  ) -> some View {
    Button(action: action) {
      Text(L10n.string(key, language: languageSettings.uiLocale))
        .frame(maxWidth: .infinity)
    }
    .buttonStyle(.borderedProminent)
    .controlSize(.large)
    .disabled(isWorking)
    .accessibilityIdentifier(identifier)
  }

  private func contentLanguage(_ text: String) -> AppLanguage {
    languageSettings.resolvedContentLanguage(for: text)
  }

  private func answerLanguage(_ text: String) -> AppLanguage {
    languageSettings.resolvedAnswerLanguage(
      for: text,
      contentText: runtime.currentItem?.prompt ?? runtime.context.learningGoal
    )
  }

  private func feedbackLanguage(_ text: String) -> AppLanguage {
    languageSettings.resolvedFeedbackLanguage(
      answerText: text,
      contentText: runtime.currentItem?.prompt ?? runtime.context.learningGoal
    )
  }

  private func assessmentLabel(_ assessment: SessionSelfAssessment) -> String {
    let key: LocalizedCopy
    switch assessment {
    case .incorrect: key = .sessionAssessmentIncorrect
    case .partial: key = .sessionAssessmentPartial
    case .correct: key = .sessionAssessmentCorrect
    }
    return L10n.string(key, language: languageSettings.uiLocale)
  }

  private func semanticHintLabel(_ level: Int) -> String {
    let key: LocalizedCopy
    switch level {
    case 1: key = .sessionSemanticHintOne
    case 2: key = .sessionSemanticHintTwo
    default: key = .sessionSemanticHintThree
    }
    return L10n.string(key, language: languageSettings.uiLocale)
  }

  private func semanticFailureText(_ failure: SemanticAssessmentError) -> String {
    let key: LocalizedCopy
    switch failure {
    case .responseUnavailable:
      key = .sessionSemanticUnavailable
    case .providerOffline:
      key = .sessionSemanticOffline
    case .providerTimedOut:
      key = .sessionSemanticTimeout
    case .invalidProviderResult:
      key = .sessionSemanticInvalid
    case .cloudConsentRequired:
      key = .sessionSemanticConsent
    case .providerFailure:
      key = .sessionSemanticUnavailable
    }
    return L10n.string(key, language: languageSettings.uiLocale)
  }

  private func saveDraft(_ field: SessionDraftUpdate.Field, text: String) {
    guard let itemID = runtime.currentItem?.id else { return }
    queueDraft(
      SessionDraftUpdate(
        sessionID: runtime.record.id,
        itemID: itemID,
        field: field,
        text: text
      )
    )
  }

  private func makeInkUpdate(_ snapshot: HandwritingSnapshot) -> SessionInkDraftUpdate {
    SessionInkDraftUpdate(
      sessionID: runtime.record.id,
      itemID: runtime.currentItem!.id,
      artifactID: SessionStableIdentifier.inkArtifactID(
        sessionID: runtime.record.id,
        itemID: runtime.currentItem!.id
      ),
      inkData: snapshot.inkData,
      previewData: snapshot.previewData,
      isEmpty: snapshot.isEmpty,
      language: answerLanguage(recognitionModel.editedText),
      retentionPolicy: retentionPolicy,
      contentKind: recognitionModel.contentKind,
      recognitionCandidates: recognitionModel.candidates,
      selectedText: recognitionTextForPersistence,
      recognitionConfidence: recognitionModel.selectedConfidence,
      recognitionProvider: recognitionModel.providerID,
      recognitionReviewStatus: recognitionModel.reviewStatus,
      recognitionApprovedAt: recognitionModel.approvedAt
    )
  }

  private var recognitionTextForPersistence: String? {
    let text = recognitionModel.editedText.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else { return nil }
    return String(text.prefix(InkArtifactStorageLimits.maximumRecognitionTextLength))
  }

  private func recognizeInk() {
    let snapshot = handwritingModel.snapshot()
    Task { @MainActor in
      let accepted = await recognitionModel.recognize(
        previewData: snapshot.previewData,
        languages: languageSettings.recognitionLanguages
      )
      guard accepted, handwritingModel.snapshot().inkData == snapshot.inkData else {
        return
      }
      queueInkDraft(makeInkUpdate(snapshot))
    }
  }

  private func contentKindLabel(_ kind: InkContentKind) -> String {
    let key: LocalizedCopy
    switch kind {
    case .unknown: key = .sessionInkTypeUnknown
    case .text: key = .sessionInkTypeText
    case .equation: key = .sessionInkTypeEquation
    case .drawing: key = .sessionInkTypeDrawing
    }
    return L10n.string(key, language: languageSettings.uiLocale)
  }

  private func handwritingToolButton(
    _ tool: HandwritingTool,
    key: LocalizedCopy,
    symbol: String
  ) -> some View {
    Button {
      handwritingModel.select(tool)
    } label: {
      Label(L10n.string(key, language: languageSettings.uiLocale), systemImage: symbol)
    }
    .buttonStyle(.bordered)
    .tint(tool == handwritingModel.selectedTool ? .accentColor : .secondary)
    .accessibilityIdentifier("session.handwriting.tool.\(tool.rawValue)")
  }

  private func retentionLabel(_ policy: InkRetentionPolicy) -> String {
    switch policy {
    case .keepUntilUserDeletes:
      L10n.string(.sessionInkRetentionManual, language: languageSettings.uiLocale)
    case .keepWithAttempt:
      L10n.string(.sessionInkRetentionAttempt, language: languageSettings.uiLocale)
    case .discardAfterAssessment:
      L10n.string(.sessionInkRetentionDiscard, language: languageSettings.uiLocale)
    }
  }

  private func stepTitle(_ step: SessionStep) -> String {
    L10n.string(step.localizedKey, language: languageSettings.uiLocale)
  }

  private func stepSymbol(_ step: SessionStep) -> String {
    switch step {
    case .prepare: "flag.checkered"
    case .activation: "brain.head.profile"
    case .learning: "book"
    case .attempt: "square.and.pencil"
    case .confidence: "gauge.with.dots.needle.50percent"
    case .feedback: "rectangle.and.text.magnifyingglass"
    case .correct: "checkmark.bubble"
    case .transfer: "arrow.triangle.branch"
    case .scheduling: "calendar.badge.clock"
    case .close: "checkmark.seal"
    }
  }

  private func scheduleReason(_ reason: SchedulingReasonCode) -> String {
    let key: LocalizedCopy
    switch reason {
    case .firstReview: key = .schedulerReasonFirstReview
    case .priorHistory: key = .schedulerReasonPriorHistory
    case .incorrect: key = .schedulerReasonIncorrect
    case .partial: key = .schedulerReasonPartial
    case .correct: key = .schedulerReasonCorrect
    case .confidentRecall: key = .schedulerReasonConfidentRecall
    case .confidentError: key = .schedulerReasonConfidentError
    case .lowConfidence: key = .schedulerReasonLowConfidence
    case .hintsUsed: key = .schedulerReasonHintsUsed
    case .fastRecall: key = .schedulerReasonFastRecall
    case .slowRecall: key = .schedulerReasonSlowRecall
    case .repeatedLapses: key = .schedulerReasonRepeatedLapses
    case .highImportance: key = .schedulerReasonHighImportance
    case .lowImportance: key = .schedulerReasonLowImportance
    case .skipped: key = .schedulerReasonSkipped
    }
    return L10n.string(key, language: languageSettings.uiLocale)
  }

  private var closeSummary: String {
    let counts = runtime.allEvents.reduce(into: [SessionSelfAssessment: Int]()) { result, event in
      if let assessment = event.selfAssessment {
        result[assessment, default: 0] += 1
      }
    }
    let skipped = runtime.allEvents.filter { $0.skippedAt != nil }.count
    return String(
      format: L10n.string(.sessionCloseSummary, language: languageSettings.uiLocale),
      counts[.correct, default: 0],
      counts[.partial, default: 0],
      counts[.incorrect, default: 0],
      skipped
    )
  }
}

private struct SessionLocationBar: View {
  @EnvironmentObject private var languageSettings: LanguageSettings
  let runtime: SessionRuntimeState

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Text(
          String(
            format: L10n.string(.sessionLocation, language: languageSettings.uiLocale),
            runtime.record.currentStep.phase07Ordinal,
            SessionStep.phase07Order.count
          )
        )
        Spacer()
        Text(
          String(
            format: L10n.string(.sessionItemLocation, language: languageSettings.uiLocale),
            runtime.record.currentItemIndex + 1,
            runtime.items.count
          )
        )
      }
      .font(.subheadline.weight(.semibold))
      .monospacedDigit()
      SwiftUI.ProgressView(
        value: Double(
          runtime.record.currentItemIndex * 6 + runtime.record.currentStep.phase07Ordinal),
        total: Double(max(runtime.items.count * 6 + 4, 1))
      )
    }
    .padding(16)
    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    .accessibilityIdentifier("session.location")
  }
}

private struct SessionTextEditor: View {
  @Binding var text: String
  let language: AppLanguage
  let identifier: String
  let placeholder: String
  let onTextChange: (String) -> Void

  var body: some View {
    ZStack(alignment: .topLeading) {
      if text.isEmpty {
        Text(placeholder)
          .foregroundStyle(.tertiary)
          .padding(.horizontal, 6)
          .padding(.vertical, 9)
          .allowsHitTesting(false)
      }
      TextEditor(text: $text)
        .frame(minHeight: 130)
        .scrollContentBackground(.hidden)
        .environment(\.locale, language.locale)
        .environment(\.layoutDirection, language.layoutDirection)
        .multilineTextAlignment(.leading)
        .accessibilityIdentifier(identifier)
    }
    .padding(8)
    .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 12))
    .onChange(of: text) { _, newValue in
      onTextChange(newValue)
    }
  }
}

private struct SessionPausedView: View {
  @EnvironmentObject private var languageSettings: LanguageSettings
  let runtime: SessionRuntimeState
  let perform: (SessionAction) -> Void

  var body: some View {
    VStack(spacing: 0) {
      SessionLocationBar(runtime: runtime)
        .frame(maxWidth: 820)
        .padding()

      ContentUnavailableView {
        Label(
          L10n.string(.sessionPausedTitle, language: languageSettings.uiLocale),
          systemImage: "pause.circle"
        )
        .accessibilityIdentifier("session.paused")
      } description: {
        Text(L10n.string(.sessionPausedMessage, language: languageSettings.uiLocale))
      } actions: {
        Button {
          perform(.resume)
        } label: {
          Label(
            L10n.string(.sessionResume, language: languageSettings.uiLocale),
            systemImage: "play.fill"
          )
        }
        .buttonStyle(.borderedProminent)
        .accessibilityIdentifier("session.resume")
      }
    }
  }
}

private struct SessionTerminalView: View {
  @EnvironmentObject private var languageSettings: LanguageSettings
  let runtime: SessionRuntimeState
  let onDone: () -> Void

  var body: some View {
    ContentUnavailableView {
      Label(
        title, systemImage: runtime.record.status == .completed ? "checkmark.seal" : "xmark.circle"
      )
      .accessibilityIdentifier(
        runtime.record.status == .completed ? "session.completed" : "session.abandoned"
      )
    } description: {
      Text(message)
    } actions: {
      Button(L10n.string(.sessionDone, language: languageSettings.uiLocale), action: onDone)
        .buttonStyle(.borderedProminent)
        .accessibilityIdentifier("session.done")
    }
  }

  private var title: String {
    L10n.string(
      runtime.record.status == .completed ? .sessionCompletedTitle : .sessionAbandonedTitle,
      language: languageSettings.uiLocale
    )
  }

  private var message: String {
    L10n.string(
      runtime.record.status == .completed ? .sessionCompletedMessage : .sessionAbandonedMessage,
      language: languageSettings.uiLocale
    )
  }
}

extension SessionStep {
  fileprivate var localizedKey: LocalizedCopy {
    switch self {
    case .prepare: .sessionStepPrepare
    case .activation: .sessionStepActivation
    case .learning: .sessionStepLearning
    case .attempt: .sessionStepAttempt
    case .confidence: .sessionStepConfidence
    case .feedback: .sessionStepFeedback
    case .correct: .sessionStepCorrect
    case .transfer: .sessionStepTransfer
    case .scheduling: .sessionStepScheduling
    case .close: .sessionStepClose
    }
  }
}
