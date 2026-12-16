import SwiftUI

struct NeonBar: View {
    var value: Double
    var colors: [Color] = []
    var height: CGFloat = 8

    var body: some View {
        let ratio = min(max(value, 0), 1)
        let tint = colors.first ?? EMITheme.emerald
        Capsule().fill(Color.white.opacity(0.10)).frame(height: height)
            .overlay(alignment: .leading) {
                GeometryReader { g in
                    Capsule()
                        .fill(LinearGradient(colors: [tint, tint.opacity(0.75)], startPoint: .leading, endPoint: .trailing))
                        .frame(width: ratio > 0 ? max(g.size.width * ratio, height) : 0, height: height)
                }
            }
            .animation(.spring(response: 0.5, dampingFraction: 0.85), value: ratio)
    }
}

struct NeonBorder: ViewModifier {
    var radius: CGFloat

    func body(content: Content) -> some View {
        content.overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(EMITheme.cardStroke, lineWidth: 1))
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
