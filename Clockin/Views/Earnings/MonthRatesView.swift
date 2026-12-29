import SwiftUI

/// The USD/TRY rate each month on this History page was converted at, so a
/// lira total can be checked against the rate behind it.
struct MonthRatesView: View {
    @Environment(\.palette) private var palette
    let months: [EarningsMonthBar]
    @State private var showsAll = false

    private static let collapsedCount = 6
    #if os(macOS)
    private static let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 6)
    #else
    private static let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)
    #endif

    private var shown: [EarningsMonthBar] {
        showsAll ? months : Array(months.suffix(Self.collapsedCount))
    }

    var body: some View {
        if months.count == 1, let month = months.first {
            single(month)
        } else if months.count > 1 {
            VStack(alignment: .leading, spacing: 8) {
                Text("MONTH RATES · USD/TRY")
                    .font(.caption2.weight(.bold)).tracking(CardLabel.tracking)
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: Self.columns, alignment: .leading, spacing: 8) {
                    ForEach(shown) { chip($0) }
                }
                if months.count > Self.collapsedCount {
                    Button(showsAll ? "Show fewer months" : "Show all \(months.count) months") { showsAll.toggle() }
                        .buttonStyle(.plain).font(.caption.weight(.semibold)).foregroundStyle(palette.accent)
                }
                Text("Each month is converted at its rate on the 15th; before then, at the latest rate.")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private func single(_ month: EarningsMonthBar) -> some View {
        if let rate = month.rate {
            let day = ExchangeRateStore.monthRateDate(month.day)
                .formatted(.dateTime.locale(AppLanguage.formatLocale).day().month(.wide))
            VStack(alignment: .leading, spacing: 2) {
                Text("1 USD = \(Self.text(rate)) TRY")
                    .font(.caption.weight(.semibold)).monospacedDigit()
                Text(ExchangeRateStore.monthRateIsSettled(month.day)
                     ? "Rate on \(day), used for the whole month."
                     : "Latest rate. The month is fixed at its rate on \(day).")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func chip(_ month: EarningsMonthBar) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(month.day.formatted(.dateTime.locale(AppLanguage.formatLocale).month(.abbreviated).year()))
                .font(.caption2).foregroundStyle(.secondary)
            Text(month.rate.map(Self.text) ?? "—")
                .font(.subheadline.weight(.semibold)).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 7).padding(.horizontal, 9)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    /// Four decimals at most: enough to redo the multiplication by hand.
    private static func text(_ rate: Double) -> String {
        rate.formatted(.number.precision(.fractionLength(2...4)).locale(AppLanguage.formatLocale))
    }
}
