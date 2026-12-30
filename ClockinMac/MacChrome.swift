import AppKit
import SwiftUI

/// Round icon button for a page's header row: one size and surface everywhere.
/// The quiet ones are secondary; `prominent` marks the row's one accent action.
struct MacIconButtonStyle: ButtonStyle {
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        IconBody(configuration: configuration, prominent: prominent)
    }

    private struct IconBody: View {
        let configuration: Configuration
        let prominent: Bool
        @Environment(\.palette) private var palette
        @Environment(\.isEnabled) private var isEnabled
        @State private var hovering = false

        var body: some View {
            configuration.label
                .labelStyle(.iconOnly)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(prominent ? palette.accent : (hovering ? Color.primary : Color.secondary))
                .frame(width: 32, height: 32)
                .background(palette.surface, in: Circle())
                .background(.primary.opacity(configuration.isPressed ? 0.1 : (hovering ? 0.05 : 0)), in: Circle())
                .overlay { Circle().strokeBorder(palette.surfaceStroke) }
                .opacity(isEnabled ? 1 : 0.4)
                .contentShape(Circle())
                .modifier(MacDeferredHover(hovering: $hovering))
        }
    }
}

/// Width a permanently shown scroll bar takes from the page; zero when macOS
/// draws scroll bars over the content.
@MainActor
final class MacScrollerWidth: ObservableObject {
    static let shared = MacScrollerWidth()
    @Published private(set) var value = MacScrollerWidth.current

    private static var current: CGFloat {
        NSScroller.preferredScrollerStyle == .legacy
            ? NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy) : 0
    }

    private init() {
        NotificationCenter.default.addObserver(
            forName: NSScroller.preferredScrollerStyleDidChangeNotification, object: nil, queue: .main
        ) { @Sendable _ in
            Task { @MainActor in MacScrollerWidth.shared.value = MacScrollerWidth.current }
        }
    }
}

/// A permanent scroll bar narrows the page on one side only, which pushed the
/// cards off the centre line of the header and the tab bar. The same width is
/// kept free on the other side while the page is long enough to scroll.
struct MacCentredScrollContent: ViewModifier {
    @ObservedObject private var scroller = MacScrollerWidth.shared
    @State private var scrolls = true

    func body(content: Content) -> some View {
        content
            .contentMargins(.leading, scrolls ? scroller.value : 0, for: .scrollContent)
            .modifier(MacScrollOverflow(overflows: $scrolls))
    }
}

/// Lines a page's fixed header up with the centred cards below it.
struct MacHeaderGutter: ViewModifier {
    @ObservedObject private var scroller = MacScrollerWidth.shared

    func body(content: Content) -> some View { content.padding(.horizontal, scroller.value) }
}

/// The same column for a `List`, which ignores horizontal content margins on
/// the Mac. The list is only as wide as its rows, so its scroll bar would stand
/// in the middle of the page; it stays hidden.
struct MacCentredList: ViewModifier {
    /// The Progress column plus the 8pt a plain list keeps free beside its rows.
    private static let width: CGFloat = 744 + 16

    func body(content: Content) -> some View {
        content
            .scrollIndicators(.never)
            .frame(maxWidth: Self.width)
            .modifier(MacHeaderGutter())
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity)
    }
}

@available(macOS 15, *)
extension ScrollGeometry {
    /// How much taller the content is than the room it has. The container is
    /// already measured without the insets (a pinned header, the tab bar's
    /// clearance, a sheet's strips); adding them made content that fits count
    /// as scrolling.
    var overflow: CGFloat { contentSize.height - containerSize.height }
}

/// Keeps a page's or a sheet's `scrolls` flag; always as set before macOS 15.
struct MacScrollOverflow: ViewModifier {
    @Binding var overflows: Bool

    func body(content: Content) -> some View {
        if #available(macOS 15, *) {
            content.onScrollGeometryChange(for: Bool.self) { $0.overflow > 1 } action: { _, value in
                overflows = value
            }
        } else {
            content
        }
    }
}

/// Rows dissolve into the page colour under the floating tab bar, so text never
/// runs into the glass.
struct MacTabBarFade: View {
    @Environment(\.palette) private var palette
    @ObservedObject private var scroller = MacScrollerWidth.shared

    var body: some View {
        LinearGradient(stops: [.init(color: palette.background.opacity(0), location: 0),
                               .init(color: palette.background.opacity(0.85), location: 0.45),
                               .init(color: palette.background, location: 1)],
                       startPoint: .top, endPoint: .bottom)
            .frame(height: MacTabBar.height + 36)
            .padding(.trailing, scroller.value)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// A thin rounded outline for a chart that takes the arrow keys. The system
/// ring is a thick square box that touches the first and last column.
struct MacChartFocusRing: ViewModifier {
    @Environment(\.palette) private var palette
    @Environment(\.controlActiveState) private var windowState
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        content
            .focused($focused)
            .focusEffectDisabled()
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(palette.accent.opacity(focused && windowState == .key ? 0.45 : 0), lineWidth: 1)
                    .padding(-3)
                    .allowsHitTesting(false)
            }
    }
}
