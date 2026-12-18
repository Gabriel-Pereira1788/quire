// "Ink and pencil": the author writes in ink, the AI in pencil. Every color has a light and a dark value.

import SwiftUI

#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

public struct ColorPair: Sendable {
    public let light: UInt32
    public let dark: UInt32

    public init(light: UInt32, dark: UInt32) {
        self.light = light
        self.dark = dark
    }
}

public enum Palette {
    public static let paper = ColorPair(light: 0xFBFAF7, dark: 0x161514)
    public static let surface = ColorPair(light: 0xF3F1EC, dark: 0x1E1D1B)
    public static let card = ColorPair(light: 0xFFFFFF, dark: 0x262421)
    public static let hairline = ColorPair(light: 0xE4E0D8, dark: 0x34312D)
    public static let ink = ColorPair(light: 0x1D1B18, dark: 0xECE8E1)
    public static let ink2 = ColorPair(light: 0x5F5A52, dark: 0xA9A398)
    public static let mark = ColorPair(light: 0x8A847A, dark: 0x7A746B)
    public static let accent = ColorPair(light: 0x2E5C88, dark: 0x8FB6DE)
    public static let accentHover = ColorPair(light: 0x1F4466, dark: 0xB5CFEA)
    public static let onAccent = ColorPair(light: 0xFFFFFF, dark: 0x161514)
    public static let pencil = ColorPair(light: 0x46544D, dark: 0xA9B8B0)
    public static let newIdea = ColorPair(light: 0x7A4E00, dark: 0xF0C677)
    public static let newIdeaFill = ColorPair(light: 0xF6EAD2, dark: 0x3A2E17)
    public static let removed = ColorPair(light: 0x8A3B12, dark: 0xF2A982)
    public static let removedFill = ColorPair(light: 0xF7E3D7, dark: 0x3B2419)
    public static let inserted = ColorPair(light: 0x2F4A3D, dark: 0xB7D3C4)
    public static let insertedFill = ColorPair(light: 0xE2ECE6, dark: 0x1F2D26)
    public static let error = ColorPair(light: 0x9B2C2C, dark: 0xE58A8A)
    /// Budget still available (the usage ring). Green reads as "left to spend" at a glance.
    public static let available = ColorPair(light: 0x2E8B57, dark: 0x5BC98B)
    /// Claude's brand terracotta, for its mark only.
    public static let claude = ColorPair(light: 0xD97757, dark: 0xE08A6C)
    public static let selection = ColorPair(light: 0xCFDDEB, dark: 0x2E4560)

    public static let sidebar = ColorPair(light: 0xEFEDE7, dark: 0x1A1917)
    public static let searchFill = ColorPair(light: 0xE4E1DA, dark: 0x2B2926)
    public static let fill = ColorPair(light: 0xF0EEE8, dark: 0x2B2926)
    public static let rowSelected = ColorPair(light: 0xE0DCD3, dark: 0x34312D)
    public static let fieldBorder = ColorPair(light: 0xDAD5CC, dark: 0x4A463F)
    public static let userBubble = ColorPair(light: 0xE6E2DA, dark: 0x34312D)
    public static let noticeFill = ColorPair(light: 0xFBF3E3, dark: 0x2E2515)
    public static let noticeBorder = ColorPair(light: 0xE8D2A4, dark: 0x5C4A26)
    public static let errorFill = ColorPair(light: 0xFBECEC, dark: 0x3B1F1F)
    public static let errorBorder = ColorPair(light: 0xEBC4C4, dark: 0x5A2E2E)
}

private struct RGB {
    let red: CGFloat
    let green: CGFloat
    let blue: CGFloat

    init(_ hex: UInt32) {
        red = CGFloat((hex >> 16) & 0xFF) / 255
        green = CGFloat((hex >> 8) & 0xFF) / 255
        blue = CGFloat(hex & 0xFF) / 255
    }
}

#if canImport(UIKit)
extension UIColor {
    public convenience init(_ pair: ColorPair, alpha: CGFloat = 1) {
        self.init { traits in
            let rgb = RGB(traits.userInterfaceStyle == .dark ? pair.dark : pair.light)
            return UIColor(red: rgb.red, green: rgb.green, blue: rgb.blue, alpha: alpha)
        }
    }
}

extension SwiftUI.Color {
    public init(_ pair: ColorPair, alpha: Double = 1) {
        self.init(uiColor: UIColor(pair, alpha: alpha))
    }
}
#else
extension NSColor {
    public convenience init(_ pair: ColorPair, alpha: CGFloat = 1) {
        self.init(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let rgb = RGB(isDark ? pair.dark : pair.light)
            return NSColor(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: alpha)
        }
    }
}

extension SwiftUI.Color {
    public init(_ pair: ColorPair, alpha: Double = 1) {
        self.init(nsColor: NSColor(pair, alpha: alpha))
    }
}
#endif
