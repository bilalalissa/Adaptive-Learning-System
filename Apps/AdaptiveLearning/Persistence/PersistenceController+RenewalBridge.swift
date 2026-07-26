import Foundation

extension PersistenceController {
  func setRenewalWarningsEnabled(_ enabled: Bool) async -> Bool {
    let previous = renewalWarningsEnabled
    renewalWarningsEnabled = enabled
    guard await persistRenewalSettings() else {
      renewalWarningsEnabled = previous
      return false
    }
    return true
  }

  func setRenewalStandingAuthorization(_ enabled: Bool) async -> Bool {
    let previous = renewalStandingAuthorization
    renewalStandingAuthorization = enabled
    guard await persistRenewalSettings() else {
      renewalStandingAuthorization = previous
      return false
    }
    return true
  }

  func recordRenewalAudit(_ event: RenewalAuditEvent) async -> Bool {
    let previous = renewalAuditEvents
    renewalAuditEvents.append(event)
    renewalAuditEvents.sort { $0.completedAt < $1.completedAt }
    if renewalAuditEvents.count > 20 {
      renewalAuditEvents.removeFirst(renewalAuditEvents.count - 20)
    }
    guard await persistRenewalSettings() else {
      renewalAuditEvents = previous
      return false
    }
    return true
  }

  private func persistRenewalSettings() async -> Bool {
    guard let repository, state == .ready else { return false }
    do {
      guard var settings = try await repository.appSettings(id: "current") else { return false }
      settings.renewalWarningsEnabled = renewalWarningsEnabled
      settings.renewalStandingAuthorization = renewalStandingAuthorization
      settings.renewalAuditEvents = renewalAuditEvents
      settings.updatedAt = Date()
      try await repository.saveAppSettings(settings)
      writeGeneration = try await repository.writeGeneration()
      return true
    } catch {
      return false
    }
  }
}
