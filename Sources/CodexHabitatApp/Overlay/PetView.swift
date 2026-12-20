import HabitatCore
import PetRuntime
import SwiftUI

struct PetView: View {
    @ObservedObject var model: HabitatOverlayModel
    let renderer: SpriteSheetRenderer
    let renderMode: PetRenderMode
    let pixelArtHint: Bool
    var accentColor: Color = .cyan

    var body: some View {
        ZStack(alignment: .top) {
            ambientAura
                .frame(width: model.overlaySize.width, height: model.overlaySize.height)
                .allowsHitTesting(false)

            PetSpriteView(
                activity: model.isAnimationActive ? model.snapshot.activity : .resting,
                requestedAnimation: model.isAnimationActive ? model.reactionAnimation : nil,
                renderer: renderer,
                renderMode: renderMode,
                pixelArtHint: pixelArtHint,
                clock: model.clock,
                availableRows: model.availableRows,
                reduceMotion: model.reduceMotion
            )
            .frame(width: model.overlaySize.width, height: model.overlaySize.height)

            if model.reactionAnimation != nil, !model.reduceMotion {
                PetReactionSparkleBurst(id: model.reactionBurstID, tint: accentColor)
                    .frame(width: model.overlaySize.width, height: model.overlaySize.height)
                    .allowsHitTesting(false)
            }

            if let speech = model.speechBubble {
                CompanionSpeechBubble(text: speech, accentColor: accentColor)
                    .padding(.top, 2)
                    .padding(.horizontal, 3)
                    .transition(
                        model.reduceMotion
                            ? .opacity
                            : .scale(scale: 0.88, anchor: .bottom).combined(with: .opacity)
                    )
                    .allowsHitTesting(false)
            }
        }
        .animation(
            model.reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.76),
            value: model.speechBubble
        )
        .frame(width: model.overlaySize.width, height: model.overlaySize.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.text("Codex Habitat pet"))
    }

    @ViewBuilder
    private var ambientAura: some View {
        let tint = auraColor
        ZStack(alignment: .bottom) {
            RadialGradient(
                colors: [
                    tint.opacity(auraOpacity),
                    tint.opacity(auraOpacity * 0.22),
                    .clear,
                ],
                center: .init(x: 0.5, y: 0.64),
                startRadius: 3,
                endRadius: 46
            )
            Ellipse()
                .fill(tint.opacity(auraOpacity * 0.65))
                .frame(width: 58, height: 10)
                .blur(radius: 5)
                .padding(.bottom, 16)
        }
    }

    private var auraColor: Color {
        switch model.snapshot.activity {
        case .working: accentColor
        case .succeeded: Color(nsColor: .systemGreen)
        case .attention: Color(nsColor: .systemOrange)
        case .failed: Color(nsColor: .systemRed)
        case .resting, .offline: accentColor
        }
    }

    private var auraOpacity: Double {
        if model.reactionAnimation != nil {
            return 0.24
        }
        return switch model.snapshot.activity {
        case .working: 0.20
        case .succeeded: 0.22
        case .attention: 0.18
        case .failed: 0.20
        case .resting: 0.08
        case .offline: 0.03
        }
    }
}

struct CompanionSpeechBubble: View {
    let text: String
    let accentColor: Color
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        VStack(spacing: 0) {
            Text(text)
                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.96))
                .lineLimit(1)
                .minimumScaleFactor(0.78)
                .padding(.horizontal, 8.5)
                .padding(.vertical, 4)
                .background {
                    ZStack {
                        if !reduceTransparency {
                            Capsule(style: .continuous)
                                .fill(.ultraThinMaterial)
                        }
                        Capsule(style: .continuous)
                            .fill(Color(red: 0.06, green: 0.08, blue: 0.13).opacity(reduceTransparency ? 0.96 : 0.84))
                        Capsule(style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.28),
                                        accentColor.opacity(0.55),
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 0.9
                            )
                    }
                }

            SpeechBubbleTail()
                .fill(Color(red: 0.06, green: 0.08, blue: 0.13).opacity(reduceTransparency ? 0.96 : 0.86))
                .frame(width: 8, height: 4)
                .offset(y: -0.5)
        }
        .shadow(color: .black.opacity(0.30), radius: 5, y: 2)
    }
}

private struct SpeechBubbleTail: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct PetReactionSparkleBurst: View {
    let id: Int
    let tint: Color
    @State private var popped = false

    var body: some View {
        ZStack {
            Image(systemName: "sparkles")
                .font(.system(size: 11.5, weight: .bold))
                .foregroundStyle(tint)
                .offset(x: popped ? -34 : -18, y: popped ? -32 : -12)
            Image(systemName: "heart.fill")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Color(red: 1.0, green: 0.42, blue: 0.62))
                .offset(x: popped ? 33 : 16, y: popped ? -35 : -14)
            Image(systemName: "sparkle")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(tint.opacity(0.85))
                .offset(x: popped ? 27 : 12, y: popped ? 6 : 1)
        }
        .opacity(popped ? 0.92 : 0.15)
        .scaleEffect(popped ? 1.04 : 0.65)
        .onAppear {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.66)) {
                popped = true
            }
        }
        .id(id)
    }
}

struct HabitatPetPressFeedback: ViewModifier {
    let isPressed: Bool
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        content
            .scaleEffect(
                x: isPressed && !reduceMotion ? 1.04 : 1,
                y: isPressed && !reduceMotion ? 0.93 : 1,
                anchor: .bottom
            )
            .opacity(isPressed ? 0.92 : 1)
            .animation(
                reduceMotion ? nil : .spring(response: 0.20, dampingFraction: 0.66),
                value: isPressed
            )
    }
}
