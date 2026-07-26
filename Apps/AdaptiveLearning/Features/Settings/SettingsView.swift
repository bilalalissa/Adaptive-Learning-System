import SwiftUI

struct SettingsView: View {
  @EnvironmentObject private var languageSettings: LanguageSettings
  @EnvironmentObject private var securitySettings: SecuritySettings
  @EnvironmentObject private var persistenceController: PersistenceController
  @EnvironmentObject private var lockController: AppLockController
  @State private var showsArchiveConfirmation = false
  @State private var passcodeSheetMode: AppPasscodeSetupView.Mode?

  var body: some View {
    NavigationStack {
      Form {
        Section {
          interfaceLanguagePicker(
            title: .uiLanguage,
            selection: $languageSettings.uiLocale,
            identifier: "settings.uiLocale"
          )
        } header: {
          Text(L10n.string(.interfaceSection, language: languageSettings.uiLocale))
        } footer: {
          Text(L10n.string(.interfaceFooter, language: languageSettings.uiLocale))
        }

        Section {
          learningLanguagePicker(
            title: .contentLanguage,
            selection: $languageSettings.contentLanguage,
            identifier: "settings.contentLanguage"
          )
          learningLanguagePicker(
            title: .answerLanguage,
            selection: $languageSettings.answerLanguage,
            identifier: "settings.answerLanguage"
          )
          learningLanguagePicker(
            title: .feedbackLanguage,
            selection: $languageSettings.feedbackLanguage,
            identifier: "settings.feedbackLanguage"
          )
        } header: {
          Text(L10n.string(.learningLanguagesSection, language: languageSettings.uiLocale))
        } footer: {
          Text(L10n.string(.learningLanguagesFooter, language: languageSettings.uiLocale))
        }

        dailyPlanningSection

        assessmentPolicySection

        Section {
          NavigationLink {
            DataAndPrivacyView()
          } label: {
            Label(
              languageSettings.uiLocale == .arabic
                ? "الخصوصية والبيانات وإمكانية الوصول"
                : "Privacy, data & accessibility",
              systemImage: "hand.raised.square"
            )
          }
          .accessibilityIdentifier("settings.dataPrivacy.open")
        } header: {
          Text(
            languageSettings.uiLocale == .arabic
              ? "الخصوصية وإمكانية الوصول"
              : "Privacy & accessibility"
          )
        } footer: {
          Text(
            languageSettings.uiLocale == .arabic
              ? "راجع حالة العمل دون اتصال وإعدادات إمكانية الوصول، وصدّر بياناتك أو استعدها أو احذفها."
              : "Review offline and accessibility status, then export, restore, or delete your data."
          )
        }

        Section {
          Picker(
            L10n.string(.autoLockPicker, language: languageSettings.uiLocale),
            selection: $securitySettings.autoLockInterval
          ) {
            ForEach(AutoLockInterval.allCases) { interval in
              Text(interval.title(language: languageSettings.uiLocale))
                .tag(interval)
            }
          }
          .accessibilityIdentifier("settings.autoLockInterval")

          if lockController.hasAppPasscode {
            Button {
              passcodeSheetMode = .change
            } label: {
              Label(
                L10n.string(.appPasscodeChange, language: languageSettings.uiLocale),
                systemImage: "key"
              )
            }
            .accessibilityIdentifier("settings.passcode.change")

            Button(role: .destructive) {
              passcodeSheetMode = .remove
            } label: {
              Label(
                L10n.string(.appPasscodeRemove, language: languageSettings.uiLocale),
                systemImage: "trash"
              )
            }
            .accessibilityIdentifier("settings.passcode.remove")
          } else {
            Button {
              passcodeSheetMode = .set
            } label: {
              Label(
                L10n.string(.appPasscodeSet, language: languageSettings.uiLocale),
                systemImage: "key"
              )
            }
            .accessibilityIdentifier("settings.passcode.set")
          }

          Button {
            lockController.lock(cause: .manual)
          } label: {
            Label(
              L10n.string(.lockNowAction, language: languageSettings.uiLocale),
              systemImage: SemanticIcon.lock.systemName
            )
          }
          .accessibilityIdentifier("settings.lockNow")
        } header: {
          Text(L10n.string(.secureAccessSection, language: languageSettings.uiLocale))
        } footer: {
          Text(L10n.string(.secureAccessFooter, language: languageSettings.uiLocale))
        }

        #if RENEWAL_BRIDGE_ENABLED
          RenewalBridgeSettingsSection()
        #endif

        persistenceSection

        Section {
          VStack(spacing: 12) {
            DirectionalText(
              text: L10n.string(.sampleEnglishContent, language: .english),
              language: .english,
              identifier: "preview.english"
            )

            Divider()

            DirectionalText(
              text: L10n.string(.sampleArabicContent, language: .arabic),
              language: .arabic,
              identifier: "preview.arabic"
            )
          }
          .accessibilityElement(children: .contain)
        } header: {
          Text(L10n.string(.mixedContentPreview, language: languageSettings.uiLocale))
        } footer: {
          Text(L10n.string(.mixedContentFooter, language: languageSettings.uiLocale))
        }
      }
      .navigationTitle(AppSection.settings.title(language: languageSettings.uiLocale))
      .accessibilityIdentifier(AppSection.settings.screenIdentifier)
    }
    .sheet(item: $passcodeSheetMode) { mode in
      AppPasscodeSetupView(mode: mode)
    }
  }

  private var dailyPlanningSection: some View {
    Section {
      planningPicker(
        title: .dailyStudyMinutes,
        values: [10, 20, 30, 45, 60],
        selection: dailyStudyMinutesBinding,
        identifier: "settings.planning.minutes"
      )
      planningPicker(
        title: .dailyNewItems,
        values: [0, 1, 3, 5, 10],
        selection: dailyNewItemsBinding,
        identifier: "settings.planning.newItems"
      )
      planningPicker(
        title: .dailyReviews,
        values: [0, 3, 5, 10, 20],
        selection: dailyReviewsBinding,
        identifier: "settings.planning.reviews"
      )
    } header: {
      Text(L10n.string(.dailyPlanningSection, language: languageSettings.uiLocale))
    } footer: {
      Text(L10n.string(.dailyPlanningFooter, language: languageSettings.uiLocale))
    }
  }

  private var assessmentPolicySection: some View {
    Section {
      Picker(
        L10n.string(.aiCloudPolicy, language: languageSettings.uiLocale),
        selection: cloudAssessmentPolicyBinding
      ) {
        ForEach(CloudAssessmentPolicy.allCases) { policy in
          Text(cloudPolicyLabel(policy)).tag(policy)
        }
      }
      .accessibilityIdentifier("settings.ai.cloudPolicy")
      .accessibilityValue(cloudPolicyLabel(persistenceController.cloudAssessmentPolicy))

      Picker(
        L10n.string(.aiSensitivePolicy, language: languageSettings.uiLocale),
        selection: sensitiveContentPolicyBinding
      ) {
        ForEach(SensitiveContentPolicy.allCases) { policy in
          Text(sensitivePolicyLabel(policy)).tag(policy)
        }
      }
      .accessibilityIdentifier("settings.ai.sensitivePolicy")
      .accessibilityValue(sensitivePolicyLabel(persistenceController.sensitiveContentPolicy))
    } header: {
      Text(L10n.string(.aiPolicySection, language: languageSettings.uiLocale))
    } footer: {
      Text(L10n.string(.aiPolicyFooter, language: languageSettings.uiLocale))
    }
  }

  private var cloudAssessmentPolicyBinding: Binding<CloudAssessmentPolicy> {
    Binding(
      get: { persistenceController.cloudAssessmentPolicy },
      set: { policy in
        Task { await persistenceController.setCloudAssessmentPolicy(policy) }
      }
    )
  }

  private var sensitiveContentPolicyBinding: Binding<SensitiveContentPolicy> {
    Binding(
      get: { persistenceController.sensitiveContentPolicy },
      set: { policy in
        Task { await persistenceController.setSensitiveContentPolicy(policy) }
      }
    )
  }

  private func cloudPolicyLabel(_ policy: CloudAssessmentPolicy) -> String {
    L10n.string(
      policy == .localOnly ? .aiCloudLocalOnly : .aiCloudAskEveryTime,
      language: languageSettings.uiLocale
    )
  }

  private func sensitivePolicyLabel(_ policy: SensitiveContentPolicy) -> String {
    L10n.string(
      policy == .alwaysLocal ? .aiSensitiveAlwaysLocal : .aiSensitiveAskEveryTime,
      language: languageSettings.uiLocale
    )
  }

  private func planningPicker(
    title: LocalizedCopy,
    values: [Int],
    selection: Binding<Int>,
    identifier: String
  ) -> some View {
    Picker(L10n.string(title, language: languageSettings.uiLocale), selection: selection) {
      ForEach(values, id: \.self) { value in
        Text("\(value)").tag(value)
      }
    }
    .accessibilityIdentifier(identifier)
  }

  private var dailyStudyMinutesBinding: Binding<Int> {
    Binding(
      get: { persistenceController.dailyStudyLimitMinutes },
      set: { value in
        Task { await persistenceController.setDailyPlanningLimits(minutes: value) }
      }
    )
  }

  private var dailyNewItemsBinding: Binding<Int> {
    Binding(
      get: { persistenceController.dailyNewItemLimit },
      set: { value in
        Task { await persistenceController.setDailyPlanningLimits(newItems: value) }
      }
    )
  }

  private var dailyReviewsBinding: Binding<Int> {
    Binding(
      get: { persistenceController.dailyReviewItemLimit },
      set: { value in
        Task { await persistenceController.setDailyPlanningLimits(reviews: value) }
      }
    )
  }

  @ViewBuilder
  private var persistenceSection: some View {
    Section {
      switch persistenceController.state {
      case .idle, .preparing:
        Label(
          L10n.string(.persistencePreparing, language: languageSettings.uiLocale),
          systemImage: "hourglass"
        )
      case .failed:
        Label(
          L10n.string(.persistenceUnavailable, language: languageSettings.uiLocale),
          systemImage: "exclamationmark.triangle"
        )
        .foregroundStyle(.red)
        .accessibilityIdentifier("settings.persistenceUnavailable")

        if let failureReason = persistenceController.failureReason {
          Text(persistenceFailureText(failureReason))
            .font(.footnote)
            .foregroundStyle(.secondary)
            .accessibilityIdentifier("settings.persistenceFailureReason")
        }

        Button {
          Task {
            await persistenceController.prepareIfNeeded(
              languageSettings: languageSettings,
              securitySettings: securitySettings
            )
          }
        } label: {
          Label(
            L10n.string(.persistenceRetry, language: languageSettings.uiLocale),
            systemImage: "arrow.clockwise"
          )
        }
        .accessibilityIdentifier("settings.persistenceRetry")

        if persistenceController.failureReason == .storeUnavailable {
          Button(role: .destructive) {
            showsArchiveConfirmation = true
          } label: {
            Label(
              L10n.string(.persistenceArchiveAction, language: languageSettings.uiLocale),
              systemImage: "archivebox"
            )
          }
          .accessibilityIdentifier("settings.persistenceArchive")
          .confirmationDialog(
            L10n.string(.persistenceArchiveTitle, language: languageSettings.uiLocale),
            isPresented: $showsArchiveConfirmation,
            titleVisibility: .visible
          ) {
            Button(
              L10n.string(.persistenceArchiveAction, language: languageSettings.uiLocale),
              role: .destructive
            ) {
              Task {
                await persistenceController.archiveUnreadableStoreAndReinitialize(
                  languageSettings: languageSettings,
                  securitySettings: securitySettings
                )
              }
            }
            Button(
              L10n.string(.persistenceArchiveCancel, language: languageSettings.uiLocale),
              role: .cancel
            ) {}
          } message: {
            Text(
              L10n.string(.persistenceArchiveMessage, language: languageSettings.uiLocale)
            )
          }
        }
      case .ready:
        Label(
          String(
            format: L10n.string(.persistenceReady, language: languageSettings.uiLocale),
            persistenceController.schemaVersion ?? 0
          ),
          systemImage: "externaldrive.fill.badge.checkmark"
        )
        .accessibilityIdentifier("settings.persistenceReady")

        if let archiveName = persistenceController.recoveryArchiveName {
          Text(
            String(
              format: L10n.string(
                .persistenceArchiveComplete,
                language: languageSettings.uiLocale
              ),
              archiveName
            )
          )
          .font(.footnote)
          .foregroundStyle(.secondary)
          .accessibilityIdentifier("settings.persistenceArchiveComplete")
        }

        if let token = persistenceController.checkpointToken,
          let checkpoint = persistenceController.checkpoint
        {
          Text(
            String(
              format: L10n.string(.persistenceCheckpoint, language: languageSettings.uiLocale),
              token,
              checkpoint.checkpointSequence
            )
          )
          .textSelection(.enabled)
          .accessibilityIdentifier("settings.persistenceToken")
        } else {
          Text(L10n.string(.persistenceNoCheckpoint, language: languageSettings.uiLocale))
            .foregroundStyle(.secondary)
            .accessibilityIdentifier("settings.persistenceNoCheckpoint")
        }

        Text(
          String(
            format: L10n.string(.persistenceGeneration, language: languageSettings.uiLocale),
            persistenceController.writeGeneration
          )
        )
        .font(.footnote.monospacedDigit())
        .foregroundStyle(.secondary)

        Button {
          Task {
            await persistenceController.saveSyntheticCheckpoint(
              languageSettings: languageSettings,
              securitySettings: securitySettings
            )
          }
        } label: {
          Label(
            L10n.string(.persistenceSave, language: languageSettings.uiLocale),
            systemImage: "square.and.arrow.down"
          )
        }
        .accessibilityIdentifier("settings.persistenceSave")

        Button {
          Task {
            await persistenceController.exportSyntheticSnapshot()
          }
        } label: {
          Label(
            L10n.string(.persistenceExport, language: languageSettings.uiLocale),
            systemImage: SemanticIcon.exportAction.systemName
          )
        }
        .disabled(persistenceController.checkpoint == nil)
        .accessibilityIdentifier("settings.persistenceExport")

        if let snapshotFilename = persistenceController.snapshotFilename {
          Text(
            String(
              format: L10n.string(.persistenceSnapshot, language: languageSettings.uiLocale),
              snapshotFilename
            )
          )
          .font(.footnote)
          .foregroundStyle(.secondary)
          .accessibilityIdentifier("settings.persistenceSnapshot")
        }

        if persistenceController.checkpoint != nil {
          Button(role: .destructive) {
            Task {
              await persistenceController.resetSyntheticCheckpoint()
            }
          } label: {
            Label(
              L10n.string(.persistenceReset, language: languageSettings.uiLocale),
              systemImage: "trash"
            )
          }
          .accessibilityIdentifier("settings.persistenceReset")
        }
      }
    } header: {
      Text(L10n.string(.persistenceSection, language: languageSettings.uiLocale))
    } footer: {
      Text(L10n.string(.persistenceFooter, language: languageSettings.uiLocale))
    }
  }

  private func interfaceLanguagePicker(
    title: LocalizedCopy,
    selection: Binding<AppLanguage>,
    identifier: String
  ) -> some View {
    Picker(
      L10n.string(title, language: languageSettings.uiLocale),
      selection: selection
    ) {
      ForEach(AppLanguage.allCases) { language in
        Text(language.displayName(uiLanguage: languageSettings.uiLocale))
          .tag(language)
      }
    }
    .accessibilityIdentifier(identifier)
    .accessibilityValue(
      selection.wrappedValue.displayName(uiLanguage: languageSettings.uiLocale)
    )
  }

  private func learningLanguagePicker(
    title: LocalizedCopy,
    selection: Binding<LearningLanguagePreference>,
    identifier: String
  ) -> some View {
    Picker(
      L10n.string(title, language: languageSettings.uiLocale),
      selection: selection
    ) {
      ForEach(LearningLanguagePreference.allCases) { preference in
        Text(preference.displayName(uiLanguage: languageSettings.uiLocale))
          .tag(preference)
      }
    }
    .accessibilityIdentifier(identifier)
    .accessibilityValue(
      selection.wrappedValue.displayName(uiLanguage: languageSettings.uiLocale)
    )
  }

  private func persistenceFailureText(
    _ reason: PersistenceController.FailureReason
  ) -> String {
    let key: LocalizedCopy
    switch reason {
    case .protectedDataUnavailable:
      key = .persistenceFailureProtectedData
    case .protectionKeyUnavailable:
      key = .persistenceFailureProtectionKey
    case .storeUnavailable:
      key = .persistenceFailureStore
    }
    return L10n.string(key, language: languageSettings.uiLocale)
  }
}
