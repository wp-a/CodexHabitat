import AppKit
import Foundation
import HabitatCore
import PetRuntime
import SwiftUI
import Testing
@testable import CodexHabitatApp

@Suite("RefactoredUXAndProgressionTests")
struct RefactoredUXAndProgressionTests {
    @Test @MainActor
    func widgetReorderingAndTogglingPreserveUserCustomSequence() async throws {
        let root = FileManager.default.temporaryDirectory
            .appending(path: "CodexHabitatReorderTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = SettingsStore(root: root.appending(path: "Settings"))
        let model = HabitatAppModel(
            settingsStore: store,
            petRoot: root.appending(path: "Pets")
        )
        await model.load()

        model.setWidget(.pomodoro, enabled: true)
        model.moveWidget(.pomodoro, offset: -4)
        #expect(model.settings.widgetOrder == [.status, .pomodoro, .tokens, .context, .speed, .usage])

        // Toggling another widget off and on must keep pomodoro in its custom slot
        model.setWidget(.speed, enabled: false)
        #expect(model.settings.widgetOrder == [.status, .pomodoro, .tokens, .context, .usage])

        model.setPomodoroFocusMinutes(45)
        model.setPomodoroRestMinutes(10)
        model.setCountdownMinutes(30)
        await model.flushSettings()

        let reloaded = try await store.load()
        #expect(reloaded.widgetOrder == [.status, .pomodoro, .tokens, .context, .usage])
        #expect(reloaded.pomodoroFocusMinutes == 45)
        #expect(reloaded.pomodoroRestMinutes == 10)
        #expect(reloaded.countdownMinutes == 30)

        model.resetDefaultWidgets()
        #expect(model.settings.widgetOrder == HabitatSettings.default.widgetOrder)
    }

    @Test @MainActor
    func fittedRailHeightHugsCompactWidgetSelectionsAndCapsAtMaxHeight() {
        let twoWidgets: [WidgetIdentifier] = [.status, .tokens]
        let allWidgets = WidgetIdentifier.allCases

        let compactHeight = WidgetRailView.fittedRailHeight(for: twoWidgets)
        let fullHeight = WidgetRailView.fittedRailHeight(for: allWidgets)

        #expect(compactHeight < HabitatOverlayLayout.widgetRailSize.height)
        #expect(compactHeight == WidgetRailView.contentHeight(for: twoWidgets))
        #expect(fullHeight == HabitatOverlayLayout.widgetRailSize.height)
    }

    @Test @MainActor
    func careInteractionsApplyExactRequestedXPAndEnergyWithoutDrift() {
        let suiteName = "CodexHabitatProgressionTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = CompanionProgressionStore(defaults: defaults)
        let initialXP = store.snapshot.totalXP

        store.recordCareInteraction(xp: 15, energyDelta: 6)
        #expect(store.snapshot.totalXP == initialXP + 15)
        #expect(store.snapshot.energyPercent == 70)

        store.recordCareInteraction(xp: 50, energyDelta: 18)
        #expect(store.snapshot.totalXP == initialXP + 65)
        #expect(store.snapshot.energyPercent == 88)
    }

    @Test
    func snapPresetsAndMultiAgentShortNamesStayConsistent() {
        #expect(CompanionScreenSnapPreset.notchIsland.relativeX == 0.50)
        #expect(CompanionScreenSnapPreset.notchIsland.relativeY == 1.0)
        for entry in CompanionProgressionSnapshot.placeholder.agents {
            if entry.id == "antigravity" {
                #expect(entry.shortName == "Antigravity")
            }
        }
    }

    @Test @MainActor
    func renderWalkthroughScreenshotsWhenRequested() async throws {
        guard let dirPath = ProcessInfo.processInfo.environment["HABITAT_RENDER_WALKTHROUGH_DIR"],
              !dirPath.isEmpty
        else {
            return
        }
        let outputDir = URL(fileURLWithPath: dirPath, isDirectory: true)
        try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

        let tempRoot = FileManager.default.temporaryDirectory
            .appending(path: "CodexHabitatSnapshots-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let store = SettingsStore(root: tempRoot.appending(path: "Settings"))
        var initial = HabitatSettings.default
        initial.onboardingCompleted = true
        initial.selectedThemeID = "workbench"
        initial.selectedPetID = "cyber-neko"
        initial.favoriteThemeIDs = ["workbench", "quiet-garden"]
        try await store.save(initial)

        let model = HabitatAppModel(
            settingsStore: store,
            petRoot: tempRoot.appending(path: "EmptyPets"),
            includeBundledPets: true
        )
        await model.load()

        let desktop = HabitatDesktopController(isWidgetRailExpanded: true)
        let richSnapshot = HabitatSnapshot(
            activity: .working,
            connectionHealth: .online,
            primaryRateLimit: RateLimitSummary(
                usedPercent: 34,
                resetAt: Date().addingTimeInterval(9_000)
            ),
            secondaryRateLimit: RateLimitSummary(
                usedPercent: 18,
                resetAt: Date().addingTimeInterval(240_000)
            ),
            tokenMetrics: TokenMetricsSummary(
                inputTokens: 128_400,
                cachedInputTokens: 92_000,
                outputTokens: 14_600,
                reasoningOutputTokens: 2_100,
                totalTokens: 143_000,
                lastInputTokens: 48_200,
                lastOutputTokens: 2_340,
                modelContextWindow: 200_000,
                recentOutputTokens: 1_860,
                updatedAt: Date()
            )
        )
        desktop.apply(snapshot: richSnapshot)

        // 1. Refactored Main Settings Window (Dark)
        try await snapshotView(
            SettingsRootView(
                model: model,
                desktopController: desktop,
                visualQAOptions: HabitatVisualQALaunchOptions(arguments: [
                    "--visual-qa", "--visual-qa-appearance", "dark", "--visual-qa-settings-width", "1020",
                ])
            ),
            size: CGSize(width: 1_020, height: 760),
            appearanceName: .darkAqua,
            to: outputDir.appending(path: "after-habitat-dark.png")
        )

        // 2. Refactored Main Settings Window (Light)
        try await snapshotView(
            SettingsRootView(
                model: model,
                desktopController: desktop,
                visualQAOptions: HabitatVisualQALaunchOptions(arguments: [
                    "--visual-qa", "--visual-qa-appearance", "light", "--visual-qa-settings-width", "1020",
                ])
            ),
            size: CGSize(width: 1_020, height: 760),
            appearanceName: .aqua,
            to: outputDir.appending(path: "after-habitat-light.png")
        )

        // 3. Upgraded Widgets Studio Page
        try await snapshotView(
            WidgetsSettingsView(model: model, desktopController: desktop)
                .frame(width: 820, height: 690)
                .background(Color(nsColor: .windowBackgroundColor))
                .environment(\.colorScheme, .dark),
            size: CGSize(width: 820, height: 690),
            appearanceName: .darkAqua,
            to: outputDir.appending(path: "after-widgets-studio.png")
        )

        // 4. Redesigned Menu Bar Popover
        try await snapshotView(
            HabitatMenuBarView(
                model: model,
                desktopController: desktop,
                isUpdaterAvailable: true,
                onOpenSettings: {},
                onCheckForUpdates: {}
            )
            .background(Color(nsColor: .windowBackgroundColor))
            .environment(\.colorScheme, .dark),
            size: CGSize(width: 334, height: 470),
            appearanceName: .darkAqua,
            to: outputDir.appending(path: "after-menubar-popover.png")
        )

        // 5. Desktop Overlay HUD (Expanded + Cyber Neko + Frosted Speech Bubble)
        if let neko = model.validPets.first,
           let url = neko.spritesheetURL,
           let atlas = neko.atlas
        {
            let renderer = SpriteSheetRenderer(contentsOf: url, atlas: atlas)
            let petOverlayModel = HabitatOverlayModel(
                initialSnapshot: richSnapshot,
                availableRows: Set(0..<9),
                reduceMotion: false
            )
            petOverlayModel.showSpeechBubble("火力全开写代码中！", durationMilliseconds: 10_000)

            let hudScene = ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.08, green: 0.11, blue: 0.18),
                        Color(red: 0.05, green: 0.07, blue: 0.12),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                HStack(spacing: 12) {
                    WidgetRailView(
                        model: desktop.widgetModel,
                        enabledWidgets: [.status, .tokens, .context, .speed, .usage],
                        theme: model.selectedTheme
                    )
                    PetView(
                        model: petOverlayModel,
                        renderer: renderer,
                        renderMode: .pixelated,
                        pixelArtHint: true,
                        accentColor: Color(habitatHex: model.selectedTheme.accentHex)
                    )
                }
                .padding(20)
            }
            try await snapshotView(
                hudScene,
                size: CGSize(width: 368, height: 184),
                appearanceName: .darkAqua,
                to: outputDir.appending(path: "after-overlay-hud.png")
            )
        }
    }

    @MainActor
    private func snapshotView<V: View>(
        _ view: V,
        size: CGSize,
        appearanceName: NSAppearance.Name,
        to destination: URL
    ) async throws {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.appearance = NSAppearance(named: appearanceName)
        window.isOpaque = false
        window.backgroundColor = .clear
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(origin: .zero, size: size)
        hosting.appearance = NSAppearance(named: appearanceName)
        window.contentView = hosting
        window.displayIfNeeded()
        hosting.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(350))
        hosting.layoutSubtreeIfNeeded()
        window.displayIfNeeded()

        guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else {
            return
        }
        hosting.cacheDisplay(in: hosting.bounds, to: rep)
        if let png = rep.representation(using: .png, properties: [:]) {
            try png.write(to: destination, options: .atomic)
        }
        window.orderOut(nil)
    }
}
