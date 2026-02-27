import Foundation

class NotificationManager {
    static let shared = NotificationManager()
    private init() {}

    // No-op: osascript notifications require no permission request.
    func requestPermission() {}

    func check(outputTokens: Int, monthlyLimit: Int, enabled: [Int: Bool]) {
        guard monthlyLimit > 0 else { return }

        let percent = Int(Double(outputTokens) / Double(monthlyLimit) * 100)
        let currentMonth = currentMonthKey()

        if storedMonth != currentMonth {
            storedMonth = currentMonth
            notifiedThresholds = []
        }

        for (threshold, isEnabled) in enabled.sorted(by: { $0.key < $1.key }) {
            guard isEnabled,
                  percent >= threshold,
                  !notifiedThresholds.contains(threshold)
            else { continue }

            notifiedThresholds.insert(threshold)
            sendNotification(percent: threshold, outputTokens: outputTokens, limit: monthlyLimit)
        }
    }

    func resetNotified() {
        notifiedThresholds = []
    }

    // MARK: - Private

    private var storedMonth: String {
        get { UserDefaults.standard.string(forKey: "notifiedMonth") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "notifiedMonth") }
    }

    private var notifiedThresholds: Set<Int> {
        get { Set((UserDefaults.standard.array(forKey: "notifiedThresholds") as? [Int]) ?? []) }
        set { UserDefaults.standard.set(Array(newValue), forKey: "notifiedThresholds") }
    }

    private func currentMonthKey() -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM"
        return fmt.string(from: Date())
    }

    private func sendNotification(percent: Int, outputTokens: Int, limit: Int) {
        let title = "Claude Code — \(percent)% Used"
        let body = "Used \(outputTokens.tokenFormatted) of \(limit.tokenFormatted) output tokens this month."

        // Escape backslashes and quotes for AppleScript string literals.
        func esc(_ s: String) -> String {
            s.replacingOccurrences(of: "\\", with: "\\\\")
             .replacingOccurrences(of: "\"", with: "\\\"")
        }

        let script = "display notification \"\(esc(body))\" with title \"\(esc(title))\""

        let task = Process()
        task.launchPath = "/usr/bin/osascript"
        task.arguments = ["-e", script]
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice
        try? task.run()
    }
}
