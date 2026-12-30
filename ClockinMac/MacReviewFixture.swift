#if DEBUG
import SwiftUI

/// Review fixtures for the main window. Sessions live in a throwaway store in the
/// temporary folder. `-Clockin.*` launch arguments read as preferences for that
/// process, so iCloud sync never starts on such a launch (`SyncCoordinator.isReviewLaunch`);
/// it used to store them and queue them for the development database.
///
/// `--sample-data idle|running|paused|empty` fills the screens with invented sessions.
/// `--progress-section goals|reports|badges` opens a part of Progress.
/// `--then-section today|history|progress` moves there two seconds after launch, as a click would.
/// `--panel-window` shows the menu bar panel in a plain window, on the sample data.
/// `--pinned-window` shows the pinned timer the same way; pick the layout with
/// `-Clockin.PinnedMode Money|Compact|Goal|All|Total`.
/// `--desk-window` shows desk mode in a window instead of full screen; add `--desk-summary` for its summary.
/// `--press-key return|escape` sends that key to the front sheet four seconds after launch.
/// `--expand-days` opens History's days. `--scroll-bottom` starts at the end of a page.
/// `--sample-days N` makes the sample history N days long instead of 75.
/// `--history-back N` opens History N pages back. `--expand-rates` opens its full list of month rates.
/// `--month-rates-window` shows the month-rate block's states on invented rates.
/// `--heatmap-select N` selects the day N days ago in Reports' heatmap.
@MainActor
enum MacReviewFixture {
    static func value(_ flag: String) -> String? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: flag), args.indices.contains(index + 1) else { return nil }
        return args[index + 1]
    }

    static func has(_ flag: String) -> Bool { ProcessInfo.processInfo.arguments.contains(flag) }

    static let store: ClockStore? = value("--sample-data").map { makeStore($0) }

    static let snapshot: InsightsSnapshot? = store.map {
        InsightsSnapshot(store: $0, now: .now,
                         dailyGoal: UserDefaults.standard.double(forKey: "Clockin.GoalDailyHours"),
                         monthlyGoal: UserDefaults.standard.double(forKey: "Clockin.GoalMonthlyHours"))
    }

    private static var panelWindow: NSWindow?
    private static var extraWindows: [NSWindow] = []

    /// A plain window on the sample data, sized like the real one.
    private static func present(_ view: some View, size: NSSize, titled: Bool) {
        let window = NSWindow(contentRect: NSRect(origin: NSPoint(x: 60, y: 80), size: size),
                              styleMask: titled ? [.titled, .closable, .resizable] : [.borderless],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        if !titled {
            window.isOpaque = false
            window.backgroundColor = .clear
        }
        let host = NSHostingView(rootView: view
            .environmentObject(store ?? SharedStore.clock)
            .environmentObject(SharedStore.exchangeRates)
            .environmentObject(FocusRadioController.shared))
        host.sizingOptions = []
        window.contentView = host
        window.orderFrontRegardless()
        extraWindows.append(window)
    }

    static func runAfterLaunch() {
        if let name = value("--then-section") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                switch name {
                case "history": MacNavigation.shared.section = .history
                case "progress": MacNavigation.shared.section = .progress
                default: MacNavigation.shared.section = .today
                }
            }
        }
        if let name = value("--press-key") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 4) { press(name) }
        }
        if extraWindows.isEmpty, let store {
            if has("--pinned-window") {
                let mode = UserDefaults.standard.string(forKey: "Clockin.PinnedMode") ?? "Money"
                present(PinnedTimerView(), size: PinnedWindowController.defaultSize(for: mode), titled: false)
            }
            if has("--desk-window") {
                present(MacDeskModeContent(summary: has("--desk-summary") ? store.sessions.last : nil),
                        size: NSSize(width: 1280, height: 760), titled: true)
            }
        }
        presentMonthRates()
        guard has("--panel-window"), panelWindow == nil else { return }
        let panel = MenuBarPanelView(actions: MenuBarPanelActions(openApp: {}, close: {}, checkForUpdates: {}, quit: {}),
                                     previewSolidBackground: true)
            .environmentObject(store ?? SharedStore.clock)
            .environmentObject(SharedStore.exchangeRates)
            .environmentObject(FocusRadioController.shared)
            .environmentObject(UpdateChecker.shared)
        let window = NSWindow(contentRect: NSRect(x: 40, y: 300, width: 320, height: 320),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.contentView = NSHostingView(rootView: panel)
        window.orderFrontRegardless()
        panelWindow = window
    }

    /// Prints which sheets are open before and after, so a check needs no pictures.
    private static func press(_ name: String) {
        func sheets() -> [NSWindow] {
            var chain: [NSWindow] = []
            var next = NSApp.windows.first { $0.sheetParent == nil && $0.attachedSheet != nil }?.attachedSheet
            while let sheet = next { chain.append(sheet); next = sheet.attachedSheet }
            return chain
        }
        func report(_ moment: String) {
            fputs("KEY \(name) \(moment): \(sheets().map { NSStringFromSize($0.frame.size) })\n", stderr)
        }
        report("before")
        guard let front = sheets().last else { return }
        let characters = name == "escape" ? "\u{1b}" : "\r"
        for type in [NSEvent.EventType.keyDown, .keyUp] {
            guard let event = NSEvent.keyEvent(with: type, location: .zero, modifierFlags: [],
                                               timestamp: ProcessInfo.processInfo.systemUptime,
                                               windowNumber: front.windowNumber, context: nil,
                                               characters: characters, charactersIgnoringModifiers: characters,
                                               isARepeat: false, keyCode: name == "escape" ? 53 : 36) else { return }
            front.sendEvent(event)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { report("after") }
    }

    private static func makeStore(_ state: String) -> ClockStore {
        let calendar = Calendar.current
        let now = Date.now
        let today = calendar.startOfDay(for: now)
        var data = ClockinData()
        data.hourlyRate = 25
        if state != "empty" {
            for back in 0..<(value("--sample-days").flatMap { Int($0) } ?? 75) {
                guard let day = calendar.date(byAdding: .day, value: -back, to: today) else { continue }
                let weekday = calendar.component(.weekday, from: day)
                guard weekday != 1, weekday != 7 || back % 3 == 0 else { continue }
                let first = day.addingTimeInterval(9 * 3600 + Double(back * 7 % 40) * 60)
                add(first, hours: 2.5 + Double(back * 13 % 9) / 6, imported: back % 4 == 1, to: &data, before: now)
                add(first.addingTimeInterval(5 * 3600), hours: 2 + Double(back * 5 % 11) / 5,
                    imported: false, to: &data, before: now)
            }
        }
        if state == "running" || state == "paused" {
            let start = now.addingTimeInterval(-6_137)
            data.running = RunningSession(start: start, accumulated: state == "paused" ? 5_400 : 0,
                                          resumedAt: state == "paused" ? nil : start, note: "")
        }
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "clockin-review-\(ProcessInfo.processInfo.processIdentifier)", directoryHint: .isDirectory)
        let file = folder.appending(path: "clockin.json")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? JSONEncoder().encode(data).write(to: file)
        return ClockStore(fileURL: file)
    }

    private static func add(_ start: Date, hours: Double, imported: Bool, to data: inout ClockinData, before now: Date) {
        let end = start.addingTimeInterval(hours * 3600)
        guard end < now else { return }
        data.sessions.append(WorkSession(id: UUID(), start: start, end: end, duration: hours * 3600,
                                         note: "", hourlyRate: 25, source: imported ? "Timecard" : "Clockin"))
    }
}

// MARK: Month rates

extension MacReviewFixture {
    private static var monthRatesShown = false

    /// The states History's month rates cannot reach on the sample data.
    fileprivate static func presentMonthRates() {
        guard has("--month-rates-window"), !monthRatesShown else { return }
        monthRatesShown = true
        present(MonthRatesReview(), size: NSSize(width: 1320, height: 860), titled: true)
    }
}

private struct MonthRatesReview: View {
    @AppStorage("Clockin.Theme") private var themeRaw = ClockinThemeChoice.carbon.rawValue
    @AppStorage(ClockinFontChoice.preferenceKey) private var fontRaw = ClockinFontChoice.system.rawValue

    /// The 10th: this month's 15th is still ahead.
    private static let now = Calendar.current.date(from: DateComponents(year: 2027, month: 1, day: 10, hour: 12)) ?? .now

    private static func months(_ count: Int, missing: Set<Int> = []) -> [EarningsMonthBar] {
        let first = Calendar.current.dateInterval(of: .month, for: now)?.start ?? now
        return (0..<count).reversed().compactMap { back in
            guard let day = Calendar.current.date(byAdding: .month, value: -back, to: first) else { return nil }
            let rate = missing.contains(back) ? nil : 51.5 - Double(back) * 0.6173 + (back % 3 == 0 ? 0 : 0.0002)
            return EarningsMonthBar(day: day, duration: 3600, earned: 100, converted: rate.map { $0 * 100 }, rate: rate)
        }
    }

    private var states: [(String, [EarningsMonthBar])] {
        [("One month, before its 15th", Self.months(1)),
         ("One settled month", Array(Self.months(2).prefix(1))),
         ("A week across two months", Self.months(2)),
         ("Three months", Self.months(3)),
         ("Five months, one without a rate", Self.months(5, missing: [2])),
         ("Six months", Self.months(6)),
         ("Fourteen months", Self.months(14)),
         ("No rates at all (shows nothing)", Self.months(3, missing: [0, 1, 2]))]
    }

    var body: some View {
        let palette = ClockinThemeChoice.selected(themeRaw).palette(font: .selected(fontRaw))
        ScrollView {
            // Two columns: each card is about as wide as History's at the smallest window.
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 20, alignment: .top), GridItem(.flexible(), alignment: .top)],
                      alignment: .leading, spacing: 16) {
                ForEach(states, id: \.0) { state in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(verbatim: state.0).font(.caption).foregroundStyle(.secondary)
                        MonthRatesView(months: state.1, now: Self.now)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16).card(palette)
                    }
                }
            }
            .padding(20)
        }
        .background(palette.background)
        .environment(\.palette, palette)
        .preferredColorScheme(palette.colorScheme)
        .fontDesign(palette.fontDesign)
        .tint(palette.accent)
    }
}

/// Puts the sample store under the main window's screens.
struct MacReviewData: ViewModifier {
    @EnvironmentObject private var store: ClockStore

    func body(content: Content) -> some View {
        content
            .environmentObject(MacReviewFixture.store ?? store)
            .defaultScrollAnchor(MacReviewFixture.has("--scroll-bottom") ? .bottom : nil)
    }
}
#endif
