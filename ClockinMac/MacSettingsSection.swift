import AppKit
import SwiftUI

struct MacSettingsSection: View {
    let category: MacSettingsCategory
    @EnvironmentObject private var store: ClockStore
    @ObservedObject private var updates = UpdateChecker.shared
    @ObservedObject private var shortcuts = KeyboardShortcutController.shared
    @AppStorage("Clockin.MacShowMenuBarDetails", store: .standard) private var showMenuBarDetails = true
    @AppStorage("Clockin.MinimalMode") private var minimalMode = false
    @AppStorage("Clockin.MinimalShowHours") private var showHours = true
    @AppStorage("Clockin.MinimalShowSeconds") private var showSeconds = false
    @AppStorage("Clockin.MinimalShowEarnings") private var showEarnings = true
    @AppStorage("Clockin.MinimalShowTRY") private var showTRY = false
    @AppStorage("Clockin.MinimalShowGoal") private var showGoal = false
    @AppStorage(WardrobeState.deskKey) private var showHome = true
    @AppStorage("Clockin.PinnedMode") private var pinnedMode = "Money"
    @AppStorage(PinnedTimerVisibility.whileClockedInKey) private var pinWhileClockedIn = false
    @State private var chromePrepared = false
    @State private var chromeError: String?
    @State private var testingMenuBar = false
    @State private var menuBarTest: MenuBarProbe.TestResult? = MenuBarProbe.lastTest

    var body: some View {
        switch category {
        case .menuBar:
            // Sayfa basligi zaten "Menu bar"; ayrinti alanlari kendi anahtarinin
            // hemen altinda, tani dugmeleri ve aciklamasi sonda ayri bir grupta.
            Section {
                Toggle("Show details in the menu bar", isOn: $showMenuBarDetails)
                Group {
                    Toggle("Show hours", isOn: $showHours)
                    Toggle("Show seconds", isOn: $showSeconds).disabled(!showHours)
                    Toggle("Show earnings", isOn: $showEarnings)
                    Toggle("Show TRY equivalent", isOn: $showTRY)
                    Toggle("Show goal progress", isOn: $showGoal)
                }
                .disabled(!showMenuBarDetails)
                Toggle("Minimal menu bar mode", isOn: Binding(
                    get: { minimalMode },
                    set: { MenuBarPanelView.setMinimalMode($0, store: store) }
                ))
            }
            Section("Pinned timer") {
                Toggle("Pin timer", isOn: Binding(get: { store.pinVisible }, set: { store.setPinned($0) }))
                Toggle("Show while clocked in", isOn: $pinWhileClockedIn)
                Picker("Layout", selection: $pinnedMode) {
                    Text("Money").tag("Money")
                    Text("Compact").tag("Compact")
                    Text("Goal").tag("Goal")
                    Text("All").tag("All")
                    Text("Total").tag("Total")
                }
            }
            Section {
                if let menuBarTest { MenuBarTestResultText(result: menuBarTest) }
                // Dar pencerede uc dugme yan yana sigmaz.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { menuBarDiagnostics }
                    VStack(alignment: .leading, spacing: 8) { menuBarDiagnostics }
                }
            } header: {
                Text("Troubleshooting")
            } footer: {
                Text("If the Clockin icon or timer doesn’t show up, macOS isn’t placing it in the menu bar. That happens when the bar has no room left beside the camera notch or the open app’s menus, or when macOS doesn’t allow Clockin there. Test menu bar tells the two apart.")
            }
        case .general:
            Section("Desk Mode") {
                Button("Open Desk Mode") { DeskModeWindowController.shared.show() }
                Toggle("Show home in desk mode", isOn: $showHome)
            }
            Section {
                Toggle("Global shortcuts", isOn: Binding(
                    get: { shortcuts.isEnabled }, set: { shortcuts.setEnabled($0) }
                ))
                LabeledContent("Clock in or resume", value: "⌥⌘I")
                LabeledContent("Pause or resume", value: "⌥⌘P")
                LabeledContent("Clock out", value: "⌥⌘O")
                LabeledContent("Open Clockin", value: "⌥⌘E")
                if shortcuts.registrationFailed {
                    Text("A global shortcut could not be registered. Check for conflicts with other apps.")
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Global shortcuts")
            } footer: {
                Text("⌥⌘I is also Show Inspector in Finder and Web Inspector in Safari and Chrome. Turn the shortcuts off if the timer starts when you press it there.")
            }
            TimerLogSection()
            Section {
                Text("Clockin can start and stop by itself when you press your work site’s Clock in and Clock out buttons in Chrome.")
                Button(ChromeExtensionInstaller.isInstalled || chromePrepared ? "Prepare the extension again" : "Prepare the Chrome extension") {
                    do {
                        try ChromeExtensionInstaller.prepare()
                        chromePrepared = true
                        chromeError = nil
                    } catch {
                        chromeError = error.localizedDescription
                    }
                }
                if chromePrepared {
                    Text("Done. The folder is open in Finder and its location is copied.")
                        .foregroundStyle(.secondary)
                }
                if let chromeError { Text(chromeError).foregroundStyle(.red) }
                VStack(alignment: .leading, spacing: 6) {
                    Text("1. In Chrome, open chrome://extensions and turn on Developer mode at the top right.")
                    Text("2. Click Load unpacked, press ⌘⇧G, paste with ⌘V and click Select.")
                    Text("3. Open your work site, click the Pulse extension and choose Pick buttons. Click the button that starts work, then the one that ends it.")
                }
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
                Button("Copy chrome://extensions") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString("chrome://extensions", forType: .string)
                }
            } header: {
                Text("Start from Chrome")
            }
        case .notifications:
            Section {
                Button("Open iPhone notification settings") { IPhoneNotificationSettings.open() }
            } header: {
                Text("iPhone notifications")
            } footer: {
                Text("Your iPhone’s Live Activity can also appear in the menu bar. Turn off “Allow Live Activities from iPhone” in iPhone Notifications to hide it.")
            }
        case .help:
            // Surum ve guncelleme tek grupta: tek satirlik "About" bolumu ve
            // sola yasli tek basina bir dugme yerine, surumun yaninda denetle.
            Section("Updates") {
                LabeledContent("Version") {
                    HStack(spacing: 10) {
                        Text(SettingsView.versionText)
                        Button("Check for Updates…") { updates.checkForUpdates() }
                            .disabled(!updates.isReady || updates.isChecking)
                    }
                }
                if let version = updates.pendingVersion { Text("Clockin \(version) is available") }
                Toggle("Automatically check for updates", isOn: Binding(
                    get: { updates.automaticallyChecksForUpdates },
                    set: { updates.setAutomaticallyChecksForUpdates($0) }
                ))
                .disabled(!updates.isReady)
                if let date = updates.lastChecked {
                    LabeledContent("Last checked", value: date.formatted(
                        Date.FormatStyle(date: .abbreviated, time: .shortened, locale: AppLanguage.formatLocale)))
                }
                if let error = updates.startupError { Text(error).foregroundStyle(.secondary) }
            }
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    private var menuBarDiagnostics: some View {
        Button(testingMenuBar ? "Testing…" : "Test menu bar") {
            testingMenuBar = true
            MenuBarController.shared.testPlacement { outcome in
                menuBarTest = outcome
                testingMenuBar = false
            }
        }
        .disabled(testingMenuBar)
        Button("Reset menu bar position") { MenuBarController.shared.resetItemPosition() }
        Button("Copy menu bar details") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(MenuBarController.shared.diagnostics(), forType: .string)
        }
    }
}
