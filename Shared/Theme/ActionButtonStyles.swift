import SwiftUI

// Mac'teki Primary/Secondary/Danger stillerinin karsiliklari. Parmakla
// basildigi icin dikey bosluk daha genis. Mac'tekiler zemin icin sabit beyaz
// saydamlik kullaniyordu; Daylight temasinda gorunmuyordu, burada paletten
// geliyor.

#if os(macOS)
// The three share one shape, height and label weight, and keep their colours when
// another window is in front: a timer is often read from behind.
struct PrimaryActionButtonStyle: ButtonStyle {
    let palette: ClockinPalette
    func makeBody(configuration: Configuration) -> some View {
        MacActionButtonBody(configuration: configuration, foreground: palette.actionForeground, fill: palette.accent)
    }
}

struct SecondaryActionButtonStyle: ButtonStyle {
    let palette: ClockinPalette
    func makeBody(configuration: Configuration) -> some View {
        MacActionButtonBody(configuration: configuration, foreground: .primary, fill: palette.surfaceStroke,
                            stroke: palette.surfaceStroke)
    }
}

struct DangerActionButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    func makeBody(configuration: Configuration) -> some View {
        // System red is too pale on its own tint in the light theme.
        MacActionButtonBody(configuration: configuration,
                            foreground: colorScheme == .light ? Color(red: 0.76, green: 0.1, blue: 0.1) : .red, fill: .red.opacity(0.16),
                            stroke: .red.opacity(0.22))
    }
}

private struct MacActionButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let foreground: Color
    let fill: Color
    var stroke: Color = .clear
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false

    var body: some View {
        configuration.label
            .font(.body.weight(.semibold))
            .lineLimit(1)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 40)
            .foregroundStyle(foreground)
            .background(fill, in: Capsule())
            .overlay { Capsule().strokeBorder(stroke) }
            .overlay {
                Capsule().fill(configuration.isPressed ? Color.black.opacity(0.14)
                               : Color.white.opacity(hovering && isEnabled ? 0.1 : 0))
                    .allowsHitTesting(false)
            }
            .opacity(isEnabled ? 1 : 0.45)
            .contentShape(Capsule())
            .modifier(MacDeferredHover(hovering: $hovering))
    }
}
#else
struct PrimaryActionButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let palette: ClockinPalette

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        configuration.label
            .pressHaptic(isPressed: configuration.isPressed)
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .foregroundStyle(palette.actionForeground)
            .background(palette.accent.opacity(configuration.isPressed ? 0.75 : 1), in: shape)
            .contentShape(shape)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct SecondaryActionButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let palette: ClockinPalette

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        configuration.label
            .pressHaptic(isPressed: configuration.isPressed)
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .foregroundStyle(.primary)
            .background(configuration.isPressed ? palette.surfaceStroke : palette.surface, in: shape)
            .overlay { shape.stroke(palette.surfaceStroke) }
            .contentShape(shape)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct DangerActionButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        configuration.label
            .pressHaptic(isPressed: configuration.isPressed)
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .foregroundStyle(.red)
            .background(.red.opacity(configuration.isPressed ? 0.22 : 0.12), in: shape)
            .contentShape(shape)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

#endif

/// Kendi zeminini ciziyor olan dugmeler icin yalnizca basma geri bildirimi:
/// ust cubuktaki yuvarlak dugmeler, rozet karolari, secilebilir satirlar.
///
/// `.plain` basildigini hic gostermiyordu; parmak kalkana kadar dokunusun
/// alinip alinmadigi belli olmuyordu. Hafif kuculme ve soluklasma yeter, daha
/// fazlasi bu kadar sik dokunulan ogelerde goz yorar.
struct PressableButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var scale: CGFloat = 0.94

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            #if os(macOS)
            .modifier(MacControlHover())
            #endif
            .pressHaptic(isPressed: configuration.isPressed)
            .scaleEffect(configuration.isPressed && !reduceMotion ? scale : 1)
            .opacity(configuration.isPressed ? 0.75 : 1)
            .animation(reduceMotion ? nil : .spring(duration: 0.22, bounce: 0.35), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressableButtonStyle {
    static var pressable: PressableButtonStyle { PressableButtonStyle() }
    static func pressable(scale: CGFloat) -> PressableButtonStyle { PressableButtonStyle(scale: scale) }
}
