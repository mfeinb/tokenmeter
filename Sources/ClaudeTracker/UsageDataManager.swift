import Foundation
import SwiftUI

// MARK: - Model

struct TokenUsage: Equatable {
    var input: Int = 0
    var output: Int = 0
    var cacheRead: Int = 0
    var cacheCreate: Int = 0

    var total: Int { input + output + cacheRead + cacheCreate }

    mutating func merge(_ other: TokenUsage) {
        input += other.input
        output += other.output
        cacheRead += other.cacheRead
        cacheCreate += other.cacheCreate
    }
}

extension Int {
    var tokenFormatted: String {
        if self < 1_000 { return "\(self)" }
        if self < 1_000_000 { return String(format: "%.1fK", Double(self) / 1_000) }
        return String(format: "%.2fM", Double(self) / 1_000_000)
    }
}

// MARK: - Manager

class UsageDataManager: ObservableObject {
    static let shared = UsageDataManager()

    // Published usage stats
    @Published var session = TokenUsage()
    @Published var today = TokenUsage()
    @Published var month = TokenUsage()
    @Published var hasActiveSession = false
    @Published var isLoading = false
    @Published var lastUpdated: Date?

    // Settings (persisted via UserDefaults with didSet)
    @Published var monthlyLimit: Int = UserDefaults.standard.integer(forKey: "monthlyLimit") {
        didSet { UserDefaults.standard.set(monthlyLimit, forKey: "monthlyLimit") }
    }
    @Published var dailyLimit: Int = UserDefaults.standard.integer(forKey: "dailyLimit") {
        didSet { UserDefaults.standard.set(dailyLimit, forKey: "dailyLimit") }
    }
    @Published var notifyAt50: Bool  = UserDefaults.standard.object(forKey: "notifyAt50")  as? Bool ?? false {
        didSet { UserDefaults.standard.set(notifyAt50,  forKey: "notifyAt50") }
    }
    @Published var notifyAt75: Bool  = UserDefaults.standard.object(forKey: "notifyAt75")  as? Bool ?? true {
        didSet { UserDefaults.standard.set(notifyAt75,  forKey: "notifyAt75") }
    }
    @Published var notifyAt90: Bool  = UserDefaults.standard.object(forKey: "notifyAt90")  as? Bool ?? true {
        didSet { UserDefaults.standard.set(notifyAt90,  forKey: "notifyAt90") }
    }
    @Published var notifyAt95: Bool  = UserDefaults.standard.object(forKey: "notifyAt95")  as? Bool ?? true {
        didSet { UserDefaults.standard.set(notifyAt95,  forKey: "notifyAt95") }
    }
    @Published var refreshIntervalSeconds: Double = UserDefaults.standard.object(forKey: "refreshInterval") as? Double ?? 60 {
        didSet {
            UserDefaults.standard.set(refreshIntervalSeconds, forKey: "refreshInterval")
            rescheduleTimer()
        }
    }

    // Derived
    var monthlyPercent: Double? {
        guard monthlyLimit > 0 else { return nil }
        return min(1.0, Double(month.output) / Double(monthlyLimit))
    }
    var dailyPercent: Double? {
        guard dailyLimit > 0 else { return nil }
        return min(1.0, Double(today.output) / Double(dailyLimit))
    }

    enum StatusLevel { case normal, warning, high, critical }

    var statusLevel: StatusLevel {
        let pct = monthlyPercent ?? dailyPercent
        guard let pct else { return .normal }
        if pct < 0.50 { return .normal }
        if pct < 0.75 { return .warning }
        if pct < 0.90 { return .high }
        return .critical
    }

    var menuBarLabel: String {
        if let pct = monthlyPercent {
            return "\(Int(pct * 100))%"
        }
        return today.output.tokenFormatted
    }

    var statusColor: Color {
        switch statusLevel {
        case .normal:   return .primary
        case .warning:  return .yellow
        case .high:     return .orange
        case .critical: return .red
        }
    }

    private var timer: Timer?

    private init() {}

    func startMonitoring() {
        refresh()
        rescheduleTimer()
    }

    func rescheduleTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: refreshIntervalSeconds, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.refresh() }
        }
    }

    func refresh() {
        guard !isLoading else { return }
        isLoading = true

        let limits = (monthly: monthlyLimit, daily: dailyLimit)
        let notifications = (
            at50: notifyAt50, at75: notifyAt75, at90: notifyAt90, at95: notifyAt95
        )

        DispatchQueue.global(qos: .userInitiated).async {
            let result = UsageDataManager.computeUsage()
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.session = result.session
                self.today = result.today
                self.month = result.month
                self.hasActiveSession = result.hasActiveSession
                self.lastUpdated = Date()
                self.isLoading = false
                NotificationManager.shared.check(
                    outputTokens: result.month.output,
                    monthlyLimit: limits.monthly,
                    enabled: [
                        50: notifications.at50,
                        75: notifications.at75,
                        90: notifications.at90,
                        95: notifications.at95,
                    ]
                )
            }
        }
    }

    // MARK: - File Parsing (runs on background queue)

    private struct ComputeResult {
        var session = TokenUsage()
        var today = TokenUsage()
        var month = TokenUsage()
        var hasActiveSession = false
    }

    nonisolated private static func computeUsage() -> ComputeResult {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        let projectsDir = home.appendingPathComponent(".claude/projects")

        guard let projectDirs = try? fm.contentsOfDirectory(
            at: projectsDir,
            includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey]
        ) else { return ComputeResult() }

        let calendar = Calendar.current
        let now = Date()
        let todayStart = calendar.startOfDay(for: now)
        let monthStart = calendar.date(
            from: calendar.dateComponents([.year, .month], from: now)
        )!
        let sessionCutoff = now.addingTimeInterval(-8 * 3600)  // 8 hours

        // Collect JSONL files
        var files: [(url: URL, modDate: Date)] = []
        for dir in projectDirs {
            guard (try? dir.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else { continue }
            guard let dirFiles = try? fm.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: [.contentModificationDateKey]
            ) else { continue }
            for file in dirFiles where file.pathExtension == "jsonl" {
                let mod = (try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                files.append((file, mod))
            }
        }

        // Current session = most recently modified file, if within 8 hours
        let currentSessionURL = files
            .filter { $0.modDate > sessionCutoff }
            .max(by: { $0.modDate < $1.modDate })?.url

        var result = ComputeResult()
        result.hasActiveSession = currentSessionURL != nil

        for (url, modDate) in files {
            guard modDate > monthStart else { continue }
            let isCurrentSession = url == currentSessionURL

            for entry in parseJSONL(at: url) {
                guard entry.timestamp > monthStart else { continue }
                result.month.merge(entry.usage)
                if entry.timestamp > todayStart {
                    result.today.merge(entry.usage)
                }
                if isCurrentSession {
                    result.session.merge(entry.usage)
                }
            }
        }

        return result
    }

    nonisolated private struct Entry {
        let timestamp: Date
        let usage: TokenUsage
    }

    nonisolated(unsafe) private static let isoFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    nonisolated(unsafe) private static let isoFormatterNoFrac: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    nonisolated private static func parseJSONL(at url: URL) -> [Entry] {
        guard let content = try? String(contentsOf: url, encoding: .utf8) else { return [] }

        var entries: [Entry] = []
        for line in content.split(separator: "\n", omittingEmptySubsequences: true) {
            guard
                let data = String(line).data(using: .utf8),
                let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                let type = json["type"] as? String, type == "assistant",
                let message = json["message"] as? [String: Any],
                let usageDict = message["usage"] as? [String: Any],
                let tsStr = json["timestamp"] as? String
            else { continue }

            let timestamp = isoFormatter.date(from: tsStr)
                ?? isoFormatterNoFrac.date(from: tsStr)
                ?? Date.distantPast

            let usage = TokenUsage(
                input:       usageDict["input_tokens"] as? Int ?? 0,
                output:      usageDict["output_tokens"] as? Int ?? 0,
                cacheRead:   usageDict["cache_read_input_tokens"] as? Int ?? 0,
                cacheCreate: usageDict["cache_creation_input_tokens"] as? Int ?? 0
            )
            entries.append(Entry(timestamp: timestamp, usage: usage))
        }
        return entries
    }
}
