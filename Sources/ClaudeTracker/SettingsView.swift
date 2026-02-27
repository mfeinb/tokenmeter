import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var usage: UsageDataManager

    var body: some View {
        Form {
            // Token Limits
            Section("Token Limits") {
                HStack {
                    Text("Monthly limit")
                    Spacer()
                    limitField(value: $usage.monthlyLimit, placeholder: "e.g. 500000")
                }
                HStack {
                    Text("Daily limit")
                    Spacer()
                    limitField(value: $usage.dailyLimit, placeholder: "e.g. 50000")
                }
                Text("Set to 0 to disable. Limits are in output tokens — the same metric Claude Code tracks in its stats.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            // Notifications
            Section("Notify When Monthly Usage Reaches") {
                Toggle("50%", isOn: $usage.notifyAt50)
                Toggle("75%", isOn: $usage.notifyAt75)
                Toggle("90%", isOn: $usage.notifyAt90)
                Toggle("95%", isOn: $usage.notifyAt95)
                Text("Notifications fire at most once per threshold per month.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Reset Notification History") {
                    NotificationManager.shared.resetNotified()
                }
                .buttonStyle(.plain)
                .foregroundStyle(.blue)
            }

            // Refresh
            Section("Refresh Interval") {
                Picker("Refresh every", selection: $usage.refreshIntervalSeconds) {
                    Text("30 seconds").tag(30.0)
                    Text("1 minute").tag(60.0)
                    Text("2 minutes").tag(120.0)
                    Text("5 minutes").tag(300.0)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 440, height: 480)
    }

    private func limitField(value: Binding<Int>, placeholder: String) -> some View {
        TextField(placeholder, value: value, format: .number)
            .textFieldStyle(.roundedBorder)
            .frame(width: 130)
            .multilineTextAlignment(.trailing)
    }
}
