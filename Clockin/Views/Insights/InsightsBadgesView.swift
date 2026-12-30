import SwiftUI

@MainActor
struct InsightsBadgesView: View {
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let badges: [InsightsBadge]
    @State private var tier: BadgeTier = .launch
    @State private var selectedBadge: InsightsBadge?
    @State private var reveal = 0.0

    private var items: [InsightsBadge] { badges.filter { $0.tier == tier } }
    // Four to a row on the Mac: seven left a tier's last mission alone on a line.
    #if os(macOS)
    private static let tileWidth: CGFloat = 140
    #else
    private static let tileWidth: CGFloat = 90
    #endif
    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            HStack {
                Text("Missions").font(.title3.bold())
                Spacer()
                Text("\(badges.filter(\.unlocked).count)/\(badges.count)")
                    .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            }
            Group {
                if typeSize.isAccessibilitySize {
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:4),count:3),spacing:8) { tabs }
                } else {
                    HStack(spacing:4) { tabs }
                }
            }
            .accessibilityElement(children:.contain).accessibilityLabel("Mission tiers")
            tierHeader
            if let next = items.first(where:{ !$0.unlocked }) {
                Button { selectedBadge = next } label: {
                    HStack(spacing:10) {
                        SpaceBadgeSeal(badge:next,size:46,phase:reveal,preview:true)
                        VStack(alignment:.leading,spacing:3) {
                            Text("Next: \(next.title)").font(.subheadline.weight(.semibold))
                            Text(next.requirement).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength:0)
                        Image(systemName:"chevron.right").font(.caption.weight(.semibold))
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain).macHoverFeedback().accessibilityHint("Opens this mission")
            }
            LazyVGrid(columns:[GridItem(.adaptive(minimum:Self.tileWidth),spacing:8)],spacing:8) {
                ForEach(items) { badge in
                    Button { selectedBadge = badge } label: {
                        VStack(spacing:3) {
                            SpaceBadgeSeal(badge:badge,size:76,phase:badge.unlocked ? reveal : 0)
                            Text(badge.title).font(.caption.weight(.semibold))
                                .multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
                            Text(badge.unlocked ? String(localized: "badge.status.earned", defaultValue: "Earned", bundle: .app) : String(localized: "Locked", bundle: .app))
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth:.infinity,minHeight:124).padding(.horizontal,4).padding(.vertical,6)
                        .background(badge.unlocked ? tier.tint.opacity(0.08) : palette.surface,
                                    in:RoundedRectangle(cornerRadius:14))
                        .overlay(RoundedRectangle(cornerRadius:14).strokeBorder(tier.tint.opacity(badge.unlocked ? 0.25 : 0.08)))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.pressable).buttonPressHaptic(false)
                    .accessibilityLabel("\(badge.title), \(tier.title)")
                    .accessibilityValue(badge.unlocked ? String(localized: "badge.status.earned", defaultValue: "Earned", bundle: .app) : badge.requirement)
                }
            }
            .id(tier)
        }
        // The Mac page's other cards keep 16 points; the titles line up down the page.
        #if os(macOS)
        .padding(16).card(palette)
        #else
        .padding(14).card(palette)
        #endif
        .hapticFeedback(.selection,trigger:tier)
        .hapticFeedback(.selection,trigger:selectedBadge?.id) { _,new in new != nil }
        .celebrationBlocked(by: selectedBadge != nil)
        .sheet(item:$selectedBadge) { selected in
            InsightsBadgeDetail(badge:badges.first { $0.id == selected.id } ?? selected)
                .macSheetFrame(width: 480, height: 560)
        }
        #if DEBUG
        // Review fixture: `--badge-tier N` opens a tier, `--badge-detail earned|locked`
        // opens the first such mission of it.
        .onAppear {
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "--badge-tier"), args.indices.contains(i + 1),
               let wanted = Int(args[i + 1]).flatMap(BadgeTier.init(rawValue:)) { tier = wanted }
            if let i = args.firstIndex(of: "--badge-detail"), args.indices.contains(i + 1) {
                selectedBadge = items.first { $0.unlocked == (args[i + 1] != "locked") }
            }
        }
        #endif
        .task(id:tier) {
            var reset = Transaction()
            reset.disablesAnimations = true
            withTransaction(reset) { reveal = 0 }
            guard !reduceMotion, !ProcessInfo.processInfo.isLowPowerModeEnabled else { return }
            // Let the reset reach the display before starting another reveal.
            do { try await Task.sleep(for: .milliseconds(30)) } catch { return }
            withAnimation(.easeInOut(duration:1.8)) { reveal = 1 }
        }
    }

    private var tabs: some View {
        ForEach(BadgeTier.allCases) { item in
            Button { tier = item } label: {
                VStack(spacing:5) {
                    TierMedal(tier:item,dimmed:item != tier,phase:item == tier ? reveal : 0)
                        .frame(width:44,height:44)
                    Text(item.title).font(.system(size:11,weight:.semibold))
                        .lineLimit(1).minimumScaleFactor(0.75)
                    Capsule().fill(item == tier ? item.tint : .clear).frame(height:2)
                }
                .frame(maxWidth:.infinity).padding(.vertical,4)
                .background(item == tier ? item.tint.opacity(0.09) : .clear,in:RoundedRectangle(cornerRadius:10))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).macHoverFeedback().accessibilityLabel("\(item.title), tier \(item.rawValue)")
            .accessibilityAddTraits(item == tier ? .isSelected : [])
            .accessibilityIdentifier("badges.tier.\(item.rawValue)")
        }
    }

    // On the theme's own surface, lit in the tier's colour, so it belongs to
    // light themes as well as dark ones instead of being a fixed black block.
    private var tierHeader: some View {
        let light = palette.colorScheme == .light
        return HStack(spacing:14) {
            TierMedal(tier:tier,phase:reveal).frame(width:94,height:94)
            VStack(alignment:.leading,spacing:7) {
                Text(tier.title).font(.title2.bold()).foregroundStyle(light ? Color.primary : tier.tint)
                Text(tier.caption).font(.caption).foregroundStyle(.secondary)
                ProgressView(value:Double(items.filter(\.unlocked).count),total:Double(max(1,items.count))).accentBar(tier.tint)
                Text("\(items.filter(\.unlocked).count) of \(items.count) earned")
                    .font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
            }
            Spacer(minLength:0)
        }
        .padding(12).frame(maxWidth:.infinity,alignment:.leading)
        .background {
            let card = RoundedRectangle(cornerRadius:18)
            card.fill(palette.surface)
                .overlay { card.fill(RadialGradient(colors:[tier.tint.opacity(light ? 0.3 : 0.2), .clear],
                                                    center:.leading, startRadius:10, endRadius:280)) }
        }
        .overlay(RoundedRectangle(cornerRadius:18).strokeBorder(tier.tint.opacity(0.3)))
    }
}

@MainActor
private struct InsightsBadgeDetail: View {
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let badge: InsightsBadge
    @State private var reveal = 0.0
    @State private var replay = 0
    @State private var medalVisible = true
    /// Mac: the sheet is as tall as the mission it shows.
    @State private var contentHeight: CGFloat = 420
    var body: some View {
        NavigationStack {
            GeometryReader { viewport in
                ScrollView {
                    VStack(alignment:.center,spacing:12) {
                        SpaceBadgeSeal(badge:badge,size:184,phase:reveal,preview:true,continuous:true,motionVisible:medalVisible)
                            .background {
                                GeometryReader { medal in
                                    Color.clear.onChange(of: medal.frame(in: .named("medalDetailViewport")), initial: true) { _, frame in
                                        medalVisible = frame.maxY > 0 && frame.minY < viewport.size.height
                                    }
                                }
                            }
                            .padding(.vertical,14)
                            .frame(maxWidth:.infinity)
                            // A stage lit in the tier's colour, on the sheet's own surface,
                            // rather than a flat panel of a different dark.
                            .background {
                                let stage = RoundedRectangle(cornerRadius: 22, style: .continuous)
                                stage.fill(palette.surface)
                                    .overlay {
                                        stage.fill(RadialGradient(colors: [badge.tier.tint.opacity(badge.unlocked ? 0.26 : 0.1), .clear],
                                                                  center: .center, startRadius: 20, endRadius: 190))
                                    }
                                    .overlay { stage.stroke(badge.tier.tint.opacity(0.18), lineWidth: 1) }
                            }
                        Text("\(badge.tier.title) / \(badge.mission.title)")
                            .font(.caption.weight(.semibold))
                            #if os(macOS)
                            // The tier's pale metals do not read as text on a light sheet.
                            .foregroundStyle(palette.colorScheme == .light ? AnyShapeStyle(.secondary) : AnyShapeStyle(badge.tier.tint))
                            #else
                            .foregroundStyle(badge.tier.tint)
                            #endif
                        Text(badge.title).font(.title2.bold()).multilineTextAlignment(.center)
                        Text(badge.requirement).multilineTextAlignment(.center)
                        Text(badge.progress).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                        Label(badge.unlocked ? "Mission complete" : "Earn it through your real-world progress",
                              systemImage:badge.unlocked ? "checkmark.circle" : "lock")
                            .font(.caption).foregroundStyle(.secondary)
                        if !reduceMotion {
                            Button("Replay effect") { replay += 1 }.font(.subheadline.weight(.semibold)).frame(minHeight:44)
                        }
                        if badge.id.hasPrefix("collection") || badge.id.hasPrefix("home") || badge.id.hasPrefix("outfits") {
                            Text("Different purchases count. Free gifts don’t. No extra coins or XP.")
                                .font(.caption2).foregroundStyle(.secondary)
                        } else if ["streak","weekstreak","monthstreak"].contains(badge.id) {
                            Text("Locks again when your current streak ends.").font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    #if os(macOS)
                    .frame(maxWidth: .infinity)
                    .sheetPagePadding()
                    #else
                    .padding(20)
                    #endif
                    .macMeasuredHeight($contentHeight)
                }
                .coordinateSpace(name: "medalDetailViewport")
            }
            .background(palette.background)
            .sheetBars(Text("Mission")) { Button("Done") { dismiss() } }
        }
        .macSheetFitting(width: 480, contentHeight: contentHeight)
        .tint(badge.tier.tint).fontDesign(palette.fontDesign).presentationDetents([.large])
        .task(id:replay) {
            var reset = Transaction()
            reset.disablesAnimations = true
            withTransaction(reset) { reveal = 0 }
            guard !reduceMotion, !ProcessInfo.processInfo.isLowPowerModeEnabled else { return }
            // Let the reset reach the display before starting another reveal.
            do { try await Task.sleep(for: .milliseconds(30)) } catch { return }
            withAnimation(.easeInOut(duration:1.8)) { reveal = 1 }
        }
    }
}
