import SwiftUI

extension Color {
    static func adaptive(light: UInt, dark: UInt) -> Color {
        Color(UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(Color(hex: dark)) : UIColor(Color(hex: light))
        })
    }

    static func soft(_ opacity: Double) -> Color {
        Color(UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(opacity)
                : UIColor.black.withAlphaComponent(opacity * 0.6)
        })
    }

    static let heroEnd = adaptive(light: 0xB8E0A0, dark: 0x111915)
    static let tileA = adaptive(light: 0xD5EEC2, dark: 0x1B2A24)
    static let tileB = adaptive(light: 0xBFE3A8, dark: 0x111915)
    static let blueTile = adaptive(light: 0xCFE1FB, dark: 0x16212F)
    static let peachTile = adaptive(light: 0xFBD9C5, dark: 0x2E2118)
    static let stroke = adaptive(light: 0xE6E9E4, dark: 0x1E2421)
    static let onAccent = adaptive(light: 0xFFFFFF, dark: 0x04241A)
}

struct AppButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.brand(16))
            .foregroundStyle(Color.onAccent)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Color.violet, in: Capsule())
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct ThemedRoot: View {
    @AppStorage("appearance") private var appearance = "light"

    var body: some View {
        RootView()
            .environment(\.font, .brand(17))
            .dynamicTypeSize(.xSmall)
            .foregroundStyle(Color.ink)
            .tint(Color.violet)
            .preferredColorScheme(appearance == "dark" ? .dark : appearance == "light" ? .light : nil)
    }
}
