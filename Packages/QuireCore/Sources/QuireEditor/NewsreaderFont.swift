// Newsreader, the reading serif, embedded as a variable font (SIL OFL). Weight and optical size are
// variation axes. If anything fails, callers fall back to the system serif, so text never disappears.

import CoreText
import Foundation

enum NewsreaderFont {
    private static let weightAxis = 0x7767_6874   // 'wght'
    private static let opticalSizeAxis = 0x6F70_737A   // 'opsz'

    // Safe: font descriptors are immutable once created, and these are only read.
    nonisolated(unsafe) private static let upright = baseDescriptor("Newsreader")
    nonisolated(unsafe) private static let italic = baseDescriptor("Newsreader-Italic")

    static func make(size: CGFloat, weight: CGFloat, isItalic: Bool) -> CTFont? {
        guard let base = isItalic ? italic : upright else { return nil }
        let withWeight = CTFontDescriptorCreateCopyWithVariation(base, weightAxis as CFNumber, weight)
        let descriptor = CTFontDescriptorCreateCopyWithVariation(
            withWeight, opticalSizeAxis as CFNumber, min(max(size, 6), 72))
        return CTFontCreateWithFontDescriptor(descriptor, size, nil)
    }

    /// Maps the platform weight (-1…1) onto the font's 200–800 axis.
    static func axisValue(forWeight weight: CGFloat) -> CGFloat {
        switch weight {
        case ..<0.1: return 400
        case ..<0.27: return 500
        case ..<0.35: return 600
        default: return 700
        }
    }

    private static func baseDescriptor(_ file: String) -> CTFontDescriptor? {
        guard let url = Bundle.module.url(forResource: file, withExtension: "ttf", subdirectory: "Fonts") else {
            return nil
        }
        var failure: Unmanaged<CFError>?
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, &failure)
        let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor]
        return descriptors?.first
    }
}
