#if RENEWAL_BRIDGE_ENABLED
  import SwiftUI

  struct RenewalBridgeSettingsSection: View {
    @EnvironmentObject private var languageSettings: LanguageSettings
    @EnvironmentObject private var persistenceController: PersistenceController
    @EnvironmentObject private var renewalController: RenewalBridgeController
    @State private var pairingCode = ""
    @State private var lastRecordedAuditID: UUID?

    var body: some View {
      Section {
        LabeledContent(
          L10n.string(.renewalBuildID, language: languageSettings.uiLocale),
          value: renewalController.buildInfo.build
        )
        .accessibilityIdentifier("settings.renewal.buildID")

        LabeledContent(
          L10n.string(.renewalExpiry, language: languageSettings.uiLocale),
          value: expirationText
        )
        .accessibilityIdentifier("settings.renewal.expiry")

        Label(warningText, systemImage: warningSymbol)
          .foregroundStyle(warningColor)
          .accessibilityIdentifier("settings.renewal.warning")

        LabeledContent(
          L10n.string(.renewalPairingStatus, language: languageSettings.uiLocale),
          value: connectionText
        )
        .accessibilityIdentifier("settings.renewal.status")

        if renewalController.trustedHelper == nil {
          if let helper = renewalController.pendingTrustedHelper {
            Text(
              String(
                format: L10n.string(
                  .renewalHelperFingerprint,
                  language: languageSettings.uiLocale
                ),
                RenewalBridgeSecurity.fingerprint(publicKey: helper.publicKey)
              )
            )
            .font(.caption.monospaced())
            .textSelection(.enabled)

            Button {
              renewalController.confirmPendingHelper()
            } label: {
              Label(
                L10n.string(.renewalConfirmHelper, language: languageSettings.uiLocale),
                systemImage: "checkmark.shield"
              )
            }
            .accessibilityIdentifier("settings.renewal.confirmHelper")

            Button(role: .cancel) {
              renewalController.cancelPendingHelper()
            } label: {
              Text(L10n.string(.renewalCancelHelper, language: languageSettings.uiLocale))
            }
            .accessibilityIdentifier("settings.renewal.cancelHelper")
          } else {
            if !renewalController.availableHelperNames.isEmpty {
              Text(
                String(
                  format: L10n.string(
                    .renewalHelperAvailable,
                    language: languageSettings.uiLocale
                  ),
                  renewalController.availableHelperNames.first ?? ""
                )
              )
              .font(.footnote)
              .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 12) {
              Text(L10n.string(.renewalPairingCode, language: languageSettings.uiLocale))
                .font(.subheadline.weight(.semibold))

              NumericCodePad(
                code: $pairingCode,
                length: 6,
                masksDigits: false,
                accessibilityIdentifier: "settings.renewal.pairingCode",
                clearTitle: L10n.string(
                  .numericCodeClear,
                  language: languageSettings.uiLocale
                ),
                deleteTitle: L10n.string(
                  .numericCodeDelete,
                  language: languageSettings.uiLocale
                ),
                replacementHint: L10n.string(
                  .numericCodeReplacementHint,
                  language: languageSettings.uiLocale
                )
              )
              .frame(maxWidth: .infinity)
            }

            Text(
              String(
                format: L10n.string(
                  .renewalDeviceFingerprint,
                  language: languageSettings.uiLocale
                ),
                renewalController.deviceFingerprint
              )
            )
            .font(.caption.monospaced())
            .textSelection(.enabled)

            Button {
              let submittedCode = pairingCode
              pairingCode = ""
              renewalController.pair(code: submittedCode)
            } label: {
              Label(
                L10n.string(.renewalPairAction, language: languageSettings.uiLocale),
                systemImage: "link"
              )
            }
            .disabled(
              pairingCode.count != 6 || renewalController.availableHelperNames.isEmpty
            )
            .accessibilityIdentifier("settings.renewal.pair")
          }
        } else {
          Button {
            renewalController.requestRenewal()
          } label: {
            Label(
              L10n.string(.renewalNowAction, language: languageSettings.uiLocale),
              systemImage: "arrow.triangle.2.circlepath"
            )
          }
          .disabled(renewalController.state == .renewing)
          .accessibilityIdentifier("settings.renewal.now")

          Toggle(
            L10n.string(.renewalWarningsToggle, language: languageSettings.uiLocale),
            isOn: warningsBinding
          )
          .accessibilityIdentifier("settings.renewal.warnings")

          Toggle(
            L10n.string(.renewalStandingToggle, language: languageSettings.uiLocale),
            isOn: standingAuthorizationBinding
          )
          .accessibilityIdentifier("settings.renewal.standing")

          Button(role: .destructive) {
            renewalController.removePairing()
          } label: {
            Label(
              L10n.string(.renewalRemovePairing, language: languageSettings.uiLocale),
              systemImage: "link.badge.minus"
            )
          }
          .accessibilityIdentifier("settings.renewal.removePairing")
        }

        if persistenceController.renewalAuditEvents.isEmpty {
          Text(L10n.string(.renewalAuditEmpty, language: languageSettings.uiLocale))
            .font(.footnote)
            .foregroundStyle(.secondary)
        } else {
          DisclosureGroup(
            L10n.string(.renewalAuditTitle, language: languageSettings.uiLocale)
          ) {
            ForEach(persistenceController.renewalAuditEvents.suffix(5).reversed()) { event in
              VStack(alignment: .leading, spacing: 3) {
                Text(resultText(event.resultCode))
                  .font(.subheadline.weight(.semibold))
                Text(event.completedAt.formatted(date: .abbreviated, time: .shortened))
                  .font(.caption)
                  .foregroundStyle(.secondary)
                if let installedBuildID = event.installedBuildID {
                  Text(
                    String(
                      format: L10n.string(
                        .renewalAuditBuild,
                        language: languageSettings.uiLocale
                      ),
                      installedBuildID
                    )
                  )
                  .font(.caption.monospacedDigit())
                }
              }
            }
          }
          .accessibilityIdentifier("settings.renewal.audit")
        }
      } header: {
        Text(L10n.string(.renewalSection, language: languageSettings.uiLocale))
      } footer: {
        Text(L10n.string(.renewalFooter, language: languageSettings.uiLocale))
      }
      .task {
        renewalController.start()
        if let event = renewalController.lastAuditEvent,
          event.id != lastRecordedAuditID,
          await persistenceController.recordRenewalAudit(event)
        {
          lastRecordedAuditID = event.id
          renewalController.acknowledgeAuditEvent(id: event.id)
        }
        if persistenceController.renewalWarningsEnabled {
          _ = await RenewalWarningScheduler.setEnabled(
            true,
            expirationDate: renewalController.provisioningSummary?.expirationDate,
            language: languageSettings.uiLocale
          )
        }
        renewalController.considerStandingRenewal(
          enabled: persistenceController.renewalStandingAuthorization,
          lastAttemptAt: latestRenewalAttemptAt
        )
      }
      .onChange(of: renewalController.availableHelperNames) { _, _ in
        renewalController.considerStandingRenewal(
          enabled: persistenceController.renewalStandingAuthorization,
          lastAttemptAt: latestRenewalAttemptAt
        )
      }
      .onChange(of: renewalController.lastAuditEvent) { _, event in
        guard let event, event.id != lastRecordedAuditID else { return }
        Task {
          if await persistenceController.recordRenewalAudit(event) {
            lastRecordedAuditID = event.id
            renewalController.acknowledgeAuditEvent(id: event.id)
          }
        }
      }
    }

    private var warningsBinding: Binding<Bool> {
      Binding(
        get: { persistenceController.renewalWarningsEnabled },
        set: { enabled in
          Task {
            let scheduled = await RenewalWarningScheduler.setEnabled(
              enabled,
              expirationDate: renewalController.provisioningSummary?.expirationDate,
              language: languageSettings.uiLocale
            )
            _ = await persistenceController.setRenewalWarningsEnabled(enabled && scheduled)
          }
        }
      )
    }

    private var standingAuthorizationBinding: Binding<Bool> {
      Binding(
        get: { persistenceController.renewalStandingAuthorization },
        set: { enabled in
          Task {
            let persisted = await persistenceController.setRenewalStandingAuthorization(enabled)
            if persisted {
              renewalController.considerStandingRenewal(
                enabled: enabled,
                lastAttemptAt: latestRenewalAttemptAt
              )
            }
          }
        }
      )
    }

    private var latestRenewalAttemptAt: Date? {
      renewalController.latestStandingAttemptAt(
        completedAuditAttemptAt: persistenceController.renewalAuditEvents.map(\.requestedAt).max()
      )
    }

    private var expirationText: String {
      renewalController.provisioningSummary?.expirationDate.formatted(
        date: .abbreviated,
        time: .shortened
      ) ?? L10n.string(.renewalExpiryUnavailable, language: languageSettings.uiLocale)
    }

    private var warningLevel: RenewalWarningLevel {
      RenewalWarningLevel.level(
        expirationDate: renewalController.provisioningSummary?.expirationDate
      )
    }

    private var warningText: String {
      let key: LocalizedCopy
      switch warningLevel {
      case .unavailable: key = .renewalWarningUnavailable
      case .expired: key = .renewalWarningExpired
      case .withinSixHours: key = .renewalWarningSix
      case .withinTwentyFourHours: key = .renewalWarningTwentyFour
      case .withinSeventyTwoHours: key = .renewalWarningSeventyTwo
      case .healthy: key = .renewalWarningHealthy
      }
      return L10n.string(key, language: languageSettings.uiLocale)
    }

    private var warningSymbol: String {
      warningLevel == .healthy ? "checkmark.shield" : "exclamationmark.triangle"
    }

    private var warningColor: Color {
      switch warningLevel {
      case .healthy: .green
      case .unavailable: .secondary
      case .expired, .withinSixHours: .red
      case .withinTwentyFourHours, .withinSeventyTwoHours: .orange
      }
    }

    private var connectionText: String {
      let key: LocalizedCopy
      switch renewalController.state {
      case .idle, .searching: key = .renewalStatusSearching
      case .helperAvailable: key = .renewalStatusAvailable
      case .pairing: key = .renewalStatusPairing
      case .paired: key = .renewalStatusPaired
      case .renewing: key = .renewalStatusRenewing
      case .succeeded: key = .renewalStatusSucceeded
      case .failed: key = .renewalStatusFailed
      }
      return L10n.string(key, language: languageSettings.uiLocale)
    }

    private func resultText(_ code: RenewalResultCode) -> String {
      let format = L10n.string(.renewalAuditResult, language: languageSettings.uiLocale)
      return String(format: format, code.rawValue)
    }
  }
#endif
