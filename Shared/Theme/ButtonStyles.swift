import SwiftUI

/// `.plain` gibi hicbir cerceve cizmez, ama tiklama alanini etiketin
/// tamamina yayar.
///
/// SwiftUI'de `.buttonStyle(.hitTarget)` isabet bolgesini cizilen piksellere
/// indirir. Bir SF Symbol 28x28'lik cerceveye konsa bile yalnizca glifin
/// ince cizgileri tiklanabilir kalir; cercevenin bos kalan kismi tiklamayi
/// almaz. `contentShape` bunu duzeltir.
struct HitTargetButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            #if os(macOS)
            .modifier(MacControlHover())
            #endif
            .pressHaptic(isPressed: configuration.isPressed)
            .contentShape(Rectangle())
    }
}

extension ButtonStyle where Self == HitTargetButtonStyle {
    static var hitTarget: HitTargetButtonStyle { HitTargetButtonStyle() }
}

#if os(macOS)
struct MacControlHover: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false
    func body(content: Content) -> some View {
        content
            .background(.primary.opacity(hovering && isEnabled ? 0.06 : 0), in: RoundedRectangle(cornerRadius: 6))
            .modifier(MacDeferredHover(hovering: $hovering))
    }
}

extension MacDeferredValue {
    func submit(_ value: Value, to binding: Binding<Value>) {
        submit(value, read: { binding.wrappedValue }, write: { binding.wrappedValue = $0 })
    }
}

/// Boyutu degistirmeyen hover vurgulari icin ortak, ertelenmis sinir.
struct MacDeferredHover: ViewModifier {
    @Binding var hovering: Bool
    @State private var delivery = MacDeferredValue<Bool>()

    func body(content: Content) -> some View {
        content
            .onHover { delivery.submit($0, to: $hovering) }
            .onDisappear { delivery.submit(false, to: $hovering) }
    }
}

/// A disclosure whose whole header row opens it, with the chevron at the
/// trailing edge. The system one answers only to its small triangle and leaves
/// the label hanging beside it.
struct RowDisclosureStyle: DisclosureGroupStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                configuration.isExpanded.toggle()
            } label: {
                HStack(spacing: 8) {
                    configuration.label
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(configuration.isExpanded ? 90 : 0))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if configuration.isExpanded { configuration.content }
        }
    }
}

#endif

extension View {
    /// Mac: the whole header row opens the group. iPhone keeps the system style.
    @ViewBuilder
    func rowDisclosure() -> some View {
        #if os(macOS)
        disclosureGroupStyle(RowDisclosureStyle())
        #else
        self
        #endif
    }

    /// Mac: a disclosure standing alone on a page gets a card of its own, so it
    /// does not float between the cards around it. iPhone is unchanged.
    @ViewBuilder
    func macDisclosureCard(_ palette: ClockinPalette) -> some View {
        #if os(macOS)
        disclosureGroupStyle(RowDisclosureStyle()).padding(14).card(palette)
        #else
        self
        #endif
    }
}
