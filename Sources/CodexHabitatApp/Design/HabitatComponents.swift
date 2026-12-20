import AppKit
import SwiftUI

enum HabitatSemanticTone: Equatable, Sendable {
    case neutral
    case accent
    case positive
    case warning
    case critical

    func foreground(accent: Color = .accentColor) -> Color {
        switch self {
        case .neutral:
            .secondary
        case .accent:
            accent
        case .positive:
            Color(nsColor: .systemGreen)
        case .warning:
            Color(nsColor: .systemOrange)
        case .critical:
            Color(nsColor: .systemRed)
        }
    }

    func fill(accent: Color = .accentColor) -> Color {
        switch self {
        case .neutral:
            Color.primary.opacity(0.06)
        case .accent:
            accent.opacity(0.12)
        case .positive:
            Color(nsColor: .systemGreen).opacity(0.13)
        case .warning:
            Color(nsColor: .systemOrange).opacity(0.13)
        case .critical:
            Color(nsColor: .systemRed).opacity(0.13)
        }
    }

    func stroke(accent: Color = .accentColor) -> Color {
        switch self {
        case .neutral:
            Color.primary.opacity(0.10)
        case .accent:
            accent.opacity(0.26)
        case .positive:
            Color(nsColor: .systemGreen).opacity(0.28)
        case .warning:
            Color(nsColor: .systemOrange).opacity(0.28)
        case .critical:
            Color(nsColor: .systemRed).opacity(0.28)
        }
    }
}

struct HabitatCardSurface: View {
    var cornerRadius: Double = 12
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.habitatAccessibility) private var accessibility

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        shape
            .fill(cardFill)
            .overlay {
                shape.strokeBorder(borderGradient, lineWidth: 1)
            }
            .shadow(
                color: .black.opacity(colorScheme == .dark ? 0.16 : 0.04),
                radius: colorScheme == .dark ? 6 : 3,
                y: 1.5
            )
    }

    private var cardFill: Color {
        if accessibility.usesOpaqueSurfaces {
            return Color(nsColor: .controlBackgroundColor)
        }
        return colorScheme == .dark
            ? Color.white.opacity(0.042)
            : Color(nsColor: .controlBackgroundColor).opacity(0.92)
    }

    private var borderGradient: LinearGradient {
        if colorScheme == .dark {
            return LinearGradient(
                colors: [
                    Color.white.opacity(max(0.11, accessibility.boundaryOpacity * 0.65)),
                    Color.white.opacity(0.05),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        return LinearGradient(
            colors: [
                Color.black.opacity(max(0.07, accessibility.boundaryOpacity * 0.5)),
                Color.black.opacity(0.09),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

struct HabitatSectionCard<HeaderAccessory: View, Content: View>: View {
    let titleKey: String?
    let symbol: String?
    var padding: Double = 16
    @ViewBuilder let accessory: HeaderAccessory
    @ViewBuilder let content: Content

    init(
        _ titleKey: String? = nil,
        symbol: String? = nil,
        padding: Double = 16,
        @ViewBuilder accessory: () -> HeaderAccessory,
        @ViewBuilder content: () -> Content
    ) {
        self.titleKey = titleKey
        self.symbol = symbol
        self.padding = padding
        self.accessory = accessory()
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let titleKey {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if let symbol {
                        Image(systemName: symbol)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    Text(L10n.text(titleKey))
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 8)
                    accessory
                }
                .padding(.horizontal, 2)
            }

            VStack(alignment: .leading, spacing: 12) {
                content
            }
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                HabitatCardSurface(cornerRadius: 12)
            }
        }
    }
}

extension HabitatSectionCard where HeaderAccessory == EmptyView {
    init(
        _ titleKey: String? = nil,
        symbol: String? = nil,
        padding: Double = 16,
        @ViewBuilder content: () -> Content
    ) {
        self.init(
            titleKey,
            symbol: symbol,
            padding: padding,
            accessory: { EmptyView() },
            content: content
        )
    }
}

struct HabitatStatusPill: View {
    let text: String
    var symbol: String? = nil
    var showsDot: Bool = false
    var tone: HabitatSemanticTone = .neutral
    var accent: Color = .accentColor

    var body: some View {
        let fg = tone.foreground(accent: accent)
        HStack(spacing: 4.5) {
            if showsDot {
                Circle()
                    .fill(fg)
                    .frame(width: 5.5, height: 5.5)
            } else if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(fg)
            }
            Text(text)
                .font(.system(size: 10.5, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(fg)
                .lineLimit(1)
        }
        .padding(.horizontal, 7.5)
        .padding(.vertical, 3)
        .background(tone.fill(accent: accent), in: Capsule(style: .continuous))
        .overlay {
            Capsule(style: .continuous)
                .strokeBorder(tone.stroke(accent: accent), lineWidth: 0.8)
        }
    }
}

struct HabitatIconBadge: View {
    let symbol: String
    var tint: Color = .accentColor
    var size: Double = 30

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
                .fill(tint.opacity(0.12))
                .overlay {
                    RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
                        .strokeBorder(tint.opacity(0.20), lineWidth: 0.75)
                }
            Image(systemName: symbol)
                .font(.system(size: size * 0.45, weight: .semibold))
                .foregroundStyle(tint)
        }
        .frame(width: size, height: size)
    }
}

struct HabitatActionChip: View {
    let title: String
    let symbol: String
    var isActive: Bool = false
    var tint: Color = .accentColor
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(isActive ? .white : tint)
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(isActive ? .white : .primary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 9.5)
            .padding(.vertical, 5)
            .background(chipBackground, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(
                        isActive ? tint.opacity(0.85) : Color.primary.opacity(isHovered ? 0.18 : 0.10),
                        lineWidth: 1
                    )
            }
            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(HabitatPressButtonStyle(radius: 7))
        .onHover { isHovered = $0 }
    }

    private var chipBackground: Color {
        if isActive {
            return tint
        }
        return Color.primary.opacity(isHovered ? 0.08 : 0.045)
    }
}

struct HabitatMenuRowButton: View {
    let title: String
    let symbol: String
    var trailingText: String? = nil
    var isDestructive: Bool = false
    var isDisabled: Bool = false
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: symbol)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(iconColor)
                    .frame(width: 17, alignment: .center)
                Text(title)
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundStyle(textColor)
                    .lineLimit(1)
                Spacer(minLength: 6)
                if let trailingText {
                    Text(trailingText)
                        .font(.system(size: 11, weight: .regular, design: .rounded))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5.5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                isHovered && !isDisabled
                    ? Color.primary.opacity(0.085)
                    : Color.clear,
                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
            )
            .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .onHover { isHovered = $0 }
    }

    private var textColor: Color {
        if isDisabled {
            return .secondary.opacity(0.55)
        }
        return isDestructive ? Color(nsColor: .systemRed) : .primary
    }

    private var iconColor: Color {
        if isDisabled {
            return .secondary.opacity(0.45)
        }
        return isDestructive ? Color(nsColor: .systemRed) : .secondary
    }
}
