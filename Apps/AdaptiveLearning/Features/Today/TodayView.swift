import Combine
import SwiftUI

struct TodayView: View {
  @EnvironmentObject private var languageSettings: LanguageSettings
  @EnvironmentObject private var persistenceController: PersistenceController
  let buildInfo: BuildInfo
  @Binding var selection: AppSection

  @State private var selectedPackID: String?
  @State private var referenceDate = Date()

  private let todayClock = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

  var body: some View {
    NavigationStack {
      ScrollView {
        LazyVStack(spacing: 20) {
          identityHeader
          weekCard
          if let plan = persistenceController.dailyPlan {
            dailyPlanCard(plan)
          }
          if let progress = snapshot.spatialProgress {
            spatialProgressCard(progress)
          } else if snapshot.plannedItemsToday > 0 {
            completedDayProgressCard
          }
          stateMessage
          primaryActions
        }
        .frame(maxWidth: 900)
        .padding()
        .frame(maxWidth: .infinity)
      }
      .navigationTitle(AppSection.today.title(language: languageSettings.uiLocale))
      .toolbar { dayPlanningMenu }
      .refreshable {
        await persistenceController.reloadToday()
      }
    }
    .onAppear {
      referenceDate = Date()
      selectDefaultPackIfNeeded()
      Task { await persistenceController.reloadToday() }
    }
    .onChange(of: persistenceController.libraryPacks) { _, _ in
      selectDefaultPackIfNeeded()
    }
    .onChange(of: persistenceController.dailyPlan) { _, _ in
      selectDefaultPackIfNeeded()
    }
    .onReceive(todayClock) { date in
      referenceDate = date
    }
    .alert(
      L10n.string(.todayNoticeTitle, language: languageSettings.uiLocale),
      isPresented: noticeIsPresented
    ) {
      Button(L10n.string(.sessionDone, language: languageSettings.uiLocale)) {
        persistenceController.dismissTodayNotice()
      }
    } message: {
      Text(L10n.string(.todayNoticeMessage, language: languageSettings.uiLocale))
    }
  }

  private var snapshot: TodayPlanningSnapshot {
    TodayPlanningSnapshot.make(
      now: referenceDate,
      calendar: .autoupdatingCurrent,
      sessions: persistenceController.todaySessions,
      currentSession: persistenceController.sessionRuntime?.record,
      overrides: persistenceController.studyDayOverrides
    )
  }

  private var identityHeader: some View {
    HStack(spacing: 14) {
      Image("BrandLock")
        .resizable()
        .scaledToFit()
        .frame(width: 56, height: 56)
        .accessibilityHidden(true)

      VStack(alignment: .leading, spacing: 4) {
        Text(L10n.string(.appName, language: languageSettings.uiLocale))
          .font(.title2.bold())
          .accessibilityIdentifier("app.name")
        Text(buildInfo.displayText(language: languageSettings.uiLocale))
          .font(.caption.monospacedDigit())
          .foregroundStyle(.secondary)
          .accessibilityIdentifier("app.build")
        Label(
          BuildInfo.offlineStatus(language: languageSettings.uiLocale),
          systemImage: "wifi.slash"
        )
        .font(.caption.weight(.semibold))
        .foregroundStyle(.green)
        .accessibilityIdentifier("app.offlineStatus")
      }
      Spacer()
    }
    .padding(18)
    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20))
  }

  private var weekCard: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text(L10n.string(.todayWeekTitle, language: languageSettings.uiLocale))
        .font(.headline)
        .accessibilityIdentifier("today.week")
      HStack(spacing: 8) {
        ForEach(snapshot.week) { day in
          VStack(spacing: 7) {
            Text(weekdayLabel(day.date))
              .font(.caption2.weight(.semibold))
              .foregroundStyle(.secondary)
            Image(systemName: weekSymbol(day.state))
              .font(.title3)
              .foregroundStyle(weekColor(day.state))
            Text(weekStateLabel(day.state))
              .font(.caption2)
              .lineLimit(2)
              .minimumScaleFactor(0.7)
              .multilineTextAlignment(.center)
          }
          .frame(maxWidth: .infinity)
          .padding(.vertical, 10)
          .background(
            weekColor(day.state).opacity(0.1),
            in: RoundedRectangle(cornerRadius: 12)
          )
          .accessibilityElement(children: .combine)
          .accessibilityIdentifier("today.week.\(day.state.rawValue)")
        }
      }
      Text(L10n.string(.todayWeekFooter, language: languageSettings.uiLocale))
        .font(.caption)
        .foregroundStyle(.secondary)
    }
    .padding(18)
    .background(.background, in: RoundedRectangle(cornerRadius: 20))
    .shadow(color: .black.opacity(0.05), radius: 10, y: 3)
  }

  private func spatialProgressCard(_ progress: SessionSpatialProgress) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      Text(L10n.string(.todayProgressTitle, language: languageSettings.uiLocale))
        .font(.headline)
        .accessibilityIdentifier("today.progress")
      SwiftUI.ProgressView(value: progress.dayFraction)
        .tint(.accentColor)
        .accessibilityIdentifier("today.progress.day.bar")
      Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 12) {
        GridRow {
          locationValue(
            key: .todayProgressDay,
            value: "\(progress.completedItemsToday)/\(progress.plannedItemsToday)",
            identifier: "today.progress.day"
          )
          locationValue(
            key: .todayProgressSession,
            value: "\(progress.sessionNumber)/\(progress.sessionCount)",
            identifier: "today.progress.session"
          )
        }
        GridRow {
          locationValue(
            key: .todayProgressStep,
            value: "\(progress.stepNumber)/\(progress.stepCount)",
            identifier: "today.progress.step"
          )
          locationValue(
            key: .todayProgressItem,
            value: "\(progress.itemNumber)/\(progress.itemCount)",
            identifier: "today.progress.item"
          )
        }
      }
      .monospacedDigit()
    }
    .padding(18)
    .background(.background, in: RoundedRectangle(cornerRadius: 20))
    .shadow(color: .black.opacity(0.05), radius: 10, y: 3)
  }

  private var completedDayProgressCard: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(L10n.string(.todayProgressTitle, language: languageSettings.uiLocale))
        .font(.headline)
        .accessibilityIdentifier("today.progress")
      SwiftUI.ProgressView(value: snapshot.dayFraction)
        .tint(.accentColor)
      locationValue(
        key: .todayProgressDay,
        value: "\(snapshot.completedItemsToday)/\(snapshot.plannedItemsToday)",
        identifier: "today.progress.day"
      )
    }
    .padding(18)
    .background(.background, in: RoundedRectangle(cornerRadius: 20))
    .shadow(color: .black.opacity(0.05), radius: 10, y: 3)
  }

  private func dailyPlanCard(_ plan: DailyPlanSnapshot) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Text(L10n.string(.todayPlanTitle, language: languageSettings.uiLocale))
          .font(.headline)
        Spacer()
        Text(
          String(
            format: L10n.string(.todayPlanSummary, language: languageSettings.uiLocale),
            plan.usedMinutes + plan.plannedMinutes,
            plan.capacityMinutes,
            plan.items.count
          )
        )
        .font(.subheadline.monospacedDigit())
        .foregroundStyle(.secondary)
        .accessibilityIdentifier("today.plan.summary")
      }

      Picker(
        L10n.string(.todayPlanEnergy, language: languageSettings.uiLocale),
        selection: todayEnergyBinding
      ) {
        ForEach(StudyEnergyLevel.allCases) { energy in
          Text(energyLabel(energy)).tag(energy)
        }
      }
      .pickerStyle(.segmented)
      .disabled(plan.isPausedByDayChoice || snapshot.resumableSessionID != nil)
      .accessibilityIdentifier("today.plan.energy")

      HStack(spacing: 8) {
        planCount(.fragile, count: plan.items.filter { $0.priority == .fragile }.count)
        planCount(.due, count: plan.items.filter { $0.priority == .due }.count)
        planCount(.transfer, count: plan.items.filter { $0.priority == .transfer }.count)
        planCount(.new, count: plan.newItemCount)
      }

      ForEach(Array(plan.items.prefix(4))) { item in
        Divider()
        HStack(alignment: .top, spacing: 12) {
          Image(systemName: prioritySymbol(item.priority))
            .foregroundStyle(priorityColor(item.priority))
          VStack(alignment: .leading, spacing: 3) {
            DirectionalText(
              text: item.prompt,
              language: AppLanguage.inferredContentLanguage(
                for: item.prompt,
                fallback: languageSettings.contentLanguage
              ),
              identifier: "today.plan.prompt.\(item.itemID.uuidString)"
            )
            .lineLimit(2)
            if let reason = item.reasons.first {
              Text(planReason(reason))
                .font(.caption)
                .foregroundStyle(.secondary)
            }
          }
          Spacer()
          Text(
            String(
              format: L10n.string(.todayPlanItemMinutes, language: languageSettings.uiLocale),
              item.estimatedMinutes
            )
          )
          .font(.caption.monospacedDigit())
          .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("today.plan.item.\(item.itemID.uuidString)")
      }
    }
    .padding(18)
    .background(.background, in: RoundedRectangle(cornerRadius: 20))
    .shadow(color: .black.opacity(0.05), radius: 10, y: 3)
    .accessibilityIdentifier("today.plan")
  }

  private func planCount(_ priority: DailyPlanPriority, count: Int) -> some View {
    VStack(spacing: 3) {
      Text("\(count)").font(.headline.monospacedDigit())
      Text(priorityLabel(priority)).font(.caption2)
    }
    .frame(maxWidth: .infinity)
    .padding(.vertical, 8)
    .background(priorityColor(priority).opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
    .accessibilityElement(children: .combine)
  }

  private func locationValue(
    key: LocalizedCopy,
    value: String,
    identifier: String
  ) -> some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(L10n.string(key, language: languageSettings.uiLocale))
        .font(.caption)
        .foregroundStyle(.secondary)
      Text(value)
        .font(.headline)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier(identifier)
  }

  @ViewBuilder
  private var stateMessage: some View {
    if snapshot.showsCompletionEncouragement {
      messageCard(
        title: .todayEncouragementTitle,
        message: .todayEncouragementMessage,
        symbol: "checkmark.seal",
        color: .green,
        identifier: "today.encouragement"
      )
    } else if snapshot.todayOverride == .plannedRest {
      messageCard(
        title: .todayRestTitle,
        message: .todayRestMessage,
        symbol: "cup.and.saucer",
        color: .blue,
        identifier: "today.rest"
      )
    } else if snapshot.todayOverride == .deferred {
      messageCard(
        title: .todayDeferredTitle,
        message: .todayDeferredMessage,
        symbol: "arrow.turn.down.right",
        color: .orange,
        identifier: "today.deferred"
      )
    } else if snapshot.week.contains(where: { $0.state == .recovery }) {
      messageCard(
        title: .todayRecoveryTitle,
        message: .todayRecoveryMessage,
        symbol: "leaf",
        color: .teal,
        identifier: "today.recovery"
      )
    }
  }

  private func messageCard(
    title: LocalizedCopy,
    message: LocalizedCopy,
    symbol: String,
    color: Color,
    identifier: String
  ) -> some View {
    HStack(alignment: .top, spacing: 14) {
      Image(systemName: symbol)
        .font(.title2)
        .foregroundStyle(color)
      VStack(alignment: .leading, spacing: 5) {
        Text(L10n.string(title, language: languageSettings.uiLocale))
          .font(.headline)
        Text(L10n.string(message, language: languageSettings.uiLocale))
          .foregroundStyle(.secondary)
      }
      Spacer()
    }
    .padding(18)
    .background(color.opacity(0.1), in: RoundedRectangle(cornerRadius: 18))
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier(identifier)
  }

  @ViewBuilder
  private var primaryActions: some View {
    if snapshot.resumableSessionID != nil {
      Button {
        Task {
          if await persistenceController.continueTodaySession() {
            selection = .session
          }
        }
      } label: {
        Label(
          L10n.string(.todayContinue, language: languageSettings.uiLocale),
          systemImage: "play.fill"
        )
        .font(.headline)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
      }
      .buttonStyle(.borderedProminent)
      .controlSize(.large)
      .disabled(persistenceController.isSessionWorking)
      .accessibilityIdentifier("today.primaryAction.continue")
    } else if snapshot.todayOverride != nil {
      EmptyView()
    } else if persistenceController.libraryPacks.isEmpty {
      ContentUnavailableView {
        Label(
          L10n.string(.todayNoPackTitle, language: languageSettings.uiLocale),
          systemImage: "books.vertical"
        )
      } description: {
        Text(L10n.string(.todayNoPackMessage, language: languageSettings.uiLocale))
      } actions: {
        Button(L10n.string(.todayImportPack, language: languageSettings.uiLocale)) {
          selection = .library
        }
        .buttonStyle(.borderedProminent)
        .accessibilityIdentifier("today.primaryAction.import")
      }
    } else if persistenceController.dailyPlan?.items.isEmpty == false {
      sessionChoiceCard
    } else {
      ContentUnavailableView {
        Label(
          L10n.string(.todayPlanEmptyTitle, language: languageSettings.uiLocale),
          systemImage: "checkmark.circle"
        )
      } description: {
        Text(L10n.string(.todayPlanEmptyMessage, language: languageSettings.uiLocale))
      }
      .accessibilityIdentifier("today.plan.empty")
    }
  }

  private var sessionChoiceCard: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text(L10n.string(.todayChooseTitle, language: languageSettings.uiLocale))
        .font(.title3.bold())
        .accessibilityIdentifier("today.sessionChoices")
      Text(L10n.string(.todayChooseMessage, language: languageSettings.uiLocale))
        .foregroundStyle(.secondary)

      if plannedPacks.count > 1 {
        Picker(
          L10n.string(.todayPackPicker, language: languageSettings.uiLocale),
          selection: selectedPackBinding
        ) {
          ForEach(plannedPacks) { pack in
            Text(pack.latest.title).tag(pack.id)
          }
        }
        .pickerStyle(.menu)
        .accessibilityIdentifier("today.packPicker")
      } else if let pack = selectedPack {
        DirectionalText(
          text: pack.latest.title,
          language: pack.latest.languages.first ?? .english,
          identifier: "today.selectedPack"
        )
        .font(.headline)
      }

      HStack(spacing: 12) {
        ForEach(TodaySessionDepth.allCases) { depth in
          Button {
            start(depth: depth)
          } label: {
            VStack(spacing: 6) {
              Image(systemName: depthSymbol(depth))
                .font(.title2)
              Text(depthLabel(depth))
                .font(.headline)
              Text(depthDetail(depth))
                .font(.caption)
                .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: 92)
          }
          .buttonStyle(.bordered)
          .tint(
            persistenceController.preferredSessionDepth == depth
              ? Color.accentColor : Color.secondary
          )
          .disabled(persistenceController.isSessionWorking || selectedPack == nil)
          .accessibilityIdentifier("today.primaryAction.\(depth.rawValue)")
        }
      }
      Text(L10n.string(.todayChoiceFooter, language: languageSettings.uiLocale))
        .font(.caption)
        .foregroundStyle(.secondary)
    }
    .padding(18)
    .background(.background, in: RoundedRectangle(cornerRadius: 20))
    .shadow(color: .black.opacity(0.05), radius: 10, y: 3)
  }

  @ToolbarContentBuilder
  private var dayPlanningMenu: some ToolbarContent {
    ToolbarItem(placement: .secondaryAction) {
      Menu {
        if snapshot.todayOverride != nil {
          Button {
            Task { await persistenceController.setTodayOverride(nil) }
          } label: {
            Label(
              L10n.string(.todayReturnToStudy, language: languageSettings.uiLocale),
              systemImage: "arrow.uturn.backward"
            )
          }
        } else {
          Button {
            Task { await persistenceController.setTodayOverride(.plannedRest) }
          } label: {
            Label(
              L10n.string(.todayPlanRest, language: languageSettings.uiLocale),
              systemImage: "cup.and.saucer"
            )
          }
          Button {
            Task { await persistenceController.setTodayOverride(.deferred) }
          } label: {
            Label(
              L10n.string(.todayDefer, language: languageSettings.uiLocale),
              systemImage: "arrow.turn.down.right"
            )
          }
        }
      } label: {
        Label(
          L10n.string(.todayDayOptions, language: languageSettings.uiLocale),
          systemImage: "ellipsis.circle"
        )
      }
      .disabled(snapshot.resumableSessionID != nil)
      .accessibilityIdentifier("today.dayOptions")
    }
  }

  private var selectedPack: LibraryPackSummary? {
    plannedPacks.first { $0.id == selectedPackID }
      ?? plannedPacks.first
  }

  private var plannedPacks: [LibraryPackSummary] {
    guard let plan = persistenceController.dailyPlan else { return [] }
    return persistenceController.libraryPacks.filter { pack in
      !plan.items(packID: pack.latest.packID, revision: pack.latest.revision).isEmpty
    }
  }

  private var selectedPackBinding: Binding<String> {
    Binding(
      get: { selectedPackID ?? plannedPacks.first?.id ?? "" },
      set: { selectedPackID = $0 }
    )
  }

  private var noticeIsPresented: Binding<Bool> {
    Binding(
      get: { persistenceController.todayNotice != nil },
      set: { presented in
        if !presented {
          persistenceController.dismissTodayNotice()
        }
      }
    )
  }

  private func selectDefaultPackIfNeeded() {
    if let selectedPackID,
      plannedPacks.contains(where: { $0.id == selectedPackID })
    {
      return
    }
    selectedPackID = plannedPacks.first?.id
  }

  private func start(depth: TodaySessionDepth) {
    guard let pack = selectedPack else { return }
    Task {
      let started = await persistenceController.startTodaySession(
        packID: pack.latest.packID,
        revision: pack.latest.revision,
        depth: depth
      )
      if started {
        selection = .session
      }
    }
  }

  private func weekdayLabel(_ date: Date) -> String {
    date.formatted(
      Date.FormatStyle(date: .omitted, time: .omitted)
        .weekday(.narrow)
        .locale(languageSettings.uiLocale.locale)
    )
  }

  private func weekStateLabel(_ state: WeeklyDayState) -> String {
    let key: LocalizedCopy
    switch state {
    case .complete: key = .todayWeekComplete
    case .partial: key = .todayWeekPartial
    case .plannedRest: key = .todayWeekRest
    case .deferred: key = .todayWeekDeferred
    case .recovery: key = .todayWeekRecovery
    case .upcoming: key = .todayWeekUpcoming
    }
    return L10n.string(key, language: languageSettings.uiLocale)
  }

  private func weekSymbol(_ state: WeeklyDayState) -> String {
    switch state {
    case .complete: "checkmark.circle.fill"
    case .partial: "circle.lefthalf.filled"
    case .plannedRest: "moon.zzz.fill"
    case .deferred: "arrow.right.circle"
    case .recovery: "leaf.fill"
    case .upcoming: "circle"
    }
  }

  private func weekColor(_ state: WeeklyDayState) -> Color {
    switch state {
    case .complete: .green
    case .partial: .accentColor
    case .plannedRest: .blue
    case .deferred: .orange
    case .recovery: .teal
    case .upcoming: .secondary
    }
  }

  private func depthLabel(_ depth: TodaySessionDepth) -> String {
    let key: LocalizedCopy
    switch depth {
    case .micro: key = .todayDepthMicro
    case .normal: key = .todayDepthNormal
    case .deep: key = .todayDepthDeep
    }
    return L10n.string(key, language: languageSettings.uiLocale)
  }

  private func depthDetail(_ depth: TodaySessionDepth) -> String {
    guard let pack = selectedPack else { return "" }
    let plannedItems =
      persistenceController.dailyPlan?.items(
        packID: pack.latest.packID,
        revision: pack.latest.revision
      ) ?? []
    let itemCount = depth.plannedItemCount(availableItemCount: plannedItems.count)
    let minutes = plannedItems.prefix(itemCount).reduce(0) { $0 + $1.estimatedMinutes }
    return String(
      format: L10n.string(.todayDepthDetail, language: languageSettings.uiLocale),
      itemCount,
      minutes
    )
  }

  private var todayEnergyBinding: Binding<StudyEnergyLevel> {
    Binding(
      get: { persistenceController.dailyPlan?.energy ?? .steady },
      set: { energy in
        Task { await persistenceController.setTodayEnergy(energy) }
      }
    )
  }

  private func energyLabel(_ energy: StudyEnergyLevel) -> String {
    let key: LocalizedCopy
    switch energy {
    case .low: key = .todayEnergyLow
    case .steady: key = .todayEnergySteady
    case .high: key = .todayEnergyHigh
    }
    return L10n.string(key, language: languageSettings.uiLocale)
  }

  private func priorityLabel(_ priority: DailyPlanPriority) -> String {
    let key: LocalizedCopy
    switch priority {
    case .fragile: key = .todayPlanFragile
    case .due: key = .todayPlanDue
    case .transfer: key = .todayPlanTransfer
    case .new: key = .todayPlanNew
    }
    return L10n.string(key, language: languageSettings.uiLocale)
  }

  private func planReason(_ reason: DailyPlanReasonCode) -> String {
    let key: LocalizedCopy
    switch reason {
    case .overdue: key = .todayPlanReasonOverdue
    case .dueToday: key = .todayPlanReasonDueToday
    case .fragileLapses: key = .todayPlanReasonFragileLapses
    case .fragilePerformance: key = .todayPlanReasonFragilePerformance
    case .transferPractice: key = .todayPlanReasonTransfer
    case .newItem: key = .todayPlanReasonNew
    case .highImportance: key = .todayPlanReasonImportance
    }
    return L10n.string(key, language: languageSettings.uiLocale)
  }

  private func prioritySymbol(_ priority: DailyPlanPriority) -> String {
    switch priority {
    case .fragile: "exclamationmark.triangle"
    case .due: "calendar.badge.clock"
    case .transfer: "arrow.triangle.branch"
    case .new: "sparkles"
    }
  }

  private func priorityColor(_ priority: DailyPlanPriority) -> Color {
    switch priority {
    case .fragile: .orange
    case .due: .blue
    case .transfer: .purple
    case .new: .teal
    }
  }

  private func depthSymbol(_ depth: TodaySessionDepth) -> String {
    switch depth {
    case .micro: "sparkle"
    case .normal: "circle.grid.2x2"
    case .deep: "mountain.2"
    }
  }
}
