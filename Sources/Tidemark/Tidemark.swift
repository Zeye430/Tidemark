import AppKit
import Combine
import SwiftUI

@main
struct TidemarkApp {
    @MainActor
    static func main() {
        signal(SIGPIPE, SIG_IGN)
        let arguments = Array(CommandLine.arguments.dropFirst())
        switch arguments.first {
        case "--hook", "--claude-status":
            Hook.run(arguments)
        case "--probe-codex", "--probe-claude":
            do {
                let quota = try arguments.first == "--probe-claude" ? ClaudeQuota.fetch() : CodexQuota.fetch()
                let encoder = JSONEncoder()
                encoder.dateEncodingStrategy = .iso8601
                let data = try encoder.encode(quota)
                print(String(decoding: data, as: UTF8.self))
            } catch {
                fputs(error.localizedDescription + "\n", stderr)
                exit(1)
            }
        case "--usage-report":
            // Prints a summary of local transcripts, for checking the scanner against the raw files.
            var index = UsageIndex.load()
            let started = Date.now
            UsageScanner.update(&index)
            try? index.save()
            let rows = UsageScanner.rows(from: index, pricing: .load(), workspaces: UsageScanner.antigravityWorkspaces())
            let range = UsageRange(rawValue: arguments.dropFirst().first ?? "week") ?? .week
            let summary = UsageSummary.make(rows: rows, range: range)
            func line(_ title: String, _ total: UsageTotal) -> String {
                let c = total.counts
                return "\(title)\ttotal=\(c.total) in=\(c.input) out=\(c.output) cw=\(c.cacheWrite) cr=\(c.cacheRead) req=\(c.requests) cost=\(String(format: "%.2f", total.cost)) unpriced=\(total.unpriced)"
            }
            print("scan \(String(format: "%.2f", Date.now.timeIntervalSince(started)))s files=\(index.files.count)")
            print(line("range:\(range.rawValue)", summary.total))
            for provider in Provider.allCases { print(line(provider.rawValue, summary.providers[provider] ?? UsageTotal())) }
            for day in summary.days { print("\(day.day)\tclaude=\(day[.claude]) codex=\(day[.codex]) gemini=\(day[.gemini]) cost=\(String(format: "%.2f", day.cost))") }
            for group in summary.projects.prefix(5) { print(line("project:\(group.title)", group.total)) }
            for group in summary.models { print(line("model:\(group.title)", group.total)) }
        case "--render":
            // --render <png> [light|dark] [today|week|month] [language]
            guard (2...5).contains(arguments.count) else { exit(64) }
            let language = arguments.count == 5 ? Language(rawValue: arguments[4]) ?? .system : .system
            Localization.language = language
            let dashboard = Dashboard(demo: true)
            dashboard.language = language
            if arguments.count == 4, let range = UsageRange(rawValue: arguments[3]) { dashboard.usageRange = range }
            let scheme: ColorScheme = arguments.count >= 3 && arguments[2] == "light" ? .light : .dark
            let renderer = ImageRenderer(content: Panel(dashboard: dashboard, scrolls: false).environment(\.colorScheme, scheme))
            renderer.scale = 2
            guard let cgImage = renderer.cgImage,
                  let png = NSBitmapImageRep(cgImage: cgImage).representation(using: .png, properties: [:]) else { exit(1) }
            do { try png.write(to: URL(fileURLWithPath: arguments[1])) } catch { exit(1) }
        default:
            let app = NSApplication.shared
            let demo = arguments.contains("--demo")
            let delegate = AppDelegate(demo: demo, showOnLaunch: true)
            app.delegate = delegate
            app.setActivationPolicy(.accessory)
            app.run()
        }
    }
}

@MainActor
private final class AppDelegate: NSObject, NSApplicationDelegate {
    let dashboard: Dashboard
    let showOnLaunch: Bool
    let popover = NSPopover()
    var statusItem: NSStatusItem?
    private var appearanceWatch: AnyCancellable?

    init(demo: Bool, showOnLaunch: Bool) {
        self.dashboard = Dashboard(demo: demo)
        self.showOnLaunch = showOnLaunch
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem = item
        item.button?.image = NSImage(systemSymbolName: AppInfo.symbol, accessibilityDescription: AppInfo.name)
        item.button?.target = self
        item.button?.action = #selector(togglePanel)
        item.button?.toolTip = AppInfo.name
        popover.behavior = .transient
        let host = NSHostingController(rootView: Panel(dashboard: dashboard))
        host.sizingOptions = [.preferredContentSize]
        popover.contentViewController = host
        appearanceWatch = dashboard.$appearance.sink { [weak self] appearance in
            switch appearance {
            case .system: self?.popover.appearance = nil
            case .light: self?.popover.appearance = NSAppearance(named: .aqua)
            case .dark: self?.popover.appearance = NSAppearance(named: .darkAqua)
            }
        }
        dashboard.start()
        if showOnLaunch { Task { @MainActor in togglePanel() } }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !popover.isShown { togglePanel() }
        return true
    }

    @objc private func togglePanel() {
        if popover.isShown {
            popover.performClose(nil)
        } else if let button = statusItem?.button {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }
}
