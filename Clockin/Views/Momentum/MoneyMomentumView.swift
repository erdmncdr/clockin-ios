import SwiftUI

struct MoneyMomentumView: View {
    @EnvironmentObject private var store: ClockStore
    @EnvironmentObject private var exchangeRates: ExchangeRateStore
    @Environment(\.palette) private var palette

    private var sessionState: MoneyMomentum.SessionState {
        guard let running = store.running else { return .idle }
        return running.isPaused ? .paused : .working
    }

    var body: some View {
        ActiveTimeline(interval: sessionState == .working ? 1 : 60) { now in
            let momentum = MoneyMomentum(
                hourlyRate: store.currentRate(at: now),
                currentEarnings: store.currentEarnings(at: now), state: sessionState,
                currencyCode: store.currencyCode, usdTryRate: exchangeRates.latestRate
            )
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: momentum.isEarning ? "flame.fill" : "gauge.with.dots.needle.67percent")
                        .foregroundStyle(momentum.isEarning ? .orange : palette.accent)
                        .frame(width: 22)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(momentum.isEarning ? "MONEY MOMENTUM" : "YOUR EARNING POWER")
                            .font(.caption2.weight(.bold))
                            .tracking(1)
                            .foregroundStyle(.secondary)
                        Text(rateLine(momentum))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(momentum.isEarning ? palette.accent : .secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .accessibilityLabel("Earning rate per second")
                            .accessibilityValue(rateLine(momentum))
                    }
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                }
                if let target = momentum.nextTarget,
                   let progress = momentum.progress {
                    VStack(alignment: .leading, spacing: 6) {
                        MomentumMilestoneLabels(target: target, currencyCode: store.currencyCode)
                            .equatable()
                        ProgressView(value: progress)
                            .accentBar(palette.accent)
                            .accessibilityLabel("Progress to next earnings milestone")
                            .id(target)
                    }
                } else if sessionState != .idle {
                    Text("Milestone unavailable for this total")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(palette)
    }

    private func rateLine(_ momentum: MoneyMomentum) -> String {
        let primary = roundedRate(momentum.perSecond, currency: store.currencyCode, digits: 3)
        if let converted = momentum.tryPerSecond {
            let secondary = roundedRate(converted, currency: "TRY", digits: 2)
            return String(localized: "\(primary) = \(secondary) /sec", bundle: .app)
        }
        return String(localized: "\(primary) /sec", bundle: .app)
    }

    private func roundedRate(_ value: Double, currency: String, digits: Int) -> String {
        let unit = pow(10.0, -Double(digits))
        // A small positive earning rate must not look like zero after rounding.
        if value > 0 && value < unit / 2 {
            return "<\(unit.money(code: currency, maxFractionDigits: digits))"
        }
        return value.money(code: currency, maxFractionDigits: digits)
    }

}

private struct MomentumMilestoneLabels: View, Equatable {
    let target: Double
    let currencyCode: String

    var body: some View {
        // Reserve a stable countdown width; stack when both labels cannot fit.
        ViewThatFits(in: .horizontal) {
            HStack {
                targetLabel
                Spacer(minLength: 8)
                MomentumRemainingLabel(target: target, currencyCode: currencyCode, alignment: .trailing)
            }
            VStack(alignment: .leading, spacing: 4) {
                targetLabel
                MomentumRemainingLabel(target: target, currencyCode: currencyCode, alignment: .leading)
            }
        }
    }

    private var targetLabel: some View {
        Text("NEXT \(target.money(code: currencyCode))")
            .font(.caption2.weight(.bold))
            .foregroundStyle(.secondary)
    }
}

private struct MomentumRemainingLabel: View {
    @EnvironmentObject private var store: ClockStore
    @Environment(\.palette) private var palette
    let target: Double
    let currencyCode: String
    let alignment: Alignment

    var body: some View {
        // SwiftUI Text and our separate glyph cells do not have identical font
        // metrics (notably Mac caption). Both children must participate in sizing:
        // the live value may also grow beyond the usual ten-unit reservation.
        ZStack(alignment: alignment) {
            label(String(localized: "\(min(10, target).money(code: currencyCode)) to go", bundle: .app), value: 0)
                .hidden()
                .accessibilityHidden(true)
            ActiveTimeline(interval: store.running?.isPaused == false ? 1 : 60) { now in
                let remaining = max(0, target - store.currentEarnings(at: now))
                label(String(localized: "\(remaining.money(code: currencyCode)) to go", bundle: .app), value: remaining)
            }
        }
    }

    @ViewBuilder
    private func label(_ text: String, value: Double) -> some View {
        #if os(macOS)
        // The shared renderer uses iPhone point sizes; this one shares a line
        // with the Mac's 10-point "NEXT" label.
        MacRollingText(text, value: value, size: 10, weight: .semibold, design: palette.fontDesign)
        #else
        RollingNumberText(text, value: value, font: .caption.weight(.semibold))
        #endif
    }
}
