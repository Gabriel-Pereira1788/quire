// Aliases that let the Markdown styler run on both the AppKit and UIKit text systems.

import SwiftUI

#if canImport(UIKit)
import UIKit
public typealias PlatformFont = UIFont
public typealias PlatformColor = UIColor
public typealias PlatformTraits = UITraitCollection
#else
import AppKit
public typealias PlatformFont = NSFont
public typealias PlatformColor = NSColor
public typealias PlatformTraits = NSAppearance
#endif

extension PlatformFont {
    static func serif(_ size: CGFloat, weight: PlatformFont.Weight = .regular, italic: Bool = false) -> PlatformFont {
        let axis = NewsreaderFont.axisValue(forWeight: weight.rawValue)
        if let font = NewsreaderFont.make(size: size, weight: axis, isItalic: italic) { return font as PlatformFont }
        return systemSerif(size, weight: weight, italic: italic)
    }

    private static func systemSerif(_ size: CGFloat, weight: PlatformFont.Weight, italic: Bool) -> PlatformFont {
        let base = PlatformFont.systemFont(ofSize: size, weight: weight)
        var descriptor = base.fontDescriptor
        if let serif = descriptor.withDesign(.serif) { descriptor = serif }
        #if canImport(UIKit)
        if italic, let slanted = descriptor.withSymbolicTraits(.traitItalic) { descriptor = slanted }
        return PlatformFont(descriptor: descriptor, size: size)
        #else
        if italic { descriptor = descriptor.withSymbolicTraits(.italic) }
        return PlatformFont(descriptor: descriptor, size: size) ?? base
        #endif
    }

    var isBold: Bool {
        #if canImport(UIKit)
        fontDescriptor.symbolicTraits.contains(.traitBold)
        #else
        fontDescriptor.symbolicTraits.contains(.bold)
        #endif
    }

    var isItalic: Bool {
        #if canImport(UIKit)
        fontDescriptor.symbolicTraits.contains(.traitItalic)
        #else
        fontDescriptor.symbolicTraits.contains(.italic)
        #endif
    }

    static func mono(_ size: CGFloat) -> PlatformFont {
        monospacedSystemFont(ofSize: size, weight: .regular)
    }
}
