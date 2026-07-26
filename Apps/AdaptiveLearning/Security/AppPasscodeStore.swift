import CryptoKit
import Foundation
import Security

enum AppPasscodeVerification: Equatable {
  case success
  case incorrect(remainingAttempts: Int)
  case locked(until: Date)
}

enum AppPasscodeStoreError: Error, Equatable {
  case invalidFormat
  case notConfigured
  case randomGenerationFailed(OSStatus)
}

protocol AppPasscodeStoring: Sendable {
  var isConfigured: Bool { get }
  func set(_ passcode: String) throws
  func verify(_ passcode: String, now: Date) throws -> AppPasscodeVerification
  func remove() throws
}

struct AppPasscodeRecord: Codable, Equatable {
  static let currentVersion = 1

  let version: Int
  let salt: Data
  let digest: Data
  let iterations: Int
  var failedAttempts: Int
  var lockedUntil: Date?
  var lockoutCount: Int
}

enum AppPasscodeDerivation {
  static func derive(
    passcode: String,
    salt: Data,
    iterations: Int
  ) -> Data {
    precondition(iterations > 0)

    let key = SymmetricKey(data: Data(passcode.utf8))
    var firstBlock = salt
    firstBlock.append(contentsOf: [0, 0, 0, 1])

    var previous = Data(HMAC<SHA256>.authenticationCode(for: firstBlock, using: key))
    var derived = [UInt8](previous)

    if iterations > 1 {
      for _ in 1..<iterations {
        previous = Data(HMAC<SHA256>.authenticationCode(for: previous, using: key))
        let bytes = [UInt8](previous)
        for index in derived.indices {
          derived[index] ^= bytes[index]
        }
      }
    }

    return Data(derived)
  }

  static func constantTimeEquals(_ lhs: Data, _ rhs: Data) -> Bool {
    guard lhs.count == rhs.count else { return false }
    var difference: UInt8 = 0
    for (left, right) in zip(lhs, rhs) {
      difference |= left ^ right
    }
    return difference == 0
  }
}

final class AppPasscodeStore: AppPasscodeStoring, @unchecked Sendable {
  static let requiredLength = 6

  private let keychain: KeychainStore
  private let account: String
  private let iterations: Int
  private let lock = NSLock()

  init(
    keychain: KeychainStore = KeychainStore(
      service: (Bundle.main.bundleIdentifier ?? "AdaptiveLearningSystem")
        + ".app-passcode"
    ),
    account: String = "passcode-record",
    iterations: Int = 80_000
  ) {
    self.keychain = keychain
    self.account = account
    self.iterations = max(1, iterations)
    #if DEBUG
      if ProcessInfo.processInfo.arguments.contains("--reset-app-passcode") {
        try? keychain.delete(account)
      }
    #endif
  }

  var isConfigured: Bool {
    lock.performLocked {
      (try? keychain.data(for: account)) != nil
    }
  }

  func set(_ passcode: String) throws {
    guard Self.isValid(passcode) else {
      throw AppPasscodeStoreError.invalidFormat
    }

    let salt = try Self.randomData(count: 16)
    let record = AppPasscodeRecord(
      version: AppPasscodeRecord.currentVersion,
      salt: salt,
      digest: AppPasscodeDerivation.derive(
        passcode: passcode,
        salt: salt,
        iterations: iterations
      ),
      iterations: iterations,
      failedAttempts: 0,
      lockedUntil: nil,
      lockoutCount: 0
    )

    try lock.performLocked {
      try keychain.set(try PropertyListEncoder().encode(record), for: account)
    }
  }

  func verify(_ passcode: String, now: Date = Date()) throws -> AppPasscodeVerification {
    guard Self.isValid(passcode) else {
      return .incorrect(remainingAttempts: 0)
    }

    return try lock.performLocked {
      guard let data = try keychain.data(for: account) else {
        throw AppPasscodeStoreError.notConfigured
      }
      var record = try PropertyListDecoder().decode(AppPasscodeRecord.self, from: data)

      if let lockedUntil = record.lockedUntil, lockedUntil > now {
        return .locked(until: lockedUntil)
      }
      if record.lockedUntil != nil {
        record.lockedUntil = nil
        record.failedAttempts = 0
      }

      let candidate = AppPasscodeDerivation.derive(
        passcode: passcode,
        salt: record.salt,
        iterations: record.iterations
      )
      if AppPasscodeDerivation.constantTimeEquals(candidate, record.digest) {
        record.failedAttempts = 0
        record.lockedUntil = nil
        record.lockoutCount = 0
        try keychain.set(try PropertyListEncoder().encode(record), for: account)
        return .success
      }

      record.failedAttempts += 1
      if record.failedAttempts >= 5 {
        let multiplier = pow(2.0, Double(min(record.lockoutCount, 4)))
        let lockedUntil = now.addingTimeInterval(60 * multiplier)
        record.failedAttempts = 0
        record.lockedUntil = lockedUntil
        record.lockoutCount += 1
        try keychain.set(try PropertyListEncoder().encode(record), for: account)
        return .locked(until: lockedUntil)
      }

      let remainingAttempts = 5 - record.failedAttempts
      try keychain.set(try PropertyListEncoder().encode(record), for: account)
      return .incorrect(remainingAttempts: remainingAttempts)
    }
  }

  func remove() throws {
    try lock.performLocked {
      try keychain.delete(account)
    }
  }

  static func isValid(_ passcode: String) -> Bool {
    passcode.utf8.count == requiredLength
      && passcode.utf8.allSatisfy { (48...57).contains($0) }
  }

  private static func randomData(count: Int) throws -> Data {
    var data = Data(count: count)
    let status = data.withUnsafeMutableBytes { bytes in
      SecRandomCopyBytes(kSecRandomDefault, count, bytes.baseAddress!)
    }
    guard status == errSecSuccess else {
      throw AppPasscodeStoreError.randomGenerationFailed(status)
    }
    return data
  }
}

extension NSLock {
  fileprivate func performLocked<T>(_ body: () throws -> T) rethrows -> T {
    lock()
    defer { unlock() }
    return try body()
  }
}
