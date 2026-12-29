import SwiftUI

/// Telefon yatay tutulunca acilan tam ekran sayac. Masada duran telefona
/// uzaktan bakilir: ekranin tamami sayaca ve kazanca ayrilir; bugunun toplami
/// ve kontroller kucuk, kenarlarda durur.
struct DeskModeView: View {
    let onClockOut: (WorkSession) -> Void

    @EnvironmentObject private var store: ClockStore
    @EnvironmentObject private var exchangeRates: ExchangeRateStore
    @Environment(\.palette) private var palette
    @Environment(\.clockinContentActive) private var contentActive
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("Clockin.GoalDailyHours") private var dailyGoalHours = 0.0

    @AppStorage(WardrobeState.deskKey) private var showHome = true

    @State private var sessionFeedback = HapticSignal()

    var body: some View {
        ActiveTimeline(interval: store.running?.isPaused == false ? 1 : 60) { now in
            let elapsed = store.running == nil ? 0 : store.elapsed(at: now)
            let todayDuration = store.todayDuration(at: now)
            let todayEarnings = store.todayEarnings(at: now)
            let earned = store.running == nil ? todayEarnings : store.currentEarnings(at: now)

            timerBlock(elapsed: elapsed, earned: earned, day: store.runningDayIfNotToday(at: now))
                #if os(macOS)
                .modifier(MacDeskTimerPanel(fill: panelFill))
                #endif
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // Bugun ve kontroller ayni alt satirda, dugmelerin ortasina hizali.
                .overlay(alignment: .bottom) {
                    HStack(alignment: .center) {
                        todaySummary(duration: todayDuration, earnings: todayEarnings)
                            #if os(macOS)
                            // Iki alt panel ayni yukseklikte ve ayni bicimde.
                            .padding(.horizontal, 22)
                            .frame(height: 56)
                            .background(panelFill, in: Capsule())
                            #endif
                        Spacer(minLength: 16)
                        controls.buttonPressHaptic(false)
                            #if os(macOS)
                            .padding(8)
                            .background(panelFill, in: Capsule())
                            #endif
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
        }
        .overlay(alignment: .topLeading) {
            if !showHome {
                DeskCompanion().frame(width: 72, height: 72)
                    .padding(.leading, 24).padding(.top, 8)
            }
        }
        .background {
            if showHome {
                #if os(macOS)
                GeometryReader { screen in
                    // 3:2 oda ekrani doldurur; pencere ve arkadas guvenli alanda kalir.
                    let size = MacDeskFraming.roomSize(in: screen.size)
                    CompanionHomeView()
                        .frame(width: size.width, height: size.height)
                        .offset(y: -MacDeskFraming.topCrop(in: screen.size))
                        .frame(width: screen.size.width, height: screen.size.height, alignment: .top)
                        .clipped()
                        .overlay { palette.background.opacity(0.12) }
                }
                .allowsHitTesting(false)
                .ignoresSafeArea()
                #else
                // The room keeps its own shape and its edges melt into the
                // screen instead of ending in hard bars. It sits low, so the
                // companion watches the timer from the bottom edge, between
                // today's total and the controls, instead of under the earnings.
                GeometryReader { screen in
                    CompanionHomeView()
                        .aspectRatio(1.5, contentMode: .fit)
                        .opacity(0.3)
                        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.14),
                                                     .init(color: .black, location: 0.86), .init(color: .clear, location: 1)],
                                             startPoint: .leading, endPoint: .trailing))
                        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.2)],
                                             startPoint: .top, endPoint: .bottom))
                        .frame(width: screen.size.width, height: screen.size.height)
                        .offset(y: screen.size.height * 0.25)
                }
                    .overlay {
                        EllipticalGradient(colors: [palette.background.opacity(0.85), palette.background.opacity(0)],
                                           center: .center, startRadiusFraction: 0.05, endRadiusFraction: 0.5)
                            .scaleEffect(x: 1, y: 0.8)
                    }
                    .allowsHitTesting(false)
                    .ignoresSafeArea()
                #endif
            }
        }
        .background { palette.background.ignoresSafeArea() }
        .hapticFeedback(sessionFeedback)
    }

    #if os(macOS)
    /// Oda resminin ustunde bulanik zemin; duz sayfada gri lekeye donusuyordu,
    /// orada diger kartlarin yuzeyi.
    private var panelFill: AnyShapeStyle {
        showHome ? AnyShapeStyle(.regularMaterial) : AnyShapeStyle(palette.surface)
    }
    #endif

    private func timerBlock(elapsed: TimeInterval, earned: Double, day: Date?) -> some View {
        let clock = DurationText.clock(elapsed)
        let earnings = earned.money(code: store.currencyCode)
        return VStack(spacing: 6) {
            HStack(spacing: 7) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
                Text(statusText)
                    .font(.caption.weight(.bold))
                    .tracking(1.3)
                    .foregroundStyle(.secondary)
            }
            RollingNumberText(clock, value: elapsed, font: .system(size: 120, weight: .medium),
                              design: palette.fontDesign,
                              foregroundColor: store.running == nil ? .secondary : .primary)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .foregroundStyle(store.running == nil ? Color.secondary : Color.primary)
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                RollingNumberText(earnings, value: earned, font: .title.weight(.semibold), foregroundColor: palette.accent)
                    .foregroundStyle(palette.accent)
                if store.currencyCode == "USD", let rate = exchangeRates.latestRate {
                    RollingNumberText((earned * rate).money(code: "TRY"), value: earned * rate, font: .title3, foregroundColor: .secondary)
                        .foregroundStyle(.secondary)
                }
            }
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            if let day {
                Label("Counts toward \(day.formatted(.dateTime.locale(AppLanguage.formatLocale).month(.abbreviated).day()))",
                      systemImage: "moon.stars")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(timerAccessibilityLabel(elapsed: elapsed, earned: earned, day: day))
    }

    /// Mac'te ozet oda resminin ustunde durur; ucuncul renk orada okunmuyordu.
    #if os(macOS)
    private static let faint = HierarchicalShapeStyle.secondary
    #else
    private static let faint = HierarchicalShapeStyle.tertiary
    #endif

    /// Bugunun toplami tek satir; hedef varsa altinda ince bir cizgi.
    private func todaySummary(duration: TimeInterval, earnings: Double) -> some View {
        let goal = GoalProgress(worked: duration, hours: dailyGoalHours)
        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Text("TODAY")
                    .font(.caption2.weight(.bold))
                    .tracking(1)
                    .foregroundStyle(Self.faint)
                RollingNumberText(DurationText.compact(duration), value: duration, font: .caption.weight(.semibold),
                                  foregroundColor: .secondary)
                    .foregroundStyle(.secondary)
                RollingNumberText(earnings.money(code: store.currencyCode), value: earnings, font: .caption.weight(.semibold),
                                  foregroundColor: palette.accent.opacity(0.8))
                    .foregroundStyle(palette.accent.opacity(0.8))
                if let goal {
                    Text("/ \(DurationText.compact(goal.target))")
                        .foregroundStyle(Self.faint)
                }
            }
            .font(.caption.weight(.semibold))
            .monospacedDigit()
            if let goal {
                GeometryReader { geometry in
                    Capsule()
                        .fill(palette.surfaceStroke)
                        .overlay(alignment: .leading) {
                            Capsule()
                                .fill(palette.accent)
                                .frame(width: geometry.size.width * goal.fraction)
                        }
                }
                .frame(width: 140, height: 3)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(todayAccessibilityLabel(duration: duration, earnings: earnings, goal: goal))
    }

    @ViewBuilder private var controls: some View {
        if let running = store.running {
            HStack(spacing: 10) {
                #if os(macOS)
                Button(running.isPaused ? "Resume" : "Pause", systemImage: running.isPaused ? "play.fill" : "pause.fill") {
                    running.isPaused ? store.resume() : store.pause()
                    sendSessionFeedback(running.isPaused ? .sessionResumed : .sessionPaused)
                }
                .buttonStyle(SecondaryActionButtonStyle(palette: palette)).fixedSize()
                Button("Clock out", systemImage: "stop.fill") {
                    if let session = store.clockOut() {
                        sendSessionFeedback(.sessionEnded)
                        onClockOut(session)
                    }
                }
                .buttonStyle(DangerActionButtonStyle()).fixedSize()
                #else
                roundButton(systemImage: running.isPaused ? "play.fill" : "pause.fill",
                            label: running.isPaused ? "Resume" : "Pause",
                            foreground: .primary, background: palette.surfaceStroke) {
                    running.isPaused ? store.resume() : store.pause()
                    sendSessionFeedback(running.isPaused ? .sessionResumed : .sessionPaused)
                }
                roundButton(systemImage: "stop.fill", label: "Clock out",
                            foreground: .red, background: .red.opacity(0.18)) {
                    if let session = store.clockOut() {
                        sendSessionFeedback(.sessionEnded)
                        onClockOut(session)
                    }
                }
                #endif
            }
        } else {
            Button {
                store.clockIn()
                sendSessionFeedback(.sessionStarted)
            } label: {
                Label("Clock in", systemImage: "play.fill")
                    .font(.subheadline.weight(.semibold))
                    #if os(iOS)
                    .padding(.horizontal, 16)
                    .frame(height: 40)
                    .foregroundStyle(palette.actionForeground)
                    .background(palette.accent, in: Capsule())
                    #endif
            }
            #if os(macOS)
            .buttonStyle(PrimaryActionButtonStyle(palette: palette)).fixedSize()
            #else
            .buttonStyle(.pressable)
            #endif
        }
    }

    private func roundButton(systemImage: String, label: LocalizedStringKey, foreground: Color, background: Color,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .foregroundStyle(foreground)
                .background(background, in: Circle())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(label)
    }

    private func sendSessionFeedback(_ event: HapticEvent) {
        guard contentActive, scenePhase == .active else { return }
        sessionFeedback.send(event)
    }

    private var statusColor: Color {
        guard let running = store.running else { return .secondary }
        return running.isPaused ? .orange : palette.accent
    }

    private var statusText: String {
        guard let running = store.running else { return String(localized: "READY", bundle: .app) }
        return running.isPaused ? String(localized: "PAUSED", bundle: .app) : String(localized: "WORKING", bundle: .app)
    }

    private func timerAccessibilityLabel(elapsed: TimeInterval, earned: Double, day: Date?) -> String {
        let duration = Duration.seconds(max(0, elapsed)).formatted(
            .units(allowed: [.hours, .minutes, .seconds], width: .wide).locale(AppLanguage.formatLocale)
        )
        let money = earned.money(code: store.currencyCode)
        var label = store.running == nil
            ? String(localized: "Ready. Earned today \(money)", bundle: .app)
            : store.running?.isPaused == true
                ? String(localized: "Paused. Session \(duration), earned \(money)", bundle: .app)
                : String(localized: "Session \(duration), earned \(money)", bundle: .app)
        if store.currencyCode == "USD", let rate = exchangeRates.latestRate {
            label += ", \((earned * rate).money(code: "TRY"))"
        }
        if let day {
            label += ". " + String(localized: "Counts toward \(day.formatted(.dateTime.locale(AppLanguage.formatLocale).month(.abbreviated).day()))", bundle: .app)
        }
        return label
    }

    private func todayAccessibilityLabel(duration: TimeInterval, earnings: Double, goal: GoalProgress?) -> String {
        var label = String(localized: "Today \(DurationText.compact(duration)), \(earnings.money(code: store.currencyCode))", bundle: .app)
        if let goal {
            label += ", " + (goal.isReached ? String(localized: "goal reached", bundle: .app) : String(localized: "\(DurationText.compact(goal.remaining)) to go", bundle: .app))
        }
        return label
    }
}

private struct DeskCompanion: View {
    @EnvironmentObject private var store: ClockStore
    @ObservedObject private var celebrations = CelebrationCenter.shared
    @ObservedObject private var nudges = NudgeController.shared
    @AppStorage("Clockin.MascotEnabled") private var enabled = true
    @AppStorage(NudgePlanner.toneKey) private var tone = NudgeTone.grumpy.rawValue

    var body: some View {
        if enabled {
            ClockinMascotStage(state: celebrations.companionState(
                running: store.running, angry: nudges.mood?.isAngry == true,
                friendly: tone == NudgeTone.friendly.rawValue))
        }
    }
}
