import AppKit
import HabitatCore
import SwiftUI

@MainActor
private enum HabitatAppEnvironment {
    static let visualQAOptions = HabitatVisualQALaunchOptions.current
    static let model = HabitatAppModel.live()
    static let settingsWindowController = HabitatSettingsWindowController()
    static let desktopController = HabitatDesktopController(
        isWidgetRailExpanded: !visualQAOptions.collapsesOverlay
    )
    static let runtimeController = HabitatRuntimeController.live()
    static let updaterController = HabitatUpdaterController()
}

struct HabitatLaunchContext: Equatable {
    let launchedAsLoginItem: Bool

    init(event: NSAppleEventDescriptor?) {
        launchedAsLoginItem = event?.paramDescriptor(
            forKeyword: AEKeyword(keyAELaunchedAsLogInItem)
        ) != nil
    }
}

enum HabitatLaunchPresentation {
    static func shouldShowSettings(
        launchedAsLoginItem: Bool,
        requiresOnboarding: Bool,
        arguments: [String]
    ) -> Bool {
        requiresOnboarding
            || arguments.contains("--show-settings")
            || !launchedAsLoginItem
    }
}

struct HabitatBridgeLaunchPolicy: Equatable {
    let allowsStatusRefresh: Bool
    let allowsWatcherResume: Bool
    let allowsPersistentBridgeStateMutation: Bool

    init(arguments: [String], environment: [String: String]) {
        let isRunningTests = environment["XCTestConfigurationFilePath"] != nil
        let isVisualQA = arguments.contains("--visual-qa")
        allowsStatusRefresh = !isRunningTests
        allowsWatcherResume = !isRunningTests && !isVisualQA
        allowsPersistentBridgeStateMutation = !isRunningTests && !isVisualQA
    }
}

struct HabitatBridgeTerminationPolicy: Equatable {
    let allowsAppearanceRestore: Bool
    let allowsPersistentBridgeStateMutation: Bool

    init(arguments: [String], environment: [String: String]) {
        let isRunningTests = environment["XCTestConfigurationFilePath"] != nil
        let isVisualQA = arguments.contains("--visual-qa")
        allowsAppearanceRestore = !isRunningTests && !isVisualQA
        allowsPersistentBridgeStateMutation = !isRunningTests && !isVisualQA
    }
}

@MainActor
enum HabitatLaunchSequence {
    static func start(
        shouldPresentSettings: Bool,
        presentSettings: () -> Void,
        bridgeWork: @escaping @MainActor @Sendable () async -> Void
    ) -> Task<Void, Never> {
        if shouldPresentSettings {
            presentSettings()
        }
        return Task {
            await bridgeWork()
        }
    }
}

@MainActor
final class HabitatApplicationDelegate: NSObject, NSApplicationDelegate {
    private let reopenAction: () -> Void
    private var launchContext = HabitatLaunchContext(event: nil)
    private var bridgeLaunchTask: Task<Void, Never>?

    override init() {
        reopenAction = {
            HabitatAppEnvironment.settingsWindowController.show(
                model: HabitatAppEnvironment.model,
                desktopController: HabitatAppEnvironment.desktopController
            )
        }
        super.init()
    }

    init(reopenAction: @escaping () -> Void) {
        self.reopenAction = reopenAction
        super.init()
    }

    func applicationWillFinishLaunching(_ notification: Notification) {
        launchContext = HabitatLaunchContext(
            event: NSAppleEventManager.shared().currentAppleEvent
        )
        if launchContext.launchedAsLoginItem {
            NSApplication.shared.setActivationPolicy(.accessory)
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Task {
            let model = HabitatAppEnvironment.model
            await model.load()
            HabitatAppEnvironment.desktopController.onOpenSettings = {
                HabitatAppEnvironment.settingsWindowController.show(
                    model: model,
                    desktopController: HabitatAppEnvironment.desktopController
                )
            }
            HabitatAppEnvironment.desktopController.bind(to: model)
            HabitatAppEnvironment.runtimeController.start(
                desktopController: HabitatAppEnvironment.desktopController
            )
            let shouldShowSettings = HabitatLaunchPresentation.shouldShowSettings(
                launchedAsLoginItem: self.launchContext.launchedAsLoginItem,
                requiresOnboarding: model.requiresOnboarding,
                arguments: CommandLine.arguments
            )
            if let sectionFlag = CommandLine.arguments.firstIndex(
                of: "--show-settings-section"
            ), CommandLine.arguments.indices.contains(sectionFlag + 1),
               let section = SettingsSection(
                rawValue: CommandLine.arguments[sectionFlag + 1]
                ) {
                model.selectedSettingsSection = section
            }
            let bridge = ThemeBridgeIntegrationModel.shared
            let bridgePolicy = HabitatBridgeLaunchPolicy(
                arguments: CommandLine.arguments,
                environment: ProcessInfo.processInfo.environment
            )
            self.bridgeLaunchTask?.cancel()
            self.bridgeLaunchTask = HabitatLaunchSequence.start(
                shouldPresentSettings: shouldShowSettings,
                presentSettings: {
                    HabitatAppEnvironment.settingsWindowController.show(
                        model: model,
                        desktopController: HabitatAppEnvironment.desktopController
                    )
                },
                bridgeWork: {
                    guard bridgePolicy.allowsStatusRefresh else { return }
                    await bridge.refresh()
                    guard !Task.isCancelled else { return }
                    if bridge.state == .ready {
                        if bridgePolicy.allowsPersistentBridgeStateMutation {
                            model.setThemeBridgeActive(false)
                        }
                        return
                    }
                    guard bridgePolicy.allowsWatcherResume,
                          model.settings.themeBridgeEnabled,
                          let bridgeThemeID = model.settings.bridgeThemeID,
                          model.codexBridgeThemeIDs.contains(bridgeThemeID)
                    else {
                        return
                    }
                    await bridge.resumeWatching(
                        themeID: bridgeThemeID,
                        approvedThemeIDs: model.codexBridgeThemeIDs
                    )
                    guard !Task.isCancelled else { return }
                    if bridge.state == .active {
                        model.setThemeBridgeActive(true, themeID: bridge.activeThemeID)
                    }
                }
            )
        }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        bridgeLaunchTask?.cancel()
        bridgeLaunchTask = nil
        ThemeBridgeIntegrationModel.shared.cancelRefresh()
        let bridgeTerminationPolicy = HabitatBridgeTerminationPolicy(
            arguments: CommandLine.arguments,
            environment: ProcessInfo.processInfo.environment
        )
        Task { @MainActor in
            await HabitatAppEnvironment.runtimeController.stop()
            if bridgeTerminationPolicy.allowsAppearanceRestore {
                await ThemeBridgeIntegrationModel.shared.restoreForApplicationTermination()
            }
            if bridgeTerminationPolicy.allowsPersistentBridgeStateMutation,
               ThemeBridgeIntegrationModel.shared.state == .ready {
                HabitatAppEnvironment.model.setThemeBridgeActive(false)
            }
            await HabitatAppEnvironment.model.flushSettings()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    func applicationShouldHandleReopen(
        _ sender: NSApplication,
        hasVisibleWindows flag: Bool
    ) -> Bool {
        reopenAction()
        return true
    }
}

struct CodexHabitatGUI: App {
    @NSApplicationDelegateAdaptor(HabitatApplicationDelegate.self) private var appDelegate
    @StateObject private var model = HabitatAppEnvironment.model

    var body: some Scene {
        MenuBarExtra {
            HabitatMenuBarView(
                model: model,
                desktopController: HabitatAppEnvironment.desktopController,
                isUpdaterAvailable: HabitatAppEnvironment.updaterController.isAvailable,
                onOpenSettings: {
                    HabitatAppEnvironment.settingsWindowController.show(
                        model: model,
                        desktopController: HabitatAppEnvironment.desktopController
                    )
                },
                onCheckForUpdates: HabitatAppEnvironment.updaterController.checkForUpdates
            )
        } label: {
            HabitatMenuBarLabel(
                desktopController: HabitatAppEnvironment.desktopController
            )
        }
        .menuBarExtraStyle(.window)
    }
}

@main
enum CodexHabitatEntryPoint {
    @MainActor
    static func main() async {
        _ = HabitatVisualQALaunchOptions.current
        if CommandLine.arguments.dropFirst() == ["--version"] {
            let version = Bundle.main.object(
                forInfoDictionaryKey: "CFBundleShortVersionString"
            ) as? String ?? HabitatCore.version
            print("Codex Habitat \(version)")
            return
        }
        if CommandLine.arguments.contains("--doctor-codex") {
            let status = await CodexDoctor.run()
            exit(status)
        }
        if CommandLine.arguments.contains("--doctor-pets") {
            let status = PetDoctor.run()
            exit(status)
        }
        if CommandLine.arguments.contains("--preview-overlay") {
            let themeID: String?
            if let themeIndex = CommandLine.arguments.firstIndex(of: "--preview-theme"),
               CommandLine.arguments.indices.contains(themeIndex + 1) {
                themeID = CommandLine.arguments[themeIndex + 1]
            } else {
                themeID = nil
            }
            OverlayPreview.run(themeID: themeID)
            return
        }
        if let previewPetIndex = CommandLine.arguments.firstIndex(of: "--preview-pet"),
           CommandLine.arguments.indices.contains(previewPetIndex + 1) {
            let status = await PetPreview.run(id: CommandLine.arguments[previewPetIndex + 1])
            exit(status)
        }
        CodexHabitatGUI.main()
    }
}
