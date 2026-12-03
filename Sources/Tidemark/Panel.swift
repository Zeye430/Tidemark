import AppKit
import SwiftUI

/// Colors for the grouped layout in both appearances.
struct Palette {
    let ground: Color
    let card: Color
    let text: Color
    let secondary: Color
    let separator: Color
    let track: Color
    let segment: Color
    let segmentSelected: Color
    let accent: Color
    let good: Color
    let warningFill: Color
    let warningText: Color
    let cacheRead: Color
    let claude: Color
    let codex: Color
    let gemini: Color

    static func make(_ scheme: ColorScheme) -> Palette {
        scheme == .dark ? dark : light
    }

    static let light = Palette(
        ground: Color(hex: 0xF2F2F7), card: .white, text: Color(hex: 0x1C1C1E), secondary: Color(hex: 0x6E6E73),
        separator: Color(hex: 0xE5E5EA), track: Color(hex: 0xE5E5EA), segment: Color(hex: 0xE3E3E8),
        segmentSelected: .white, accent: Color(hex: 0x0A64D6), good: Color(hex: 0x28A745),
        warningFill: Color(hex: 0xFF9500), warningText: Color(hex: 0xB25000), cacheRead: Color(hex: 0xAEAEB2),
        claude: Color(hex: 0xC15F2C), codex: Color(hex: 0x1F8A7A), gemini: Color(hex: 0x6E56CF))

    static let dark = Palette(
        ground: Color(hex: 0x1C1C1E), card: Color(hex: 0x2C2C2E), text: Color(hex: 0xF5F5F7), secondary: Color(hex: 0xA1A1A6),
        separator: Color(hex: 0x3A3A3C), track: Color(hex: 0x3A3A3C), segment: Color(hex: 0x2C2C2E),
        segmentSelected: Color(hex: 0x5A5A5E), accent: Color(hex: 0x3B9BFF), good: Color(hex: 0x30D158),
        warningFill: Color(hex: 0xFF9F0A), warningText: Color(hex: 0xFFB340), cacheRead: Color(hex: 0x636366),
        claude: Color(hex: 0xE07A3F), codex: Color(hex: 0x3CC2AC), gemini: Color(hex: 0x9F86F0))

    func color(_ provider: Provider) -> Color {
        switch provider {
        case .claude: claude
        case .codex: codex
        case .gemini: gemini
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

enum Format {
    static func tokens(_ value: Int) -> String {
        let number = Double(value)
        func trimmed(_ text: String) -> String {
            text.contains(".") ? text.replacingOccurrences(of: #"\.?0+$"#, with: "", options: .regularExpression) : text
        }
        switch value {
        case ..<1_000: return "\(value)"
        case ..<100_000: return trimmed(String(format: "%.1f", number / 1_000)) + "K"
        case ..<1_000_000: return String(format: "%.0fK", number / 1_000)
        case ..<10_000_000: return String(format: "%.2fM", number / 1_000_000)
        case ..<100_000_000: return String(format: "%.1fM", number / 1_000_000)
        case ..<1_000_000_000: return String(format: "%.0fM", number / 1_000_000)
        default: return String(format: "%.2fB", number / 1_000_000_000)
        }
    }

    static func cost(_ value: Double) -> String {
        value >= 100 ? String(format: "$%.0f", value) : String(format: "$%.2f", value)
    }

    static func ago(_ date: Date, now: Date) -> String {
        let seconds = max(0, Int(now.timeIntervalSince(date)))
        if seconds < 10 { return L("just now") }
        if seconds < 60 { return L("%ds", seconds) }
        if seconds < 3600 { return L("%dm", seconds / 60) }
        if seconds < 86_400 { return L("%dh", seconds / 3600) }
        return L("%dd", seconds / 86_400)
    }

    static func countdown(to date: Date, now: Date) -> String {
        let minutes = max(1, Int(ceil(date.timeIntervalSince(now) / 60)))
        if minutes >= 1440 {
            let hours = minutes % 1440 / 60
            return hours == 0 ? L("%dd", minutes / 1440) : L("%dd %dh", minutes / 1440, hours)
        }
        if minutes >= 60 { return L("%dh %dm", minutes / 60, minutes % 60) }
        return L("%d min", minutes)
    }
}

struct Panel: View {
    @ObservedObject var dashboard: Dashboard
    var scrolls = true

    @Environment(\.colorScheme) private var scheme

    private var palette: Palette { Palette.make(scheme) }

    private var maxHeight: CGFloat {
        ((NSScreen.main?.visibleFrame.height ?? 900) - 40).clamped(to: 420...980)
    }

    var body: some View {
        Group {
            if scrolls {
                ScrollView(.vertical) {
                    content.background(GeometryReader { proxy in
                        Color.clear.preference(key: HeightKey.self, value: proxy.size.height)
                    })
                }
                .scrollIndicators(.never)
                .frame(height: min(dashboard.panelHeight, maxHeight))
                .onPreferenceChange(HeightKey.self) { height in
                    if abs(dashboard.panelHeight - height) > 0.5 { dashboard.panelHeight = height }
                }
            } else {
                content
            }
        }
        .frame(width: 400)
        .background(palette.ground)
        .foregroundStyle(palette.text)
    }

    private var content: some View {
        VStack(spacing: 12) {
            header
            heroCard
            if dashboard.usageRange == .today { shareCard } else { trendCard }
            quotaCard
            sessionsCard
            footer
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: AppInfo.symbol)
                .font(.system(size: 16, weight: .medium))
                .accessibilityHidden(true)
            Text(AppInfo.name).font(.system(size: 16, weight: .semibold)).lineLimit(1).fixedSize()
            Spacer(minLength: 4)
            rangePicker
            Button { dashboard.toggleNotifications() } label: {
                Image(systemName: dashboard.notifications ? "bell.fill" : "bell")
                    .font(.system(size: 13))
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(dashboard.notifications ? palette.accent : palette.secondary)
            .help(dashboard.notifications ? L("Stop reply notifications") : L("Notify when a reply finishes"))
            .accessibilityLabel(dashboard.notifications ? L("Turn off notifications") : L("Turn on notifications"))
            settingsMenu
        }
    }

    private var rangePicker: some View {
        HStack(spacing: 0) {
            ForEach(UsageRange.allCases, id: \.self) { range in
                let selected = dashboard.usageRange == range
                Button { dashboard.usageRange = range } label: {
                    Text(range.title)
                        .font(.system(size: 12, weight: selected ? .semibold : .regular))
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(selected ? palette.segmentSelected : .clear, in: RoundedRectangle(cornerRadius: 6))
                        .shadow(color: .black.opacity(selected && scheme == .light ? 0.12 : 0), radius: 1, y: 1)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(selected ? palette.text : palette.secondary)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(2)
        .background(palette.segment, in: RoundedRectangle(cornerRadius: 8))
    }

    @ViewBuilder
    private var settingsMenu: some View {
        if scrolls {
            settingsMenuButton
        } else {
            // ImageRenderer cannot draw menus; snapshots show the icon alone.
            Image(systemName: "gearshape").font(.system(size: 13)).foregroundStyle(palette.secondary)
        }
    }

    private var settingsMenuButton: some View {
        Menu {
            Picker(L("Appearance"), selection: $dashboard.appearance) {
                ForEach(Appearance.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            Picker(L("Language"), selection: $dashboard.language) {
                ForEach(Language.allCases, id: \.self) { Text($0.nativeName).tag($0) }
            }
            Picker(L("Reply sound"), selection: Binding(get: { dashboard.sound }, set: { dashboard.choose($0) })) {
                ForEach(CompletionSound.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            Divider()
            Toggle(L("Open at login"), isOn: Binding(get: { dashboard.launchAtLogin },
                                               set: { _ in dashboard.toggleLaunchAtLogin() }))
            Divider()
            Button(L("Refresh now")) {
                dashboard.refresh(manual: true)
                dashboard.scanUsage()
            }
            Button(L("Open data folder")) { dashboard.openDataFolder() }
            Divider()
            Button(L("Quit %@", AppInfo.name)) { NSApplication.shared.terminate(nil) }
        } label: {
            Image(systemName: "gearshape")
                .font(.system(size: 13))
                .foregroundStyle(palette.secondary)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(L("Settings"))
        .accessibilityLabel(L("Settings"))
    }

    // MARK: Token totals

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) { content() }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.card, in: RoundedRectangle(cornerRadius: 12))
    }

    private var heroCard: some View {
        let usage = dashboard.usage
        let counts = usage.total.counts
        return card {
            VStack(alignment: .leading, spacing: 11) {
                HStack(alignment: .firstTextBaseline) {
                    Text(dashboard.usageRange.heroTitle)
                        .font(.system(size: 13)).foregroundStyle(palette.secondary)
                    Spacer()
                    if counts.requests > 0 {
                        Text(L("%d requests", counts.requests)).font(.system(size: 12)).foregroundStyle(palette.secondary)
                    }
                }
                if !dashboard.usageReady {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(L("Reading local session logs…")).font(.system(size: 13)).foregroundStyle(palette.secondary)
                    }
                    .frame(height: 46)
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 9) {
                        Text(Format.tokens(counts.total))
                            .font(.system(size: 36, weight: .semibold))
                            .monospacedDigit()
                            .tracking(-0.6)
                        if usage.total.cost > 0 {
                            Text("≈ " + Format.cost(usage.total.cost)).font(.system(size: 15))
                        }
                        Spacer(minLength: 0)
                        if let change = change(usage) {
                            Text(change).font(.system(size: 11)).foregroundStyle(palette.secondary)
                        }
                    }
                    Text(costNote(usage.total)).font(.system(size: 11)).foregroundStyle(palette.secondary)
                    breakdownBar(counts)
                    breakdownLegend(counts)
                }
            }
            .padding(16)
        }
    }

    private func change(_ usage: UsageSummary) -> String? {
        let previous = usage.previous.counts.total
        guard previous > 0 else { return nil }
        let ratio = Double(usage.total.counts.total) / Double(previous) - 1
        let label = dashboard.usageRange == .today ? L("vs. yesterday") : L("vs. previous")
        let arrow = ratio >= 0 ? "▲" : "▼"
        return "\(label) \(arrow)\(Int((abs(ratio) * 100).rounded()))%"
    }

    private func costNote(_ total: UsageTotal) -> String {
        guard total.unpriced > 0 else { return L("Cost at API list prices; subscriptions aren’t billed this way") }
        return L("At API list prices") + " · " + L("%@ unpriced", Format.tokens(total.unpriced))
    }

    private func breakdownBar(_ counts: TokenCounts) -> some View {
        let parts: [(Int, Color)] = [(counts.cacheRead, palette.cacheRead), (counts.cacheWrite, palette.accent),
                                     (counts.output, palette.text), (counts.input, palette.secondary)]
        let total = max(1, counts.total)
        return GeometryReader { proxy in
            HStack(spacing: 1.5) {
                ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                    if part.0 > 0 {
                        part.1.frame(width: max(2, proxy.size.width * CGFloat(part.0) / CGFloat(total)))
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .frame(height: 8)
        .background(palette.track)
        .clipShape(Capsule())
        .accessibilityHidden(true)
    }

    private func breakdownLegend(_ counts: TokenCounts) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 7) {
            GridRow {
                legendItem(L("Cache read"), counts.cacheRead, swatch: palette.cacheRead)
                legendItem(L("Cache write"), counts.cacheWrite, swatch: palette.accent)
            }
            GridRow {
                legendItem(L("Output"), counts.output, swatch: palette.text)
                legendItem(L("Input"), counts.input, swatch: palette.secondary)
            }
        }
    }

    private func legendItem(_ title: String, _ value: Int, swatch: Color) -> some View {
        HStack(spacing: 7) {
            RoundedRectangle(cornerRadius: 2).fill(swatch).frame(width: 8, height: 8)
            Text(title).foregroundStyle(palette.secondary)
            Spacer(minLength: 6)
            Text(Format.tokens(value)).monospacedDigit()
        }
        .font(.system(size: 12))
        .frame(maxWidth: .infinity)
    }

    // MARK: Today's share

    private var shareCard: some View {
        let providers = Provider.allCases.sorted { $0.order < $1.order }
        let totals = dashboard.usage.providers
        let sum = max(1, providers.reduce(0) { $0 + (totals[$1]?.counts.total ?? 0) })
        return card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text(L("Today’s share")).font(.system(size: 13)).foregroundStyle(palette.secondary)
                    Spacer()
                    Text(L("by tokens")).font(.system(size: 11)).foregroundStyle(palette.secondary)
                }
                GeometryReader { proxy in
                    HStack(spacing: 1.5) {
                        ForEach(providers, id: \.self) { provider in
                            let value = totals[provider]?.counts.total ?? 0
                            if value > 0 {
                                palette.color(provider)
                                    .frame(width: max(3, proxy.size.width * CGFloat(value) / CGFloat(sum)))
                            }
                        }
                        Spacer(minLength: 0)
                    }
                }
                .frame(height: 10)
                .background(palette.track)
                .clipShape(Capsule())
                .accessibilityHidden(true)
                Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 9) {
                    ForEach(providers, id: \.self) { provider in
                        shareRow(provider, total: totals[provider] ?? UsageTotal(), sum: sum)
                    }
                }
            }
            .padding(16)
        }
    }

    private func shareRow(_ provider: Provider, total: UsageTotal, sum: Int) -> some View {
        let value = total.counts.total
        let share = Double(value) / Double(sum) * 100
        let percent = value == 0 ? "—" : share < 1 ? "<1%" : "\(Int(share.rounded()))%"
        return GridRow {
            HStack(spacing: 7) {
                Circle().fill(palette.color(provider)).frame(width: 8, height: 8)
                Text(provider.title).foregroundStyle(palette.text)
            }
            .gridColumnAlignment(.leading)
            Text(value > 0 ? Format.tokens(value) : L("No activity"))
                .foregroundStyle(value > 0 ? palette.text : palette.secondary)
                .frame(maxWidth: .infinity, alignment: .trailing)
            Text(percent).fontWeight(.semibold).frame(width: 40, alignment: .trailing)
            Text(costLabel(total)).foregroundStyle(palette.secondary).frame(width: 62, alignment: .trailing)
        }
        .font(.system(size: 12))
        .monospacedDigit()
        .accessibilityElement(children: .combine)
    }

    private func costLabel(_ total: UsageTotal) -> String {
        if total.cost > 0 { return "≈ " + Format.cost(total.cost) }
        return total.unpriced > 0 ? L("Unpriced") : ""
    }

    // MARK: Trend

    private var trendCard: some View {
        let days = dashboard.usage.days
        let peak = max(1, days.map(\.total).max() ?? 1)
        let total = days.reduce(0) { $0 + $1.total }
        let cost = days.reduce(0) { $0 + $1.cost }
        return card {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text(L("Last %d days", days.count)).font(.system(size: 13)).foregroundStyle(palette.secondary)
                    Spacer()
                    Text(Format.tokens(total) + (cost > 0 ? " · ≈ " + Format.cost(cost) : ""))
                        .font(.system(size: 12)).monospacedDigit()
                }
                HStack(alignment: .bottom, spacing: days.count > 10 ? 3 : 9) {
                    ForEach(Array(days.enumerated()), id: \.element.day) { index, day in
                        dayBar(day, peak: peak, isToday: index == days.count - 1)
                    }
                }
                .frame(height: 84, alignment: .bottom)
                .overlay(alignment: .bottom) { palette.separator.frame(height: 1) }
                dayLabels(days)
                providerLegend(days)
            }
            .padding(16)
        }
    }

    private func dayBar(_ day: UsageSummary.Day, peak: Int, isToday: Bool) -> some View {
        let height = CGFloat(day.total) / CGFloat(peak) * 82
        return VStack(spacing: 0) {
            Spacer(minLength: 0)
            if day.total == 0 {
                palette.track.frame(height: 2)
            } else {
                VStack(spacing: 0) {
                    ForEach([Provider.gemini, .codex, .claude], id: \.self) { provider in
                        if day[provider] > 0 {
                            palette.color(provider)
                                .frame(height: max(1, height * CGFloat(day[provider]) / CGFloat(day.total)))
                        }
                    }
                }
                .frame(height: max(2, height))
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3))
                .opacity(isToday ? 1 : 0.6)
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .help(dayHelp(day))
    }

    private func dayHelp(_ day: UsageSummary.Day) -> String {
        var parts = [day.day, Format.tokens(day.total)]
        if day.cost > 0 { parts.append("≈ " + Format.cost(day.cost)) }
        return parts.joined(separator: " · ")
    }

    private func dayLabels(_ days: [UsageSummary.Day]) -> some View {
        HStack(spacing: days.count > 10 ? 3 : 9) {
            ForEach(Array(days.enumerated()), id: \.element.day) { index, day in
                Text(dayLabel(day.day, index: index, count: days.count))
                    .font(.system(size: 10, weight: index == days.count - 1 ? .semibold : .regular))
                    .foregroundStyle(index == days.count - 1 ? palette.text : palette.secondary)
                    .lineLimit(1)
                    .fixedSize()
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private func dayLabel(_ key: String, index: Int, count: Int) -> String {
        if index == count - 1 { return L("Today") }
        guard let date = Self.dayParser.date(from: key) else { return "" }
        if count <= 10 {
            return Localization.weekday(date)
        }
        // Thirty bars: label one day a week, counted back from today.
        guard (count - 1 - index) % 7 == 0 else { return "" }
        let parts = Calendar.current.dateComponents([.month, .day], from: date)
        return "\(parts.month ?? 0)/\(parts.day ?? 0)"
    }

    private static let dayParser: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private func providerLegend(_ days: [UsageSummary.Day]) -> some View {
        HStack(spacing: 14) {
            ForEach(Provider.allCases.sorted { $0.order < $1.order }, id: \.self) { provider in
                let total = days.reduce(0) { $0 + $1[provider] }
                HStack(spacing: 5) {
                    Circle().fill(palette.color(provider)).frame(width: 7, height: 7)
                    Text(provider.shortTitle).foregroundStyle(palette.text)
                    Text(total > 0 ? Format.tokens(total) : L("No activity")).foregroundStyle(palette.secondary).monospacedDigit()
                }
            }
        }
        .font(.system(size: 11))
    }

    // MARK: Quota

    private var quotaCard: some View {
        card {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(L("Plan limits · remaining")).font(.system(size: 13)).foregroundStyle(palette.secondary)
                    Spacer()
                    if !dashboard.demo {
                        Button { dashboard.refresh(manual: true) } label: {
                            Image(systemName: "arrow.clockwise").font(.system(size: 11, weight: .medium))
                                .frame(width: 22, height: 22).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(palette.secondary)
                        .disabled(dashboard.refreshingAnyQuota)
                        .help(L("Refresh plan limits"))
                        .accessibilityLabel(L("Refresh limits"))
                    }
                }
                .padding(.top, 12)
                .padding(.bottom, 4)
                let providers = dashboard.quotaProviders
                ForEach(Array(providers.enumerated()), id: \.element) { index, provider in
                    quotaRow(provider)
                    if index < providers.count - 1 { palette.separator.frame(height: 1) }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 6)
        }
    }

    private func quotaRow(_ provider: Provider) -> some View {
        let quota = dashboard.quotas[provider]
        let error = switch provider {
        case .codex: dashboard.codexError
        case .claude: dashboard.claudeError
        case .gemini: dashboard.antigravityError
        }
        // Antigravity meters Gemini models and Claude/GPT models separately; the second group shows once used.
        let other = provider == .gemini ? dashboard.antigravityThirdParty : nil
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(provider.title).font(.system(size: 14, weight: .semibold))
                Spacer()
                Text(quotaStatus(provider, quota: quota ?? other)).font(.system(size: 11)).foregroundStyle(palette.secondary)
            }
            if other != nil { groupCaption(L("Gemini models")) }
            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 7) {
                meter(L("5 hours"), quota?.fiveHour)
                meter(L("Weekly"), quota?.week)
            }
            if let other {
                groupCaption(L("Claude and GPT models")).padding(.top, 2)
                Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 7) {
                    meter(L("5 hours"), other.fiveHour)
                    meter(L("Weekly"), other.week)
                }
            }
            if let error {
                Text(error).font(.system(size: 11)).foregroundStyle(palette.warningText).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 10)
    }

    private func groupCaption(_ text: String) -> some View {
        Text(text).font(.system(size: 11, weight: .medium)).foregroundStyle(palette.secondary)
    }

    private func quotaStatus(_ provider: Provider, quota: Quota?) -> String {
        if let quota {
            return dashboard.now.timeIntervalSince(quota.observedAt) < 10
                ? L("updated just now") : L("updated %@ ago", Format.ago(quota.observedAt, now: dashboard.now))
        }
        if provider == .claude, dashboard.refreshingClaude { return L("Loading…") }
        if provider == .codex, dashboard.refreshing { return L("Loading…") }
        if provider == .gemini, dashboard.refreshingAntigravity { return L("Loading…") }
        if provider == .claude, dashboard.claudeEventsReceived { return L("Session connected") }
        return L("Waiting for data")
    }

    private func meter(_ title: String, _ window: QuotaWindow?) -> some View {
        let remaining = window.flatMap { $0.isCurrent(at: dashboard.now) ? 100 - $0.used : nil }
        let low = (remaining ?? 100) <= 20
        return GridRow {
            Text(title).font(.system(size: 12)).foregroundStyle(palette.secondary)
                .lineLimit(1).minimumScaleFactor(0.85).frame(width: 54, alignment: .leading)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(palette.track)
                    if let remaining {
                        Capsule().fill(low ? palette.warningFill : palette.good)
                            .frame(width: max(3, proxy.size.width * remaining / 100))
                    }
                }
            }
            .frame(height: 6)
            .accessibilityHidden(true)
            Text(remaining.map { $0.formatted(.number.precision(.fractionLength(0...1))) + "%" } ?? "—")
                .font(.system(size: 12, weight: low ? .semibold : .regular))
                .foregroundStyle(low ? palette.warningText : palette.text)
                .monospacedDigit()
                .frame(width: 40, alignment: .trailing)
            Text(resetText(window))
                .font(.system(size: 11)).foregroundStyle(palette.secondary).monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(width: 88, alignment: .trailing)
                .help(window?.resetsAt.map {
                    L("Resets %@", $0.formatted(.dateTime.month().day().hour().minute().locale(Localization.language.locale)))
                } ?? "")
        }
        .accessibilityElement(children: .combine)
    }

    private func resetText(_ window: QuotaWindow?) -> String {
        guard let window else { return "" }
        if window.used == 0 { return L("Unused") }
        guard let reset = window.resetsAt else { return "" }
        return reset > dashboard.now ? Format.countdown(to: reset, now: dashboard.now) : L("Awaiting refresh")
    }

    // MARK: Sessions

    private var sessionsCard: some View {
        card {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text(L("Sessions")).font(.system(size: 13)).foregroundStyle(palette.secondary)
                    Spacer()
                    if dashboard.attentionCount > 0 {
                        Text(L("Needs attention: %d", dashboard.attentionCount))
                            .font(.system(size: 12, weight: .semibold)).foregroundStyle(palette.warningText)
                    } else if !dashboard.sessions.isEmpty {
                        Text(L("Last 24 hours")).font(.system(size: 11)).foregroundStyle(palette.secondary)
                    }
                }
                .padding(.top, 12)
                .padding(.bottom, 4)
                if dashboard.sessions.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L("No sessions yet")).font(.system(size: 13, weight: .medium))
                        Text(L("After connecting hooks, send a message in Claude Code or Codex."))
                            .font(.system(size: 12)).foregroundStyle(palette.secondary)
                    }
                    .padding(.vertical, 12)
                } else if scrolls && dashboard.sessions.count > 4 {
                    ScrollView { sessionRows }.frame(height: 4 * 50)
                } else {
                    sessionRows
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 4)
        }
    }

    private var sessionRows: some View {
        VStack(spacing: 0) {
            ForEach(dashboard.sessions) { session in
                sessionRow(session)
                if session.id != dashboard.sessions.last?.id { palette.separator.frame(height: 1) }
            }
        }
    }

    private func sessionRow(_ session: Session) -> some View {
        let phase = session.event.phase
        let attention = phase == .approval || phase == .failed
        var detail = [session.event.provider.title, session.event.title]
        if let tokens = dashboard.tokens(for: session), tokens > 0 { detail.append(Format.tokens(tokens) + " token") }
        let codex = session.event.provider == .codex
        return Button { dashboard.open(session) } label: {
            HStack(spacing: 10) {
                phaseDot(phase)
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.project).font(.system(size: 13)).lineLimit(1)
                    Text(detail.joined(separator: " · "))
                        .font(.system(size: 11))
                        .foregroundStyle(attention ? palette.warningText : palette.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 6)
                Text(Format.ago(session.event.at, now: dashboard.now))
                    .font(.system(size: 11)).foregroundStyle(palette.secondary).monospacedDigit()
                Image(systemName: codex ? "arrow.up.right" : "doc.on.doc")
                    .font(.system(size: 11)).foregroundStyle(palette.secondary)
                    .accessibilityHidden(true)
            }
            .frame(height: 49)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(codex ? L("Open Codex session") : L("Copy claude --resume command"))
        .accessibilityLabel(([session.project] + detail).joined(separator: ", "))
        .contextMenu {
            Button(L("Copy resume command")) { dashboard.copyResume(session) }
        }
    }

    @ViewBuilder
    private func phaseDot(_ phase: Phase) -> some View {
        switch phase {
        case .approval, .failed:
            Circle().fill(palette.warningFill).frame(width: 8, height: 8)
        case .ready:
            Circle().fill(palette.good).frame(width: 8, height: 8)
        case .working, .background:
            Circle().strokeBorder(palette.accent, lineWidth: 1.5).frame(width: 8, height: 8)
        case .idle, .interrupted, .closed:
            Circle().strokeBorder(palette.secondary, lineWidth: 1).frame(width: 8, height: 8)
        }
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 8) {
            if dashboard.scanningUsage && !dashboard.usageReady {
                ProgressView().controlSize(.mini)
            }
            Text(dashboard.feedback ?? (dashboard.demo ? L("Demo data") : L("Data is read on this Mac only, never uploaded")))
                .lineLimit(1)
            Spacer()
        }
        .font(.system(size: 11))
        .foregroundStyle(palette.secondary)
        .padding(.horizontal, 4)
    }
}

private struct HeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

private extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self { min(max(self, range.lowerBound), range.upperBound) }
}

extension Provider {
    var shortTitle: String {
        switch self {
        case .claude: "Claude"
        case .codex: "Codex"
        case .gemini: "Antigravity"
        }
    }

    var order: Int {
        switch self {
        case .claude: 0
        case .codex: 1
        case .gemini: 2
        }
    }
}

/// The product name in one place.
enum AppInfo {
    static let name = "Tidemark"
    static let symbol = "water.waves"
}
