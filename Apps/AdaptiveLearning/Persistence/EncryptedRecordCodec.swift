import CryptoKit
import Foundation

enum EncryptedRecordCodecError: Error, Equatable {
  case invalidKeyLength
  case missingCombinedRepresentation
}

struct EncryptedRecordCodec: Sendable {
  private let key: SymmetricKey
  private let encoder: JSONEncoder
  private let decoder: JSONDecoder

  init(keyData: Data) throws {
    guard keyData.count == 32 else {
      throw EncryptedRecordCodecError.invalidKeyLength
    }

    key = SymmetricKey(data: keyData)

    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .millisecondsSince1970
    encoder.outputFormatting = [.sortedKeys]
    self.encoder = encoder

    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .millisecondsSince1970
    self.decoder = decoder
  }

  func seal<T: Encodable>(_ value: T, table: String, recordKey: String) throws -> Data {
    let cleartext = try encoder.encode(value)
    let sealedBox = try AES.GCM.seal(
      cleartext,
      using: key,
      authenticating: associatedData(table: table, recordKey: recordKey)
    )
    guard let combined = sealedBox.combined else {
      throw EncryptedRecordCodecError.missingCombinedRepresentation
    }
    return combined
  }

  func open<T: Decodable>(
    _ type: T.Type,
    from encryptedData: Data,
    table: String,
    recordKey: String
  ) throws -> T {
    let sealedBox = try AES.GCM.SealedBox(combined: encryptedData)
    let cleartext = try AES.GCM.open(
      sealedBox,
      using: key,
      authenticating: associatedData(table: table, recordKey: recordKey)
    )
    return try decoder.decode(type, from: cleartext)
  }

  private func associatedData(table: String, recordKey: String) -> Data {
    Data("AdaptiveLearningSystem|\(table)|\(recordKey)|v1".utf8)
  }
}
