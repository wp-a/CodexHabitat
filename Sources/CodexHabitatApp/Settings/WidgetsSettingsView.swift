import HabitatCore
import SwiftUI
import WidgetRuntime

struct WidgetsSettingsView: View {
    @ObservedObject var model: HabitatAppModel
    @ObservedObject var desktopController: HabitatDesktopController

    init(
        model: HabitatAppModel,
        desktopController: HabitatDesktopController? = nil
    ) {
        self.model = model
        _desktopController = ObservedObject(
            wrappedValue: desktopController ?? HabitatDesktopController()
        )
    }

    private var orderedDescriptors: [WidgetDescriptor] {
        let all = WidgetRegistry.builtIn.descriptors
        let byID = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
        let enabled = model.settings.widgetOrder.compactMap { byID[$0] }
        let enabledSet = Set(model.settings.widgetOrder)
        let disabled = all.filter { !enabledSet.contains($0.id) }
        return enabled + disabled
    }

    var body: some View {
        SettingsPage(
            "Widgets",
            subtitle: "Compact, local modules shown beside the pet"
        ) {
            livePreviewCard

            HabitatSectionCard("Desktop widgets", symbol: "rectangle.3.group.fill", padding: 0) {
                if model.settings.widgetOrder != HabitatSettings.default.widgetOrder {
                    Button(L10n.text("Reset defaults"), action: model.resetDefaultWidgets)
                        .buttonStyle(.borderless)
                        .font(.system(size: 11.5, weight: .medium))
                }
            } content: {
                VStack(spacing: 0) {
                    let items = orderedDescriptors
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, descriptor in
                        widgetRow(descriptor)
                            .padding(.horizontal, 16)
                        if index < items.count - 1 {
                            Divider()
                                .padding(.leading, 58)
                                .opacity(0.65)
                        }
                    }
                }
            }

            timerDurationsGroup
        }
    }

    private var livePreviewCard: some View {
        let theme = model.selectedTheme
        let surface = Color(habitatHex: theme.surfaceHex)
        let panel = Color(habitatHex: theme.panelHex)
        let accent = Color(habitatHex: theme.accentHex)

        return HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.text("Preview"))
                    .font(.system(size: 13.5, weight: .semibold))
                Text(L10n.text("Keep the desktop rail focused on the metrics and timers you use."))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HabitatStatusPill(
                    text: model.settings.widgetOrder.isEmpty
                        ? L10n.text("Widget rail off")
                        : L10n.format("%d widgets enabled", model.settings.widgetOrder.count),
                    tone: model.settings.widgetOrder.isEmpty ? .neutral : .accent
                )
                .padding(.top, 4)
            }

            Spacer(minLength: 12)

            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [surface, panel],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(accent.opacity(0.24), lineWidth: 1)
                    }

                if model.settings.widgetOrder.isEmpty {
                    Text(L10n.text("Widget rail off"))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color(habitatHex: theme.textHex).opacity(0.65))
                } else {
                    WidgetRailView(
                        model: desktopController.widgetModel,
                        enabledWidgets: model.settings.widgetOrder,
                        theme: theme
                    )
                }
            }
            .frame(width: 204, height: 154)
        }
        .padding(16)
        .background {
            HabitatCardSurface(cornerRadius: 13)
        }
    }

    private func widgetRow(_ descriptor: WidgetDescriptor) -> some View {
        let enabledIndex = model.settings.widgetOrder.firstIndex(of: descriptor.id)
        let isEnabled = enabledIndex != nil

        return HStack(spacing: 12) {
            HabitatIconBadge(
                symbol: descriptor.systemImage,
                tint: isEnabled ? .accentColor : .secondary,
                size: 30
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.text(descriptor.displayName))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(isEnabled ? .primary : .secondary)
                Text(L10n.text(detail(for: descriptor.id)))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if let enabledIndex {
                HStack(spacing: 2) {
                    Button {
                        model.moveWidget(descriptor.id, offset: -1)
                    } label: {
                        Image(systemName: "chevron.up")
                            .font(.system(size: 10, weight: .semibold))
                            .frame(width: 22, height: 22)
                    }
                    .buttonStyle(.borderless)
                    .disabled(enabledIndex == 0)
                    .help(L10n.text("Move up"))
                    .accessibilityLabel(L10n.text("Move up"))

                    Button {
                        model.moveWidget(descriptor.id, offset: 1)
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .semibold))
                            .frame(width: 22, height: 22)
                    }
                    .buttonStyle(.borderless)
                    .disabled(enabledIndex >= model.settings.widgetOrder.count - 1)
                    .help(L10n.text("Move down"))
                    .accessibilityLabel(L10n.text("Move down"))
                }
            }

            Toggle(
                L10n.text(descriptor.displayName),
                isOn: Binding(
                    get: { isEnabled },
                    set: { model.setWidget(descriptor.id, enabled: $0) }
                )
            )
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)
            .accessibilityIdentifier("widgets.toggle.\(descriptor.id.rawValue)")
        }
        .padding(.vertical, 10)
    }

    private var timerDurationsGroup: some View {
        SettingsGroup("Timer durations") {
            durationRow(
                titleKey: "Focus duration",
                symbol: "flame.fill",
                minutes: model.settings.pomodoroFocusMinutes,
                range: 5...90,
                step: 5,
                onChange: model.setPomodoroFocusMinutes
            )

            Divider()
                .opacity(0.6)

            durationRow(
                titleKey: "Rest duration",
                symbol: "cup.and.saucer.fill",
                minutes: model.settings.pomodoroRestMinutes,
                range: 1...30,
                step: 1,
                onChange: model.setPomodoroRestMinutes
            )

            Divider()
                .opacity(0.6)

            durationRow(
                titleKey: "Countdown duration",
                symbol: "hourglass",
                minutes: model.settings.countdownMinutes,
                range: 1...120,
                step: 5,
                onChange: model.setCountdownMinutes
            )
        }
    }

    private func durationRow(
        titleKey: String,
        symbol: String,
        minutes: Int,
        range: ClosedRange<Int>,
        step: Int,
        onChange: @escaping (Int) -> Void
    ) -> some View {
        HStack(spacing: 12) {
            HabitatIconBadge(symbol: symbol, tint: .accentColor, size: 28)
            Text(L10n.text(titleKey))
                .font(.system(size: 13, weight: .medium))
            Spacer()
            Stepper(
                value: Binding(
                    get: { minutes },
                    set: { onChange($0) }
                ),
                in: range,
                step: step
            ) {
                Text(L10n.format("%d min", minutes))
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 58, alignment: .trailing)
            }
        }
    }

    private func detail(for id: WidgetIdentifier) -> String {
        switch id {
        case .status: "Current Codex activity and connection"
        case .tokens: "Latest request input plus output Tokens"
        case .context: "Current context-window utilization"
        case .speed: "Output Token delta in the last 60 seconds"
        case .usage: "Five-hour or weekly account quota when available"
        case .clock: "Local system time"
        case .pomodoro: "Focus and rest timer"
        case .countdown: "Simple local countdown"
        }
    }
}
