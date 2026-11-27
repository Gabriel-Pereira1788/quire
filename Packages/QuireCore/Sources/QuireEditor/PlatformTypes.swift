// Aliases that let the Markdown styler run on both the AppKit and UIKit text systems.

import SwiftUI

#if canImport(UIKit)
import UIKit
public typealias PlatformFont = UIFont
public typealias PlatformColor = UIColor
#else
import AppKit
public typealias PlatformFont = NSFont
public typealias PlatformColor = NSColor
#endif

extension PlatformFont {
    static func serif(_ size: CGFloat, weight: PlatformFont.Weight = .regular, italic: Bool = false) -> PlatformFont {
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

    static func mono(_ size: CGFloat) -> PlatformFont {
        monospacedSystemFont(ofSize: size, weight: .regular)
    }
}
