import Charts
import SwiftUI

struct EarningsChartView: View {
    @Environment(\.palette) private var palette
    let snapshot: EarningsSnapshot
    let months: [EarningsMonthBar]
    let range: EarningsRange
    let currencyCode: String
    let hasAnySessions: Bool
    @Binding var showTRY: Bool
    let onPage: (Int) -> Void
    @State private var selectedDate: Date?
    #if os(macOS)
    @State private var hoveredDate: Date?
    @State private var hoverDelivery = MacDeferredValue<Date?>()
    @State private var selectionDelivery = MacDeferredValue<Date?>()
    #endif
    private var inspectionDate: Date? {
        selectedDate
    }
    @ScaledMetric(relativeTo: .caption) private var axisTopPadding = 10.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var converting: Bool { showTRY && currencyCode == "USD" }
    private var chartConverting: Bool { converting && snapshot.hasConvertedDays }
    private var displayCode: String { chartConverting ? "TRY" : currencyCode }
    private var selected: EarningsDay? {
        guard let selectedDate = inspectionDate else { return nil }
        return snapshot.points.first { Calendar.current.isDate($0.day, inSameDayAs: selectedDate) }
    }
    private var chartInterval: DateInterval {
        let interval = snapshot.interval
        let start = range == .all ? (snapshot.points.first?.day ?? Calendar.current.startOfDay(for: interval.end.addingTimeInterval(-1))) : interval.start
        return DateInterval(start: start, end: interval.end)
    }

    @State private var selectionFeedback = HapticSignal()
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // At the largest text sizes the totals stack under the earnings
            // instead of truncating both columns.
            AdaptiveTotalsStack(stacked: typeSize.isAccessibilitySize) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("PERIOD EARNINGS").font(.caption2.weight(.bold)).tracking(CardLabel.tracking).foregroundStyle(.secondary)
                    Text(money(snapshot.money))
                        .font(.title2.bold()).monospacedDigit()
                        .contentTransition(.numericText())
                    if currencyCode == "USD", let converted = snapshot.converted {
                        Text((converting ? snapshot.earned : converted).money(code: converting ? "USD" : "TRY"))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            } trailing: {
                VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 4) {
                    Text(DurationText.compact(snapshot.duration)).font(.headline)
                        .contentTransition(.numericText())
                    Text("\(snapshot.sessions.count) completed").font(.caption)
                        .contentTransition(.numericText())
                    if snapshot.includesActive { Text("+ active session").font(.caption2) }
                }
                .foregroundStyle(.secondary)
            }
            AdaptiveTotalsStack(stacked: typeSize.isAccessibilitySize, alignment: Self.chartTitleAlignment) {
                Text(range == .sixMonths ? "MONTHLY EARNINGS" : "DAILY EARNINGS").font(.caption2.weight(.bold)).tracking(CardLabel.tracking).foregroundStyle(.secondary)
            } trailing: {
                if currencyCode == "USD" {
                    Picker("History currency", selection: $showTRY.hapticSelection($selectionFeedback)) {
                        Text("USD").tag(false)
                        Text("TRY").tag(true)
                    }
                    .pickerStyle(.segmented).labelsHidden()
                    #if os(macOS)
                    .fixedSize()
                    #else
                    .frame(width: 130)
                    #endif
                } else {
                    Text(currencyCode).font(.caption.bold())
                }
            }
            ZStack {
                Group {
                    if snapshot.points.isEmpty {
                        VStack(spacing: 10) {
                            #if os(macOS)
                            Image(systemName: "chart.bar.xaxis")
                                .font(.system(size: 26)).foregroundStyle(.tertiary)
                                .accessibilityHidden(true)
                            #endif
                            Text(hasAnySessions ? "No work in this period." : "No sessions yet. Clock in or add a past entry.")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                            .frame(maxWidth: .infinity, minHeight: Self.emptyHeight)
                            .overlay {
                                ChartInteraction(pageable: range != .all, onTap: { _ in }, onPage: onPage)
                                    .accessibilityHidden(true)
                            }
                    } else {
                        chart
                    }
                }
                .id(EarningsPeriod.PageID(range: range, interval: snapshot.interval))
                .transition(.opacity)
            }
            .clipped()
            #if os(macOS)
            .modifier(MacPeriodNavigation(enabled: range != .all, onPage: onPage))
            .modifier(MacChartFocusRing())
            .accessibilityLabel("Earnings chart")
            .accessibilityHint("Use Left and Right arrow keys to change period.")
            #endif
            if !snapshot.points.isEmpty {
                #if os(iOS)
                if converting { MonthRatesView(months: months) }
                #endif
                if range == .sixMonths, let bar = selectedMonth {
                    Text("\(bar.day.formatted(.dateTime.locale(AppLanguage.formatLocale).month(.wide).year())) · \(DurationText.compact(bar.duration)) · \(money(HistoryAmount(earned: bar.earned, converted: bar.converted)))")
                        .font(.caption).monospacedDigit()
                    if currencyCode == "USD", let converted = bar.converted {
                        Text((converting ? bar.earned : converted).money(code: converting ? "USD" : "TRY")).font(.caption)
                    }
                } else if let point = selected {
                    detail(point)
                } else if let selectedDate = inspectionDate {
                    Text(range == .sixMonths
                        ? "No work in \(selectedDate.formatted(.dateTime.locale(AppLanguage.formatLocale).month(.wide).year()))."
                        : "No work on \(selectedDate.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: AppLanguage.formatLocale))).")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    #if os(macOS)
                    Text(range == .sixMonths ? "Click a month in the chart to inspect it." : "Click a day in the chart to inspect it.")
                        .font(.caption).foregroundStyle(.secondary)
                    #else
                    Text(range == .sixMonths ? "Tap a month in the chart to inspect it." : "Tap a day in the chart to inspect it.")
                        .font(.caption).foregroundStyle(.secondary)
                    #endif
                }
                if range != .month { averages }
                #if os(macOS)
                // After the inspected day and the averages: a clicked day reads
                // right under the chart, and the rates sit with the fine print.
                if converting { MonthRatesView(months: months) }
                #endif
                Text("Overnight sessions count toward their start date. Active work updates every minute.")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
        .hapticFeedback(selectionFeedback)
        // Aralik secimi de animasyonlu; sayfalama transaction'i History'den gelir.
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.22),
                   value: EarningsPeriod.PageID(range: range, interval: snapshot.interval))
        .animation(reduceMotion ? nil : .smooth(duration: 0.35), value: showTRY)
        .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: selectedDate)
        .hapticFeedback(.selection, trigger: selectedDate) { _, new in new != nil }
        #if os(macOS)
        .onChange(of: snapshot.interval) { _, _ in resetInspection() }
        .onChange(of: range) { _, _ in resetInspection() }
        .onChange(of: currencyCode) { _, _ in resetInspection() }
        .onDisappear { resetInspection() }
        #else
        .onChange(of: snapshot.interval) { _, _ in selectedDate = nil }
        .onChange(of: range) { _, _ in selectedDate = nil }
        .onChange(of: currencyCode) { _, _ in selectedDate = nil }
        #endif
    }

    /// Donem ortalamalari. Takvim gunune bolunur, cunku soru "gunde ne kadar"
    /// ve calisilmayan gunler de o sorunun parcasi; calisilan gunlerin
    /// ortalamasi ayrica verilir.
    #if os(macOS)
    private static let averageColumns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 5)
    private static let chartTitleAlignment = VerticalAlignment.center
    // As tall as the chart, so paging past an empty period does not move the page.
    private static let emptyHeight: CGFloat = 190
    private static let macAxisLabels = true
    #else
    private static let macAxisLabels = false
    private static let averageColumns = [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]
    private static let chartTitleAlignment = VerticalAlignment.top
    private static let emptyHeight: CGFloat = 100
    #endif

    private var averages: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("AVERAGES · \(snapshot.calendarDays) CALENDAR DAYS")
                .font(.caption2.weight(.bold)).tracking(CardLabel.tracking)
                .foregroundStyle(.secondary)
            LazyVGrid(columns: Self.averageColumns, spacing: 8) {
                averageChip("Daily", DurationText.compact(snapshot.dailyAverage), money: money(snapshot.money.divided(by: Double(snapshot.calendarDays))))
                averageChip("Weekly", DurationText.compact(snapshot.weeklyAverage), money: money(snapshot.money.divided(by: Double(snapshot.calendarDays) / 7)))
                averageChip("Monthly", DurationText.compact(snapshot.monthlyAverage), money: money(snapshot.money.divided(by: Double(snapshot.calendarDays) / 30.44)))
                averageChip("Active days", "\(snapshot.activeDays)")
                averageChip("Per active day", DurationText.compact(snapshot.activeDayAverage), money: money(snapshot.money.divided(by: Double(max(1, snapshot.activeDays)))))
            }
        }
    }

    private func money(_ amount: HistoryAmount) -> String {
        amount.value(showTRY: converting).money(code: amount.code(currency: currencyCode, showTRY: converting))
    }

    private func averageChip(_ title: LocalizedStringKey, _ value: String, money: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.subheadline.weight(.semibold)).monospacedDigit()
                .contentTransition(.numericText())
            if let money {
                Text(money).font(.caption).monospacedDigit()
                    .contentTransition(.numericText())
            } else {
                #if os(macOS)
                // Same height as its neighbours in the row.
                Text(verbatim: " ").font(.caption).accessibilityHidden(true)
                #endif
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 7).padding(.horizontal, 9)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var selectedMonth: EarningsMonthBar? {
        guard let selectedDate = inspectionDate else { return nil }
        return months.first { Calendar.current.isDate($0.day, equalTo: selectedDate, toGranularity: .month) }
    }

    private var chartMaximum: Double {
        let values = range == .sixMonths
            ? months.compactMap { chartConverting ? $0.converted : $0.earned }
            : snapshot.points.compactMap { chartConverting ? $0.converted : $0.earned }
        return EarningsChartAxis.earningsUpperBound(values.max() ?? 0)
    }

    private var chart: some View {
        Chart {
            if range == .sixMonths {
                ForEach(months) { bar in
                    if let value = chartConverting ? bar.converted : bar.earned {
                        BarMark(x: .value("Month", bar.day, unit: .month), y: .value(displayCode, value))
                            .foregroundStyle(palette.accent.gradient)
                            .cornerRadius(3)
                            .opacity(selectedMonth == nil || selectedMonth?.day == bar.day ? 1 : 0.45)
                            .accessibilityLabel(bar.day.formatted(.dateTime.locale(AppLanguage.formatLocale).month(.wide).year()))
                            .accessibilityValue("\(value.money(code: displayCode)), \(DurationText.compact(bar.duration))")
                    }
                }
            } else {
                ForEach(snapshot.points) { point in
                    if let value = chartConverting ? point.converted : point.earned {
                        BarMark(x: .value("Day", point.day, unit: .day), y: .value(displayCode, value))
                            .foregroundStyle(palette.accent.gradient)
                            .cornerRadius(3)
                            .opacity(selected == nil || selected?.day == point.day ? 1 : 0.45)
                            .accessibilityLabel(point.day.formatted(Date.FormatStyle(date: .complete, time: .omitted, locale: AppLanguage.formatLocale)))
                            .accessibilityValue("\(value.money(code: displayCode)), \(DurationText.compact(point.duration))")
                    }
                }
                if let selected {
                    RuleMark(x: .value("Selected day", selected.day, unit: .day))
                        .foregroundStyle(palette.secondary)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                }
            }
        }
        .chartXScale(domain: EarningsChartAxis.dateDomain(chartInterval))
        .chartYScale(domain: 0...chartMaximum)
        .chartXAxis {
            if range == .sixMonths {
                AxisMarks(values: .automatic(desiredCount: 6)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.month(.abbreviated))
                }
            } else if Self.macAxisLabels, range == .week {
                // A week is seven bars wide; each one gets its date.
                AxisMarks(values: .stride(by: .day)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                }
            } else if Self.macAxisLabels, range == .all, chartInterval.duration > 366 * 86_400 {
                // Over a year of history shows the same month twice; the year tells them apart.
                AxisMarks(values: EarningsChartAxis.dayMarks(in: chartInterval)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.day().month(.abbreviated).year(.twoDigits))
                }
            } else {
                AxisMarks(values: EarningsChartAxis.dayMarks(in: chartInterval)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                }
            }
        }
        .chartYAxis { AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) }
        .chartOverlay { proxy in
            GeometryReader { geometry in
                if let anchor = proxy.plotFrame {
                    let frame = geometry[anchor]
                    ChartInteraction(pageable: range != .all, onTap: { location in
                        guard frame.contains(location) else { return }
                        #if os(macOS)
                        guard let date = inspectableDate(proxy.value(atX: location.x - frame.minX, as: Date.self)) else { return }
                        selectionDelivery.submit(date, to: $selectedDate)
                        #else
                        selectedDate = proxy.value(atX: location.x - frame.minX, as: Date.self)
                        #endif
                    }, onPage: onPage)
                    #if os(macOS)
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let location):
                            hoverDelivery.submit(frame.contains(location)
                                ? inspectableDate(proxy.value(atX: location.x - frame.minX, as: Date.self)) : nil, to: $hoveredDate)
                        case .ended: hoverDelivery.submit(nil, to: $hoveredDate)
                        }
                    }
                    #endif
                    .accessibilityHidden(true)
                }
            }
        }
        .frame(height: 190)
        // Sayfa kirpmasi ust eksen etiketine degmesin.
        .padding(.top, axisTopPadding)
        #if os(macOS)
        .overlay(alignment: .topTrailing) {
            if let hoveredDate {
                hoverReadout(hoveredDate)
                    .font(.caption).monospacedDigit()
                    .padding(8)
                    .frame(maxWidth: 300, alignment: .leading)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                    .allowsHitTesting(false)
            }
        }
        #endif
    }

    #if os(macOS)
    private func resetInspection() {
        hoverDelivery.submit(nil, to: $hoveredDate)
        selectionDelivery.submit(nil, to: $selectedDate)
    }

    // Hover yalniz overlay cizer; List satirinin boyu/isaretci alani sabit kalir.
    @ViewBuilder
    private func hoverReadout(_ date: Date) -> some View {
        if range == .sixMonths, let bar = months.first(where: { Calendar.current.isDate($0.day, equalTo: date, toGranularity: .month) }) {
            Text("\(bar.day.formatted(.dateTime.locale(AppLanguage.formatLocale).month(.wide).year())) · \(DurationText.compact(bar.duration)) · \(money(HistoryAmount(earned: bar.earned, converted: bar.converted)))")
        } else if let point = snapshot.points.first(where: { Calendar.current.isDate($0.day, inSameDayAs: date) }) {
            detail(point)
        } else {
            Text(range == .sixMonths
                ? "No work in \(date.formatted(.dateTime.locale(AppLanguage.formatLocale).month(.wide).year()))."
                : "No work on \(date.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: AppLanguage.formatLocale))).")
        }
    }

    private func inspectableDate(_ date: Date?) -> Date? {
        MacChartInspection.date(date, monthly: range == .sixMonths, interval: chartInterval)
    }
    #endif

    private func detail(_ point: EarningsDay) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(point.day.formatted(Date.FormatStyle(date: .complete, time: .omitted, locale: AppLanguage.formatLocale))).font(.subheadline.bold())
            Text("\(DurationText.compact(point.duration)) · \(money(HistoryAmount(earned: point.earned, converted: point.converted)))")
                .font(.subheadline).monospacedDigit()
            if currencyCode == "USD", let converted = point.converted {
                Text((converting ? point.earned : converted).money(code: converting ? "USD" : "TRY"))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Two columns side by side, or one under the other.
private struct AdaptiveTotalsStack<Leading: View, Trailing: View>: View {
    let stacked: Bool
    var alignment: VerticalAlignment = .top
    @ViewBuilder let leading: Leading
    @ViewBuilder let trailing: Trailing
    var body: some View {
        if stacked {
            VStack(alignment: .leading, spacing: 8) { leading; trailing }
        } else {
            HStack(alignment: alignment) { leading; Spacer(minLength: 4); trailing }
        }
    }
}
