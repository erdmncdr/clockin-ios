import SwiftUI

/// The Mac's system progress bar carries its own margins and turns grey when the
/// window is not in front. The goal, pace and mission bars share this one there.
/// iPhone keeps the system bar.
private struct AccentBarStyle: ProgressViewStyle {
    let color: Color

    func makeBody(configuration: Configuration) -> some View {
        let fraction = min(1, max(0, configuration.fractionCompleted ?? 0))
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(color.opacity(0.15))
                Capsule().fill(color)
                    .frame(width: fraction > 0 ? max(6, geometry.size.width * fraction) : 0)
            }
        }
        .frame(height: 6)
    }
}

extension View {
    func accentBar(_ color: Color) -> some View {
        #if os(macOS)
        progressViewStyle(AccentBarStyle(color: color))
        #else
        tint(color)
        #endif
    }
}

/// Letter spacing of the small capital labels inside cards.
enum CardLabel {
    #if os(macOS)
    static let tracking: CGFloat = 1
    #else
    static let tracking: CGFloat = 0
    #endif
}
