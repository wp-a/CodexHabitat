import AppKit
import HabitatCore
import PetRuntime
import SwiftUI

struct HabitatMenuBarStatusPresentation: Equatable {
    let symbol: String
    let accessibilityTitle: String

    init(activity: AgentActivity) {
        switch activity {
        case .offline:
            (symbol, accessibilityTitle) = ("pawprint", "No activity available")
        case .resting:
            (symbol, accessibilityTitle) = ("pawprint.fill", "Codex resting")
        case .working:
            (symbol, accessibilityTitle) = ("pawprint.circle.fill", "Codex working")
        case .attention:
            (symbol, accessibilityTitle) = ("exclamationmark.bubble.fill", "Review requested")
        case .succeeded:
            (symbol, accessibilityTitle) = ("checkmark.circle.fill", "Task complete")
        case .failed:
            (symbol, accessibilityTitle) = ("exclamationmark.triangle.fill", "Needs attention")
        }
    }
}

struct HabitatMenuConnectionPresentation: Equatable {
    let title: String
    let badge: String
    let symbol: String

    init(health: ConnectionHealth) {
        switch health {
        case .online:
            (title, badge, symbol) = ("Connected", "LIVE", "network")
        case .estimated:
            (title, badge, symbol) = ("Local activity estimate", "EST.", "waveform.path.ecg")
        case .reconnecting:
            (title, badge, symbol) = (
                "Reconnecting",
                "RETRY",
                "arrow.trianglehead.2.clockwise.rotate.90"
            )
        case .offline:
            (title, badge, symbol) = ("Disconnected", "OFF", "network.slash")
        }
    }
}

struct HabitatMoveModePresentation: Equatable {
    let title: String
    let symbol: String

    init(isActive: Bool) {
        if isActive {
            (title, symbol) = ("Finish Moving", "checkmark")
        } else {
            (title, symbol) = (
                "Move Habitat",
                "arrow.up.and.down.and.arrow.left.and.right"
            )
        }
    }
}

struct HabitatMenuBarLabel: View {
    @ObservedObject var desktopController: HabitatDesktopController

    var body: some View {
        let presentation = HabitatMenuBarStatusPresentation(
            activity: desktopController.currentSnapshot.activity
        )
        Image(systemName: presentation.symbol)
            .accessibilityLabel(L10n.text(presentation.accessibilityTitle))
    }
}

struct HabitatMenuBarView: View {
    @ObservedObject var model: HabitatAppModel
    @ObservedObject var desktopController: HabitatDesktopController
    let isUpdaterAvailable: Bool
    let onOpenSettings: () -> Void
    let onCheckForUpdates: () -> Void
    @ObservedObject private var progression = CompanionProgressionStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            headerSection

            connectionCard

            multiAgentCompactRow

            telemetrySummarySection

            usageSection

            if desktopController.isVisible {
                quickCareRow
            }

            if model.settings.widgetOrder.contains(.pomodoro)
                || model.settings.widgetOrder.contains(.countdown)
            {
                HabitatMenuTimerControls(
                    model: desktopController.widgetModel,
                    showsPomodoro: model.settings.widgetOrder.contains(.pomodoro),
                    showsCountdown: model.settings.widgetOrder.contains(.countdown)
                )
            }

            Divider()
                .opacity(0.65)

            menuActionsSection
        }
        .padding(12)
        .frame(width: 334)
        .task {
            await model.load()
            progression.refreshIfNeeded()
        }
    }

    private var activePetEntry: PetLibraryEntry? {
        model.validPets.first(where: { $0.manifest?.id == model.settings.selectedPetID })
            ?? model.validPets.first
    }

    private var headerSection: some View {
        HStack(spacing: 10) {
            MenuCompanionBadge(pet: activePetEntry)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(L10n.text("Codex Habitat"))
                        .font(.system(size: 13.5, weight: .semibold))
                    HabitatStatusPill(
                        text: L10n.format("Lv.%d", progression.snapshot.level),
                        tone: .accent
                    )
                }
                Text(L10n.text(model.selectedTheme.name))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Toggle(L10n.text("Show Habitat"), isOn: $model.isHabitatVisible)
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
                .help(L10n.text("Show Habitat"))
                .accessibilityLabel(L10n.text("Show Habitat"))
                .accessibilityIdentifier("menu.show-habitat")
        }
        .padding(.horizontal, 4)
        .padding(.top, 2)
    }

    private var connectionCard: some View {
        let connection = HabitatMenuConnectionPresentation(
            health: desktopController.currentSnapshot.connectionHealth
        )
        return HStack(spacing: 9) {
            HabitatIconBadge(symbol: connection.symbol, tint: connectionTint, size: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(L10n.text(connection.title))
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                Text(L10n.text(activityTitle))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            HabitatStatusPill(
                text: L10n.text(connection.badge),
                showsDot: true,
                tone: connectionTone
            )
        }
        .padding(9)
        .background {
            HabitatCardSurface(cornerRadius: 10)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("menu.connection")
    }

    private var multiAgentCompactRow: some View {
        HStack(spacing: 6) {
            ForEach(progression.snapshot.agents) { agent in
                let isDetected = agent.status != .notDetected
                let dotColor = isDetected
                    ? Color(habitatHex: agent.tintHex)
                    : Color.secondary.opacity(0.32)
                HStack(spacing: 4) {
                    Circle()
                        .fill(dotColor)
                        .frame(width: 5.5, height: 5.5)
                    Text(agent.shortName)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(isDetected ? .primary : .secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    Spacer(minLength: 2)
                    if agent.sessionCount > 0 {
                        Text("\(agent.sessionCount)")
                            .font(.system(size: 9.5, weight: .semibold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .fixedSize()
                    }
                }
                .padding(.horizontal, 6.5)
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity)
                .background {
                    HabitatCardSurface(cornerRadius: 8)
                }
            }
        }
    }

    @ViewBuilder
    private var telemetrySummarySection: some View {
        if let metrics = desktopController.currentSnapshot.tokenMetrics {
            HStack(spacing: 6) {
                menuMetricPill(
                    title: L10n.text("Latest request"),
                    value: metrics.latestRequestTokens.map(WidgetRailView.compactCount) ?? "--"
                )
                menuMetricPill(
                    title: L10n.text("Context"),
                    value: metrics.contextUsedPercent.map { "\(Int($0.rounded()))%" } ?? "--"
                )
                menuMetricPill(
                    title: L10n.text("Task cumulative"),
                    value: WidgetRailView.compactCount(metrics.taskCumulativeTokens)
                )
            }
        }
    }

    private func menuMetricPill(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .rounded).monospacedDigit())
                .lineLimit(1)
        }
        .padding(.horizontal, 8.5)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            HabitatCardSurface(cornerRadius: 8)
        }
    }

    @ViewBuilder
    private var usageSection: some View {
        let snapshot = desktopController.currentSnapshot
        let primary = snapshot.primaryRateLimit
        let secondary = snapshot.secondaryRateLimit
        if primary?.usedPercent != nil || secondary?.usedPercent != nil {
            VStack(spacing: 7) {
                quotaRow(titleKey: "5-hour limit", limit: primary)
                quotaRow(titleKey: "Weekly limit", limit: secondary)
            }
            .padding(9)
            .background {
                HabitatCardSurface(cornerRadius: 10)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(L10n.text("Account usage"))
        }
    }

    @ViewBuilder
    private func quotaRow(titleKey: String, limit: RateLimitSummary?) -> some View {
        if let usedPercent = limit?.usedPercent {
            let percent = min(max(usedPercent, 0), 100)
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(L10n.text(titleKey))
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(quotaDetailText(percent: percent, resetAt: limit?.resetAt))
                        .font(.system(size: 10.5, design: .rounded).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                ProgressView(value: percent, total: 100)
                    .progressViewStyle(.linear)
                    .controlSize(.small)
                    .tint(percent >= 90 ? Color(nsColor: .systemOrange) : .accentColor)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(L10n.text(titleKey))
            .accessibilityValue(quotaDetailText(percent: percent, resetAt: limit?.resetAt))
        }
    }

    private func quotaDetailText(percent: Double, resetAt: Date?) -> String {
        let used = "\(Int(percent.rounded()))%"
        guard let reset = WidgetRailView.quotaResetText(resetAt) else { return used }
        return "\(used) · \(reset)"
    }

    private var quickCareRow: some View {
        HStack(spacing: 6) {
            HabitatActionChip(
                title: L10n.text("Pat Companion"),
                symbol: "hand.wave.fill",
                action: desktopController.patPet
            )
            .accessibilityIdentifier("menu.pat-companion")

            HabitatActionChip(
                title: L10n.text("Feed Energy"),
                symbol: "bolt.heart.fill",
                action: desktopController.feedSnack
            )

            Spacer(minLength: 0)

            Menu {
                ForEach(CompanionScreenSnapPreset.allCases) { preset in
                    Button {
                        desktopController.snapToPreset(preset)
                    } label: {
                        Label(L10n.text(preset.titleKey), systemImage: preset.symbol)
                    }
                }
            } label: {
                Image(systemName: "menubar.dock.rectangle")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 24, height: 22)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help(L10n.text("Snap Position"))
        }
    }

    private var menuActionsSection: some View {
        VStack(spacing: 2) {
            let moveMode = HabitatMoveModePresentation(
                isActive: desktopController.isTemporaryMoveMode
            )
            HabitatMenuRowButton(
                title: L10n.text(moveMode.title),
                symbol: moveMode.symbol,
                isDisabled: !desktopController.isVisible,
                action: toggleMoveMode
            )
            .accessibilityIdentifier("menu.move-habitat")

            HabitatMenuRowButton(
                title: L10n.text("Settings…"),
                symbol: "gearshape",
                trailingText: "⌘,",
                action: onOpenSettings
            )
            .keyboardShortcut(",")
            .accessibilityIdentifier("menu.settings")

            if isUpdaterAvailable {
                HabitatMenuRowButton(
                    title: L10n.text("Check for Updates…"),
                    symbol: "arrow.down.circle",
                    action: onCheckForUpdates
                )
                .accessibilityIdentifier("menu.check-for-updates")
            }

            Divider()
                .padding(.vertical, 3)
                .opacity(0.65)

            HabitatMenuRowButton(
                title: L10n.text("Quit Codex Habitat"),
                symbol: "power",
                trailingText: "⌘Q",
                action: { NSApp.terminate(nil) }
            )
            .keyboardShortcut("q")
            .accessibilityIdentifier("menu.quit")
        }
    }

    private func toggleMoveMode() {
        if desktopController.isTemporaryMoveMode {
            desktopController.endTemporaryMoveMode()
        } else {
            desktopController.beginTemporaryMoveMode()
        }
    }

    private var connectionTone: HabitatSemanticTone {
        switch desktopController.currentSnapshot.connectionHealth {
        case .online: .positive
        case .estimated, .reconnecting: .warning
        case .offline: .neutral
        }
    }

    private var connectionTint: Color {
        connectionTone.foreground()
    }

    private var activityTitle: String {
        switch desktopController.currentSnapshot.activity {
        case .resting: "Codex resting"
        case .working: "Codex working"
        case .attention: "Review requested"
        case .succeeded: "Task complete"
        case .failed: "Needs attention"
        case .offline: "No activity available"
        }
    }
}

private struct MenuCompanionBadge: View {
    let pet: PetLibraryEntry?
    @State private var image: CGImage?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color.primary.opacity(0.06))
                .overlay {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.8)
                }
            if let image {
                Image(decorative: image, scale: 1, orientation: .up)
                    .resizable()
                    .interpolation(.none)
                    .aspectRatio(contentMode: .fit)
                    .padding(3)
            } else {
                Image(systemName: "pawprint.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.tint)
            }
        }
        .frame(width: 34, height: 34)
        .task(id: pet?.packageURL) {
            guard let pet else {
                image = nil
                return
            }
            image = await PetThumbnailStore.shared.image(for: pet)
        }
    }
}

private struct HabitatMenuTimerControls: View {
    @ObservedObject var model: WidgetRailModel
    let showsPomodoro: Bool
    let showsCountdown: Bool

    var body: some View {
        VStack(spacing: 6) {
            if showsPomodoro {
                timerRow(
                    title: model.pomodoroSnapshot.phase == .rest ? "Rest" : "Focus",
                    duration: model.pomodoroSnapshot.remainingSeconds,
                    isRunning: model.pomodoroSnapshot.isRunning,
                    toggle: model.togglePomodoro,
                    reset: model.resetPomodoro
                )
            }
            if showsCountdown {
                timerRow(
                    title: "Countdown",
                    duration: model.countdownSnapshot.remainingSeconds,
                    isRunning: model.countdownSnapshot.isRunning,
                    toggle: model.toggleCountdown,
                    reset: model.resetCountdown
                )
            }
        }
        .padding(9)
        .background {
            HabitatCardSurface(cornerRadius: 10)
        }
    }

    private func timerRow(
        title: String,
        duration: Int,
        isRunning: Bool,
        toggle: @escaping () -> Void,
        reset: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 9) {
            Image(systemName: title == "Countdown" ? "hourglass" : "timer")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(.tint)
                .frame(width: 18)
            VStack(alignment: .leading, spacing: 1) {
                Text(L10n.text(title))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                Text(formattedDuration(duration))
                    .font(.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit())
            }
            Spacer()
            menuTimerButton(
                systemImage: isRunning ? "pause.fill" : "play.fill",
                label: L10n.format(isRunning ? "Pause %@" : "Start %@", L10n.text(title)),
                isProminent: isRunning,
                action: toggle
            )
            menuTimerButton(
                systemImage: "arrow.counterclockwise",
                label: L10n.format("Reset %@", L10n.text(title)),
                isProminent: false,
                action: reset
            )
        }
    }

    private func menuTimerButton(
        systemImage: String,
        label: String,
        isProminent: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(isProminent ? Color.accentColor : .primary)
                .frame(width: 26, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(
            isProminent ? Color.accentColor.opacity(0.15) : Color.primary.opacity(0.06),
            in: RoundedRectangle(cornerRadius: 6, style: .continuous)
        )
        .help(label)
        .accessibilityLabel(label)
    }

    private func formattedDuration(_ seconds: Int) -> String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}
