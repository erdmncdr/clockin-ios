import SwiftUI

@MainActor
struct InsightsAggregateHeatmapView: View {
    @Environment(\.palette) private var palette
    @EnvironmentObject private var exchangeRates: ExchangeRateStore
    let periods: [InsightsPeriod]
    let grouping: InsightsGrouping
    let currencyCode: String
    @State private var selectedStart: Date?
    #if os(macOS)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    #endif

    var body: some View {
        let selected = periods.first { $0.start == selectedStart } ?? periods.last
        #if os(macOS)
        // A handful of periods covers under half of the card; their details
        // stand beside them instead of under them, as in the day grid.
        let beside = periods.count <= 5
        let layout = beside ? AnyLayout(HStackLayout(alignment: .top, spacing: 16))
                            : AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
        #else
        let beside = false
        let layout = AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
        #endif
        VStack(alignment: .leading, spacing: 12) {
            Text("Each cell shows \(grouping == .week ? String(localized: "a week from Monday to Sunday", bundle: .app) : String(localized: "a calendar month", bundle: .app)). Color shows relative earnings across your archive.")
                .font(.caption).foregroundStyle(.secondary)
            layout {
                VStack(alignment: .leading, spacing: 12) {
                    ScrollViewReader { proxy in
                        VStack(spacing: 8) {
                            // Nothing to jump to while every period is on screen.
                            if !beside {
                                HStack {
                                    Button(String(localized: "heatmap.jump.start", defaultValue: "Start", bundle: .app)) {
                                        if let first = periods.first { proxy.scrollTo(first.id, anchor: .leading) }
                                    }
                                    Spacer()
                                    Button("Today") {
                                        selectedStart = periods.last?.start
                                        if let last = periods.last { proxy.scrollTo(last.id, anchor: .trailing) }
                                    }
                                }
                                .font(.subheadline.weight(.semibold))
                                #if os(macOS)
                                .controlSize(.small)
                                #else
                                .frame(minHeight: 44)
                                #endif
                            }
                            ScrollView(.horizontal) {
                                LazyHStack(alignment: .top, spacing: 8) {
                                    ForEach(periods) { period in
                                        periodCell(period, selected: selected?.id == period.id).id(period.id)
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                            .frame(width: beside ? CGFloat(periods.count) * 78 - 8 : nil)
                            #if os(macOS)
                            .modifier(MacPeriodNavigation(capturesScroll: false) { direction in
                                guard let selected, let index = periods.firstIndex(where: { $0.id == selected.id }),
                                      periods.indices.contains(index + direction) else { return }
                                let next = periods[index + direction]
                                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) {
                                    selectedStart = next.start
                                    proxy.scrollTo(next.id, anchor: .center)
                                }
                            })
                            .modifier(MacChartFocusRing())
                            #endif
                        }
                        .onAppear {
                            if let last = periods.last { proxy.scrollTo(last.id, anchor: .trailing) }
                        }
                    }
                    Text("Less earnings → More earnings")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if let selected {
                    if beside {
                        #if os(macOS)
                        detail(selected)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                            .background(palette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        #endif
                    } else {
                        VStack(alignment: .leading, spacing: 12) {
                            Divider()
                            detail(selected)
                        }
                    }
                }
            }
        }
        .hapticFeedback(.selection, trigger: selectedStart) { _, new in new != nil }
    }

    private func detail(_ selected: InsightsPeriod) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title(selected)).font(.subheadline.weight(.semibold))
                #if os(macOS)
                // As bright as the selected day's title in the day grid.
                .foregroundStyle(.primary)
                #endif
            Text("\(DurationText.compact(selected.duration)) • \(selected.earnings.money(code: currencyCode))")
                .contentTransition(.numericText())
                .animation(.snappy, value: selected.id)
                .font(.subheadline).monospacedDigit().foregroundStyle(palette.accent)
            if currencyCode == "USD" {
                if let conversion = selected.conversion(currencyCode: currencyCode,
                    startRate: exchangeRates.rate(onCalendarDay: selected.start), latestRate: exchangeRates.latestRate) {
                    Text("\(conversion.earnings.money(code: "TRY")) • 1 USD = \(conversion.rate.formatted(.number.precision(.fractionLength(3)).locale(AppLanguage.formatLocale))) TRY")
                    Text(conversion.usedLatest ? "Latest rate fallback applied to the whole period." : "Each month is converted at its rate on the 15th; before then, at the latest rate.")
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("TRY rate unavailable.")
                }
            }
            if selected.duration == 0 { Text("No time logged in this period.") }
        }
        .font(.caption).foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
    }

    private func title(_ period: InsightsPeriod) -> String {
        if grouping == .month { return period.start.formatted(.dateTime.locale(AppLanguage.formatLocale).month(.wide).year()) }
        let last = Calendar.current.date(byAdding: .day, value: -1, to: period.end) ?? period.start
        return "\(period.start.formatted(.dateTime.locale(AppLanguage.formatLocale).month(.abbreviated).day())) – \(last.formatted(.dateTime.locale(AppLanguage.formatLocale).month(.abbreviated).day().year()))"
    }

    private func periodCell(_ period: InsightsPeriod, selected: Bool) -> some View {
        Button { selectedStart = period.start } label: {
            VStack(spacing: 6) {
                Text(grouping == .month
                     ? period.start.formatted(.dateTime.locale(AppLanguage.formatLocale).month(.abbreviated).year(.twoDigits))
                     : period.start.formatted(.dateTime.locale(AppLanguage.formatLocale).month(.abbreviated).day()))
                    .font(.caption2).foregroundStyle(.secondary)
                RoundedRectangle(cornerRadius: 6)
                    .fill(period.intensity > 0 ? palette.accent.opacity(period.intensity) : palette.surfaceStroke)
                    .frame(height: 52)
                    .overlay {
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(selected ? palette.accent : palette.surfaceStroke, lineWidth: selected ? 2 : 1)
                    }
                Text(DurationText.compact(period.duration)).font(.caption.weight(.semibold))
                Text(period.earnings.money(code: currencyCode, maxFractionDigits: 0)).font(.caption2)
            }
            .frame(width: 70)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .buttonPressHaptic(false)
        #if os(macOS)
        .help("\(title(period)) · \(DurationText.compact(period.duration)) · \(period.earnings.money(code: currencyCode))")
        #endif
        .accessibilityLabel(title(period))
        .accessibilityValue("\(DurationText.compact(period.duration)), \(period.earnings.money(code: currencyCode))\(selected ? ", " + String(localized: "selected", bundle: .app) : "")")
        .accessibilityHint("Shows period hours, earnings and available conversion below the grid")
    }
}
