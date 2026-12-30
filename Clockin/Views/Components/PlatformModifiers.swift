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
            // A sheet whose content fits does not bounce.
            .scrollBounceBehavior(.basedOnSize)
            // Nor does one opened over a scrolling sheet keep room for that one's bar.
            .environment(\.macSheetScrollerWidth, 0)
            .modifier(MacSheetWindow())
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
            .preference(key: MacSheetSizePreference.self, value: CGSize(width: width, height: height))
        #else
        self
        #endif
    }

    /// Reports the height of a sheet's scrolling content for `macSheetFitting`.
    /// Nothing on the iPhone, whose sheets have fixed sizes.
    func macMeasuredHeight(_ height: Binding<CGFloat>) -> some View {
        #if os(macOS)
        onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height.wrappedValue = $0 }
        #else
        self
        #endif
    }

    /// A sheet as tall as its content (`macMeasuredHeight`) and its two strips, up
    /// to the height of the main window. It never shows a scroll bar: a permanent
    /// one narrows the content, which changes the height being measured.
    func macSheetFitting(width: CGFloat, contentHeight: CGFloat) -> some View {
        #if os(macOS)
        macPreferredSheetSize(width: width, height: min(contentHeight.rounded(.up) + MacSheetMetrics.bars, 760))
            .scrollIndicators(.never)
            .contentMargins(.leading, 0, for: .scrollContent)
        #else
        self
        #endif
    }

    /// A labelled option in a plain card: the label at the left and the control at
    /// the right, as in the grouped forms. iPhone: the control alone.
    func macOptionRow(_ label: LocalizedStringKey) -> some View {
        #if os(macOS)
        HStack(spacing: 12) {
            Text(label)
            Spacer(minLength: 12)
            labelsHidden().fixedSize()
        }
        #else
        self
        #endif
    }

    /// The shadow under a share picture; on the Mac small enough to end before the
    /// sheet's strips, which cut a larger one off in a straight line.
    func sharePictureShadow() -> some View {
        #if os(macOS)
        shadow(color: .black.opacity(0.22), radius: 7, y: 3)
        #else
        shadow(color: .black.opacity(0.35), radius: 18, y: 8)
        #endif
    }

    /// Side margins of a plain sheet page: 16 points on the iPhone; on the Mac
    /// the margin its title and buttons keep.
    func sheetPagePadding() -> some View {
        #if os(macOS)
        modifier(MacSheetPagePadding())
        #else
        padding(16)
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
    /// margin, so its content sat off-centre. The sheet makes room for its own
    /// scroll bar instead, and only while it scrolls.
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

    /// A sheet's title and its Cancel and confirm buttons. iPhone: the navigation
    /// bar. Mac: the theme's own title and button strips (`MacSheetBars`), where
    /// `macAccessory` is an extra action at the left of the buttons.
    func sheetBars<Accessory: View, Cancel: View, Confirm: View>(
        _ title: Text,
        @ViewBuilder macAccessory: () -> Accessory = { EmptyView() },
        @ViewBuilder cancel: () -> Cancel = { EmptyView() },
        @ViewBuilder confirm: () -> Confirm
    ) -> some View {
        #if os(macOS)
        modifier(MacSheetBars(title: title, accessory: macAccessory(), cancel: cancel(), confirm: confirm()))
        #else
        let cancelButton = cancel(), confirmButton = confirm()
        return navigationTitle(title)
            .inlineNavigationTitle()
            .toolbar {
                if Cancel.self != EmptyView.self {
                    ToolbarItem(placement: .cancellationAction) { cancelButton }
                }
                ToolbarItem(placement: .confirmationAction) { confirmButton }
            }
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
/// A permanent scroll bar takes its width out of the page's own right margin
/// (`sheetPagePadding`), so the cards stay on the lines of the sheet's title and
/// buttons, and keep their width whether or not the sheet scrolls.
private struct MacSheetScrollMargins: ViewModifier {
    @ObservedObject private var scroller = MacScrollerWidth.shared
    @State private var scrolls = false

    func body(content: Content) -> some View {
        content
            .contentMargins(.leading, 0, for: .scrollContent)
            .environment(\.macSheetScrollerWidth, scrolls ? scroller.value : 0)
            .modifier(MacScrollOverflow(overflows: $scrolls))
    }
}

private struct MacSheetPagePadding: ViewModifier {
    @Environment(\.macSheetScrollerWidth) private var scrollerWidth

    func body(content: Content) -> some View {
        content
            .padding(.leading, MacSheetMetrics.margin)
            .padding(.trailing, max(0, MacSheetMetrics.margin - scrollerWidth))
            .padding(.top, 8)
            .padding(.bottom, MacSheetMetrics.margin)
    }
}

private struct MacSheetScrollerWidthKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

private extension EnvironmentValues {
    var macSheetScrollerWidth: CGFloat {
        get { self[MacSheetScrollerWidthKey.self] }
        set { self[MacSheetScrollerWidthKey.self] = newValue }
    }
}
#endif
