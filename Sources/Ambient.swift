import SwiftUI

struct AmbientGlow: View {
    var tone: Color
    var animated: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !animated)) { context in
            let t = animated ? context.date.timeIntervalSinceReferenceDate : 0
            GeometryReader { g in
                ZStack {
                    Color.matte
                    blob(tone, 0.38, 460,
                         g.size.width * (0.85 + 0.10 * sin(t / 5)),
                         g.size.height * (0.06 + 0.05 * cos(t / 6)))
                    blob(Color(red: 0.35, green: 0.55, blue: 1.0), 0.24, 420,
                         g.size.width * (0.05 + 0.12 * cos(t / 7)),
                         g.size.height * (0.46 + 0.07 * sin(t / 4)))
                    blob(Color(red: 0.80, green: 0.30, blue: 0.90), 0.22, 440,
                         g.size.width * (0.92 + 0.08 * sin(t / 6)),
                         g.size.height * (0.88 + 0.05 * cos(t / 5)))
                }
            }
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 1.2), value: tone)
    }

    private func blob(_ color: Color, _ opacity: Double, _ size: CGFloat, _ x: CGFloat, _ y: CGFloat) -> some View {
        RadialGradient(colors: [color.opacity(opacity), .clear], center: .center,
                       startRadius: 0, endRadius: size / 2)
            .frame(width: size, height: size)
            .position(x: x, y: y)
    }
}
