import SwiftUI

@MainActor
struct InsightsHeatmapView: View {
    @Environment(\.palette) private var palette
    let daily: [Date: TimeInterval]
    let earnings: [Date: Double]
    let currencyCode: String
    let now: Date

    @AppStorage("Clockin.InsightsHeatmapDayRange") private var range = 12
    @AppStorage("Clockin.InsightsHeatmapGrouping") private var grouping: InsightsGrouping = .day
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedDay: Date?

    private var calendar: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = 2
        return calendar
    }

    @State private var selectionFeedback = HapticSignal()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("WORK HEATMAP").inCard()
            Picker("Heatmap grouping", selection: $grouping.hapticSelection($selectionFeedback)) {
                ForEach(InsightsGrouping.allCases, id: \.self) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
            }
            .pickerStyle(.segmented).labelsHidden()
            Group {
                if grouping == .day {
                    dayContent
                } else {
                    InsightsAggregateHeatmapView(periods: InsightsPeriods.buckets(daily: daily, earnings: earnings,
                        grouping: grouping, now: now, calendar: calendar), grouping: grouping, currencyCode: currencyCode)
                        .id(grouping)
                }
            }
            // Gorunum degisince icerik kesilip yenisi aniden belirmesin;
            // kisa bir solma, hangi modda oldugunu goz kaybetmeden gosterir.
            .transition(.opacity)
            .animation(reduceMotion ? nil : .smooth(duration: 0.28), value: grouping)
        }
        .hapticFeedback(selectionFeedback)
        .padding(16).card(palette)
        .transaction { if reduceMotion { $0.animation = nil } }
    }

    private var dayContent: some View {
        let today = calendar.startOfDay(for: now)
        let weeks = InsightsPeriods.dayWeeks(daily: daily, now: now, range: range, calendar: calendar)
        let selected = selectedDay ?? today

        return VStack(alignment: .leading, spacing: 12) {
            Picker("Heatmap range", selection: $range.hapticSelection($selectionFeedback)) {
                Text("4 weeks").tag(4)
                Text("12 weeks").tag(12)
                Text("All").tag(0)
            }
            .pickerStyle(.segmented).labelsHidden()
            #if os(macOS)
            Text("Each square is a day. Scroll across and click a day for details.")
                .font(.caption).foregroundStyle(.secondary)
            #else
            Text("Each square is a day. Swipe across and tap a day for details.")
                .font(.caption).foregroundStyle(.secondary)
            #endif
            ScrollViewReader { proxy in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Button(String(localized: "heatmap.jump.start", defaultValue: "Start", bundle: .app)) {
                            if let first = weeks.first { proxy.scrollTo(first, anchor: .leading) }
                        }
                        Spacer()
                        Button("Today") {
                            selectedDay = today
                            if let last = weeks.last { proxy.scrollTo(last, anchor: .trailing) }
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                    #if os(macOS)
                    .controlSize(.small)
                    #else
                    .frame(minHeight: 44)
                    #endif
                    HStack(alignment: .top, spacing: 4) {
                        VStack(spacing: 0) {
                            // Genislik verilmezse bos alan yatayda yayilip satirin
                            // yarisini kapliyor, izgara sag yariya sikisiyordu.
                            Color.clear.frame(width: 30, height: 36)
                            ForEach(0..<7, id: \.self) { index in
                                Text(weekdayLabel(index))
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 30, height: 44)
                            }
                        }
                        .accessibilityHidden(true)
                        ScrollView(.horizontal) {
                            LazyHStack(alignment: .top, spacing: 0) {
                                ForEach(weeks, id: \.self) { week in
                                    VStack(spacing: 0) {
                                        // The grid is fixed in size, so its labels are too; scaled
                                        // text only turned into "1…" in a 44-point column.
                                        Text(week.formatted(.dateTime.locale(AppLanguage.formatLocale).month(.abbreviated).day()))
                                            .font(.system(size: 11))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(2).minimumScaleFactor(0.8)
                                            .frame(width: 44, height: 36)
                                            .multilineTextAlignment(.center)
                                        ForEach(0..<7, id: \.self) { offset in
                                            if let day = calendar.date(byAdding: .day, value: offset, to: week) {
                                                dayCell(day, today: today, selected: selected)
                                            }
                                        }
                                    }
                                    .id(week)
                                }
                            }
                            .padding(.bottom, 8)
                        }
                        .frame(height: 352)
                        #if os(macOS)
                        // At rest the first week stands clear of the fade on the left.
                        .contentMargins(.leading, 12, for: .scrollContent)
                        .modifier(MacPeriodNavigation(capturesScroll: false) { direction in
                            guard let next = calendar.date(byAdding: .day, value: direction, to: selected),
                                  next <= today, next >= (weeks.first ?? today) else { return }
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) {
                                selectedDay = next
                                if let week = weeks.last(where: { $0 <= next }) { proxy.scrollTo(week, anchor: .center) }
                            }
                        })
                        #endif
                        // A week cut by the edge fades out beside the weekday
                        // labels instead of showing half a date.
                        .mask {
                            HStack(spacing: 0) {
                                LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing)
                                    .frame(width: 12)
                                Color.black
                            }
                        }
                        #if os(macOS)
                        .modifier(MacChartFocusRing())
                        #endif
                    }
                }
                .onAppear {
                    if let last = weeks.last { proxy.scrollTo(last, anchor: .trailing) }
                }
                .onChange(of: range) { _, _ in
                    selectedDay = nil
                    if let last = weeks.last { proxy.scrollTo(last, anchor: .trailing) }
                }
            }
            HStack(spacing: 5) {
                Text("0h")
                ForEach(0..<5, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 3)
                        .fill(heatColor(hours: [0, 0.5, 2, 4, 8][index]))
                        .frame(width: 16, height: 16)
                        .accessibilityHidden(true)
                }
                Text("8h+")
            }
            .font(.caption).foregroundStyle(.secondary)
            Divider()
            VStack(alignment: .leading, spacing: 5) {
                Text(selected.formatted(.dateTime.locale(AppLanguage.formatLocale).weekday(.wide).month(.wide).day().year()))
                    .font(.subheadline.weight(.semibold))
                Text("\(DurationText.compact(daily[selected, default: 0])) • \(earnings[selected, default: 0].money(code: currencyCode))")
                    .font(.subheadline).monospacedDigit().foregroundStyle(palette.accent)
                    .contentTransition(.numericText())
                    .animation(reduceMotion ? nil : .snappy, value: selected)
                if daily[selected, default: 0] == 0 {
                    Text("No time logged on this day.").font(.caption).foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)
        }
        .hapticFeedback(.selection, trigger: selectedDay) { _, new in new != nil }
    }

    private func dayCell(_ day: Date, today: Date, selected: Date) -> some View {
        let duration = daily[day, default: 0]
        #if os(macOS)
        let tooltip = [day.formatted(.dateTime.locale(AppLanguage.formatLocale).day().month()),
                       DurationText.compact(duration), earnings[day, default: 0].money(code: currencyCode)].joined(separator: " · ")
        #endif
        return Button { selectedDay = day } label: {
            RoundedRectangle(cornerRadius: 6)
                .fill(day > today ? Color.clear : heatColor(hours: duration / 3600))
                .frame(width: 34, height: 34)
                .overlay {
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(day == selected ? palette.accent : palette.surfaceStroke,
                                lineWidth: day == selected ? 2 : 1)
                }
                .overlay {
                    if day == today {
                        Circle().fill(palette.actionForeground).frame(width: 5, height: 5)
                    }
                }
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .buttonPressHaptic(false)
        #if os(macOS)
        .help(tooltip)
        #endif
        .disabled(day > today)
        .opacity(day > today ? 0 : 1)
        .accessibilityHidden(day > today)
        .accessibilityLabel(day.formatted(.dateTime.locale(AppLanguage.formatLocale).weekday(.wide).month(.wide).day().year()))
        .accessibilityValue("\(DurationText.compact(duration)), \(earnings[day, default: 0].money(code: currencyCode))\(day == selected ? ", " + String(localized: "selected", bundle: .app) : "")")
        .accessibilityHint("Shows daily details below the grid")
    }

    private func heatColor(hours: Double) -> Color {
        hours > 0 ? palette.accent.opacity(InsightsPeriods.heatIntensity(hours)) : palette.surfaceStroke
    }

    private func weekdayLabel(_ index: Int) -> String {
        let symbols = AppLanguage.calendar.shortWeekdaySymbols
        return symbols[(index + 1) % 7]
    }

}
