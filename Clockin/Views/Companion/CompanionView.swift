import SwiftUI

struct CompanionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var wardrobe = WardrobeStore.shared
    @State private var category: WardrobeCategory?
    @State private var preview: WardrobeItem?
    @State private var roomEditor: RoomEditorSession?
    @State private var visible = false
    @State private var headerVisible = false
    #if os(macOS)
    @State private var visibilityDelivery = MacDeferredValue<Bool>()
    #endif
    @Environment(\.dynamicTypeSize) private var typeSize
    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 150 : 96), spacing: 8)]
    }

    var body: some View {
        NavigationStack {
            GeometryReader { viewport in
            let viewportHeight = viewport.size.height
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Group {
                        if category?.isHome == false {
                            CompanionHomeView(outfitCloseup: true)
                        } else {
                            CompanionHomeView()
                        }
                    }
                        .modifier(CompanionPreviewFrame(isHome: category?.isHome != false, outfitHeight: 156))
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 20))
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .environment(\.clockinContentActive, visible && headerVisible && preview == nil && roomEditor == nil && scenePhase == .active)
                        .onGeometryChange(for: Bool.self) { proxy in
                            let frame = proxy.frame(in: .named("companionScroll"))
                            return frame.maxY > 0 && frame.minY < viewportHeight
                        } action: {
                            #if os(macOS)
                            visibilityDelivery.submit($0, to: $headerVisible)
                            #else
                            headerVisible = $0
                            #endif
                        }
                        .onDisappear {
                            #if os(macOS)
                            visibilityDelivery.submit(false, to: $headerVisible)
                            #else
                            headerVisible = false
                            #endif
                        }
                    if category == nil || category?.isHome == true {
                        #if os(macOS)
                        // The same capsule as the app's other secondary actions, not a
                        // tinted bar across the sheet.
                        Button { roomEditor = RoomEditorSession(state:wardrobe.state) } label: {
                            Label("Edit room",systemImage:"move.3d")
                        }.buttonStyle(SecondaryActionButtonStyle(palette: palette)).accessibilityIdentifier("companion.editRoom")
                        #else
                        Button { roomEditor = RoomEditorSession(state:wardrobe.state) } label: {
                            Label("Edit room",systemImage:"move.3d").frame(maxWidth:.infinity,minHeight:44)
                        }.buttonStyle(.bordered).accessibilityIdentifier("companion.editRoom")
                        #endif
                        // Room settings sit with the room, not among the wardrobe items.
                        DisclosureGroup("Room settings") {
                            VStack(spacing: 12) {
                                Picker("Room layout", selection: Binding(get: { wardrobe.state.homeLayout }, set: { wardrobe.setHomeLayout($0) })) {
                                    ForEach(CompanionHomeLayout.allCases, id: \.self) { Text($0.title).tag($0) }
                                }.pickerStyle(.segmented).labelsHidden().macOptionRow("Room layout")
                                Toggle("Room lamp", isOn: Binding(get: { wardrobe.state.homeLampOn }, set: { wardrobe.setHomeLamp($0) }))
                                    #if os(macOS)
                                    .toggleStyle(.switch)
                                    #endif
                                    .macOptionRow("Room lamp")
                            }.padding(.top, 8)
                        }
                        .macDisclosureCard(palette)
                    }
                    #if os(macOS)
                    // The balance and how it grows belong together, on one surface.
                    VStack(alignment: .leading, spacing: 12) {
                        coinBalance
                        Divider()
                        coinRules.rowDisclosure()
                    }
                    .padding(14).card(palette)
                    HStack(alignment: .firstTextBaseline) {
                        CompanionCategoryTabs(selection: $category, accent: palette.accent, surface: palette.surface)
                        Spacer(minLength: 12)
                        Text("\(displayedItems.count) items")
                            .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    Text("Click any item to preview it. Owned and locked items stay together in their category.")
                        .font(.footnote).foregroundStyle(.secondary)
                    #else
                    coinBalance
                    coinRules
                    CompanionCategoryTabs(selection: $category, accent: palette.accent, surface: palette.surface)
                    Text("\(displayedItems.count) items")
                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    Text("Tap any item to preview it. Owned and locked items stay together in their category.")
                        .font(.footnote).foregroundStyle(.secondary)
                    #endif
                    ForEach(displayedCategories) { section in
                        let items = displayedItems.filter { $0.category == section }
                        if !items.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Label(section.title, systemImage: section.symbol)
                                    .font(.headline).accessibilityAddTraits(.isHeader)
                                grid(items)
                            }
                        }
                    }
                }.sheetPagePadding()
            }
            .coordinateSpace(name: "companionScroll")
            #if DEBUG
            // Review fixture: `--companion-bottom` starts at the end of the page.
            .defaultScrollAnchor(ProcessInfo.processInfo.arguments.contains("--companion-bottom") ? .bottom : nil)
            #endif
            }
            .background(palette.background)
            .sheetBars(Text("Companion")) { Button("Done") { dismiss() } }
            .sheet(item: $preview) { item in
                // A room preview with its options closed is 465pt tall; at 600 it
                // missed fitting by 8pt and showed a scroll bar for that.
                CompanionHomePreview(item: item).macSheetFrame(width: 480, height: 616)
            }
            .fullScreenSheet(item: $roomEditor) { session in RoomEditorView(state:session.state) }

        }
        .macSheetScrollMargins()
        .tint(palette.accent).fontDesign(palette.fontDesign).preferredColorScheme(palette.colorScheme)
        .onAppear { visible = true }
        .onDisappear { visible = false }
        .celebrationBlocked(by: preview != nil || roomEditor != nil)
        #if DEBUG
        // Review fixture: `--companion-category <id>` opens a category,
        // `--companion-preview <item id>` an item and `--room-editor` the room editor.
        .task {
            let args = ProcessInfo.processInfo.arguments
            func value(_ flag: String) -> String? {
                args.firstIndex(of: flag).flatMap { args.indices.contains($0 + 1) ? args[$0 + 1] : nil }
            }
            if let id = value("--companion-category") { category = WardrobeCategory(rawValue: id) }
            // Once this sheet is up, as a click would.
            try? await Task.sleep(for: .seconds(1))
            if let id = value("--companion-preview") { preview = WardrobeCatalog.items.first { $0.id == id } }
            if args.contains("--room-editor") {
                // A few home items, so the editor's controls have something to move.
                var state = wardrobe.state
                for id in ["turkish-flag", "ataturk-portrait", "floor-lamp", "big-plant", "round-rug", "bookshelf"] {
                    if let item = WardrobeCatalog.items.first(where: { $0.id == id }) { state = state.previewing(item) }
                }
                roomEditor = RoomEditorSession(state: state)
            }
        }
        #endif
    }

    private var coinBalance: some View {
        Label("\(wardrobe.balance.formatted(.number.locale(AppLanguage.formatLocale))) focus coins", systemImage: "circle.circle.fill")
            .font(.title3.bold()).foregroundStyle(palette.accent)
    }

    private var coinRules: some View {
        DisclosureGroup("How coins work") {
            Text("10 coins/hour, 25/goal day, 50/work badge, 100/level. Saved work only; minutes round down. Edits recalculate coins. Purchased items stay yours.")
                .font(.footnote).foregroundStyle(.secondary).padding(.top, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func grid(_ items: [WardrobeItem]) -> some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
            ForEach(items) { item in
                let owned = wardrobe.state.owned.contains(item.id)
                Button { preview = item } label: {
                    CompanionProductTile(
                        name: item.name,
                        status: owned ? (wardrobe.selected(item) ? String(localized: "Equipped", bundle: .app) : String(localized: "Owned", bundle: .app)) : item.unlock.label,
                        symbol: owned ? (wardrobe.selected(item) ? "checkmark.circle.fill" : "checkmark") : (item.unlock.price == nil ? "lock.fill" : "circle.circle"),
                        selected: wardrobe.selected(item), accent: palette.accent, surface: palette.surface
                    ) { WardrobeThumbnail(item: item) }
                }
                .buttonStyle(.plain).macHoverFeedback().buttonPressHaptic(false)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Preview before choosing")
                .accessibilityIdentifier("companion.item.\(item.id)")
            }
        }
    }

    private var displayedCategories: [WardrobeCategory] {
        category.map { [$0] } ?? WardrobeCategory.allCases
    }

    private var displayedItems: [WardrobeItem] {
        WardrobeCatalog.items.filter { (category == nil || $0.category == category) && WardrobeArt.available($0) }
    }

}

private struct WardrobeThumbnail: View {
    let item: WardrobeItem
    @State private var image: CGImage?
    var body: some View {
        Group {
            if let image {
                // HD skins are smooth renders; the rest is pixel art.
                Image(decorative: image, scale: 1).resizable()
                    .interpolation(WardrobeSkins.all[item.id]?.hdStyle == nil ? .none : .high).scaledToFit()
            }
            else { Image(systemName: item.slot == .colorway ? "paintpalette" : (item.slot == .skin ? "shield.lefthalf.filled" : "square.dashed")).foregroundStyle(.secondary) }
        }
        .task(id: item.id) {
            let item = item
            let decoded = await Task.detached(priority: .utility) {
                if item.slot == .colorway {
                    return await WardrobeFrameCache.shared.image("h01", colorway: item.id)
                }
                if item.slot == .skin {
                    var outfit = WardrobeState()
                    outfit.equipped[WardrobeSlot.skin.rawValue] = item.id
                    return await WardrobeFrameCache.shared.composite(frame: "h01", outfit: outfit, size: 132)
                }
                if item.slot == .room { return WardrobeArt.home.rooms[item.id].flatMap { WardrobeArt.decode($0.file, folder: "Home") } }
                if WardrobeSlot.furniture.contains(item.slot) { return WardrobeArt.home.items[item.id].flatMap { WardrobeArt.decode($0.file, folder: "Home") } }
                return WardrobeArt.decode(item.id + ".png", folder: "Wardrobe")
            }.value
            guard !Task.isCancelled else { return }
            image = decoded
        }
    }
}
