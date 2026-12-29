import AppKit
import CloudKit
import Combine
import OSLog
import SwiftUI

@MainActor
final class ClockinMacAppDelegate: NSObject, NSApplicationDelegate {
    private var refreshSubscription: AnyCancellable?
    private var refreshTask: Task<Void, Never>?
    private var lastRateDates: [Date]?
    private var cloudAccountObserver: NSObjectProtocol?
    // Cikista sync durumunu beklemek icin `.terminateLater` kullanilmaz: cikis bir
    // ana kuyruk isinden gelirse yanit gorevi hic baslamaz ve uygulama kapanmaz (25).
    // Yazilmamis son durum zararsiz: acilista arsiv uzlastirilir, jeton yeniden cekilir.

    func applicationWillFinishLaunching(_ notification: Notification) {
        // Before launch finishes, so a clockin:// link that launched the app
        // is handled here too.
        ExternalClockCommandReceiver.shared.install()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        if MoveToApplications.offerIfNeeded() {
            NSApp.terminate(nil)
            return
        }
        let store = SharedStore.clock
        let minimal = UserDefaults.standard.bool(forKey: "Clockin.MinimalMode")
        UpdateChecker.shared.start()
        ChromeExtensionInstaller.refreshIfInstalled()
        MenuBarController.shared.start(.clockin())
        #if DEBUG
        MenuBarProbe.runFixtureIfRequested()
        LevelShareRenderFixture.runIfRequested()
        StatsShareRenderFixture.runIfRequested()
        #endif
        PinnedWindowController.shared.start(store: store)
        KeyboardShortcutController.shared.start(store: store)
        MacAppServices.shared.start(store: store)
        // iCloud yetkisi olmayan derlemede hicbir sey yapmaz.
        let sync = SyncCoordinator.shared
        sync.start()
        if sync.isEnabled { NSApplication.shared.registerForRemoteNotifications() }
        // A menu bar app runs all day; it must not depend on push alone.
        sync.setPolling(true)
        cloudAccountObserver = NotificationCenter.default.addObserver(
            forName: .CKAccountChanged, object: nil, queue: nil
        ) { @Sendable _ in
            Task { @MainActor in SyncCoordinator.shared.accountMayHaveChanged() }
        }
        #if DEBUG
        // Review fixture: `--clock-in` starts the timer on the debug data copy.
        if ProcessInfo.processInfo.arguments.contains("--clock-in"), store.running == nil { store.clockIn() }
        // Review fixtures: `--pin` shows the pinned timer, `--menu-panel` opens the menu bar panel.
        if ProcessInfo.processInfo.arguments.contains("--pin") { store.setPinned(true) }
        if ProcessInfo.processInfo.arguments.contains("--menu-panel") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { MenuBarController.shared.open() }
        }
        // Review fixture: `--desk-mode` opens the full-screen desk window.
        if ProcessInfo.processInfo.arguments.contains("--desk-mode") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { DeskModeWindowController.shared.show() }
        }
        #endif
        refreshSubscription = store.objectWillChange.sink { [weak self] _ in
            Task { @MainActor in self?.refreshRates() }
        }
        refreshRates()
        if !minimal {
            MacNavigation.shared.open(Self.launchSection)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                if !UserDefaults.standard.bool(forKey: "Clockin.MinimalMode") {
                    MacNavigation.shared.open()
                }
            }
        }
    }

    /// Review fixture: `--open-section history|progress|settings` opens a
    /// section without clicks. Release builds always open where they left off.
    private static var launchSection: MacSection? {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "--open-section"), args.indices.contains(index + 1) else { return nil }
        switch args[index + 1] {
        case "today": return .today
        case "history": return .history
        case "progress": return .progress
        case "settings": return .settings
        default: return nil
        }
        #else
        nil
        #endif
    }

    // Refresh even on a minimal launch, before any main-window view exists.
    private func refreshRates() {
        #if DEBUG
        // Sample data asks for its own months' rates, so its lira figures are real.
        let store = MacReviewFixture.store ?? SharedStore.clock
        #else
        let store = SharedStore.clock
        #endif
        let dates = store.sessions.map(\.start) + (store.running.map { [$0.start] } ?? [])
        let rateDates = Array(Set(dates.map { ExchangeRateStore.calendarRateDate($0) })).sorted()
        guard rateDates != lastRateDates else { return }
        lastRateDates = rateDates
        refreshTask?.cancel()
        refreshTask = Task {
            let rates = SharedStore.exchangeRates
            await rates.refresh(sessionDates: rateDates)
            guard !Task.isCancelled, !rates.liveCheckFailed, rates.latestRate != nil else { return }
            SessionMirror.shared.refresh()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        MacNavigation.shared.open()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        KeyboardShortcutController.shared.stop()
        MacAppServices.shared.stop()
        refreshTask?.cancel()
        refreshSubscription = nil
        if let cloudAccountObserver { NotificationCenter.default.removeObserver(cloudAccountObserver) }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        SyncCoordinator.shared.sceneDidBecomeActive()
    }

    func application(_ application: NSApplication, didReceiveRemoteNotification userInfo: [String: Any]) {
        Logger(subsystem: "com.erdmncdr.clockin", category: "sync").notice("push delivered to the app")
        guard SyncCoordinator.shared.isEnabled,
              let notice = CKNotification(fromRemoteNotificationDictionary: userInfo) as? CKDatabaseNotification,
              notice.containerIdentifier == ClockinCloudRecord.containerID,
              notice.databaseScope == .private else { return }
        Task { @MainActor in
            await SyncCoordinator.shared.handleRemoteNotification()
            await SessionMirror.shared.finishPendingUpdates()
        }
    }
}

@main
@MainActor
struct ClockinMacApp: App {
    @NSApplicationDelegateAdaptor(ClockinMacAppDelegate.self) private var appDelegate

    init() {
        // Started by Chrome for the extension: answer it and exit, no app UI.
        if ChromeNativeHost.isHostLaunch() { ChromeNativeHost.run() }
        // 1.1.6'dan gelen tercihler, onlari okuyan her seyden once cevrilir.
        MacLegacyMigration.migrate(in: .standard)
        #if DEBUG
        // Review fixture: `--reset-language` returns this Mac to the system language.
        if ProcessInfo.processInfo.arguments.contains("--reset-language") {
            AppLanguage.shared?.removeObject(forKey: AppLanguage.key)
        }
        #endif
        AppLanguage.applyToSystem()
    }

    var body: some Scene {
        Settings { SettingsSceneRedirect() }
            .commands { MacCommands() }
    }
}

/// macOS may open this scene itself; redirect every presentation to the sidebar.
private struct SettingsSceneRedirect: NSViewRepresentable {
    final class RedirectView: NSView {
        private var visibility: NSKeyValueObservation?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            visibility = nil
            guard let window else { return }
            window.alphaValue = 0
            visibility = window.observe(\.isVisible, options: [.initial, .new]) { @Sendable window, _ in
                DispatchQueue.main.async {
                    guard window.isVisible else { return }
                    window.orderOut(nil)
                    MacNavigation.shared.open(.settings)
                }
            }
        }
    }

    func makeNSView(context: Context) -> RedirectView { RedirectView(frame: .zero) }
    func updateNSView(_ nsView: RedirectView, context: Context) {}
}
