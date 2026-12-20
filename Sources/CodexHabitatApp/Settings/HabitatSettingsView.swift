import HabitatCore
import PetRuntime
import SwiftUI

struct HabitatSettingsView: View {
    @ObservedObject var model: HabitatAppModel
    @ObservedObject private var bridge = ThemeBridgeIntegrationModel.shared
    @ObservedObject private var progression = CompanionProgressionStore.shared
    @Binding var selectedSection: SettingsSection
    @ObservedObject var desktopController: HabitatDesktopController
    @State private var demoWorkingMode = false

    var body: some View {
        SettingsPage(
            "Habitat",
            subtitle: "Desktop placement, interaction, and motion"
        ) {
            HabitatStageCard(
                model: model,
                desktopController: desktopController,
                progression: progression.snapshot,
                demoWorkingMode: $demoWorkingMode
            )

            overviewBands

            HabitatInsightsDeck(snapshot: progression.snapshot)

            displayAndMotionSettings

            interactionSettings
        }
        .task {
            progression.refreshIfNeeded()
        }
    }

    private var overviewState: HabitatOverviewState {
        let rawPetName = model.validPets.first {
            $0.manifest?.id == model.settings.selectedPetID
        }?.manifest?.displayName
        let petName = rawPetName.map(L10n.text)
        return HabitatOverviewState(
            isHabitatVisible: model.isHabitatVisible,
            selectedPetName: petName,
            positionLocked: model.settings.positionLocked,
            enabledWidgetCount: model.settings.widgetOrder.count,
            snapshot: desktopController.currentSnapshot,
            selectedThemeName: model.selectedTheme.name,
            themeSupportsCodexBridge: model.selectedThemeSupportsCodexBridge,
            themeBridgeState: bridge.state,
            canRestoreOfficialAppearance: bridge.canRestore
        )
    }

    private var overviewBands: some View {
        VStack(spacing: 0) {
            ForEach(Array(overviewState.sections.enumerated()), id: \.element.id) { index, section in
                overviewRow(section)
                    .padding(.horizontal, 16)
                if index < overviewState.sections.count - 1 {
                    Divider()
                        .padding(.leading, 56)
                        .opacity(0.65)
                }
            }
        }
        .background {
            HabitatCardSurface(cornerRadius: 12)
        }
        .accessibilityIdentifier("habitat.overview")
    }

    private func overviewRow(_ section: HabitatOverviewState.Section) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) {
                overviewSummary(section)
                Spacer(minLength: 12)
                overviewActions(section)
            }
            VStack(alignment: .leading, spacing: 10) {
                overviewSummary(section)
                overviewActions(section)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 62, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityIdentifier("habitat.overview.\(section.kind.rawValue)")
    }

    private func overviewSummary(_ section: HabitatOverviewState.Section) -> some View {
        HStack(spacing: 12) {
            HabitatIconBadge(symbol: section.systemImage, tint: .accentColor, size: 30)

            VStack(alignment: .leading, spacing: 2.5) {
                HStack(spacing: 7) {
                    Text(L10n.text(section.title))
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Text(section.primaryContent.localized)
                        .font(.system(size: 13.5, weight: .semibold))
                        .lineLimit(1)
                }

                HStack(spacing: 6) {
                    ForEach(Array(section.factContents.enumerated()), id: \.offset) { index, fact in
                        if index > 0 {
                            Text("·")
                                .foregroundStyle(.tertiary)
                        }
                        Text(fact.localized)
                            .lineLimit(1)
                    }
                }
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            }
        }
    }

    private func overviewActions(_ section: HabitatOverviewState.Section) -> some View {
        HStack(spacing: 6) {
            ForEach(Array(section.actions.enumerated()), id: \.offset) { _, action in
                overviewAction(action)
            }
        }
    }

    @ViewBuilder
    private func overviewAction(_ action: HabitatOverviewState.Action) -> some View {
        switch action {
        case let .setHabitatVisibility(isVisible):
            Button {
                perform(action)
            } label: {
                Label(
                    action.content.localized,
                    systemImage: isVisible ? "eye" : "eye.slash"
                )
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .accessibilityIdentifier("habitat.overview.visibility")
        case let .setPositionLocked(isLocked):
            Button {
                perform(action)
            } label: {
                Label(
                    action.content.localized,
                    systemImage: isLocked ? "lock" : "lock.open"
                )
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .accessibilityIdentifier("habitat.overview.position-lock")
        case .navigate:
            Button {
                perform(action)
            } label: {
                HStack(spacing: 4) {
                    Text(action.content.localized)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                }
            }
            .buttonStyle(.borderless)
        }
    }

    private func perform(_ action: HabitatOverviewState.Action) {
        switch action {
        case let .setHabitatVisibility(isVisible):
            model.isHabitatVisible = isVisible
        case let .setPositionLocked(isLocked):
            model.setPositionLocked(isLocked)
        case let .navigate(section):
            selectedSection = section
        }
    }

    private var displayAndMotionSettings: some View {
        SettingsGroup("Display and motion") {
            scaleControl

            Divider()
                .opacity(0.6)

            HStack(spacing: 12) {
                Label(L10n.text("Motion"), systemImage: "sparkles")
                    .frame(width: 124, alignment: .leading)
                Spacer(minLength: 8)
                Picker(
                    L10n.text("Motion"),
                    selection: Binding(
                        get: { model.settings.reduceMotion },
                        set: { model.setReduceMotion($0) }
                    )
                ) {
                    Text(L10n.text("System")).tag(ReduceMotionPreference.system)
                    Text(L10n.text("Reduced")).tag(ReduceMotionPreference.reduce)
                    Text(L10n.text("Full")).tag(ReduceMotionPreference.full)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 280)
                .accessibilityIdentifier("habitat.motion")
            }

            Divider()
                .opacity(0.6)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    Label(L10n.text("Snap Position"), systemImage: "menubar.dock.rectangle")
                        .frame(width: 124, alignment: .leading)
                    Spacer(minLength: 8)
                    snapPresetButtons
                }
                VStack(alignment: .leading, spacing: 8) {
                    Label(L10n.text("Snap Position"), systemImage: "menubar.dock.rectangle")
                    snapPresetButtons
                }
            }
        }
    }

    private var snapPresetButtons: some View {
        HStack(spacing: 6) {
            ForEach(CompanionScreenSnapPreset.allCases) { preset in
                HabitatActionChip(
                    title: L10n.text(preset.titleKey),
                    symbol: preset.symbol,
                    action: { desktopController.snapToPreset(preset) }
                )
            }
        }
    }

    private var scaleControl: some View {
        HStack(spacing: 12) {
            Label(L10n.text("Scale"), systemImage: "arrow.up.left.and.arrow.down.right")
                .frame(width: 124, alignment: .leading)
            Slider(
                value: Binding(
                    get: { model.settings.scale },
                    set: { model.setScale($0) }
                ),
                in: 0.75...1.5,
                step: 0.05
            )
            .accessibilityIdentifier("habitat.scale")
            .accessibilityLabel(L10n.text("Scale"))
            .accessibilityValue(scaleAccessibilityValue)

            Text(model.settings.scale, format: .percent.precision(.fractionLength(0)))
                .font(.system(size: 12.5, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 44, alignment: .trailing)

            Button(action: { model.setScale(1) }) {
                Image(systemName: "arrow.counterclockwise")
            }
            .buttonStyle(.borderless)
            .help(L10n.text("Reset scale"))
            .accessibilityLabel(L10n.text("Reset scale"))
            .accessibilityIdentifier("habitat.scale.reset")
        }
    }

    private var scaleAccessibilityValue: String {
        model.settings.scale.formatted(.percent.precision(.fractionLength(0)))
    }

    private var interactionSettings: some View {
        SettingsGroup("Interaction") {
            Toggle(
                L10n.text("Click through the overlay"),
                isOn: Binding(
                    get: { model.settings.clickThrough },
                    set: { model.setClickThrough($0) }
                )
            )
            .accessibilityIdentifier("habitat.click-through")

            Divider()
                .opacity(0.6)

            Toggle(
                L10n.text("Lock overlay position"),
                isOn: Binding(
                    get: { model.settings.positionLocked },
                    set: { model.setPositionLocked($0) }
                )
            )
            .disabled(model.settings.clickThrough)
            .accessibilityIdentifier("habitat.position-locked")

            Divider()
                .opacity(0.6)

            Toggle(
                L10n.text("Open Codex Habitat at login"),
                isOn: Binding(
                    get: { model.settings.launchAtLogin },
                    set: { model.setLaunchAtLogin($0) }
                )
            )
            .accessibilityIdentifier("habitat.launch-at-login")

            if model.launchAtLoginStatus == .requiresApproval {
                HStack(spacing: 12) {
                    Label(
                        L10n.text("Approval required in Login Items"),
                        systemImage: "person.badge.key.fill"
                    )
                    .font(.caption)
                    .foregroundStyle(.orange)
                    Spacer()
                    Button(L10n.text("Open Settings"), action: model.openLoginItemSettings)
                        .controlSize(.small)
                }
            } else if model.launchAtLoginStatus == .unavailable {
                Label(
                    L10n.text("Login item unavailable for this app location"),
                    systemImage: "exclamationmark.triangle"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            if let errorMessage = model.errorMessage {
                Label(L10n.text(errorMessage), systemImage: "exclamationmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }
}
