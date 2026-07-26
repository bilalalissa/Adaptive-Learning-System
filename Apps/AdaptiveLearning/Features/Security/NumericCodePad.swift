import SwiftUI

enum FixedLengthNumericCode {
  static func sanitized(_ value: String, length: Int) -> String {
    String(value.filter(\.isNumber).prefix(max(0, length)))
  }

  static func appending(_ digit: Int, to value: String, length: Int) -> String {
    guard (0...9).contains(digit) else {
      return sanitized(value, length: length)
    }
    if sanitized(value, length: length).count >= length {
      return String(digit)
    }
    return sanitized(value + String(digit), length: length)
  }

  static func deletingLastDigit(from value: String, length: Int) -> String {
    String(sanitized(value, length: length).dropLast())
  }
}

struct NumericCodePad: View {
  @Binding var code: String
  @ScaledMetric(relativeTo: .title2) private var codeSlotWidth = 38
  @ScaledMetric(relativeTo: .title2) private var codeSlotHeight = 46

  let length: Int
  let masksDigits: Bool
  let accessibilityIdentifier: String
  let clearTitle: String
  let deleteTitle: String
  let replacementHint: String

  private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 3)

  var body: some View {
    VStack(spacing: 16) {
      HStack(spacing: 12) {
        ForEach(0..<length, id: \.self) { index in
          codeSlot(at: index)
        }
      }
      .frame(maxWidth: .infinity)
      .accessibilityElement(children: .ignore)
      .accessibilityValue("\(code.count) / \(length)")

      LazyVGrid(columns: columns, spacing: 12) {
        ForEach(1...9, id: \.self) { digit in
          digitButton(digit)
        }

        Button {
          code = ""
        } label: {
          VStack(spacing: 4) {
            Image(systemName: "xmark.circle")
            Text(clearTitle)
              .font(.caption)
          }
          .frame(maxWidth: .infinity, minHeight: 52)
        }
        .disabled(code.isEmpty)
        .accessibilityIdentifier("\(accessibilityIdentifier).clear")

        digitButton(0)

        Button {
          code = FixedLengthNumericCode.deletingLastDigit(from: code, length: length)
        } label: {
          VStack(spacing: 4) {
            Image(systemName: "delete.left")
            Text(deleteTitle)
              .font(.caption)
          }
          .frame(maxWidth: .infinity, minHeight: 52)
        }
        .disabled(code.isEmpty)
        .accessibilityIdentifier("\(accessibilityIdentifier).delete")
      }
      .buttonStyle(.borderless)

      if code.count == length {
        Text(replacementHint)
          .font(.caption)
          .foregroundStyle(.secondary)
          .multilineTextAlignment(.center)
          .accessibilityIdentifier("\(accessibilityIdentifier).replacementHint")
      }
    }
    .frame(maxWidth: 360)
    .accessibilityIdentifier(accessibilityIdentifier)
    .onChange(of: code, initial: true) { _, value in
      let sanitized = FixedLengthNumericCode.sanitized(value, length: length)
      if sanitized != value {
        code = sanitized
      }
    }
  }

  @ViewBuilder
  private func codeSlot(at index: Int) -> some View {
    let isFilled = index < code.count
    if isFilled, !masksDigits {
      let codeIndex = code.index(code.startIndex, offsetBy: index)
      Text(String(code[codeIndex]))
        .font(.title2.monospacedDigit().weight(.semibold))
        .frame(width: codeSlotWidth, height: codeSlotHeight)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 10))
    } else {
      Circle()
        .fill(isFilled ? Color.primary : Color.secondary.opacity(0.25))
        .frame(width: 13, height: 13)
        .frame(width: codeSlotWidth, height: codeSlotHeight)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 10))
    }
  }

  private func digitButton(_ digit: Int) -> some View {
    Button {
      code = FixedLengthNumericCode.appending(digit, to: code, length: length)
    } label: {
      Text(String(digit))
        .font(.title2.monospacedDigit())
        .frame(maxWidth: .infinity, minHeight: 44)
    }
    .accessibilityIdentifier("\(accessibilityIdentifier).digit.\(digit)")
  }
}
