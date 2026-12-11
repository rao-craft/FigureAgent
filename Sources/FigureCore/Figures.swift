//  WHAT: The three things figure does, on a folder: `draw` a description into `public/blog-assets/<slug>/NN-name.svg`
//        and read the file back; `read` the description a drawn figure carries; `check` a folder's figures by measuring
//        them again. What the agent calls and the `figure` command runs.
//  PIN:  NUMBERED IN ORDER, NEVER OVER ANOTHER. A new figure takes the next free two-digit number in its post's folder;
//        a name that is already there is drawn again only when the call says `replace`, and keeps its number, so the
//        post's Markdown still points at it.
//  PIN:  WRITTEN, THEN READ BACK. The file is opened again from disk, parsed and measured; one that does not read back
//        as the figure placed is taken away (the figure it replaced put back) and the call fails as this Mac's.

import Foundation

/// One figure, checked.
public struct FigureReport: Codable, Equatable, Sendable {
    /// The file, relative to the folder the check ran in.
    public var file: String
    /// `figure` when it carries its description and can be read and drawn again; `hand` when it was drawn by hand.
    public var drawn: String
    public var width: Int?
    public var height: Int?
    /// What is wrong with it, one sentence each; empty when it is sound.
    public var findings: [String]

    public init(file: String, drawn: String, width: Int?, height: Int?, findings: [String]) {
        self.file = file; self.drawn = drawn; self.width = width; self.height = height; self.findings = findings
    }
}

public enum Figures {
    /// Where figures live in a site's folder.
    public static let assets = "public/blog-assets"

    public struct Drawn: Sendable, Equatable {
        /// The file, relative to the folder it was drawn in.
        public var path: String
        public var file: String
        public var width: Int
        public var height: Int
        /// Whether it took the place of a figure of the same name.
        public var replaced: Bool
        /// The line that places it in the post.
        public var markdown: String
        public var notes: [String]
        /// The description as it was drawn and is kept in the file.
        public var spec: FigureSpec
    }

    // MARK: - Draw

    /// Draws `draft` under `directory` and reads the file back.
    public static func draw(_ draft: FigureDraft, in directory: URL) throws -> Drawn {
        var spec = try draft.spec()
        let folder = try folder(for: spec.slug, in: directory, making: true)
        let name = try kebab(spec.name)
        spec.name = name.stem
        let target = try target(name, in: folder, slug: spec.slug, replace: draft.replace ?? false)

        let scene = try FigureLayouts.scene(for: spec)
        let svg = FigureSVG.svg(scene, spec: spec)
        // Held as a file before it is one: the text parsed and measured as `check` would.
        let parsed = try FigureFile.read(Data(svg.utf8), named: target.file)
        let findings = parsed.findings()
        guard findings.isEmpty, parsed.spec == spec else {
            throw FigureError.device("The figure was placed and did not read back sound (\(findings.first ?? "its description changed on the way")): this is figure's own fault, not the description's.")
        }

        let url = folder.appendingPathComponent(target.file)
        let before = try? Data(contentsOf: url)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data(svg.utf8).write(to: url, options: .atomic)
        } catch {
            throw FigureError.device("The figure could not be written to \(url.path): \(error.localizedDescription)")
        }
        guard let written = try? Data(contentsOf: url), written == Data(svg.utf8), let again = try? FigureFile.read(written, named: target.file),
              again.findings().isEmpty, again.spec == spec else {
            if let before { try? before.write(to: url, options: .atomic) } else { try? FileManager.default.removeItem(at: url) }
            throw FigureError.device("\(url.path) did not read back as it was written, so it was taken away\(before == nil ? "" : " and the figure it replaced put back"): check the disk and draw again.")
        }

        let path = relative(url, to: directory)
        let width = Int(scene.width), height = Int(scene.height)
        var notes = ["Drew \(path), \(width)×\(height), layout `\(spec.layout.rawValue)`\(target.existed ? ", in place of the figure that was there" : "")."]
        if spec.width == .float, height > 380 {
            notes.append("It is \(height) tall and a float is shown at most 380 tall, so the page draws it at \(Int((380.0 / Double(height) * 100).rounded()))% of its size: fewer rows keep its words larger.")
        }
        return Drawn(path: path, file: target.file, width: width, height: height, replaced: target.existed, markdown: markdown(spec, file: target.file),
                     notes: notes, spec: spec)
    }

    /// The line that places a figure in its post: a float on the right at 320, in the column otherwise.
    public static func markdown(_ spec: FigureSpec, file: String) -> String {
        let alt = spec.alt.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            .replacingOccurrences(of: "[", with: "(").replacingOccurrences(of: "]", with: ")")
        let address = "/blog-assets/\(spec.slug)/\(file)"
        return spec.width == .float ? "![\(alt)](\(address) \"float-right\")" : "![\(alt)](\(address))"
    }

    // MARK: - Read

    /// The description the figure called `name` (with or without its number) carries, in the post `slug`.
    public static func read(slug: String, name: String, in directory: URL) throws -> (path: String, spec: FigureSpec) {
        let folder = try folder(for: slug, in: directory, making: false)
        let wanted = try kebab(name)
        let present = numbered(in: folder)
        guard let found = present.first(where: { $0.stem == wanted.stem && (wanted.number == nil || wanted.number == $0.number) })
            ?? present.first(where: { $0.stem == wanted.stem }) else {
            let there = present.map { "`\($0.file)`" }.joined(separator: ", ")
            throw FigureError.input("No figure called \(wanted.stem) is in \(assets)/\(slug)\(there.isEmpty ? ": the folder holds no figures" : ": it holds \(there)").")
        }
        let url = folder.appendingPathComponent(found.file)
        return (relative(url, to: directory), try read(url))
    }

    /// The description `file` carries; one drawn by hand carries none, and is refused saying so.
    public static func read(_ file: URL) throws -> FigureSpec {
        guard let data = try? Data(contentsOf: file) else { throw FigureError.input("There is no file at \(file.path).") }
        let parsed = try FigureFile.read(data, named: file.lastPathComponent)
        guard let spec = parsed.spec else {
            throw FigureError.input("\(file.lastPathComponent) was drawn by hand, so it carries no description to read: edit the SVG itself, or describe the figure afresh and `draw` it with `replace`.")
        }
        return spec
    }

    // MARK: - Check

    /// Every figure of one post (`slug`), or of every post, measured again.
    public static func check(slug: String?, in directory: URL) throws -> [FigureReport] {
        if let slug {
            return try check(folder: try folder(for: slug, in: directory, making: false), relativeTo: directory)
        }
        let base = directory.appendingPathComponent(assets, isDirectory: true)
        guard let folders = try? FileManager.default.contentsOfDirectory(at: base, includingPropertiesForKeys: [.isDirectoryKey]) else {
            throw FigureError.input("There is no \(assets) in \(directory.path): run figure in the site's folder.")
        }
        var reports: [FigureReport] = []
        for folder in folders.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) where (try? folder.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
            reports += try check(folder: folder, relativeTo: directory)
        }
        return reports
    }

    /// Every `.svg` in `folder`, measured again, in name order.
    public static func check(folder: URL, relativeTo directory: URL? = nil) throws -> [FigureReport] {
        guard let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else {
            throw FigureError.input("There is no folder at \(folder.path).")
        }
        return files.filter { $0.pathExtension.lowercased() == "svg" }.sorted { $0.lastPathComponent < $1.lastPathComponent }.map { url in
            let name = directory.map { relative(url, to: $0) } ?? url.lastPathComponent
            guard let data = try? Data(contentsOf: url) else {
                return FigureReport(file: name, drawn: "hand", width: nil, height: nil, findings: ["it could not be read"])
            }
            do {
                let parsed = try FigureFile.read(data, named: url.lastPathComponent)
                return FigureReport(file: name, drawn: parsed.spec == nil ? "hand" : "figure", width: parsed.size.map { Int($0.width) }, height: parsed.size.map { Int($0.height) },
                                    findings: parsed.findings())
            } catch {
                return FigureReport(file: name, drawn: "hand", width: nil, height: nil, findings: ["\(error)"])
            }
        }
    }

    // MARK: - Where

    /// The folder of a post's figures; refused when the slug is not one, or the site's `public/` is not there.
    static func folder(for slug: String, in directory: URL, making: Bool) throws -> URL {
        guard slug.range(of: #"^[a-z0-9][a-z0-9-]*$"#, options: .regularExpression) != nil else {
            throw FigureError.input("`slug` is \"\(slug)\": a post's slug is lower-case letters, digits and hyphens, like notes-on-tides.")
        }
        var isFolder: ObjCBool = false
        let site = directory.appendingPathComponent("public", isDirectory: true)
        guard FileManager.default.fileExists(atPath: site.path, isDirectory: &isFolder), isFolder.boolValue else {
            throw FigureError.input("There is no public/ folder in \(directory.path): figure writes into \(assets)/<slug>/, so run it in the site's folder.")
        }
        let folder = directory.appendingPathComponent(assets, isDirectory: true).appendingPathComponent(slug, isDirectory: true)
        if !making {
            guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &isFolder), isFolder.boolValue else {
                throw FigureError.input("There is no \(assets)/\(slug) in \(directory.path): no figure has been drawn for that post.")
            }
        }
        return folder
    }

    /// A name in kebab case, its two-digit number apart when it carries one.
    static func kebab(_ name: String) throws -> (number: Int?, stem: String) {
        var text = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if text.hasSuffix(".svg") { text.removeLast(4) }
        if let slash = text.lastIndex(of: "/") { text = String(text[text.index(after: slash)...]) }
        let mapped = text.unicodeScalars.map { scalar -> Character in
            (scalar.isASCII && (CharacterSet.lowercaseLetters.contains(scalar) || CharacterSet.decimalDigits.contains(scalar))) ? Character(scalar) : "-"
        }
        var stem = String(mapped).split(separator: "-", omittingEmptySubsequences: true).joined(separator: "-")
        var number: Int?
        if let match = stem.range(of: #"^\d\d-"#, options: .regularExpression) {
            number = Int(stem[match].dropLast())
            stem = String(stem[match.upperBound...])
        }
        guard !stem.isEmpty, stem.contains(where: \.isLetter) else {
            throw FigureError.input("`name` is \"\(name)\": name the figure in a few words, like path-of-a-send.")
        }
        return (number, stem)
    }

    /// The figures in a folder that are named `NN-stem.svg`.
    static func numbered(in folder: URL) -> [(number: Int, stem: String, file: String)] {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return files.sorted().compactMap { file in
            guard file.range(of: #"^\d\d-.+\.svg$"#, options: .regularExpression) != nil, let number = Int(file.prefix(2)) else { return nil }
            return (number, String(file.dropFirst(3).dropLast(4)), file)
        }
    }

    /// The file a figure is written to: the one of its name when it is there (`replace` must say so), else the number
    /// its name carries, or the next free.
    static func target(_ name: (number: Int?, stem: String), in folder: URL, slug: String, replace: Bool) throws -> (file: String, existed: Bool) {
        let present = numbered(in: folder)
        if let same = present.first(where: { $0.stem == name.stem }) {
            guard replace else {
                throw FigureError.input("\(assets)/\(slug)/\(same.file) is already there: give `replace` as true to draw it again in place, or another `name` for a new figure.")
            }
            return (same.file, true)
        }
        let next = (present.map(\.number).max() ?? 0) + 1
        if let number = name.number {
            if let holder = present.first(where: { $0.number == number }) {
                throw FigureError.input("The number \(String(format: "%02d", number)) is \(holder.file)'s: leave the number off `name` and the figure takes the next, \(String(format: "%02d", next)).")
            }
            return (String(format: "%02d", number) + "-\(name.stem).svg", false)
        }
        guard next <= 99 else { throw FigureError.input("\(assets)/\(slug) holds 99 figures: a post that needs more has too many.") }
        return (String(format: "%02d", next) + "-\(name.stem).svg", false)
    }

    /// `url` relative to `folder` when it is inside it; whole otherwise.
    static func relative(_ url: URL, to folder: URL) -> String {
        let base = folder.standardizedFileURL.path
        let inside = base.hasSuffix("/") ? base : base + "/"
        let path = url.standardizedFileURL.path
        return path.hasPrefix(inside) ? String(path.dropFirst(inside.count)) : path
    }
}
