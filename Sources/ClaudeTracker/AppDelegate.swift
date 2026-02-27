import AppKit
import SwiftUI
import Combine

class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var settingsWindow: NSWindow?
    private var cancellables = Set<AnyCancellable>()

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusBar()
        setupPopover()

        NotificationManager.shared.requestPermission()
        UsageDataManager.shared.startMonitoring()

        // Update status bar whenever usage data changes.
        // objectWillChange fires *before* the update, so defer to get the new values.
        UsageDataManager.shared.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] in
                DispatchQueue.main.async { self?.updateStatusButton() }
            }
            .store(in: &cancellables)
    }

    // MARK: - Status Bar

    private func setupStatusBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.action = #selector(handleStatusClick(_:))
            button.target = self
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        updateStatusButton()
    }

    @objc private func handleStatusClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else { return }
        if event.type == .rightMouseUp {
            let menu = NSMenu()
            menu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
            menu.addItem(withTitle: "Refresh Now", action: #selector(refreshNow), keyEquivalent: "r")
            menu.addItem(.separator())
            menu.addItem(withTitle: "Quit ClaudeTracker", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
            menu.items.forEach { $0.target = self }
            statusItem.menu = menu
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
        } else {
            togglePopover()
        }
    }

    private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    func updateStatusButton() {
        guard let button = statusItem.button else { return }
        let usage = UsageDataManager.shared

        let nsColor: NSColor = switch usage.statusLevel {
        case .normal:   .labelColor
        case .warning:  .systemYellow
        case .high:     .systemOrange
        case .critical: .systemRed
        }

        let symbolConfig = NSImage.SymbolConfiguration(paletteColors: [nsColor])
        if let img = NSImage(systemSymbolName: "hexagon.fill", accessibilityDescription: "Claude Code")?
            .withSymbolConfiguration(symbolConfig) {
            button.image = img
            button.imagePosition = .imageLeft
        }
        button.title = " \(usage.menuBarLabel)"
    }

    // MARK: - Popover

    private func setupPopover() {
        popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true

        let content = MenuBarContentView(onOpenSettings: { [weak self] in
            self?.popover.performClose(nil)
            self?.showSettings()
        })
        .environmentObject(UsageDataManager.shared)

        let controller = NSHostingController(rootView: content)
        controller.sizingOptions = .preferredContentSize
        popover.contentViewController = controller
    }

    // MARK: - Settings

    @objc func showSettings() {
        if let w = settingsWindow, w.isVisible {
            w.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 500),
            styleMask: [.titled, .closable, .utilityWindow],
            backing: .buffered,
            defer: false
        )
        window.title = "Tokenmeter Settings"
        window.contentViewController = NSHostingController(
            rootView: SettingsView().environmentObject(UsageDataManager.shared)
        )
        window.center()
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow = window
    }

    @objc func refreshNow() {
        UsageDataManager.shared.refresh()
    }
}
