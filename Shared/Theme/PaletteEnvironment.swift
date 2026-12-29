import SwiftUI

extension EnvironmentValues {
    /// Secili tema. Kok gorunum `RootView` atar.
    @Entry var palette: ClockinPalette = ClockinThemeChoice.carbon.palette
}

extension View {
    /// Mac'teki `cardBackground` ile ayni yuzey.
    func card(_ palette: ClockinPalette, cornerRadius: CGFloat = 18) -> some View {
        background {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(palette.surface)
                .overlay {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(palette.surfaceStroke)
                }
        }
    }
}

struct SectionTitle: View {
    let text: Text
    /// Above a card the title steps in from the card's rounded corner.
    private var inset: CGFloat = 2

    /// Sabit basliklar cevrilir; hesaplanan metinler (tarih gibi) oldugu gibi gorunur.
    init(_ key: LocalizedStringKey) { text = Text(key) }
    @_disfavoredOverload init<S: StringProtocol>(_ content: S) { text = Text(content) }

    /// Inside a card the title starts on the same edge as the rows under it.
    /// iPhone keeps its inset.
    func inCard() -> SectionTitle {
        #if os(macOS)
        var copy = self
        copy.inset = 0
        return copy
        #else
        self
        #endif
    }

    var body: some View {
        text
            .font(.caption.weight(.bold))
            .tracking(1.2)
            .foregroundStyle(.secondary)
            .padding(.leading, inset)
    }
}
