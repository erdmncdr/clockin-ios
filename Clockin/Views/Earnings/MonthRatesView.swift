import SwiftUI

/// The USD/TRY rate each month on this History page was converted at, so a
/// lira total can be checked against the rate behind it.
struct MonthRatesView: View {
    @Environment(\.palette) private var palette
    let months: [EarningsMonthBar]
    /// The clock that decides whether a month still runs on the latest rate.
    var now = Date.now
    @State private var showsAll = false

    private static let collapsedCount = 6
    #if os(macOS)
    private static let widestRow = 6
    #else
    private static let widestRow = 3
    #endif

    private var shown: [EarningsMonthBar] {
        showsAll ? months : Array(months.suffix(Self.collapsedCount))
    }

    /// A short row fills the card's width like the averages beside it, instead
    /// of leaving half of it empty.
    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 8), count: min(Self.widestRow, max(1, shown.count)))
    }

    var body: some View {
        // With no rate at all there is nothing to check a total against.
        if !months.contains(where: { $0.rate != nil }) {
            EmptyView()
        } else if months.count == 1, let month = months.first {
            single(month)
        } else {
            let digits = Self.fractionDigits(months.compactMap(\.rate))
            VStack(alignment: .leading, spacing: 8) {
                Text("MONTH RATES · USD/TRY")
                    .font(.caption2.weight(.bold)).tracking(CardLabel.tracking)
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
                    ForEach(shown) { chip($0, digits: digits) }
                }
                if months.count > Self.collapsedCount {
                    Button { showsAll.toggle() } label: {
                        HStack(spacing: 4) {
                            Text(showsAll ? "Show fewer months" : "Show all \(months.count) months")
                            Image(systemName: showsAll ? "chevron.up" : "chevron.down")
                                .font(.caption2.weight(.semibold))
                                .accessibilityHidden(true)
                        }
                        .font(.caption.weight(.semibold)).foregroundStyle(palette.accent)
                        #if os(iOS)
                        .frame(minHeight: 32)
                        #endif
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                Text("Each month is converted at its rate on the 15th; before then, at the latest rate.")
                    .font(.caption2).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            #if DEBUG && os(macOS)
            // Review fixture: `--expand-rates` opens the full list of months.
            .onAppear { if MacReviewFixture.has("--expand-rates") { showsAll = true } }
            #endif
        }
    }

    @ViewBuilder
    private func single(_ month: EarningsMonthBar) -> some View {
        if let rate = month.rate {
            VStack(alignment: .leading, spacing: 2) {
                Text("1 USD = \(Self.text(rate)) TRY")
                    .font(.caption.weight(.semibold)).monospacedDigit()
                Text(settledText(month))
                    .font(.caption2).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func isSettled(_ month: EarningsMonthBar) -> Bool {
        ExchangeRateStore.monthRateIsSettled(month.day, now: now)
    }

    private func settledText(_ month: EarningsMonthBar) -> String {
        let day = ExchangeRateStore.monthRateDate(month.day)
            .formatted(.dateTime.locale(AppLanguage.formatLocale).day().month(.wide))
        return isSettled(month)
            ? String(localized: "Rate on \(day), used for the whole month.", bundle: .app)
            : String(localized: "Latest rate. The month is fixed at its rate on \(day).", bundle: .app)
    }

    private func chip(_ month: EarningsMonthBar, digits: Int) -> some View {
        // A running month before its 15th shows a rate that will still move.
        let provisional = month.rate != nil && !isSettled(month)
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Text(month.day.formatted(.dateTime.locale(AppLanguage.formatLocale).month(.abbreviated).year()))
                    .lineLimit(1)
                if provisional {
                    Image(systemName: "clock").imageScale(.small)
                        .accessibilityLabel(settledText(month))
                }
            }
            .font(.caption2).foregroundStyle(.secondary)
            Text(month.rate.map { Self.text($0, digits: digits...digits) } ?? "—")
                .font(.subheadline.weight(.semibold)).monospacedDigit()
                .foregroundStyle(month.rate == nil ? .secondary : .primary)
                .lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 7).padding(.horizontal, 9)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        #if os(macOS)
        .help(provisional ? settledText(month) : "")
        #endif
        .accessibilityElement(children: .combine)
    }

    /// Four decimals at most: enough to redo the multiplication by hand.
    private static func text(_ rate: Double, digits: ClosedRange<Int> = 2...4) -> String {
        rate.formatted(.number.precision(.fractionLength(digits)).locale(AppLanguage.formatLocale))
    }

    /// The decimals the longest of these rates needs, between two and four, so
    /// a row of months lines up instead of mixing 50,34 with 51,241.
    static func fractionDigits(_ rates: [Double]) -> Int {
        rates.map { rate -> Int in
            let scaled = (rate * 10_000).rounded()
            guard scaled.isFinite, abs(scaled) < 1e15 else { return 2 }
            let whole = Int(scaled)
            return whole % 100 == 0 ? 2 : (whole % 10 == 0 ? 3 : 4)
        }.max() ?? 2
    }
}
