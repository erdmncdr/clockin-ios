import SwiftUI

/// The title above a sheet and the buttons below it, drawn on the theme's own
/// background. The system's title and toolbar strips stay grey in every theme and
/// indent the title for a back button that is never there.
///
/// Titles start on the cards' left edge. The buttons keep the Mac's places: the
/// confirming one at the far right, Cancel beside it, and anything else
/// (`accessory`: delete, change source) on its own at the left.
struct MacSheetBars<Accessory: View, Cancel: View, Confirm: View>: ViewModifier {
    let title: Text
    let accessory: Accessory
    let cancel: Cancel
    let confirm: Confirm

    @Environment(\.palette) private var palette
    @State private var edges = MacSheetEdges()

    func body(content: Content) -> some View {
        VStack(spacing: 0) {
            title
                .font(.title3.bold())
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, MacSheetMetrics.margin)
                .padding(.top, 4)
                .frame(height: MacSheetMetrics.headerHeight)
                .overlay(alignment: .bottom) { hairline(visible: edges.above) }
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .modifier(MacSheetEdgeReader(edges: $edges))
            HStack(spacing: 8) {
                accessory
                Spacer(minLength: 16)
                cancel.keyboardShortcut(.cancelAction)
                confirm
                    .buttonStyle(MacSheetButtonStyle(role: .prominent))
                    .keyboardShortcut(.defaultAction)
            }
            .buttonStyle(MacSheetButtonStyle())
            .padding(.horizontal, MacSheetMetrics.margin)
            .frame(height: MacSheetMetrics.footerHeight)
            .overlay(alignment: .top) { hairline(visible: edges.below) }
        }
        .background {
            // A sheet with a single Done closes with Escape as well.
            if Cancel.self == EmptyView.self { MacSheetEscape() }
        }
        .background(palette.background)
    }

    /// Only while content really runs under the bar; a sheet that fits stays one calm surface.
    private func hairline(visible: Bool) -> some View {
        Rectangle().fill(palette.surfaceStroke).frame(height: 1).opacity(visible ? 1 : 0)
    }
}

/// Closes the sheet with Escape while it shows no Cancel button.
struct MacSheetEscape: View {
    @Environment(\.macSheetDismiss) private var dismissSheet

    var body: some View {
        Button("") { dismissSheet?() }
            .keyboardShortcut(.cancelAction)
            .buttonStyle(.plain)
            // A button without a size does not take its shortcut.
            .frame(width: 1, height: 1)
            .opacity(0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct MacSheetDismissKey: EnvironmentKey {
    static let defaultValue: DismissAction? = nil
}

extension EnvironmentValues {
    /// The sheet's own dismiss. Inside its navigation stack `dismiss` means the
    /// stack's page and does nothing at the first one.
    var macSheetDismiss: DismissAction? {
        get { self[MacSheetDismissKey.self] }
        set { self[MacSheetDismissKey.self] = newValue }
    }
}

enum MacSheetMetrics {
    /// The grouped forms' own side margin; plain pages use the same.
    static let margin: CGFloat = 20
    static let headerHeight: CGFloat = 48
    static let footerHeight: CGFloat = 62
    static let bars = headerHeight + footerHeight
}

private struct MacSheetEdges: Equatable {
    var above = false
    var below = false
}

private struct MacSheetEdgeReader: ViewModifier {
    @Binding var edges: MacSheetEdges

    func body(content: Content) -> some View {
        if #available(macOS 15, *) {
            content.onScrollGeometryChange(for: MacSheetEdges.self) { geometry in
                let top = geometry.contentOffset.y + geometry.contentInsets.top
                return MacSheetEdges(above: top > 1, below: geometry.overflow - top > 1)
            } action: { _, value in
                edges = value
            }
        } else {
            content
        }
    }
}

/// The sheet bar's buttons: the capsules of the app's larger actions at the size
/// of a dialog button. They keep their colours when another window is in front.
struct MacSheetButtonStyle: ButtonStyle {
    enum Role {
        case plain, prominent
        /// Clock out: solid red, as everywhere in the app.
        case danger
        /// Delete, across from the confirming button: red words without a surface.
        case destructive
    }
    var role = Role.plain

    func makeBody(configuration: Configuration) -> some View {
        ButtonBody(configuration: configuration, role: role)
    }

    private struct ButtonBody: View {
        let configuration: Configuration
        let role: Role
        @Environment(\.palette) private var palette
        @Environment(\.isEnabled) private var isEnabled
        @State private var hovering = false

        private var foreground: Color {
            switch role {
            case .plain: .primary
            case .prominent: palette.actionForeground
            case .danger: .white
            case .destructive: .red
            }
        }

        private var fill: Color {
            switch role {
            case .plain: palette.surfaceStroke
            case .prominent: palette.accent
            case .danger: DangerActionButtonStyle.fill
            case .destructive: .red.opacity(hovering ? 0.14 : 0)
            }
        }

        private var destructive: Bool { role == .destructive }

        var body: some View {
            configuration.label
                .font(.body.weight(role == .prominent || role == .danger ? .semibold : .medium))
                .lineLimit(1)
                .foregroundStyle(foreground)
                .padding(.horizontal, destructive ? 12 : 16)
                .frame(minWidth: destructive ? nil : 72, minHeight: 30)
                .background(fill, in: Capsule())
                .overlay {
                    if !destructive {
                        Capsule().fill(configuration.isPressed ? Color.black.opacity(0.14)
                                       : Color.white.opacity(hovering && isEnabled ? 0.1 : 0))
                            .allowsHitTesting(false)
                    }
                }
                .opacity(isEnabled ? (destructive && configuration.isPressed ? 0.7 : 1) : 0.45)
                .contentShape(Capsule())
                // Its words, not the capsule's edge, stand on the cards' left edge.
                .padding(.leading, destructive ? -12 : 0)
                .modifier(MacDeferredHover(hovering: $hovering))
        }
    }
}

struct MacSheetSizePreference: PreferenceKey {
    static let defaultValue: CGSize? = nil
    static func reduce(value: inout CGSize?, nextValue: () -> CGSize?) { value = value ?? nextValue() }
}

/// SwiftUI sizes a sheet once, as it opens. One whose content changes (the
/// summary after an end time, the result of an import, opened options) kept the
/// first size, cut off or half empty; its window follows the size it asks for.
struct MacSheetWindow: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var size: CGSize?

    func body(content: Content) -> some View {
        content
            .environment(\.macSheetDismiss, dismiss)
            .onPreferenceChange(MacSheetSizePreference.self) { value in
                // Preferences arrive during layout; the window moves on the next turn.
                Task { @MainActor in size = value }
            }
            .background(MacSheetWindowSize(size: size, animated: !reduceMotion))
    }
}

private struct MacSheetWindowSize: NSViewRepresentable {
    let size: CGSize?
    let animated: Bool

    func makeNSView(context: Context) -> SizingView { SizingView() }
    func updateNSView(_ view: SizingView, context: Context) { view.request(size, animated: animated) }

    final class SizingView: NSView {
        private var requested: CGSize?
        private var opened: Date?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            opened = window == nil ? nil : .now
            schedule(animated: false)
        }

        func request(_ size: CGSize?, animated: Bool) {
            guard size != requested else { return }
            requested = size
            // Settling while the sheet slides in is not a change to show.
            schedule(animated: animated && opened.map { Date.now.timeIntervalSince($0) > 0.6 } == true)
        }

        private func schedule(animated: Bool) {
            Task { @MainActor [weak self] in self?.apply(animated: animated) }
        }

        private func apply(animated: Bool) {
            guard let window, let parent = window.sheetParent, let requested else { return }
            let old = window.frame
            guard abs(old.width - requested.width) > 0.5 || abs(old.height - requested.height) > 0.5 else { return }
            // Sheets stand on their parent's centre; growing keeps it, inside the screen.
            var frame = NSRect(x: old.midX - requested.width / 2, y: old.midY - requested.height / 2,
                               width: requested.width, height: requested.height)
            if let screen = (parent.screen ?? window.screen)?.visibleFrame {
                frame.size.height = min(frame.height, screen.height)
                frame.origin.y = min(max(frame.minY, screen.minY), screen.maxY - frame.height)
            }
            guard animated else { return window.setFrame(frame, display: true) }
            NSAnimationContext.runAnimationGroup { animation in
                animation.duration = 0.22
                window.animator().setFrame(frame, display: true)
            }
        }
    }
}
