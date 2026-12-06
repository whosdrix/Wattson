import Foundation

/// Runs a command-line tool off the main thread and returns its combined output.
enum Shell {
    struct Result: Sendable {
        let status: Int32
        let output: String
    }

    nonisolated static func run(_ path: String, _ arguments: [String]) async -> Result {
        await Task.detached(priority: .utility) {
            runBlocking(path, arguments)
        }.value
    }

    @discardableResult
    nonisolated static func runBlocking(_ path: String, _ arguments: [String]) -> Result {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        process.standardInput = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            return Result(status: -1, output: error.localizedDescription)
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return Result(status: process.terminationStatus, output: String(decoding: data, as: UTF8.self))
    }
}
