//
//  ThemeManager.swift
//  SideStore
//
//  Created by Magesh K on 9/8/26.
//  Copyright © 2026 SideStore. All rights reserved.
//

import UIKit
import Combine

public enum AppAppearanceMode: String, CaseIterable, Identifiable {
    case system = "System"
    case dark   = "Dark"
    case light  = "Light"

    public var id: String { rawValue }

    public var userInterfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system: return .unspecified
        case .dark:   return .dark
        case .light:  return .light
        }
    }
}

public struct ThemePreset: Identifiable, Equatable {
    public let id: String
    public let name: String
    public let hex: String
    
    public var color: UIColor {
        UIColor(hex: hex) ?? .defaultAltPrimary
    }
    
    public static let presets: [ThemePreset] = [
        ThemePreset(id: "crepuscoloGraphite", name: "Crepuscolo Graphite", hex: "#6E6E73"),
        ThemePreset(id: "silverMist", name: "Silver Mist", hex: "#A1A1AA"),
        ThemePreset(id: "obsidianAsh", name: "Obsidian Ash", hex: "#3A3A3C"),
        ThemePreset(id: "slateSteel", name: "Slate Steel", hex: "#52525B"),
        ThemePreset(id: "smokeGray", name: "Smoke Gray", hex: "#8E8E93"),
        ThemePreset(id: "carbonFrost", name: "Carbon Frost", hex: "#C7C7CC"),
        ThemePreset(id: "crimsonDusk", name: "Crimson Dusk", hex: "#EF4444"),
        ThemePreset(id: "sapphireNight", name: "Sapphire Night", hex: "#3B82F6")
    ]
}

public final class ThemeManager: ObservableObject {
    public static let shared = ThemeManager()
    public static let themeDidChangeNotification = Notification.Name("SideStoreThemeDidChangeNotification")

    private static let userDefaultsKey = "userCustomThemeHex"
    private static let appearanceModeKey = "crepuscoloAppearanceMode"
    private static let oledBlackKey = "crepuscoloOLEDBlackEnabled"

    @Published public var primaryColor: UIColor {
        didSet {
            UserDefaults.standard.set(primaryColor.hexString, forKey: Self.userDefaultsKey)
            NotificationCenter.default.post(name: Self.themeDidChangeNotification, object: primaryColor)
            applyWindowTheme()
        }
    }

    @Published public var appearanceMode: AppAppearanceMode {
        didSet {
            UserDefaults.standard.set(appearanceMode.rawValue, forKey: Self.appearanceModeKey)
            NotificationCenter.default.post(name: Self.themeDidChangeNotification, object: primaryColor)
            applyWindowTheme()
        }
    }

    @Published public var isOLEDBlackEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isOLEDBlackEnabled, forKey: Self.oledBlackKey)
            NotificationCenter.default.post(name: Self.themeDidChangeNotification, object: primaryColor)
        }
    }

    private init() {
        if let hex = UserDefaults.standard.string(forKey: Self.userDefaultsKey),
           let color = UIColor(hex: hex) {
            self.primaryColor = color
        } else {
            self.primaryColor = .defaultAltPrimary
        }

        if let rawMode = UserDefaults.standard.string(forKey: Self.appearanceModeKey),
           let mode = AppAppearanceMode(rawValue: rawMode) {
            self.appearanceMode = mode
        } else {
            self.appearanceMode = .system
        }

        self.isOLEDBlackEnabled = UserDefaults.standard.bool(forKey: Self.oledBlackKey)
    }

    // needs proper testing across multi-window scenes on iPadOS
    public func applyWindowTheme() {
        let color = self.primaryColor
        let style = self.appearanceMode.userInterfaceStyle
        Task { @MainActor in
            if let scenes = UIApplication.alt_shared?.connectedScenes {
                for scene in scenes {
                    guard let windowScene = scene as? UIWindowScene else { continue }
                    for window in windowScene.windows {
                        window.tintColor = color
                        window.overrideUserInterfaceStyle = style
                    }
                }
            } else if let window = UIApplication.alt_shared?.alt_keyWindow {
                window.tintColor = color
                window.overrideUserInterfaceStyle = style
            }
        }
    }

    public func resetToDefault() {
        self.primaryColor = .defaultAltPrimary
        self.appearanceMode = .system
        self.isOLEDBlackEnabled = false
        UserDefaults.standard.removeObject(forKey: Self.userDefaultsKey)
        UserDefaults.standard.removeObject(forKey: Self.appearanceModeKey)
        UserDefaults.standard.removeObject(forKey: Self.oledBlackKey)
    }
}

public extension UIColor {
    convenience init?(hex: String) {
        var hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if hexSanitized.hasPrefix("#") {
            hexSanitized.remove(at: hexSanitized.startIndex)
        }

        var rgbValue: UInt64 = 0
        guard Scanner(string: hexSanitized).scanHexInt64(&rgbValue) else { return nil }

        let r, g, b, a: CGFloat
        if hexSanitized.count == 6 {
            r = CGFloat((rgbValue & 0xFF0000) >> 16) / 255.0
            g = CGFloat((rgbValue & 0x00FF00) >> 8) / 255.0
            b = CGFloat(rgbValue & 0x0000FF) / 255.0
            a = 1.0
        } else if hexSanitized.count == 8 {
            r = CGFloat((rgbValue & 0xFF000000) >> 24) / 255.0
            g = CGFloat((rgbValue & 0x00FF0000) >> 16) / 255.0
            b = CGFloat((rgbValue & 0x0000FF00) >> 8) / 255.0
            a = CGFloat(rgbValue & 0x000000FF) / 255.0
        } else {
            return nil
        }

        self.init(red: r, green: g, blue: b, alpha: a)
    }

    var rgbComponents: (r: Int, g: Int, b: Int) {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return (Int(r * 255), Int(g * 255), Int(b * 255))
    }

    var hslComponents: (h: Int, s: Int, l: Int) {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)

        let maxVal = max(r, max(g, b))
        let minVal = min(r, min(g, b))
        let delta = maxVal - minVal

        var h: CGFloat = 0
        var s: CGFloat = 0
        let l: CGFloat = (maxVal + minVal) / 2.0

        if delta != 0 {
            s = l > 0.5 ? delta / (2.0 - maxVal - minVal) : delta / (maxVal + minVal)

            if maxVal == r {
                h = (g - b) / delta + (g < b ? 6 : 0)
            } else if maxVal == g {
                h = (b - r) / delta + 2
            } else {
                h = (r - g) / delta + 4
            }
            h /= 6.0
        }

        return (Int(h * 360), Int(s * 100), Int(l * 100))
    }
}
