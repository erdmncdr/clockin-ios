import SwiftUI
import CoreTransferable
import UniformTypeIdentifiers
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// One page as a PNG file named after its page, so three pages do not
/// arrive as three files with one name.
private struct StatsPNG: Transferable {
    let page: StatsSharePage
    let data: Data
    let url: URL
    let image: CGImage
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .png) { SentTransferredFile($0.url) }
        DataRepresentation(exportedContentType: .png) { $0.data }
    }
    var preview: Image { Image(decorative: image, scale: ShareImageRenderer.scale) }
}

struct StatsShareSnapshot: Identifiable {
    let id = UUID()
    let date: Date
    let level: Int
    let values: [StatsShareField: String]

    @MainActor
    init(store: ClockStore, dailyGoal: Double, monthlyGoal: Double) {
        let now = Date()
        let stats = InsightsSnapshot(store: store, now: now, dailyGoal: dailyGoal, monthlyGoal: monthlyGoal)
        date = now
        level = stats.level
        var fields: [StatsShareField: String] = [
            .time: DurationText.compact(stats.totalDuration),
            .earnings: stats.totalEarnings.money(code: store.currencyCode),
            .sessions: "\(stats.sessionCount)", .activeDays: "\(stats.daily.count)",
            .streak: String(localized: "\(stats.currentStreak) days", bundle: .app), .longestStreak: String(localized: "\(stats.longestStreak) days", bundle: .app),
            .badges: "\(stats.badges.filter(\.unlocked).count)", .xp: stats.xp.formatted(.number.locale(AppLanguage.formatLocale)), .level: "\(stats.level)",
            .fullDays: "\(stats.fullDays)", .longDays: "\(stats.longDays)",
            .bigMonths: "\(stats.bigMonths)", .momentum: String(format: "%+.0f%%", stats.monthTrend * 100),
            .weekday: stats.bestWeekday.map { AppLanguage.calendar.weekdaySymbols[$0 - 1] } ?? String(localized: "No sessions", bundle: .app),
            .hour: stats.bestStartHour.map { String(format: "%02d:00", $0) } ?? String(localized: "No sessions", bundle: .app)
        ]
        if let day = stats.bestDay {
            fields[.bestDay] = day.formatted(.dateTime.locale(AppLanguage.formatLocale).month(.abbreviated).day())
            fields[.bestDayDuration] = DurationText.compact(stats.bestDayDuration)
        }
        values = fields
    }

    /// Given values, for checks and review fixtures.
    init(date: Date, level: Int, values: [StatsShareField: String]) {
        self.date = date
        self.level = level
        self.values = values
    }
}

/// Share from Insights: the stats as pictures in the look of the level-up
/// card, the picture large on the screen, one page or all three.
@MainActor
struct ShareStatsView: View {
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let snapshot: StatsShareSnapshot
    @State private var privacy: StatsSharePrivacy = .publicStats
    @State private var page: StatsSharePage = .overview
    @State private var mode: StatsShareMode = .all
    @State private var pages: [StatsPNG] = []
    @State private var status: String?
    @State private var selectionFeedback = HapticSignal()

    private var allPages: Binding<Bool> {
        Binding(get: { mode == .all }, set: { mode = $0 ? .all : .current })
    }
    private var shown: StatsPNG? { pages.first { $0.page == page } ?? pages.first }

    var body: some View {
        NavigationStack {
            ScrollView {
                #if os(macOS)
                // The Mac has the width: picture on the left, choices beside it.
                HStack(alignment: .top, spacing: 20) {
                    picture(maxHeight: 496).frame(width: 279, height: 496)
                    VStack(spacing: 16) { options; actions }.frame(maxWidth: .infinity)
                }.sheetPagePadding()
                #else
                VStack(spacing: 16) { picture(maxHeight: 440); options; actions }.padding(16)
                #endif
            }
            .background(palette.background)
            .sheetBars(Text("Share stats")) { Button("Done") { dismiss() } }
        }
        #if os(macOS)
        // The sheet takes this size instead of the system's form size, so the
        // picture fits beside the choices. The height is the picture plus its
        // margins; the caller's frame follows it, so no strip of sheet
        // background shows under the page.
        .frame(width: 680, height: 634)
        .macPreferredSheetSize(width: 680, height: 634)
        .modifier(FittedSheet())
        #endif
        .hapticFeedback(selectionFeedback)
        .tint(palette.accent).fontDesign(palette.fontDesign)
        .preferredColorScheme(palette.colorScheme)
        .onAppear(perform: render)
        .onChange(of: privacy) { render() }
        .onChange(of: page) { render() }
        .onChange(of: mode) { render() }
        .transaction { if reduceMotion { $0.animation = nil } }
    }

    @ViewBuilder
    private func picture(maxHeight: CGFloat) -> some View {
        if let shown {
            shown.preview.resizable().scaledToFit()
                .frame(maxHeight: maxHeight)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .sharePictureShadow()
                .accessibilityLabel("Stats image preview")
                .accessibilityValue(previewDescription)
        }
    }

    private var options: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Page", selection: $page.hapticSelection($selectionFeedback)) {
                ForEach(StatsSharePage.allCases) { Text($0.title).tag($0) }
            }.pickerStyle(.segmented).labelsHidden().accessibilityLabel("Preview page")
            Picker("Privacy", selection: $privacy.hapticSelection($selectionFeedback)) {
                ForEach(StatsSharePrivacy.allCases) { Text($0.title).tag($0) }
            }.pickerStyle(.segmented).labelsHidden().accessibilityLabel("Stats privacy")
            Text("Private hides headline time, earnings and best-day duration. XP, level, streaks and rhythm remain visible. It is not anonymization.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Toggle("Share all three pages", isOn: allPages.hapticSelection($selectionFeedback))
                .font(.subheadline)
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).card(palette)
    }

    @ViewBuilder
    private var actions: some View {
        if let shown {
            if mode == .all {
                ShareLink(items: pages, preview: { SharePreview($0.page.title, image: $0.preview) }) {
                    Label("Share images", systemImage: "square.and.arrow.up")
                }.buttonStyle(PrimaryActionButtonStyle(palette: palette))
            } else {
                ShareLink(item: shown, preview: SharePreview(shown.page.title, image: shown.preview)) {
                    Label("Share image", systemImage: "square.and.arrow.up")
                }.buttonStyle(PrimaryActionButtonStyle(palette: palette))
            }
            Button {
                #if canImport(UIKit)
                UIPasteboard.general.setData(shown.data, forPasteboardType: UTType.png.identifier)
                #else
                NSPasteboard.general.clearContents()
                guard NSPasteboard.general.setData(shown.data, forType: .png) else {
                    status = String(localized: "Could not copy image. Please try again.", bundle: .app)
                    return
                }
                #endif
                status = String(localized: "PNG copied to clipboard.", bundle: .app)
            } label: { Label("Copy image", systemImage: "doc.on.doc") }
            #if os(macOS)
            .buttonStyle(SecondaryActionButtonStyle(palette: palette))
            #else
            .buttonStyle(.bordered)
            #endif
        } else {
            Button("Retry image rendering", action: render)
        }
        if let status {
            Text(status).font(.footnote).foregroundStyle(.secondary)
        }
    }

    private var previewDescription: String {
        page.title + ": " + StatsShareFields.rows(page: page, privacy: privacy, values: snapshot.values)
            .map { "\($0.field.title): \($0.value)" }.joined(separator: ", ")
    }

    // One moment for every page, so the preview and the files agree.
    private func render() {
        status = nil
        var rendered: [StatsPNG] = []
        for selected in mode.pages(current: page) {
            guard let result = ShareImageRenderer.render(StatsShareCard(snapshot: snapshot, privacy: privacy, page: selected)),
                  let url = ShareImageRenderer.file(named: "Clockin-\(selected.rawValue.lowercased()).png", png: result.png) else {
                pages = []
                status = String(localized: "Could not create image. Please try again.", bundle: .app)
                return
            }
            rendered.append(StatsPNG(page: selected, data: result.png, url: url, image: result.image))
        }
        pages = rendered
    }
}

#if os(macOS)
private struct FittedSheet: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 15.0, *) { content.presentationSizing(.fitted) } else { content }
    }
}
#endif

/// A stats page in the look of the level-up card: the rank's backdrop and
/// colours, the title on a banner rule, the figures in one panel.
struct StatsShareCard: View {
    let snapshot: StatsShareSnapshot
    let privacy: StatsSharePrivacy
    let page: StatsSharePage
    private var style: LevelPrestige { .init(level: snapshot.level) }
    private var rows: [StatsShareRow] { StatsShareFields.rows(page: page, privacy: privacy, values: snapshot.values) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                PrestigeInsignia(style: style).frame(width: 19, height: 22)
                Text(style.name).font(.system(.subheadline, design: .rounded, weight: .semibold)).foregroundStyle(.white)
                Spacer(minLength: 8)
                Text(verbatim: "LV \(snapshot.level)")
                    .font(.system(.subheadline, design: .rounded, weight: .bold)).foregroundStyle(style.highlight.opacity(0.9))
            }
            .padding(.horizontal, 28).padding(.top, 26)
            Spacer(minLength: 0)
            banner.padding(.horizontal, 24)
            Text(snapshot.date.formatted(.dateTime.locale(AppLanguage.formatLocale).month(.wide).day().year()))
                .font(.caption).foregroundStyle(.white.opacity(0.55))
                .padding(.top, 10)
            panel.padding(.horizontal, 28).padding(.top, 26)
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: "CLOCKIN").font(.system(size: 12, weight: .black)).tracking(3).foregroundStyle(.white.opacity(0.85))
                Spacer()
                Text(verbatim: "\((StatsSharePage.allCases.firstIndex(of: page) ?? 0) + 1) / 3")
                    .font(.system(.caption, design: .rounded, weight: .semibold)).monospacedDigit()
                    .foregroundStyle(.white.opacity(0.45))
                Text(privacy.title).font(.caption.weight(.semibold)).foregroundStyle(style.highlight.opacity(0.85))
                    .padding(.leading, 10)
            }
            .padding(.horizontal, 28).padding(.bottom, 24)
        }
        .frame(width: 360, height: 640)
        .background { LevelUpBackdrop(stage: style.stage).equatable() }
        .clipped()
        .environment(\.colorScheme, .dark)
    }

    private var banner: some View {
        HStack(spacing: 12) {
            LevelUpRule(style: style, leading: true).frame(maxWidth: 48)
            Text(title)
                .font(.system(size: 22, weight: .heavy).width(.expanded))
                .tracking(1.2)
                .lineLimit(2)
                .minimumScaleFactor(0.5)
                .multilineTextAlignment(.center)
                .foregroundStyle(LinearGradient(colors: [.white, style.highlight, style.tint], startPoint: .top, endPoint: .bottom))
                .shadow(color: .black.opacity(0.6), radius: 0, y: 2)
                .shadow(color: style.tint.opacity(0.5), radius: 12)
                .layoutPriority(1)
            LevelUpRule(style: style, leading: false).frame(maxWidth: 48)
        }
    }

    private var panel: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 { Rectangle().fill(style.highlight.opacity(0.14)).frame(height: 1) }
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(row.field.title).font(.footnote).foregroundStyle(.white.opacity(0.62))
                    Spacer(minLength: 0)
                    Text(row.value).font(.system(.body, design: .rounded, weight: .semibold)).foregroundStyle(.white)
                        .lineLimit(1).minimumScaleFactor(0.6)
                }
                .padding(.vertical, 12)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 4)
        .background { LevelUpPanel(style: style, glow: 0) }
        // Seven rows must not be squeezed by the spacers above and below.
        .fixedSize(horizontal: false, vertical: true)
    }

    private var title: String {
        switch page {
        case .overview: privacy == .publicStats ? String(localized: "FOCUS\nIN NUMBERS", bundle: .app) : String(localized: "FOCUS\nJOURNEY", bundle: .app)
        case .rhythm: String(localized: "RHYTHM\nREPORT", bundle: .app)
        case .milestones: String(localized: "MILESTONES\n& MOMENTUM", bundle: .app)
        }
    }
}

#if DEBUG
/// `--stats-share-render DIR` writes the three public pages and the private
/// overview for a level 450 sample to DIR and quits.
enum StatsShareRenderFixture {
    /// A level 450 sample; `--stats-share-sheet` opens the sheet with it on the Mac.
    static var sample: StatsShareSnapshot {
        let values: [StatsShareField: String] = [
            .time: "2.245 sa", .earnings: "$38.420", .sessions: "1.312", .activeDays: "418", .streak: "23 gün",
            .longestStreak: "61 gün", .badges: "27", .xp: "224.680", .level: "450", .fullDays: "96", .longDays: "31",
            .bigMonths: "9", .momentum: "+12%", .weekday: "Salı", .hour: "09:00", .bestDay: "14 Mar", .bestDayDuration: "12 sa 40 dk",
        ]
        return StatsShareSnapshot(date: Date(timeIntervalSince1970: 1_792_500_000), level: 450, values: values)
    }

    static func runIfRequested() {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "--stats-share-render"), arguments.indices.contains(index + 1) else { return }
        let folder = URL(fileURLWithPath: arguments[index + 1], isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let snapshot = sample
        Task { @MainActor in
            for (page, privacy) in [(StatsSharePage.overview, StatsSharePrivacy.publicStats), (.rhythm, .publicStats), (.milestones, .publicStats), (.overview, .privateStats)] {
                guard let rendered = ShareImageRenderer.render(StatsShareCard(snapshot: snapshot, privacy: privacy, page: page)) else {
                    print("STATS_SHARE ERROR: \(page) \(privacy)"); exit(1)
                }
                let name = "stats-\(page.rawValue.lowercased())-\(privacy == .publicStats ? "public" : "private").png"
                try? rendered.png.write(to: folder.appendingPathComponent(name))
                print("STATS_SHARE \(name) \(rendered.image.width)x\(rendered.image.height)")
            }
            exit(0)
        }
    }
}
#endif
