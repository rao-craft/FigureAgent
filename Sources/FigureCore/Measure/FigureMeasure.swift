//  WHAT: How wide a run of words is drawn, measured with CoreText: the three faces a figure is set in (sans, serif,
//        monospace), each read as the widest of the fonts in its stack that this Mac has, at the size, weight, slant
//        and letter spacing the figure gives it.
//  PIN:  THE WIDEST OF THE STACK. A figure is an SVG a browser sets in the first font of the stack it has: San Francisco,
//        New York and SF Mono on a Mac or a phone, Helvetica, Georgia and Menlo elsewhere. Measuring the widest of those
//        this Mac holds keeps the words inside their boxes on any of them.
//  PIN:  NOTHING IS GUESSED FROM A CHARACTER COUNT. A count is only ever said in a refusal, as the fix.

import AppKit
import CoreText
import Foundation

/// The three faces a figure is set in, each a CSS font stack.
public enum FigureFace: String, Codable, Sendable, CaseIterable {
    case sans, serif, mono

    /// The class the drawing's stylesheet names it by.
    var css: String {
        switch self {
        case .sans: return "s"
        case .serif: return "r"
        case .mono: return "m"
        }
    }

    /// The stack, as the drawing's stylesheet writes it.
    var stack: String {
        switch self {
        case .sans: return "-apple-system, BlinkMacSystemFont, 'SF Pro Text', 'Helvetica Neue', Arial, sans-serif"
        case .serif: return "ui-serif, 'New York', Georgia, 'Times New Roman', serif"
        case .mono: return "ui-monospace, 'SF Mono', Menlo, Consolas, monospace"
        }
    }

    init?(css: String) {
        guard let face = Self.allCases.first(where: { $0.css == css }) else { return nil }
        self = face
    }
}

/// How a run of words is set.
public struct FigureStyle: Equatable, Sendable {
    public var face: FigureFace
    public var size: Double
    public var bold: Bool
    public var italic: Bool
    /// Letter spacing, in em.
    public var spacing: Double

    public init(_ face: FigureFace, _ size: Double, bold: Bool = false, italic: Bool = false, spacing: Double = 0) {
        self.face = face; self.size = size; self.bold = bold; self.italic = italic; self.spacing = spacing
    }

    func sized(_ size: Double) -> FigureStyle {
        var copy = self
        copy.size = size
        return copy
    }
}

public enum FigureMeasure {
    /// The width `text` is drawn at in `style`, in CSS pixels.
    public static func width(_ text: String, _ style: FigureStyle) -> Double {
        guard !text.isEmpty else { return 0 }
        var widest = 0.0
        for font in fonts(style) {
            let attributed = NSAttributedString(string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
            let line = CTLineCreateWithAttributedString(attributed)
            widest = max(widest, CTLineGetTypographicBounds(line, nil, nil, nil))
        }
        return widest + style.spacing * style.size * Double(text.count)
    }

    /// The families measured for a face on this Mac, the stack's order kept.
    public static func families(_ face: FigureFace) -> [String] {
        fonts(FigureStyle(face, 10)).map { CTFontCopyFamilyName($0) as String }
    }

    // MARK: - Fonts

    private struct Key: Hashable {
        let face: FigureFace
        let tenths: Int
        let bold: Bool
        let italic: Bool
    }

    private final class Cache: @unchecked Sendable {
        private let lock = NSLock()
        private var held: [Key: [CTFont]] = [:]

        func fonts(_ key: Key, make: () -> [CTFont]) -> [CTFont] {
            lock.lock()
            defer { lock.unlock() }
            if let fonts = held[key] { return fonts }
            let fonts = make()
            held[key] = fonts
            return fonts
        }
    }

    private static let cache = Cache()

    private static func fonts(_ style: FigureStyle) -> [CTFont] {
        let key = Key(face: style.face, tenths: Int((style.size * 10).rounded()), bold: style.bold, italic: style.italic)
        return cache.fonts(key) {
            let size = CGFloat(key.tenths) / 10
            var traits: CTFontSymbolicTraits = []
            if style.bold { traits.insert(.traitBold) }
            if style.italic { traits.insert(.traitItalic) }
            return stack(style.face, size: size).map { font in
                guard !traits.isEmpty else { return font }
                return CTFontCreateCopyWithSymbolicTraits(font, size, nil, traits, [.traitBold, .traitItalic]) ?? font
            }
        }
    }

    /// The fonts of a face's stack this Mac has, the system's first.
    private static func stack(_ face: FigureFace, size: CGFloat) -> [CTFont] {
        switch face {
        case .sans:
            let system: [CTFont] = CTFontCreateUIFontForLanguage(.system, size, nil).map { [$0] } ?? []
            return system + named(["Helvetica Neue", "Arial"], size: size)
        case .serif:
            var fonts: [CTFont] = []
            if let descriptor = NSFont.systemFont(ofSize: size).fontDescriptor.withDesign(.serif), let font = NSFont(descriptor: descriptor, size: size) {
                fonts.append(font as CTFont)
            }
            return fonts + named(["Georgia", "Times New Roman"], size: size)
        case .mono:
            return [NSFont.monospacedSystemFont(ofSize: size, weight: .regular) as CTFont] + named(["Menlo"], size: size)
        }
    }

    /// The fonts called `names` that are installed: CoreText answers a missing name with another font, which is left out.
    private static func named(_ names: [String], size: CGFloat) -> [CTFont] {
        names.compactMap { name in
            let font = CTFontCreateWithName(name as CFString, size, nil)
            return (CTFontCopyFamilyName(font) as String) == name ? font : nil
        }
    }
}

/// Words made to fit a width: the size they are set at and the lines they are broken into.
struct FigureFit: Equatable {
    var size: Double
    var lines: [String]

    /// `text` on one line at `style`'s size; then smaller, down to `floor`; then on more lines, up to `lines`, again
    /// from the full size down. Nil when it fits no way. Sizes are tried to a tenth and the last of them is the floor
    /// itself, so the size a fit says is the size it was measured at, and what fits at the floor is never refused.
    static func fit(_ text: String, _ style: FigureStyle, width: Double, floor: Double, lines maxLines: Int = 1) -> FigureFit? {
        let top = tenth(style.size), bottom = min(top, tenth(floor))
        for count in 1...max(1, maxLines) {
            var size = top
            while true {
                if let lines = wrap(text, into: count, style.sized(size), width: width) { return FigureFit(size: size, lines: lines) }
                guard size > bottom + 0.001 else { break }
                size = max(bottom, tenth(size - 0.2))
            }
        }
        return nil
    }

    private static func tenth(_ value: Double) -> Double { (value * 10).rounded() / 10 }

    /// `text` broken at its spaces into exactly `count` lines no wider than `width`, as even as they can be.
    static func wrap(_ text: String, into count: Int, _ style: FigureStyle, width: Double) -> [String]? {
        if count <= 1 { return FigureMeasure.width(text, style) <= width ? [text] : nil }
        let words = text.split(separator: " ").map(String.init)
        guard words.count >= count else { return nil }
        if count == 2 {
            var best: (lines: [String], widest: Double)?
            for cut in 1..<words.count {
                let first = words[..<cut].joined(separator: " "), second = words[cut...].joined(separator: " ")
                let widest = max(FigureMeasure.width(first, style), FigureMeasure.width(second, style))
                if widest <= width, widest < (best?.widest ?? .infinity) { best = ([first, second], widest) }
            }
            return best?.lines
        }
        var lines: [String] = [], current = ""
        for word in words {
            let tried = current.isEmpty ? word : current + " " + word
            if FigureMeasure.width(tried, style) <= width { current = tried; continue }
            guard !current.isEmpty else { return nil }
            lines.append(current)
            current = word
            guard FigureMeasure.width(current, style) <= width else { return nil }
        }
        if !current.isEmpty { lines.append(current) }
        return lines.count <= count ? lines : nil
    }

    /// How many characters of `text`, from its start, fit in `width` on at most `lines` lines at `style`: the longest
    /// beginning the rule that refused it (`fit`, at the floor) takes. Only ever said in a refusal, as the length to
    /// aim for, so it is found by fitting and never by a ratio: a length it names is one that draws.
    static func capacity(_ text: String, _ style: FigureStyle, width: Double, lines: Int = 1) -> Int {
        let characters = Array(text)
        var low = 0, high = characters.count
        while low < high {
            let middle = (low + high + 1) / 2
            let tried = String(characters[..<middle]).trimmingCharacters(in: .whitespaces)
            if fit(tried, style, width: width, floor: style.size, lines: lines) != nil { low = middle } else { high = middle - 1 }
        }
        return max(1, low)
    }
}
