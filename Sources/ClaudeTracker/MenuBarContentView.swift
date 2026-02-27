import SwiftUI

struct MenuBarContentView: View {
    @EnvironmentObject var usage: UsageDataManager
    let onOpenSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()

            VStack(alignment: .leading, spacing: 14) {
                if usage.hasActiveSession {
                    sessionSection
                    Divider()
                }
                todaySection
                Divider()
                monthSection
            }
            .padding()

            Divider()
            footer
        }
        .frame(width: 310)
    }

    // MARK: - Header

    private var header: some View {
        HStack {
            Image(systemName: "hexagon.fill")
                .foregroundStyle(usage.statusColor)
            Text("Tokenmeter")
                .font(.headline)
            Spacer()
            Button("Quit") { NSApplication.shared.terminate(nil) }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .font(.caption)
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
    }

    // MARK: - Session

    private var sessionSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel("Current Session", icon: "bolt.fill", color: .blue)
            HStack(spacing: 10) {
                tokenBadge("Output", count: usage.session.output, color: .primary)
                tokenBadge("Input", count: usage.session.input, color: .secondary)
                tokenBadge("Cache ↓", count: usage.session.cacheRead, color: .secondary)
            }
        }
    }

    // MARK: - Today

    private var todaySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel("Today", icon: "sun.max.fill", color: .orange)
            HStack(spacing: 10) {
                tokenBadge("Output", count: usage.today.output, color: .primary)
                tokenBadge("Input", count: usage.today.input, color: .secondary)
                tokenBadge("Cache ↓", count: usage.today.cacheRead, color: .secondary)
            }
            if let pct = usage.dailyPercent {
                usageBar(percent: pct, used: usage.today.output, limit: usage.dailyLimit, period: "day")
            }
        }
    }

    // MARK: - Month

    private var monthSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel(monthLabel, icon: "calendar", color: .purple)
            HStack {
                Text(usage.month.output.tokenFormatted)
                    .font(.title2.weight(.semibold).monospacedDigit())
                if usage.monthlyLimit > 0 {
                    Text("/ \(usage.monthlyLimit.tokenFormatted)")
                        .foregroundStyle(.secondary)
                }
                Text("output tokens")
                    .foregroundStyle(.secondary)
                Spacer()
            }
            if let pct = usage.monthlyPercent {
                usageBar(percent: pct, used: usage.month.output, limit: usage.monthlyLimit, period: "month")
            }
        }
    }

    private var monthLabel: String {
        let fmt = DateFormatter()
        fmt.dateFormat = "MMMM"
        return fmt.string(from: Date())
    }

    // MARK: - Footer

    private var footer: some View {
        HStack {
            if let updated = usage.lastUpdated {
                Text("Updated \(updated, style: .time)")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            } else {
                Text("Loading…")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            Spacer()
            Button {
                usage.refresh()
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(.plain)
            .disabled(usage.isLoading)

            Button {
                onOpenSettings()
            } label: {
                Image(systemName: "gearshape")
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    // MARK: - Helpers

    private func sectionLabel(_ title: String, icon: String, color: Color) -> some View {
        Label(title, systemImage: icon)
            .font(.caption.weight(.semibold))
            .foregroundStyle(color)
    }

    private func tokenBadge(_ label: String, count: Int, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(count.tokenFormatted)
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundStyle(color == .secondary ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary))
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 6))
    }

    private func usageBar(percent: Double, used: Int, limit: Int, period: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            ProgressView(value: percent)
                .progressViewStyle(.linear)
                .tint(progressTint(percent))
            HStack {
                Text("\(Int(percent * 100))% of \(period) limit")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\((limit - used).tokenFormatted) remaining")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func progressTint(_ pct: Double) -> Color {
        if pct < 0.50 { return .green }
        if pct < 0.75 { return .yellow }
        if pct < 0.90 { return .orange }
        return .red
    }
}
