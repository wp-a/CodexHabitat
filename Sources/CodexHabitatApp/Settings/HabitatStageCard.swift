import HabitatCore
import PetRuntime
import SwiftUI

struct HabitatStageCard: View {
    @ObservedObject var model: HabitatAppModel
    @ObservedObject var desktopController: HabitatDesktopController
    let progression: CompanionProgressionSnapshot
    @Binding var demoWorkingMode: Bool
    @State private var stageReaction: PetAnimation?
    @State private var stageSpeech: String?
    @State private var stageReactionTask: Task<Void, Never>?
    @State private var stagePatCounter = 0

    private var selectedPetEntry: PetLibraryEntry? {
        model.validPets.first(where: { $0.manifest?.id == model.settings.selectedPetID })
            ?? model.validPets.first
    }

    private var featuredThemes: [HabitatThemeDescriptor] {
        let spotlightIDs = [
            "workbench",
            "arcade-signal",
            "cyber-cafe",
            "nebula-vanguard",
            "spirit-lantern-town",
            "quiet-garden",
        ]
        return spotlightIDs.compactMap { id in
            model.availableThemes.first(where: { $0.id == id })
        }
    }

    var body: some View {
        let theme = model.selectedTheme
        let themeAccent = Color(habitatHex: theme.accentHex)

        VStack(alignment: .leading, spacing: 14) {
            stageHeader

            previewViewport(theme: theme, themeAccent: themeAccent)

            quickSwitchFooter(themeAccent: themeAccent)
        }
        .padding(16)
        .background {
            HabitatCardSurface(cornerRadius: 14)
        }
        .onDisappear {
            stageReactionTask?.cancel()
        }
    }

    private var stageHeader: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 10) {
                stageTitleCluster
                Spacer(minLength: 8)
                stageActionCluster
            }
            VStack(alignment: .leading, spacing: 10) {
                stageTitleCluster
                stageActionCluster
            }
        }
    }

    private var stageTitleCluster: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 7) {
                Text(L10n.text("Live Companion Stage"))
                    .font(.system(size: 14.5, weight: .semibold))

                HabitatStatusPill(
                    text: L10n.format("Lv.%d · %@", progression.level, L10n.text(progression.tier.titleKey)),
                    symbol: progression.tier.symbol,
                    tone: .accent
                )

                if progression.streakDays > 0 {
                    HabitatStatusPill(
                        text: L10n.format("%d-day streak", progression.streakDays),
                        symbol: "flame.fill",
                        tone: .warning
                    )
                }
            }

            HStack(spacing: 8) {
                Text(L10n.text(model.selectedTheme.name))
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)

                Text("·")
                    .foregroundStyle(.tertiary)

                HStack(spacing: 5) {
                    Text(L10n.text("XP"))
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)

                    GeometryReader { barProxy in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.primary.opacity(0.10))
                            Capsule()
                                .fill(Color.accentColor)
                                .frame(width: max(5, barProxy.size.width * progression.levelProgress))
                        }
                    }
                    .frame(width: 68, height: 4.5)

                    Text("\(progression.energyPercent)%")
                        .font(.system(size: 10.5, weight: .medium, design: .rounded).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var stageActionCluster: some View {
        HStack(spacing: 6) {
            HabitatActionChip(
                title: L10n.text("Pat Companion"),
                symbol: "hand.wave.fill",
                action: triggerStagePat
            )
            HabitatActionChip(
                title: L10n.text("Feed Energy"),
                symbol: "bolt.heart.fill",
                action: triggerStageFeed
            )
            HabitatActionChip(
                title: L10n.text(demoWorkingMode ? "Coding Preview" : "Simulate Coding"),
                symbol: demoWorkingMode ? "bolt.fill" : "play.fill",
                isActive: demoWorkingMode,
                action: { demoWorkingMode.toggle() }
            )
        }
    }

    private func previewViewport(theme: HabitatThemeDescriptor, themeAccent: Color) -> some View {
        let surface = Color(habitatHex: theme.surfaceHex)
        let panel = Color(habitatHex: theme.panelHex)
        let text = Color(habitatHex: theme.textHex)

        return HStack(spacing: 16) {
            Spacer(minLength: 0)

            WidgetRailView(
                model: desktopController.widgetModel,
                enabledWidgets: model.settings.widgetOrder.isEmpty
                    ? HabitatSettings.default.widgetOrder
                    : model.settings.widgetOrder,
                theme: theme
            )

            CockpitLivePetStage(
                pet: selectedPetEntry,
                activity: demoWorkingMode
                    ? .working
                    : desktopController.currentSnapshot.activity,
                requestedAnimation: stageReaction,
                speechBubble: stageSpeech,
                accentColor: themeAccent,
                textColor: text,
                onTap: triggerStagePat
            )
            .frame(width: 142, height: 140)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [surface, panel],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                RadialGradient(
                    colors: [themeAccent.opacity(0.16), .clear],
                    center: .trailing,
                    startRadius: 12,
                    endRadius: 260
                )
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
        }
    }

    private func quickSwitchFooter(themeAccent: Color) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                companionQuickPicker
                Spacer(minLength: 8)
                themeQuickPicker
            }
            VStack(alignment: .leading, spacing: 8) {
                companionQuickPicker
                themeQuickPicker
            }
        }
    }

    @ViewBuilder
    private var companionQuickPicker: some View {
        if !model.validPets.isEmpty {
            HStack(spacing: 8) {
                Text(L10n.text("Quick Companion"))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)

                HStack(spacing: 5) {
                    ForEach(model.validPets.prefix(4), id: \.packageURL) { entry in
                        let petID = entry.manifest?.id
                        let isSelected = petID == model.settings.selectedPetID
                        Button {
                            model.selectPet(petID)
                        } label: {
                            StagePetMiniAvatar(pet: entry)
                                .frame(width: 28, height: 28)
                                .padding(3)
                                .background(
                                    isSelected
                                        ? Color.accentColor.opacity(0.15)
                                        : Color.primary.opacity(0.045),
                                    in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                                )
                                .overlay {
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .strokeBorder(
                                            isSelected ? Color.accentColor : Color.primary.opacity(0.10),
                                            lineWidth: isSelected ? 1.5 : 1
                                        )
                                }
                        }
                        .buttonStyle(.plain)
                        .help(L10n.text(entry.manifest?.displayName ?? "Pet"))
                    }
                }
            }
        }
    }

    private var themeQuickPicker: some View {
        HStack(spacing: 8) {
            Text(L10n.text("Quick Theme"))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)

            HStack(spacing: 6) {
                ForEach(featuredThemes, id: \.id) { candidate in
                    let isSelected = candidate.id == model.selectedTheme.id
                    Button {
                        model.selectTheme(candidate.id)
                    } label: {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(habitatHex: candidate.accentHex),
                                        Color(habitatHex: candidate.surfaceHex),
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 20, height: 20)
                            .overlay {
                                Circle()
                                    .strokeBorder(
                                        isSelected ? Color.primary : Color.primary.opacity(0.18),
                                        lineWidth: isSelected ? 2 : 1
                                    )
                            }
                    }
                    .buttonStyle(.plain)
                    .help(L10n.text(candidate.name))
                }
            }
        }
    }

    private func triggerStagePat() {
        desktopController.patPet()
        stageReactionTask?.cancel()
        stagePatCounter &+= 1
        let lines = [
            L10n.text("Purr~ Ship great code!"),
            L10n.text("Systems nominal · +15 XP"),
            L10n.text("Zero bugs today!"),
        ]
        stageSpeech = lines[stagePatCounter % lines.count]
        stageReaction = stagePatCounter.isMultiple(of: 2) ? .jumping : .waving
        stageReactionTask = Task {
            try? await Task.sleep(for: .milliseconds(1_900))
            guard !Task.isCancelled else { return }
            stageReaction = nil
            stageSpeech = nil
        }
    }

    private func triggerStageFeed() {
        desktopController.feedSnack()
        stageReactionTask?.cancel()
        stageSpeech = L10n.text("Yum! Energy +18% · +50 XP")
        stageReaction = .jumping
        stageReactionTask = Task {
            try? await Task.sleep(for: .milliseconds(2_100))
            guard !Task.isCancelled else { return }
            stageReaction = nil
            stageSpeech = nil
        }
    }
}

private struct CockpitLivePetStage: View {
    let pet: PetLibraryEntry?
    let activity: AgentActivity
    let requestedAnimation: PetAnimation?
    let speechBubble: String?
    let accentColor: Color
    let textColor: Color
    let onTap: () -> Void
    @State private var renderer: SpriteSheetRenderer?
    @State private var availableRows: Set<Int> = Set(0..<9)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: onTap) {
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(textColor.opacity(0.045))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(textColor.opacity(0.12), lineWidth: 1)
                    }

                RadialGradient(
                    colors: [accentColor.opacity(0.20), .clear],
                    center: .center,
                    startRadius: 4,
                    endRadius: 58
                )

                if let renderer {
                    PetSpriteView(
                        activity: activity,
                        requestedAnimation: requestedAnimation,
                        renderer: renderer,
                        renderMode: .pixelated,
                        pixelArtHint: true,
                        clock: SystemAnimationClock(),
                        availableRows: availableRows,
                        reduceMotion: reduceMotion
                    )
                    .frame(width: 120, height: 126)
                    .offset(y: -11)
                } else {
                    Image(systemName: "sparkles")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(accentColor)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                if let speechBubble {
                    VStack {
                        CompanionSpeechBubble(text: speechBubble, accentColor: accentColor)
                            .padding(.top, 4)
                        Spacer()
                    }
                }

                if let name = pet?.manifest?.displayName {
                    Text(L10n.text(name))
                        .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(textColor.opacity(0.90))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(.black.opacity(0.36), in: Capsule())
                        .padding(.bottom, 5)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .help(L10n.text("Pat Companion"))
        .task(id: pet?.packageURL) {
            guard let pet, let url = pet.spritesheetURL, let atlas = pet.atlas else {
                renderer = nil
                return
            }
            let loaded = await Task.detached(priority: .userInitiated) {
                SpriteSheetRenderer(contentsOf: url, atlas: atlas)
            }.value
            guard !Task.isCancelled else { return }
            renderer = loaded.isRenderable ? loaded : nil
            availableRows = Set(0..<min(atlas.rows, 9))
        }
    }
}

struct StagePetMiniAvatar: View {
    let pet: PetLibraryEntry
    @State private var image: CGImage?

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 1, orientation: .up)
                    .resizable()
                    .interpolation(.none)
                    .aspectRatio(contentMode: .fit)
            } else {
                Image(systemName: "pawprint.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .task(id: pet.packageURL) {
            image = await PetThumbnailStore.shared.image(for: pet)
        }
    }
}
