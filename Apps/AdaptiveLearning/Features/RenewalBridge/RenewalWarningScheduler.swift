#if RENEWAL_BRIDGE_ENABLED
  import Foundation
  import UserNotifications

  enum RenewalWarningScheduler {
    private static let identifiers = [
      "renewal-warning-72-hours", "renewal-warning-24-hours", "renewal-warning-6-hours",
    ]

    static func setEnabled(
      _ enabled: Bool,
      expirationDate: Date?,
      language: AppLanguage,
      center: UNUserNotificationCenter = .current()
    ) async -> Bool {
      center.removePendingNotificationRequests(withIdentifiers: identifiers)
      guard enabled, let expirationDate else { return !enabled }
      do {
        guard try await center.requestAuthorization(options: [.alert, .badge]) else { return false }
        let warnings: [(hours: Int, identifier: String)] = [
          (72, identifiers[0]), (24, identifiers[1]), (6, identifiers[2]),
        ]
        for warning in warnings {
          let fireDate = expirationDate.addingTimeInterval(TimeInterval(-warning.hours * 3_600))
          guard fireDate > Date() else { continue }
          let content = UNMutableNotificationContent()
          content.title = L10n.string(.renewalNotificationTitle, language: language)
          content.body = String(
            format: L10n.string(.renewalNotificationBody, language: language),
            warning.hours
          )
          content.sound = .default
          let components = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: fireDate
          )
          try await center.add(
            UNNotificationRequest(
              identifier: warning.identifier,
              content: content,
              trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            )
          )
        }
        return true
      } catch {
        return false
      }
    }
  }
#endif
