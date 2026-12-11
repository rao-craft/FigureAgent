//  WHAT: `figure`, the same three things from a terminal, by hand:
//          figure draw <spec.json> [--directory <site>] [--replace]   draw the figure a JSON file describes
//          figure read <figure.svg>                                   print the description a figure carries
//          figure check <folder>                                      measure every figure in a folder again
//        The JSON is the one a call to the agent gives. Exit 0 when done (for `check`, when every figure is sound),
//        1 when refused or a figure has findings, 2 when the command itself is wrong.

import FigureCore
import Foundation

let usage = """
usage:
  figure draw <spec.json> [--directory <site>] [--replace]
  figure read <figure.svg>
  figure check <folder>

draw   writes public/blog-assets/<slug>/NN-name.svg under the site's folder (the current folder when --directory
       is left out) and prints the Markdown line that places it. --replace draws over the figure of the same name.
read   prints the description a drawn figure carries, as JSON you can edit and draw again.
check  measures every .svg in the folder again and prints what is wrong with each.
"""

func fail(_ message: String, code: Int32) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(code)
}

var arguments = Array(CommandLine.arguments.dropFirst())
guard let command = arguments.first else { fail(usage, code: 2) }
arguments.removeFirst()

func url(_ path: String) -> URL {
    URL(fileURLWithPath: (path as NSString).expandingTildeInPath, relativeTo: URL(fileURLWithPath: FileManager.default.currentDirectoryPath)).standardizedFileURL
}

do {
    switch command {
    case "draw":
        var directory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        var replace = false
        var file: String?
        var index = 0
        while index < arguments.count {
            switch arguments[index] {
            case "--directory":
                guard index + 1 < arguments.count else { fail("--directory needs a folder\n\n" + usage, code: 2) }
                directory = url(arguments[index + 1])
                index += 1
            case "--replace":
                replace = true
            default:
                file = arguments[index]
            }
            index += 1
        }
        guard let file else { fail(usage, code: 2) }
        guard let data = try? Data(contentsOf: url(file)) else { fail("There is no file at \(file).", code: 1) }
        var draft: FigureDraft
        do {
            draft = try JSONDecoder().decode(FigureDraft.self, from: data)
        } catch {
            fail("\(file) does not read as a figure's description: \(error)", code: 1)
        }
        if replace { draft.replace = true }
        let drawn = try Figures.draw(draft, in: directory)
        for note in drawn.notes { print(note) }
        print(drawn.markdown)
    case "read":
        guard let file = arguments.first else { fail(usage, code: 2) }
        print(try Figures.read(url(file)).json(pretty: true))
    case "check":
        guard let folder = arguments.first else { fail(usage, code: 2) }
        let reports = try Figures.check(folder: url(folder))
        var unsound = 0
        for report in reports {
            let size = report.width.flatMap { width in report.height.map { "\(width)×\($0)" } } ?? "?"
            if report.findings.isEmpty {
                print("\(report.file): sound (\(size), \(report.drawn == "figure" ? "drawn by figure" : "drawn by hand"))")
            } else {
                unsound += 1
                for finding in report.findings { print("\(report.file): \(finding)") }
            }
        }
        print(unsound == 0 ? "\(reports.count) figure(s) checked: all sound." : "\(reports.count) figure(s) checked: \(unsound) with findings.")
        if unsound > 0 { exit(1) }
    case "-h", "--help", "help":
        print(usage)
    default:
        fail("figure does not know `\(command)`.\n\n" + usage, code: 2)
    }
} catch let error as FigureError {
    fail(error.reason, code: 1)
} catch {
    fail("\(error)", code: 1)
}
