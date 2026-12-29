import SwiftUI

/// One permission row for a page that lists several notification features.
/// Each feature section carries its own "Allow notifications" button, so a page
/// that shows two of them repeated the same button. The sections below this one
/// are created with `showsPermissionRow: false` and refresh the permission state.
struct NotificationPermissionSection: View {
    @Environment(\.openURL) private var openURL
    @AppStorage(NudgePlanner.enabledKey) private var nudges = true
    @AppStorage(LongSessionReminderSchedule.preferenceKey) private var hours = LongSessionReminderSchedule.defaultHours
    @ObservedObject private var chime = FocusChimeController.shared

    /// Nothing asks for permission while every notification feature is off.
    private var wanted: Bool { nudges || hours > 0 }

    var body: some View {
        if wanted, chime.needsSystemSettings {
            Section {
                Button("Open notification settings", systemImage: "gear") {
                    if let url = SystemSettings.notifications { openURL(url) }
                }
            } footer: {
                Text(chime.permissionText)
            }
        } else if wanted, !chime.canNotify {
            Section {
                Button("Allow notifications") { Task { await chime.requestPermission() } }
            } footer: {
                Text("Allow notifications to receive reminders.")
            }
        }
    }
}
