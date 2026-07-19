import SwiftUI

struct TodayView: View {
  let buildInfo: BuildInfo

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(spacing: 24) {
          Image(systemName: "brain.head.profile")
            .font(.system(size: 64, weight: .medium))
            .foregroundStyle(.tint)
            .accessibilityHidden(true)

          VStack(spacing: 8) {
            Text("Adaptive Learning System")
              .font(.largeTitle.bold())
              .multilineTextAlignment(.center)
              .accessibilityIdentifier("app.name")

            Text(buildInfo.displayText)
              .font(.subheadline.monospacedDigit())
              .foregroundStyle(.secondary)
              .accessibilityIdentifier("app.build")
          }

          Label(BuildInfo.offlineStatus, systemImage: "wifi.slash")
            .font(.headline)
            .foregroundStyle(.green)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(.green.opacity(0.12), in: Capsule())
            .accessibilityIdentifier("app.offlineStatus")

          VStack(spacing: 8) {
            Text("Today")
              .font(.title2.bold())
            Text("Your daily learning plan will appear here in a later approved phase.")
              .foregroundStyle(.secondary)
              .multilineTextAlignment(.center)
          }
          .accessibilityElement(children: .combine)
          .accessibilityIdentifier("screen.today")
        }
        .frame(maxWidth: 640)
        .padding(32)
        .frame(maxWidth: .infinity)
      }
      .navigationTitle("Today")
    }
  }
}
