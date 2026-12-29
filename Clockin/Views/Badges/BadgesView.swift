import SwiftUI

/// Seviye, seriler ve rozetler.
///
/// Once Insights'in icindeydi. Insights hedefler, isi haritasi, ritim ve
/// raporlarla zaten uzun bir sayfaydi; kirk alti rozet de eklenince
/// kaydirmak zorlasti. Alttaki Ayarlar sekmesi Bugun ekranina tasininca bos
/// kalan yere ilerleme kendi sekmesiyle geldi.
@MainActor
struct BadgesView: View {
    @EnvironmentObject private var store: ClockStore
    @ObservedObject private var celebrations = CelebrationCenter.shared
    @Environment(\.palette) private var palette

    @State private var showCompanion = false
    @State private var showRanks = false
    #if os(macOS)
    @State private var levelExpanded = false
    #endif

    var body: some View {
        Group {
            Group {
                if let stats = celebrations.snapshot {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            InsightsBadgesView(badges: stats.badges)
                            #if os(macOS)
                            levelSection(stats)
                            companionRow
                            #else
                            DisclosureGroup("Level & XP") { levelCard(stats) }
                            companionSection(totalHours: stats.totalDuration / 3600)
                            #endif
                        }
                        .padding(16)
                    .macPageColumn()
                    }
                    .macTabBarClearance()
        .scrollBounceBehavior(.basedOnSize)
                }
            }
            .background(palette.background)
        }
        .sheet(isPresented: $showCompanion) { CompanionView().macSheetFrame() }
        .sheet(isPresented: $showRanks) {
            LevelBadgeGallery(currentLevel: celebrations.snapshot?.level ?? 1, xp: celebrations.snapshot?.xp ?? 0)
                .macSheetFrame()
        }
        .celebrationBlocked(by: showCompanion || showRanks)
        #if DEBUG
        // Review fixture: `--badges-sheet ranks|companion` opens a sheet of this page.
        .onAppear {
            let args = ProcessInfo.processInfo.arguments
            #if os(macOS)
            // `--badges-level` opens the Level & XP card.
            if args.contains("--badges-level") { levelExpanded = true }
            #endif
            guard let i = args.firstIndex(of: "--badges-sheet"), args.indices.contains(i + 1) else { return }
            if args[i + 1] == "ranks" { showRanks = true }
            if args[i + 1] == "companion" { showCompanion = true }
        }
        #endif
        .tint(palette.accent)
        .fontDesign(palette.fontDesign)
    }

    #if os(macOS)
    /// The page's three cards share one header: a title on the left, what the
    /// card holds on the right. Level & XP opens in place from its whole row.
    private func levelSection(_ stats: InsightsSnapshot) -> some View {
        DisclosureGroup(isExpanded: $levelExpanded) {
            levelDetails(stats).padding(.top, 14)
        } label: {
            HStack(alignment: .firstTextBaseline) {
                Text("Level & XP").font(.title3.bold())
                Spacer(minLength: 12)
                if !levelExpanded {
                    Text("Level \(stats.level)").fontWeight(.semibold).foregroundStyle(palette.accent)
                    Text("\(stats.xp.formatted(.number.locale(AppLanguage.formatLocale))) XP")
                        .foregroundStyle(.secondary)
                }
            }
            .font(.subheadline).monospacedDigit().lineLimit(1)
        }
        .rowDisclosure()
        .padding(16).card(palette)
        .accessibilityIdentifier("badges.level")
    }

    /// One row that opens Companion, like Today's companion card, instead of a
    /// card holding a single page-wide button.
    private var companionRow: some View {
        Button { showCompanion = true } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Companion").font(.title3.bold())
                    Text("Outfits, coins and home").font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 12)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .card(palette)
        .accessibilityIdentifier("badges.companion")
    }
    #else
    private func companionSection(totalHours: Double) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("COMPANION")
            Button { showCompanion = true } label: {
                Label("Outfits, coins and home", systemImage: "tshirt.fill")
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }

        }
        .padding(16).card(palette)
    }

    private func levelCard(_ stats: InsightsSnapshot) -> some View {
        levelDetails(stats).padding(16).card(palette)
    }
    #endif

    private func levelDetails(_ stats: InsightsSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            // Kupa bu uygulamada bir sey anlatmiyordu (Bugun ekranindan da
            // kaldirilmisti); sekmenin ikonu olan rozet kullaniliyor.
            Label("Level \(stats.level)", systemImage: "rosette")
                .contentTransition(.numericText())
                .font(.title2.bold())
                .foregroundStyle(palette.accent)
            Text("\(stats.xp.formatted(.number.locale(AppLanguage.formatLocale))) XP")
                .font(.headline).monospacedDigit()
                .contentTransition(.numericText())
            PrestigeProgressBar(level: stats.level, progress: LevelPrestige.progress(xp: stats.xp), active: !showCompanion && !showRanks)
                .accessibilityLabel("Progress to next level")
            Text("\(500 - stats.xp % 500) XP to level \(stats.level + 1)")
                .font(.subheadline).foregroundStyle(.secondary)
            Text("\(LevelPrestige(level: stats.level).name) · Next rank at level \(LevelPrestige(level: stats.level).nextUnlock)")
                .font(.caption).foregroundStyle(.secondary)
            Button { showRanks = true } label: {
                HStack {
                    Label("Level badges", systemImage: "square.grid.2x2")
                    Spacer()
                    #if os(macOS)
                    Text("View all").font(.caption).foregroundStyle(.secondary)
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    #else
                    Text("View all").font(.caption)
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                    #endif
                }
                #if os(macOS)
                // A row like the next mission above, not a page-wide bordered button.
                .frame(minHeight: 32).contentShape(Rectangle())
                #else
                .frame(minHeight: 44)
                #endif
            }
            #if os(macOS)
            .buttonStyle(.plain).macHoverFeedback()
            #endif
            .accessibilityIdentifier("badges.levelGallery")
            Divider()
            metric("Current streak", value: String(localized: "\(stats.currentStreak) days", bundle: .app))
            metric("Longest streak", value: String(localized: "\(stats.longestStreak) days", bundle: .app))
            DisclosureGroup("How XP works") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("100 XP per hour: \(stats.baseXP.formatted(.number.locale(AppLanguage.formatLocale))) XP")
                    Text("Streaks: +\(stats.streakXP.formatted(.number.locale(AppLanguage.formatLocale))) XP")
                    Text("Streak bonuses add up: 3 days +100, 7 +250, 14 +500, 30 +1,000 and 60 +2,000 XP.")
                    Text("Personal goals do not add XP.")
                }
                .font(.footnote).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 8)
            }
            .rowDisclosure()
            .font(.subheadline)
            if let running = store.running {
                Label(running.isPaused ? "Includes paused session" : "Includes running session • updates every minute",
                      systemImage: running.isPaused ? "pause.circle" : "clock")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func metric(_ title: LocalizedStringKey, value: String) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).foregroundStyle(.secondary)
                Spacer(minLength: 12)
                Text(value).fontWeight(.semibold).monospacedDigit()
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(title).foregroundStyle(.secondary)
                Text(value).fontWeight(.semibold).monospacedDigit()
            }
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }
}
