//
//  EMITheme.swift
//  EMI Reminder
//
//  Theme: "Midnight Emerald"
//  A premium dark-fintech theme designed for the EMI Reminder app.
//  Drop this file into your Xcode project and use the helpers below.
//  Requires iOS 16+ / SwiftUI.
//

import SwiftUI

// MARK: - Colours

enum EMITheme {

    // Backgrounds — layered charcoal with a very slight green tint,
    // so cards separate from the background without harsh borders.
    static let background      = Color(hex: 0x050807) // app background
    static let card            = Color(hex: 0x121614) // main cards
    static let cardElevated    = Color(hex: 0x1A1F1C) // inner / raised cards
    static let cardStroke      = Color.white.opacity(0.07)

    // Brand — emerald = paid, safe, on track.
    static let emerald         = Color(hex: 0x2EE6A8)
    static let emeraldDeep     = Color(hex: 0x0E9F6E)
    static let emeraldSoft     = Color(hex: 0x2EE6A8).opacity(0.14)

    // Accent — warm gold for "due soon" and highlights.
    // Use sparingly: one gold element per screen is enough.
    static let gold            = Color(hex: 0xF5C66B)
    static let goldSoft        = Color(hex: 0xF5C66B).opacity(0.14)

    // Status
    static let paid            = emerald
    static let pending         = gold
    static let overdue         = Color(hex: 0xFF5A66)
    static let overdueSoft     = Color(hex: 0xFF5A66).opacity(0.14)

    // Text
    static let textPrimary     = Color.white
    static let textSecondary   = Color.white.opacity(0.62)
    static let textTertiary    = Color.white.opacity(0.38)

    // MARK: Gradients

    /// Hero card / primary button gradient.
    static let heroGradient = LinearGradient(
        colors: [Color(hex: 0x14352A), Color(hex: 0x0B1F19), card],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let emeraldGradient = LinearGradient(
        colors: [emerald, emeraldDeep],
        startPoint: .leading,
        endPoint: .trailing
    )

    static let goldGradient = LinearGradient(
        colors: [Color(hex: 0xFFD98A), gold],
        startPoint: .leading,
        endPoint: .trailing
    )

    // MARK: Shape & spacing

    enum Radius {
        static let card: CGFloat   = 28
        static let inner: CGFloat  = 20
        static let pill: CGFloat   = 999
    }

    enum Spacing {
        static let screen: CGFloat = 20
        static let cardPadding: CGFloat = 20
        static let section: CGFloat = 28
        static let item: CGFloat = 14
    }

    // MARK: Typography
    // Rounded design feels friendly; keep italics only for the tagline,
    // not for amounts — numbers read better upright and tabular.

    static let amountLarge  = Font.system(size: 40, weight: .bold, design: .rounded)
    static let amountMedium = Font.system(size: 22, weight: .bold, design: .rounded)
    static let title        = Font.system(size: 20, weight: .bold, design: .rounded)
    static let headline     = Font.system(size: 16, weight: .semibold)
    static let body         = Font.system(size: 15, weight: .regular)
    static let caption      = Font.system(size: 13, weight: .medium)
    static let tagline      = Font.system(size: 13, weight: .medium).italic()
}

// MARK: - Colour from hex

extension Color {
    init(hex: UInt, alpha: Double = 1) {
        self.init(
            .sRGB,
            red:   Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue:  Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

// MARK: - Background

/// Full-screen background with a soft emerald glow at the top.
/// Usage: ZStack { EMIBackground(); content }
struct EMIBackground: View {
    var body: some View {
        ZStack {
            EMITheme.background
            RadialGradient(
                colors: [EMITheme.emerald.opacity(0.13), .clear],
                center: .top,
                startRadius: 0,
                endRadius: 420
            )
        }
        .ignoresSafeArea()
    }
}

// MARK: - Card modifier

extension View {
    /// Standard EMI card: dark surface, hairline stroke, soft shadow.
    /// Usage: VStack { ... }.emiCard()
    func emiCard(padding: CGFloat = EMITheme.Spacing.cardPadding) -> some View {
        self
            .padding(padding)
            .background(EMITheme.card)
            .clipShape(RoundedRectangle(cornerRadius: EMITheme.Radius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: EMITheme.Radius.card, style: .continuous)
                    .stroke(EMITheme.cardStroke, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.35), radius: 18, x: 0, y: 10)
    }

    /// Hero version with the emerald-tinted gradient (Total EMI card).
    func emiHeroCard(padding: CGFloat = EMITheme.Spacing.cardPadding) -> some View {
        self
            .padding(padding)
            .background(EMITheme.heroGradient)
            .clipShape(RoundedRectangle(cornerRadius: EMITheme.Radius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: EMITheme.Radius.card, style: .continuous)
                    .stroke(EMITheme.emerald.opacity(0.18), lineWidth: 1)
            )
            .shadow(color: EMITheme.emeraldDeep.opacity(0.18), radius: 24, x: 0, y: 12)
    }
}

// MARK: - Status

enum EMIStatus {
    case paid, pending, overdue, active

    var title: String {
        switch self {
        case .paid:    return "Paid"
        case .pending: return "Pending"
        case .overdue: return "Overdue"
        case .active:  return "Active"
        }
    }

    var icon: String {
        switch self {
        case .paid, .active: return "checkmark.circle.fill"
        case .pending:       return "clock.fill"
        case .overdue:       return "exclamationmark.circle.fill"
        }
    }

    var colour: Color {
        switch self {
        case .paid, .active: return EMITheme.paid
        case .pending:       return EMITheme.pending
        case .overdue:       return EMITheme.overdue
        }
    }

    var softColour: Color { colour.opacity(0.14) }
}

/// Small status pill, e.g. "✓ Active" / "✓ Paid this month".
struct EMIStatusPill: View {
    let status: EMIStatus
    var customTitle: String? = nil

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: status.icon)
            Text(customTitle ?? status.title)
        }
        .font(EMITheme.caption)
        .foregroundStyle(status.colour)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(status.softColour)
        .clipShape(Capsule())
    }
}

// MARK: - Progress bar

/// Loan progress, e.g. EMIProgressBar(value: 18, total: 24)
struct EMIProgressBar: View {
    let value: Double
    let total: Double
    var tint: Color = EMITheme.emerald

    private var fraction: Double {
        guard total > 0 else { return 0 }
        return min(max(value / total, 0), 1)
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.10))
                Capsule()
                    .fill(LinearGradient(colors: [tint, tint.opacity(0.75)],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: geo.size.width * fraction)
            }
        }
        .frame(height: 8)
        .animation(.spring(response: 0.5, dampingFraction: 0.85), value: fraction)
    }
}

// MARK: - Primary button

/// Usage: Button("Mark as Paid") { ... }.buttonStyle(EMIPrimaryButtonStyle())
struct EMIPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(EMITheme.headline)
            .foregroundStyle(Color(hex: 0x04241A))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(EMITheme.emeraldGradient)
            .clipShape(Capsule())
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - Preview

#Preview {
    ZStack {
        EMIBackground()
        VStack(alignment: .leading, spacing: EMITheme.Spacing.item) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Total EMI this month")
                    .font(EMITheme.caption)
                    .foregroundStyle(EMITheme.textSecondary)
                Text("₹35,665")
                    .font(EMITheme.amountLarge)
                    .foregroundStyle(EMITheme.textPrimary)
                HStack(spacing: 10) {
                    EMIStatusPill(status: .paid)
                    EMIStatusPill(status: .pending)
                    EMIStatusPill(status: .overdue)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .emiHeroCard()

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("My Loan").font(EMITheme.title)
                    Spacer()
                    EMIStatusPill(status: .active)
                }
                .foregroundStyle(EMITheme.textPrimary)
                EMIProgressBar(value: 18, total: 24)
                Text("18 of 24 EMIs paid")
                    .font(EMITheme.caption)
                    .foregroundStyle(EMITheme.textSecondary)
                Button("Mark as Paid") {}
                    .buttonStyle(EMIPrimaryButtonStyle())
            }
            .emiCard()
        }
        .padding(EMITheme.Spacing.screen)
    }
    .preferredColorScheme(.dark)
}
