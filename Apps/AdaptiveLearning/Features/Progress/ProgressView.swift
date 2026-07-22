import SwiftUI

struct ProgressDashboardView: View {
  @EnvironmentObject private var languageSettings: LanguageSettings
  @EnvironmentObject private var persistenceController: PersistenceController
  @State private var selectedConcept: ConceptProgress?
  @State private var selectedSession: SessionProgressSummary?

  var body: some View {
    NavigationStack {
      Group {
        if persistenceController.isProgressLoading
          && persistenceController.progressAnalytics == .empty
        {
          ProgressViewLoading()
        } else if persistenceController.progressLoadFailed {
          unavailable
        } else if persistenceController.progressAnalytics.eligibleAttemptCount == 0
          && persistenceController.progressAnalytics.scheduledReviewItemCount == 0
          && persistenceController.progressAnalytics.sessions.isEmpty
        {
          empty
        } else {
          dashboard(persistenceController.progressAnalytics)
        }
      }
      .navigationTitle(AppSection.progress.title(language: languageSettings.uiLocale))
      .accessibilityIdentifier(AppSection.progress.screenIdentifier)
      .sheet(item: $selectedConcept) { concept in
        NavigationStack {
          ConceptProgressDetailView(concept: concept)
            .toolbar {
              ToolbarItem(placement: .confirmationAction) {
                Button(copy(.sessionDone)) { selectedConcept = nil }
              }
            }
        }
      }
      .sheet(item: $selectedSession) { session in
        NavigationStack {
          SessionProgressDetailView(session: session)
            .toolbar {
              ToolbarItem(placement: .confirmationAction) {
                Button(copy(.sessionDone)) { selectedSession = nil }
              }
            }
        }
      }
    }
  }

  private var empty: some View {
    ContentUnavailableView {
      Label(copy(.progressEmptyTitle), systemImage: "chart.line.uptrend.xyaxis")
    } description: {
      Text(copy(.progressEmptyMessage))
    }
    .accessibilityIdentifier("progress.empty")
  }

  private var unavailable: some View {
    ContentUnavailableView {
      Label(copy(.progressUnavailableTitle), systemImage: "lock.trianglebadge.exclamationmark")
    } description: {
      Text(copy(.progressUnavailableMessage))
    } actions: {
      Button(copy(.progressRetry)) {
        Task { await persistenceController.reloadProgress() }
      }
      .buttonStyle(.borderedProminent)
      .accessibilityIdentifier("progress.retry")
    }
  }

  private func dashboard(_ snapshot: ProgressAnalyticsSnapshot) -> some View {
    ScrollView {
      LazyVStack(spacing: 18) {
        overview(snapshot)
        methodNotice
        delayedRecall(snapshot)
        behavior(snapshot)
        sessionHistory(snapshot.sessions)
        conceptSection(
          title: .progressWeakTitle,
          concepts: snapshot.concepts.filter(\.isWeak),
          identifier: "progress.weak"
        )
        conceptSection(
          title: .progressHighConfidenceTitle,
          concepts: snapshot.concepts.filter(\.hasHighConfidenceError),
          identifier: "progress.highConfidence"
        )
        conceptSection(
          title: .progressAllConceptsTitle,
          concepts: snapshot.concepts,
          identifier: "progress.concepts"
        )
      }
      .frame(maxWidth: 900)
      .padding()
      .frame(maxWidth: .infinity)
    }
    .refreshable {
      await persistenceController.reloadProgress()
    }
  }

  private var methodNotice: some View {
    Label(copy(.progressMethodFooter), systemImage: "info.circle")
      .font(.footnote)
      .foregroundStyle(.secondary)
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(14)
      .background(.quaternary.opacity(0.25), in: RoundedRectangle(cornerRadius: 14))
      .accessibilityIdentifier("progress.method")
  }

  private func delayedRecall(_ snapshot: ProgressAnalyticsSnapshot) -> some View {
    AnalyticsCard(title: copy(.progressDelayedTitle), symbol: "calendar.badge.clock") {
      Text(copy(.progressScheduledTitle))
        .font(.headline)
      MetricRow(
        label: copy(.progressScheduledDueNow),
        value: "\(snapshot.dueReviewCount)",
        detail: copy(.progressScheduledDueDetail),
        identifier: "progress.scheduled.due"
      )
      Divider()
      HStack(spacing: 10) {
        ForEach(snapshot.scheduledReviews) { metric in
          CountTile(
            value: metric.itemCount,
            label: String(
              format: copy(.progressScheduledWithinDays),
              metric.maximumDays
            ),
            identifier: "progress.scheduled.\(metric.maximumDays)"
          )
        }
      }
      Text(
        String(
          format: copy(.progressScheduledFooter),
          snapshot.laterReviewCount
        )
      )
      .font(.footnote)
      .foregroundStyle(.secondary)

      Divider()
      Text(copy(.progressDelayedCompletedTitle))
        .font(.headline)
      HStack(spacing: 10) {
        ForEach(snapshot.delayedRecall) { metric in
          VStack(spacing: 5) {
            Text(
              String(
                format: copy(.progressDelayedDays),
                metric.minimumDays
              )
            )
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            Text(percent(metric.averageScore))
              .font(.title3.bold().monospacedDigit())
            Text(sampleCount(metric.attemptCount))
              .font(.caption2)
              .foregroundStyle(.secondary)
          }
          .frame(maxWidth: .infinity)
          .padding(.vertical, 10)
          .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 12))
          .accessibilityElement(children: .combine)
          .accessibilityIdentifier("progress.delayed.\(metric.minimumDays)")
        }
      }
      Text(copy(.progressDelayedFooter))
        .font(.footnote)
        .foregroundStyle(.secondary)
    }
  }

  private func overview(_ snapshot: ProgressAnalyticsSnapshot) -> some View {
    AnalyticsCard(title: copy(.progressOverviewTitle), symbol: "chart.bar.xaxis") {
      HStack(spacing: 12) {
        CountTile(
          value: snapshot.eligibleAttemptCount,
          label: copy(.progressAttempts),
          identifier: "progress.attempts"
        )
        CountTile(
          value: snapshot.practicedConceptCount,
          label: copy(.progressConcepts),
          identifier: "progress.conceptCount"
        )
        PercentageTile(
          value: snapshot.sessionContinuityRate,
          label: copy(.progressContinuity),
          noData: copy(.progressNoData),
          identifier: "progress.continuity"
        )
      }
    }
  }

  private func behavior(_ snapshot: ProgressAnalyticsSnapshot) -> some View {
    AnalyticsCard(title: copy(.progressBehaviorTitle), symbol: "waveform.path.ecg") {
      MetricRow(
        label: copy(.progressIndependent),
        value: percent(snapshot.independentRecallRate),
        detail: sampleCount(snapshot.eligibleAttemptCount),
        identifier: "progress.independent"
      )
      Divider()
      MetricRow(
        label: copy(.progressCalibration),
        value: percent(snapshot.confidenceCalibration),
        detail: sampleCount(snapshot.confidenceSampleCount),
        identifier: "progress.calibration"
      )
      Divider()
      MetricRow(
        label: copy(.progressHints),
        value: percent(snapshot.hintUseRate),
        detail: "\(snapshot.totalHintCount)",
        identifier: "progress.hints"
      )
      Divider()
      MetricRow(
        label: copy(.progressLatency),
        value: relativeLatency(snapshot.typicalLatencyRatio),
        detail: String(
          format: copy(.progressLatencyDetail),
          snapshot.latencyComparisonCount
        ),
        identifier: "progress.latency"
      )
      Divider()
      MetricRow(
        label: copy(.progressTransfer),
        value: percent(snapshot.transferAverageScore),
        detail: sampleCount(snapshot.transferAttemptCount),
        identifier: "progress.transfer"
      )
      Divider()
      MetricRow(
        label: copy(.progressContinuity),
        value: percent(snapshot.sessionContinuityRate),
        detail: "\(snapshot.completedSessionCount) / "
          + "\(snapshot.completedSessionCount + snapshot.abandonedSessionCount)",
        identifier: "progress.continuity.detail"
      )
    }
  }

  @ViewBuilder
  private func conceptSection(
    title: LocalizedCopy,
    concepts: [ConceptProgress],
    identifier: String
  ) -> some View {
    if !concepts.isEmpty {
      AnalyticsCard(title: copy(title), symbol: "scope") {
        ForEach(Array(concepts.enumerated()), id: \.element.id) { index, concept in
          if index > 0 { Divider() }
          Button {
            selectedConcept = concept
          } label: {
            HStack(spacing: 12) {
              VStack(alignment: .leading, spacing: 4) {
                DirectionalText(
                  text: concept.prompt,
                  language: AppLanguage.inferredContentLanguage(
                    for: concept.prompt,
                    fallback: languageSettings.contentLanguage
                  ),
                  identifier: "progress.concept.prompt.\(concept.itemID.uuidString)"
                )
                .lineLimit(2)
                Text("\(concept.packTitle) • \(concept.unitTitle)")
                  .font(.caption)
                  .foregroundStyle(.secondary)
                  .lineLimit(1)
              }
              Spacer()
              Text(percent(concept.latestScore))
                .font(.headline.monospacedDigit())
            }
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityIdentifier("\(identifier).\(concept.itemID.uuidString)")
        }
      }
    }
  }

  @ViewBuilder
  private func sessionHistory(_ sessions: [SessionProgressSummary]) -> some View {
    if !sessions.isEmpty {
      AnalyticsCard(title: copy(.progressSessionHistoryTitle), symbol: "clock.arrow.circlepath") {
        ForEach(Array(sessions.enumerated()), id: \.element.id) { index, session in
          if index > 0 { Divider() }
          Button {
            selectedSession = session
          } label: {
            HStack(spacing: 12) {
              Image(systemName: sessionSymbol(session.status))
                .foregroundStyle(sessionColor(session.status))
              VStack(alignment: .leading, spacing: 3) {
                Text(session.packTitle ?? copy(.progressSessionHistoryTitle))
                  .font(.headline)
                Text(session.startedAt.formatted(date: .abbreviated, time: .shortened))
                  .font(.caption)
                  .foregroundStyle(.secondary)
              }
              Spacer()
              Text(sessionStatus(session.status))
                .font(.subheadline.weight(.semibold))
            }
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityIdentifier("progress.session.\(session.sessionID.uuidString)")
        }
      }
    }
  }

  private func copy(_ key: LocalizedCopy) -> String {
    L10n.string(key, language: languageSettings.uiLocale)
  }

  private func percent(_ value: Double?) -> String {
    guard let value else { return copy(.progressNoData) }
    return value.formatted(.percent.precision(.fractionLength(0)))
  }

  private func percent(_ value: Double) -> String {
    percent(Optional(value))
  }

  private func relativeLatency(_ value: Double?) -> String {
    guard let value else { return copy(.progressNoData) }
    return value.formatted(.percent.precision(.fractionLength(0)))
  }

  private func sampleCount(_ count: Int) -> String {
    String(format: copy(.progressSampleCount), count)
  }

  private func sessionStatus(_ status: SessionStatus) -> String {
    switch status {
    case .completed: copy(.progressSessionCompleted)
    case .abandoned: copy(.progressSessionAbandoned)
    case .active: copy(.progressSessionActive)
    case .paused: copy(.progressSessionPaused)
    }
  }

  private func sessionSymbol(_ status: SessionStatus) -> String {
    switch status {
    case .completed: "checkmark.circle.fill"
    case .abandoned: "xmark.circle"
    case .active: "play.circle"
    case .paused: "pause.circle"
    }
  }

  private func sessionColor(_ status: SessionStatus) -> Color {
    switch status {
    case .completed: .green
    case .abandoned: .orange
    case .active: .blue
    case .paused: .secondary
    }
  }
}

private struct ProgressViewLoading: View {
  @EnvironmentObject private var languageSettings: LanguageSettings

  var body: some View {
    SwiftUI.ProgressView(
      L10n.string(.progressLoading, language: languageSettings.uiLocale)
    )
    .accessibilityIdentifier("progress.loading")
  }
}

private struct AnalyticsCard<Content: View>: View {
  let title: String
  let symbol: String
  @ViewBuilder let content: Content

  init(title: String, symbol: String, @ViewBuilder content: () -> Content) {
    self.title = title
    self.symbol = symbol
    self.content = content()
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Label(title, systemImage: symbol)
        .font(.headline)
      content
    }
    .padding(18)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(.background, in: RoundedRectangle(cornerRadius: 20))
    .shadow(color: .black.opacity(0.05), radius: 10, y: 3)
  }
}

private struct CountTile: View {
  let value: Int
  let label: String
  let identifier: String

  var body: some View {
    VStack(spacing: 4) {
      Text("\(value)").font(.title2.bold().monospacedDigit())
      Text(label).font(.caption).foregroundStyle(.secondary)
    }
    .frame(maxWidth: .infinity)
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier(identifier)
  }
}

private struct PercentageTile: View {
  let value: Double?
  let label: String
  let noData: String
  let identifier: String

  var body: some View {
    VStack(spacing: 4) {
      Text(value?.formatted(.percent.precision(.fractionLength(0))) ?? noData)
        .font(.title2.bold().monospacedDigit())
      Text(label).font(.caption).foregroundStyle(.secondary)
    }
    .frame(maxWidth: .infinity)
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier(identifier)
  }
}

private struct MetricRow: View {
  let label: String
  let value: String
  let detail: String
  let identifier: String

  var body: some View {
    HStack {
      VStack(alignment: .leading, spacing: 3) {
        Text(label).font(.subheadline.weight(.semibold))
        Text(detail).font(.caption).foregroundStyle(.secondary)
      }
      Spacer()
      Text(value).font(.headline.monospacedDigit())
    }
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier(identifier)
  }
}

private struct ConceptProgressDetailView: View {
  @EnvironmentObject private var languageSettings: LanguageSettings
  let concept: ConceptProgress

  var body: some View {
    List {
      Section {
        DirectionalText(
          text: concept.prompt,
          language: AppLanguage.inferredContentLanguage(
            for: concept.prompt,
            fallback: languageSettings.contentLanguage
          ),
          identifier: "progress.detail.prompt"
        )
        Text("\(concept.packTitle) • \(concept.unitTitle)")
          .foregroundStyle(.secondary)
      }

      Section(copy(.progressOverviewTitle)) {
        detailRow(.progressAverage, percent(concept.averageScore))
        detailRow(.progressLatest, percent(concept.latestScore))
        detailRow(.progressIndependent, percent(concept.independentRecallRate))
        detailRow(.progressCalibration, percent(concept.confidenceCalibration))
        detailRow(.progressHints, percent(concept.hintUseRate))
        detailRow(.progressLatency, relativeLatency(concept.latestLatencyRatioToPriorTypical))
        detailRow(.progressTransfer, "\(concept.transferAttemptCount)")
      }

      if !concept.weakReasons.isEmpty {
        Section(copy(.progressWeakTitle)) {
          ForEach(concept.weakReasons, id: \.rawValue) { reason in
            Label(weakReason(reason), systemImage: "exclamationmark.circle")
          }
        }
      }

      Section(copy(.progressAttemptHistory)) {
        ForEach(concept.attempts) { attempt in
          VStack(alignment: .leading, spacing: 8) {
            HStack {
              Text(attempt.completedAt.formatted(date: .abbreviated, time: .shortened))
                .font(.headline)
              Spacer()
              Text(percent(attempt.score)).font(.headline.monospacedDigit())
            }
            HStack(spacing: 14) {
              Text(
                "\(copy(.progressConfidence)): \(attempt.confidence.map(String.init) ?? copy(.progressNoData))"
              )
              Text("\(copy(.progressHints)): \(attempt.hintCount)")
              Text(
                "\(copy(.progressLatencyRelative)): \(relativeLatency(attempt.latencyRatioToPriorTypical))"
              )
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            Text(
              "\(copy(.progressTransferIncluded)): "
                + copy(attempt.includedTransfer ? .progressYes : .progressNo)
            )
            .font(.caption)
            .foregroundStyle(.secondary)
          }
          .accessibilityElement(children: .combine)
        }
      }
    }
    .navigationTitle(copy(.progressConceptDetailTitle))
  }

  private func detailRow(_ key: LocalizedCopy, _ value: String) -> some View {
    LabeledContent(copy(key), value: value)
  }

  private func weakReason(_ reason: WeakConceptReason) -> String {
    switch reason {
    case .recentRecall: copy(.progressWeakRecent)
    case .repeatedLapses: copy(.progressWeakLapses)
    }
  }

  private func copy(_ key: LocalizedCopy) -> String {
    L10n.string(key, language: languageSettings.uiLocale)
  }

  private func percent(_ value: Double?) -> String {
    value?.formatted(.percent.precision(.fractionLength(0))) ?? copy(.progressNoData)
  }

  private func percent(_ value: Double) -> String { percent(Optional(value)) }

  private func relativeLatency(_ value: Double?) -> String {
    value?.formatted(.percent.precision(.fractionLength(0))) ?? copy(.progressNoData)
  }
}

private struct SessionProgressDetailView: View {
  @EnvironmentObject private var languageSettings: LanguageSettings
  let session: SessionProgressSummary

  var body: some View {
    List {
      Section {
        Text(copy(.progressSessionDetailTitle))
          .font(.headline)
          .accessibilityIdentifier("progress.session.detail")
        if let packTitle = session.packTitle {
          LabeledContent(
            AppSection.library.title(language: languageSettings.uiLocale), value: packTitle)
        }
        LabeledContent(copy(.progressSessionStarted)) {
          Text(session.startedAt.formatted(date: .abbreviated, time: .shortened))
        }
        if let endedAt = session.endedAt {
          LabeledContent(copy(.progressSessionEnded)) {
            Text(endedAt.formatted(date: .abbreviated, time: .shortened))
          }
        }
        LabeledContent(copy(.progressSessionItems)) {
          Text("\(session.completedItemCount)/\(session.plannedItemCount)")
            .monospacedDigit()
        }
        if let depth = session.depth {
          LabeledContent(copy(.progressSessionDepth), value: depthLabel(depth))
        }
        LabeledContent(copy(.progressSessionStep), value: stepLabel(session.currentStep))
      }
    }
    .navigationTitle(statusLabel(session.status))
  }

  private func copy(_ key: LocalizedCopy) -> String {
    L10n.string(key, language: languageSettings.uiLocale)
  }

  private func statusLabel(_ status: SessionStatus) -> String {
    switch status {
    case .completed: copy(.progressSessionCompleted)
    case .abandoned: copy(.progressSessionAbandoned)
    case .active: copy(.progressSessionActive)
    case .paused: copy(.progressSessionPaused)
    }
  }

  private func depthLabel(_ depth: TodaySessionDepth) -> String {
    switch depth {
    case .micro: copy(.todayDepthMicro)
    case .normal: copy(.todayDepthNormal)
    case .deep: copy(.todayDepthDeep)
    }
  }

  private func stepLabel(_ step: SessionStep) -> String {
    let key: LocalizedCopy
    switch step {
    case .prepare: key = .sessionStepPrepare
    case .activation: key = .sessionStepActivation
    case .learning: key = .sessionStepLearning
    case .attempt: key = .sessionStepAttempt
    case .confidence: key = .sessionStepConfidence
    case .feedback: key = .sessionStepFeedback
    case .correct: key = .sessionStepCorrect
    case .transfer: key = .sessionStepTransfer
    case .scheduling: key = .sessionStepScheduling
    case .close: key = .sessionStepClose
    }
    return copy(key)
  }
}
