import SwiftUI

// iPhone'a ozgu gorunum ayarlari tek yerde. Mac'te karsiligi ya yok ya da
// pencere ayni isi zaten yapiyor; cagri yerleri platform ayrimi tasimaz.
extension View {
    func inlineNavigationTitle() -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }

    func decimalPadKeyboard() -> some View {
        #if os(iOS)
        keyboardType(.decimalPad)
        #else
        self
        #endif
    }

    func noAutocapitalization() -> some View {
        #if os(iOS)
        textInputAutocapitalization(.never)
        #else
        self
        #endif
    }

    func hiddenNavigationBar() -> some View {
        #if os(iOS)
        toolbar(.hidden, for: .navigationBar)
        #else
        self
        #endif
    }

    @ViewBuilder
    func insetGroupedList() -> some View {
        #if os(iOS)
        listStyle(.insetGrouped)
        #else
        listStyle(.inset)
        #endif
    }

    /// Mac'te sheet icerigi kadar acilir; iPhone icin yazilmis liste ve
    /// formlar daracik kalirdi. iPhone'da degisiklik yok. Icerik
    /// `macPreferredSheetSize` ile kendi olcusunu bildirmisse o kullanilir.
    func macSheetFrame(width: CGFloat = 560, height: CGFloat = 680) -> some View {
        #if os(macOS)
        MacSheetSizer(fallback: CGSize(width: width, height: height)) { self }
            .formStyle(.grouped)
            .pickerStyle(.menu)
            .buttonStyle(.bordered)
            .controlSize(.regular)
            // Ortalanan sayfalarin kaydirma cubugu payi (`MacCentredScrollContent`)
            // ortamdan sheet'e gecip icerigi saga kaydiriyordu.
            .contentMargins(.leading, nil, for: .scrollContent)
            .macFittedSheet()
        #else
        self
        #endif
    }

    /// Tek bir `.sheet` birkac ekran gosterdiginde her ekran kendi olcusunu
    /// buradan verir; kisa bir form uzun bos bir sayfada kalmaz.
    func macPreferredSheetSize(width: CGFloat, height: CGFloat) -> some View {
        #if os(macOS)
        layoutValue(key: MacSheetSizeKey.self, value: CGSize(width: width, height: height))
        #else
        self
        #endif
    }

    /// Sheet icerigin olcusunde acilir. macOS 15'ten beri sheet, istenen ideal
    /// olcuyu degil sistemin sabit form genisligini (yaklasik 510 pt)
    /// kullaniyordu; genis icerik sikisiyor, dar icerik bos kenarla kaliyordu.
    @ViewBuilder
    func macFittedSheet() -> some View {
        #if os(macOS)
        if #available(macOS 15.0, *) { presentationSizing(.fitted) } else { self }
        #else
        self
        #endif
    }

    /// Genis Mac penceresinde kartlar satir boyu okunur kalsin diye ortalanir.
    func macReadableWidth(_ width: CGFloat = 720) -> some View {
        #if os(macOS)
        frame(maxWidth: width).frame(maxWidth: .infinity)
        #else
        self
        #endif
    }

    /// Cam cubugun altinda kayar; son satir cubugun ustune cikabilir.
    func macTabBarClearance() -> some View {
        #if os(macOS)
        contentMargins(.bottom, MacTabBar.clearance, for: .scrollContent)
        #else
        self
        #endif
    }

    func macPageColumn() -> some View {
        #if os(macOS)
        padding(.horizontal, 12).macReadableWidth(800)
        #else
        self
        #endif
    }

    /// A sheet opened over a scrolling page inherits that page's scroll-bar
    /// margin, so its content sits off-centre whenever the sheet itself does
    /// not scroll. The sheet keeps its own margin instead: the scroll bar's
    /// width while it scrolls, nothing while it fits.
    func macSheetScrollMargins() -> some View {
        #if os(macOS)
        modifier(MacSheetScrollMargins())
        #else
        self
        #endif
    }

    func macHoverFeedback() -> some View {
        #if os(macOS)
        modifier(MacControlHover())
        #else
        self
        #endif
    }

    func macSettingsField() -> some View {
        #if os(macOS)
        // Gruplu formda alan kendi basligini da yaziyordu; satir zaten etiketli.
        labelsHidden().frame(width: 110).textFieldStyle(.roundedBorder)
        #else
        self
        #endif
    }

    /// iPhone'da tam ekran kapak, Mac'te sheet.
    func fullScreenSheet<Item: Identifiable, Content: View>(
        item: Binding<Item?>, @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        #if os(iOS)
        fullScreenCover(item: item, content: content)
        #else
        sheet(item: item) { content($0).macSheetFrame(width: 820, height: 720) }
        #endif
    }

    /// Klavye acildiginda; Mac'te yazilim klavyesi yok.
    func onKeyboardShow(perform action: @escaping () -> Void) -> some View {
        #if os(iOS)
        onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in action() }
        #else
        self
        #endif
    }
}

#if os(macOS)
private struct MacSheetSizeKey: LayoutValueKey {
    static let defaultValue: CGSize? = nil
}

/// Sheet'in ideal olcusu: icerigin bildirdigi, yoksa cagri yerinde verilen.
/// Daha kucuge ve buyuge esner, `frame(min:ideal:max:)` gibi.
private struct MacSheetSizer: Layout {
    let fallback: CGSize

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let ideal = subviews.first?[MacSheetSizeKey.self] ?? fallback
        return CGSize(width: max(proposal.width ?? ideal.width, min(ideal.width, 460)),
                      height: max(proposal.height ?? ideal.height, min(ideal.height, 420)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews {
            subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        }
    }
}
#endif

/// Sheet'lerdeki satir listeleri. Mac'te `List` duz, kenardan kenara satirlar
/// ciziyor ve bolum altligini tek satirda kesiyordu; Ayarlar'daki gibi gruplu
/// kartlar kullanilir. iPhone'da degisiklik yok.
struct PlatformList<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        #if os(macOS)
        Form { content }.formStyle(.grouped)
        #else
        List { content }
        #endif
    }
}

extension ToolbarItemPlacement {
    static var trailingBar: ToolbarItemPlacement {
        #if os(iOS)
        .topBarTrailing
        #else
        .primaryAction
        #endif
    }
}

enum SystemSettings {
    static var notifications: URL? {
        #if os(iOS)
        URL(string: UIApplication.openNotificationSettingsURLString)
        #else
        URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")
        #endif
    }
}

#if os(macOS)
/// `MacCentredScrollContent` for a sheet. A sheet's scroll view reports the
/// title bar and any bottom bar as content insets that are not part of its
/// container, so counting them in (as a page does) made every sheet look as
/// if it scrolled: the content alone is measured against the container.
private struct MacSheetScrollMargins: ViewModifier {
    @ObservedObject private var scroller = MacScrollerWidth.shared
    @State private var scrolls = false

    func body(content: Content) -> some View {
        if #available(macOS 15, *) {
            content
                .contentMargins(.leading, scrolls ? scroller.value : 0, for: .scrollContent)
                .onScrollGeometryChange(for: Bool.self) { geometry in
                    geometry.contentSize.height > geometry.containerSize.height + 1
                } action: { _, value in
                    scrolls = value
                }
        } else {
            content.contentMargins(.leading, 0, for: .scrollContent)
        }
    }
}
#endif
