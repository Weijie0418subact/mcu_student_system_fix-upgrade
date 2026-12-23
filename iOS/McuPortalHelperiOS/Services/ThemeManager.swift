import Foundation
import Observation
import SwiftUI
import UIKit

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        var rgb: UInt64 = 0
        guard Scanner(string: cleaned).scanHexInt64(&rgb) else {
            self = Color(red: 0.082, green: 0.498, blue: 0.388)
            return
        }
        switch cleaned.count {
        case 6:
            let r = Double((rgb >> 16) & 0xFF) / 255.0
            let g = Double((rgb >> 8) & 0xFF) / 255.0
            let b = Double(rgb & 0xFF) / 255.0
            self = Color(red: r, green: g, blue: b)
        case 8:
            let a = Double((rgb >> 24) & 0xFF) / 255.0
            let r = Double((rgb >> 16) & 0xFF) / 255.0
            let g = Double((rgb >> 8) & 0xFF) / 255.0
            let b = Double(rgb & 0xFF) / 255.0
            self = Color(red: r, green: g, blue: b, opacity: a)
        default:
            self = Color(red: 0.082, green: 0.498, blue: 0.388)
        }
    }

    func toHex() -> String {
        let uiColor = UIColor(self)
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        guard uiColor.getRed(&r, green: &g, blue: &b, alpha: &a) else {
            return "#157F63"
        }
        return String(
            format: "#%02X%02X%02X",
            Int(round(min(max(r, 0), 1) * 255)),
            Int(round(min(max(g, 0), 1) * 255)),
            Int(round(min(max(b, 0), 1) * 255))
        )
    }
}

enum AppAppearanceMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "跟隨系統"
        case .light: return "淺色模式"
        case .dark: return "深色模式"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

struct ThemePreset: Identifiable, Sendable {
    var id: String { hex }
    let name: String
    let hex: String
    let subtitle: String
}

@MainActor
@Observable
final class ThemeManager {
    static let shared = ThemeManager()

    static let presets: [ThemePreset] = [
        ThemePreset(name: "銘傳經典綠", hex: "#157F63", subtitle: "經典穩重"),
        ThemePreset(name: "薄荷蘇打", hex: "#06B6D4", subtitle: "清爽透亮"),
        ThemePreset(name: "電光紫羅蘭", hex: "#8B5CF6", subtitle: "潮流活力"),
        ThemePreset(name: "蜜桃珊瑚", hex: "#FB7185", subtitle: "溫柔亮眼"),
        ThemePreset(name: "落日暖橘", hex: "#F97316", subtitle: "元氣滿點"),
        ThemePreset(name: "海鹽晴空藍", hex: "#3B82F6", subtitle: "俐落清新"),
        ThemePreset(name: "青檸萊姆", hex: "#65A30D", subtitle: "鮮活自然"),
        ThemePreset(name: "莓果氣泡粉", hex: "#EC4899", subtitle: "甜酷撞色")
    ]

    private enum Keys {
        static let appearance = "mcu.ios.theme.appearance"
        static let primaryHex = "mcu.ios.theme.primaryHex"
        static let useCustomButton = "mcu.ios.theme.useCustomButton"
        static let buttonHex = "mcu.ios.theme.buttonHex"
        static let useCustomSchedule = "mcu.ios.theme.useCustomSchedule"
        static let scheduleHex = "mcu.ios.theme.scheduleHex"
        static let useCustomScore = "mcu.ios.theme.useCustomScore"
        static let scoreHex = "mcu.ios.theme.scoreHex"
        static let useCustomAttendance = "mcu.ios.theme.useCustomAttendance"
        static let attendanceHex = "mcu.ios.theme.attendanceHex"
    }

    private enum Defaults {
        static let primary = "#157F63"
        static let schedule = "#3B82F6"
        static let score = "#D97706"
    }

    var appearanceMode: AppAppearanceMode {
        didSet { UserDefaults.standard.set(appearanceMode.rawValue, forKey: Keys.appearance) }
    }

    var primaryHex: String {
        didSet { UserDefaults.standard.set(primaryHex, forKey: Keys.primaryHex) }
    }

    var useCustomButtonColor: Bool {
        didSet { UserDefaults.standard.set(useCustomButtonColor, forKey: Keys.useCustomButton) }
    }
    var buttonHex: String {
        didSet { UserDefaults.standard.set(buttonHex, forKey: Keys.buttonHex) }
    }

    var useCustomScheduleColor: Bool {
        didSet { UserDefaults.standard.set(useCustomScheduleColor, forKey: Keys.useCustomSchedule) }
    }
    var scheduleHex: String {
        didSet { UserDefaults.standard.set(scheduleHex, forKey: Keys.scheduleHex) }
    }

    var useCustomScoreColor: Bool {
        didSet { UserDefaults.standard.set(useCustomScoreColor, forKey: Keys.useCustomScore) }
    }
    var scoreHex: String {
        didSet { UserDefaults.standard.set(scoreHex, forKey: Keys.scoreHex) }
    }

    var useCustomAttendanceColor: Bool {
        didSet { UserDefaults.standard.set(useCustomAttendanceColor, forKey: Keys.useCustomAttendance) }
    }
    var attendanceHex: String {
        didSet { UserDefaults.standard.set(attendanceHex, forKey: Keys.attendanceHex) }
    }

    /// Transient state used to replay the animated launch splash on demand from Settings.
    var isShowingReplaySplash: Bool = false

    var primaryColor: Color { Color(hex: primaryHex) }
    var buttonColor: Color { useCustomButtonColor ? Color(hex: buttonHex) : primaryColor }
    var scheduleColor: Color { useCustomScheduleColor ? Color(hex: scheduleHex) : primaryColor }
    var scoreColor: Color { useCustomScoreColor ? Color(hex: scoreHex) : Color(hex: Defaults.score) }
    var attendanceColor: Color { useCustomAttendanceColor ? Color(hex: attendanceHex) : primaryColor }

    private init() {
        let d = UserDefaults.standard
        let storedAppearance = d.string(forKey: Keys.appearance) ?? AppAppearanceMode.system.rawValue
        self.appearanceMode = AppAppearanceMode(rawValue: storedAppearance) ?? .system

        let storedPrimary = d.string(forKey: Keys.primaryHex) ?? Defaults.primary
        self.primaryHex = storedPrimary
        self.useCustomButtonColor = d.bool(forKey: Keys.useCustomButton)
        self.buttonHex = d.string(forKey: Keys.buttonHex) ?? storedPrimary
        self.useCustomScheduleColor = d.bool(forKey: Keys.useCustomSchedule)
        self.scheduleHex = d.string(forKey: Keys.scheduleHex) ?? Defaults.schedule
        self.useCustomScoreColor = d.bool(forKey: Keys.useCustomScore)
        self.scoreHex = d.string(forKey: Keys.scoreHex) ?? Defaults.score
        self.useCustomAttendanceColor = d.bool(forKey: Keys.useCustomAttendance)
        self.attendanceHex = d.string(forKey: Keys.attendanceHex) ?? storedPrimary
    }

    func applyPreset(_ preset: ThemePreset) {
        primaryHex = preset.hex
        if !useCustomButtonColor { buttonHex = preset.hex }
        if !useCustomScheduleColor { scheduleHex = preset.hex }
        if !useCustomAttendanceColor { attendanceHex = preset.hex }
    }

    func resetAllToDefault() {
        appearanceMode = .system
        primaryHex = Defaults.primary
        useCustomButtonColor = false
        buttonHex = Defaults.primary
        useCustomScheduleColor = false
        scheduleHex = Defaults.schedule
        useCustomScoreColor = false
        scoreHex = Defaults.score
        useCustomAttendanceColor = false
        attendanceHex = Defaults.primary
    }
}
