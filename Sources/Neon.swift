import SwiftUI

struct NeonBar: View {
    var value: Double
    var colors: [Color] = [.neonCyan, .violet]
    var height: CGFloat = 7

    var body: some View {
        let ratio = min(max(value, 0), 1)
        Capsule().fill(Color.white.opacity(0.08)).frame(height: height)
            .overlay(alignment: .leading) {
                GeometryReader { g in
                    Capsule()
                        .fill(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
                        .frame(width: ratio > 0 ? max(g.size.width * ratio, height) : 0, height: height)
                        .shadow(color: (colors.last ?? .clear).opacity(0.8), radius: 6)
                }
            }
            .animation(.spring(duration: 0.6), value: ratio)
    }
}

struct NeonBorder: ViewModifier {
    var radius: CGFloat

    func body(content: Content) -> some View {
        content.overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(Color.black, lineWidth: 2))
    }
}

extension View {
    func neonBorder(radius: CGFloat = 22, animated: Bool = true) -> some View {
        modifier(NeonBorder(radius: radius))
    }
}

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .brightness(configuration.isPressed ? 0.06 : 0)
            .animation(.spring(duration: 0.25, bounce: 0.3), value: configuration.isPressed)
    }
}
