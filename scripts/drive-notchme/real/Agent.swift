// One real agent session that this script started.
import Foundation

let workRoot = FileManager.default.currentDirectoryPath + "/.build/drive-notchme-real/work"
/// Unique per run, so that no file, row or card can be one of the user's.
// "zq": OCR reads some letters, such as "nm", as Cyrillic ones.
let runID = "zq\(Int(Date().timeIntervalSince1970) % 100_000)"

private(set) var started: [Agent] = []
private var folders = 0

final class Agent {
    let marker: String
    let folder: String
    private(set) var pty: Pty!
    /// Titles that the agent gave the session, when they do not hold the marker.
    var titles: Set<String> = []
    var readTitles: (Agent) -> Set<String> = { _ in [] }
    private var lastRead = Date.distantPast

    /// A new work folder that is its own git repository, so that the repository name is the marker.
    init() throws {
        folders += 1
        marker = "\(runID)x\(folders)"
        folder = workRoot + "/" + marker
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        _ = try run(["git", "init", "-q"], in: folder)
    }

    func start(_ argv: [String]) throws {
        pty = try Pty(argv, cwd: folder, log: "\(captureDir)/\(marker)-\(argv[0]).log")
        started.append(self)
        print("     started \(argv[0]) pid \(pty.pid) in work/\(marker)")
    }

    func refreshTitles() {
        guard Date().timeIntervalSince(lastRead) > 2 else { return }

        lastRead = Date()
        titles.formUnion(readTitles(self))
    }

    func path(_ name: String) -> String { folder + "/" + name }
    func exists(_ name: String) -> Bool { FileManager.default.fileExists(atPath: path(name)) }
    func text(_ name: String) -> String { (try? String(contentsOfFile: path(name), encoding: .utf8)) ?? "" }

    func waitFile(_ name: String, _ limit: TimeInterval = agentWait) throws {
        _ = try waitFor("file \(name)", limit) { exists(name) ? true : nil }
    }
}

/// The output of a short command; used for git and for the OpenCode API.
func run(_ argv: [String], in folder: String? = nil) throws -> String {
    let process = Process()
    let output = Pipe()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    process.arguments = argv
    process.environment = childEnvironment()
    process.standardOutput = output
    process.standardError = FileHandle.nullDevice
    if let folder { process.currentDirectoryURL = URL(fileURLWithPath: folder) }
    try process.run()

    let data = output.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    return String(decoding: data, as: UTF8.self)
}
