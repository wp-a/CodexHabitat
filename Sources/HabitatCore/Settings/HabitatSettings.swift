import Foundation

public enum WidgetIdentifier: String, Codable, CaseIterable, Equatable, Sendable {
    case status = "codex.status"
    case tokens = "codex.tokens"
    case context = "codex.context"
    case speed = "codex.speed"
    case usage = "codex.usage"
    case clock = "system.clock"
    case pomodoro = "timer.pomodoro"
    case countdown = "timer.countdown"
}

public enum ReduceMotionPreference: String, Codable, Equatable, Sendable {
    case system
    case reduce
    case full
}

public struct OverlayPosition: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public enum HabitatSettingsError: Error, Equatable, Sendable {
    case unsupportedSchema(Int)
}

public struct HabitatSettings: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 7
    private static let themeBridgeSchemaVersion = 1
    private static let independentBridgeThemeSchemaVersion = 7
    private static let usefulMetricsSchemaVersion = 4
    private static let legacyDefaultWidgetOrder: [WidgetIdentifier] = [
        .status, .usage, .clock, .pomodoro,
    ]

    public var schemaVersion: Int
    public var selectedPetID: String?
    public var selectedThemeID: String
    public var themePetPairings: [String: String]
    public var widgetOrder: [WidgetIdentifier]
    public var overlayPositions: [String: OverlayPosition]
    public var scale: Double
    public var clickThrough: Bool
    public var positionLocked: Bool
    public var launchAtLogin: Bool
    public var reduceMotion: ReduceMotionPreference
    public var themeBridgeEnabled: Bool
    public var bridgeThemeID: String?
    public var onboardingCompleted: Bool
    public var favoriteThemeIDs: [String]
    public var recentThemeIDs: [String]
    public var pomodoroFocusMinutes: Int
    public var pomodoroRestMinutes: Int
    public var countdownMinutes: Int

    public static let `default` = HabitatSettings(
        schemaVersion: currentSchemaVersion,
        selectedPetID: nil,
        selectedThemeID: "workbench",
        themePetPairings: [:],
        widgetOrder: [.status, .tokens, .context, .speed, .usage],
        overlayPositions: [:],
        scale: 1,
        clickThrough: false,
        positionLocked: false,
        launchAtLogin: false,
        reduceMotion: .system,
        themeBridgeEnabled: false,
        bridgeThemeID: nil,
        onboardingCompleted: false,
        favoriteThemeIDs: [],
        recentThemeIDs: [],
        pomodoroFocusMinutes: 25,
        pomodoroRestMinutes: 5,
        countdownMinutes: 15
    )

    public init(
        schemaVersion: Int,
        selectedPetID: String?,
        selectedThemeID: String,
        themePetPairings: [String: String],
        widgetOrder: [WidgetIdentifier],
        overlayPositions: [String: OverlayPosition],
        scale: Double,
        clickThrough: Bool,
        positionLocked: Bool,
        launchAtLogin: Bool,
        reduceMotion: ReduceMotionPreference,
        themeBridgeEnabled: Bool,
        bridgeThemeID: String? = nil,
        onboardingCompleted: Bool = false,
        favoriteThemeIDs: [String] = [],
        recentThemeIDs: [String] = [],
        pomodoroFocusMinutes: Int = 25,
        pomodoroRestMinutes: Int = 5,
        countdownMinutes: Int = 15
    ) {
        self.schemaVersion = schemaVersion
        self.selectedPetID = selectedPetID
        self.selectedThemeID = selectedThemeID
        self.themePetPairings = themePetPairings
        self.widgetOrder = widgetOrder
        self.overlayPositions = overlayPositions
        self.scale = scale
        self.clickThrough = clickThrough
        self.positionLocked = positionLocked
        self.launchAtLogin = launchAtLogin
        self.reduceMotion = reduceMotion
        self.themeBridgeEnabled = themeBridgeEnabled
        self.bridgeThemeID = bridgeThemeID
        self.onboardingCompleted = onboardingCompleted
        self.favoriteThemeIDs = favoriteThemeIDs
        self.recentThemeIDs = recentThemeIDs
        self.pomodoroFocusMinutes = min(max(pomodoroFocusMinutes, 1), 120)
        self.pomodoroRestMinutes = min(max(pomodoroRestMinutes, 1), 60)
        self.countdownMinutes = min(max(countdownMinutes, 1), 180)
    }

    public init(from decoder: any Decoder) throws {
        let defaults = HabitatSettings.default
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let storedSchemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 0
        guard storedSchemaVersion <= HabitatSettings.currentSchemaVersion else {
            throw HabitatSettingsError.unsupportedSchema(storedSchemaVersion)
        }

        schemaVersion = HabitatSettings.currentSchemaVersion
        selectedPetID = try container.decodeIfPresent(String.self, forKey: .selectedPetID)
        selectedThemeID = try container.decodeIfPresent(String.self, forKey: .selectedThemeID)
            ?? defaults.selectedThemeID
        themePetPairings = try container.decodeIfPresent(
            [String: String].self,
            forKey: .themePetPairings
        ) ?? defaults.themePetPairings
        let decodedWidgetOrder = try container.decodeIfPresent(
            [WidgetIdentifier].self,
            forKey: .widgetOrder
        )
        if storedSchemaVersion < HabitatSettings.usefulMetricsSchemaVersion,
           decodedWidgetOrder == HabitatSettings.legacyDefaultWidgetOrder {
            widgetOrder = defaults.widgetOrder
        } else {
            widgetOrder = decodedWidgetOrder ?? defaults.widgetOrder
        }
        overlayPositions = try container.decodeIfPresent(
            [String: OverlayPosition].self,
            forKey: .overlayPositions
        ) ?? defaults.overlayPositions
        scale = try container.decodeIfPresent(Double.self, forKey: .scale) ?? defaults.scale
        clickThrough = try container.decodeIfPresent(Bool.self, forKey: .clickThrough)
            ?? defaults.clickThrough
        positionLocked = try container.decodeIfPresent(Bool.self, forKey: .positionLocked)
            ?? defaults.positionLocked
        launchAtLogin = try container.decodeIfPresent(Bool.self, forKey: .launchAtLogin)
            ?? defaults.launchAtLogin
        reduceMotion = try container.decodeIfPresent(
            ReduceMotionPreference.self,
            forKey: .reduceMotion
        ) ?? defaults.reduceMotion
        themeBridgeEnabled = storedSchemaVersion >= HabitatSettings.themeBridgeSchemaVersion
            ? try container.decodeIfPresent(Bool.self, forKey: .themeBridgeEnabled) ?? false
            : false
        if !themeBridgeEnabled {
            bridgeThemeID = nil
        } else if storedSchemaVersion >= HabitatSettings.independentBridgeThemeSchemaVersion {
            bridgeThemeID = try container.decodeIfPresent(String.self, forKey: .bridgeThemeID)
        } else {
            bridgeThemeID = selectedThemeID
        }
        onboardingCompleted = try container.decodeIfPresent(
            Bool.self,
            forKey: .onboardingCompleted
        ) ?? false
        favoriteThemeIDs = try container.decodeIfPresent(
            [String].self,
            forKey: .favoriteThemeIDs
        ) ?? []
        recentThemeIDs = try container.decodeIfPresent(
            [String].self,
            forKey: .recentThemeIDs
        ) ?? []
        pomodoroFocusMinutes = min(max(
            try container.decodeIfPresent(Int.self, forKey: .pomodoroFocusMinutes)
                ?? defaults.pomodoroFocusMinutes,
            1
        ), 120)
        pomodoroRestMinutes = min(max(
            try container.decodeIfPresent(Int.self, forKey: .pomodoroRestMinutes)
                ?? defaults.pomodoroRestMinutes,
            1
        ), 60)
        countdownMinutes = min(max(
            try container.decodeIfPresent(Int.self, forKey: .countdownMinutes)
                ?? defaults.countdownMinutes,
            1
        ), 180)
    }
}
