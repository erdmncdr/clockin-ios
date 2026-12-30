import SwiftUI
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// The same try-first flow is used for clothing, colors, rooms and furniture.
struct CompanionHomePreview: View {
    let item: WardrobeItem
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @EnvironmentObject private var store: ClockStore
    @ObservedObject private var wardrobe = WardrobeStore.shared
    @State private var layout: CompanionHomeLayout
    @State private var lamp: Bool
    @State private var time = "Now"
    @State private var activity: CompanionHomeActivity?
    @State private var purchaseError = false
    @State private var purchased = false
    @State private var visible = false
    @State private var sceneVisible = false
    /// Mac: the sheet is as tall as the item it shows.
    @State private var contentHeight: CGFloat = 340
    @State private var showsSceneOptions = false
    #if os(macOS)
    @State private var visibilityDelivery = MacDeferredValue<Bool>()
    #endif

    init(item: WardrobeItem) {
        self.item = item
        _layout = State(initialValue: WardrobeStore.shared.state.homeLayout)
        _lamp = State(initialValue: WardrobeStore.shared.state.homeLampOn)
    }
    private var draft: WardrobeState {
        var copy = wardrobe.state.previewing(item)
        if item.isHomeItem { copy.homeLayout = layout; copy.homeLampOn = lamp }
        return copy
    }
    private var light: CompanionHomeLight? {
        switch time { case "Day": .day; case "Evening": .dusk; case "Night": .night; default: nil }
    }
    private var owned: Bool { wardrobe.state.owned.contains(item.id) }
    private var canChoose: Bool { owned || (item.unlock.price.map { $0 <= wardrobe.balance } ?? false) }
    private var actionTitle: String {
        if purchased { return String(localized: "Done", bundle: .app) }
        if owned { return item.isHomeItem ? String(localized: "Use in my room", bundle: .app) : String(localized: "Wear this", bundle: .app) }
        if let price = item.unlock.price { return String(localized: "Buy for \(price) coins", bundle: .app) }
        return item.unlock.label
    }

    var body: some View {
        NavigationStack {
            GeometryReader { viewport in
                let viewportHeight = viewport.size.height
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        CompanionHomeView(outfitCloseup: !item.isHomeItem, stateOverride: draft,
                                          activityOverride: activity, lightOverride: light)
                            .modifier(CompanionPreviewFrame(isHome: item.isHomeItem, outfitHeight: 220))
                            .background(palette.surface, in: RoundedRectangle(cornerRadius: 24))
                            .clipShape(RoundedRectangle(cornerRadius: 24))
                            .environment(\.clockinContentActive, visible && sceneVisible && !purchaseError)
                            .onGeometryChange(for: Bool.self) { proxy in
                                let frame = proxy.frame(in: .named("itemPreview"))
                                return frame.maxY > 0 && frame.minY < viewportHeight
                            } action: {
                                #if os(macOS)
                                visibilityDelivery.submit($0, to: $sceneVisible)
                                #else
                                sceneVisible = $0
                                #endif
                            }
                        if purchased {
                            Label("Purchased", systemImage: "checkmark.circle.fill")
                                .font(.title3.bold()).foregroundStyle(palette.accent)
                                .accessibilityIdentifier("companion.purchase.success")
                            Text("\(item.name) is yours and equipped.").foregroundStyle(.secondary)
                        } else {
                            Text(item.isHomeItem ? "Try it in your room" : "Try it on")
                                .font(.title3.bold())
                            // The title already says try; say what kind of item it is.
                            Text(item.category.title)
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                        if item.isHomeItem && !purchased {
                            DisclosureGroup("Scene options", isExpanded: $showsSceneOptions) { sceneOptions.padding(.top, 12) }
                                .macDisclosureCard(palette)
                        }
                        // A price the button already shows is not repeated here.
                        if !owned && (item.unlock.price == nil || !canChoose) {
                            Label(item.unlock.label, systemImage: item.unlock.price == nil ? "lock" : "circle.circle")
                                .font(.subheadline.weight(.semibold))
                            if !canChoose {
                                Text(item.unlock.price == nil ? "Reach the milestone to unlock." : "Keep working to earn more coins.")
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                    #if os(macOS)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .sheetPagePadding()
                    #else
                    .padding(20)
                    #endif
                    .macMeasuredHeight($contentHeight)
                }.coordinateSpace(name: "itemPreview")
            }
            #if os(iOS)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 10) {
                    if !purchased {
                        Text("Balance: \(wardrobe.balance.formatted(.number.locale(AppLanguage.formatLocale))) coins")
                            .font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    actionButton.buttonStyle(PrimaryActionButtonStyle(palette: palette))
                    if canRemove { removeButton.font(.subheadline).frame(minHeight: 44) }
                }
                .padding(16)
                .background(palette.background)
            }
            .background(palette.background)
            .navigationTitle(item.name).inlineNavigationTitle()
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(purchased ? "Close" : "Cancel") { dismiss() } } }
            #else
            .background(palette.background)
            .sheetBars(Text(item.name), macAccessory: {
                if canRemove {
                    removeButton
                } else if !purchased {
                    Text("Balance: \(wardrobe.balance.formatted(.number.locale(AppLanguage.formatLocale))) coins")
                        .font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                }
            }, cancel: {
                if purchased { MacSheetEscape() } else { Button("Cancel") { dismiss() } }
            }, confirm: {
                actionButton
            })
            #endif
            .alert("Not enough coins", isPresented: $purchaseError) { Button("OK", role: .cancel) {} }
        }
        .macSheetFitting(width: 480, contentHeight: contentHeight)
        .tint(palette.accent).fontDesign(palette.fontDesign).preferredColorScheme(palette.colorScheme)
        .onAppear { visible = true }
        #if DEBUG
        // Review fixture: `--companion-scene-options` opens them a second after the sheet.
        .task {
            guard ProcessInfo.processInfo.arguments.contains("--companion-scene-options") else { return }
            try? await Task.sleep(for: .seconds(1))
            showsSceneOptions = true
        }
        #endif
        #if os(macOS)
        .onDisappear {
            if visible { visible = false }
            visibilityDelivery.submit(false, to: $sceneVisible)
        }
        #else
        .onDisappear { visible = false; sceneVisible = false }
        #endif
    }

    private var actionButton: some View {
        Button(actionTitle) {
            if purchased { dismiss() } else { choose() }
        }
        .disabled(!purchased && !canChoose)
        .accessibilityIdentifier("companion.purchase.action")
    }

    private var canRemove: Bool {
        !purchased && wardrobe.selected(item) && item.slot != .room && item.id != "classic"
    }

    private var removeButton: some View {
        Button(item.isHomeItem ? "Remove from room" : (item.slot == .colorway ? "Use classic color" : "Take off")) {
            wardrobe.clear(item.slot)
            Haptics.play(.companionReaction)
            dismiss()
        }
        .accessibilityIdentifier("companion.item.remove")
    }

    private var sceneOptions: some View {
        VStack(spacing: 16) {
            Picker("Room layout", selection: $layout) {
                ForEach(CompanionHomeLayout.allCases, id: \.self) { Text($0.title).tag($0) }
            }.pickerStyle(.segmented).labelsHidden().macOptionRow("Room layout")
            Picker("Window light", selection: $time) {
                ForEach(["Now", "Day", "Evening", "Night"], id: \.self) { Text(LocalizedStringKey($0)) }
            }.pickerStyle(.segmented).labelsHidden().macOptionRow("Window light")
            Toggle("Room lamp", isOn: $lamp)
                #if os(macOS)
                .toggleStyle(.switch)
                #endif
                .macOptionRow("Room lamp")
            Picker("Companion activity", selection: $activity) {
                Text("Automatic").tag(Optional<CompanionHomeActivity>.none)
                Text("Working").tag(Optional(CompanionHomeActivity.working))
                Text("Taking a break").tag(Optional(CompanionHomeActivity.relaxing))
                if draft.furniture["floorRight"] == "companion-bed" { Text("Resting").tag(Optional(CompanionHomeActivity.sleeping)) }
            }
            .macOptionRow("Companion activity")
        }
    }

    private func choose() {
        guard !purchased else { return }
        CelebrationCenter.shared.refresh(store: store)
        let wasOwned = wardrobe.state.owned.contains(item.id)
        if wasOwned { wardrobe.equip(item) }
        else if !wardrobe.buy(item) { purchaseError = true; return }
        if item.isHomeItem { wardrobe.setHomeLayout(layout); wardrobe.setHomeLamp(lamp) }
        Haptics.play(.companionReaction)
        if wasOwned { dismiss() } else {
            purchased = true
            #if canImport(UIKit)
            UIAccessibility.post(notification: .announcement, argument: String(localized: "Purchased. \(item.name) is yours and equipped.", bundle: .app))
            #else
            if let window = NSApplication.shared.keyWindow {
                NSAccessibility.post(element: window, notification: .announcementRequested, userInfo: [
                    .announcement: String(localized: "Purchased. \(item.name) is yours and equipped.", bundle: .app),
                    .priority: NSAccessibilityPriorityLevel.high.rawValue
                ])
            }
            #endif
        }
    }
}
