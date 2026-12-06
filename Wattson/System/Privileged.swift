import Foundation

/// Runs the few `pmset` commands Wattson needs as root.
///
/// Two paths:
/// - With the optional helper rule installed (`/etc/sudoers.d/wattson`), the exact
///   commands in `allowedCommands` run through `sudo -n` with no prompt. Closed-lid
///   mode requires this, because a password prompt cannot be answered with the lid shut.
/// - Without it, each change shows the standard macOS administrator prompt.
enum Privileged {
    static let rulePath = "/etc/sudoers.d/wattson"

    /// The only commands the helper rule allows. Nothing else runs without a password.
    static let allowedCommands: [[String]] = [
        ["-a", "disablesleep", "0"],
        ["-a", "disablesleep", "1"],
        ["-a", "lowpowermode", "0"],
        ["-a", "lowpowermode", "1"],
    ]

    enum Failure: LocalizedError {
        case cancelled
        case failed(String)

        var errorDescription: String? {
            switch self {
            case .cancelled: "The administrator prompt was cancelled."
            case .failed(let message): message
            }
        }
    }

    static var helperInstalled: Bool {
        FileManager.default.fileExists(atPath: rulePath)
    }

    /// Runs `/usr/bin/pmset <args>` as root.
    /// `interactive: false` never shows a prompt and fails if the helper is missing.
    static func pmset(_ args: [String], interactive: Bool = true) async throws {
        if helperInstalled, allowedCommands.contains(args) {
            let result = await Shell.run("/usr/bin/sudo", ["-n", "/usr/bin/pmset"] + args)
            if result.status == 0 { return }
            if !interactive { throw Failure.failed(result.output) }
        } else if !interactive {
            throw Failure.failed("The Wattson admin helper is not installed.")
        }
        try runAsAdmin("/usr/bin/pmset " + args.map(shellQuote).joined(separator: " "))
    }

    /// Installs the sudoers rule after one administrator prompt. The rule is checked with `visudo` first.
    static func installHelper() throws {
        let user = NSUserName()
        guard user.range(of: "^[A-Za-z0-9._-]+$", options: .regularExpression) != nil else {
            throw Failure.failed("Unsupported user name \(user).")
        }
        let commands = allowedCommands
            .map { "/usr/bin/pmset " + $0.joined(separator: " ") }
            .joined(separator: ", ")
        let rule = """
        # Installed by Wattson. Lets \(user) run these exact pmset commands without a password.
        # Remove with: sudo rm \(rulePath)
        \(user) ALL=(root) NOPASSWD: \(commands)

        """
        let temp = FileManager.default.temporaryDirectory
            .appendingPathComponent("wattson-sudoers-\(UUID().uuidString)")
        try rule.write(to: temp, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: temp) }
        let path = shellQuote(temp.path)
        try runAsAdmin("/usr/sbin/visudo -cf \(path) && /usr/bin/install -m 0440 -o root -g wheel \(path) \(rulePath)")
    }

    static func removeHelper() throws {
        try runAsAdmin("/bin/rm -f \(rulePath)")
    }

    /// Reads `SleepDisabled` from `pmset -g`.
    static func sleepDisabled() async -> Bool {
        let result = await Shell.run("/usr/bin/pmset", ["-g"])
        return result.output
            .split(separator: "\n")
            .contains { line in
                let parts = line.split(whereSeparator: \.isWhitespace)
                return parts.count >= 2 && parts[0] == "SleepDisabled" && parts[1] == "1"
            }
    }

    /// Synchronous variant for app termination, where there is no time for async work.
    static func restoreSleepBlocking() {
        guard helperInstalled else { return }
        Shell.runBlocking("/usr/bin/sudo", ["-n", "/usr/bin/pmset", "-a", "disablesleep", "0"])
    }

    private static func runAsAdmin(_ command: String) throws {
        let escaped = command
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let source = "do shell script \"\(escaped)\" with administrator privileges"
        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
        if let error {
            if (error[NSAppleScript.errorNumber] as? Int) == -128 { throw Failure.cancelled }
            throw Failure.failed(error[NSAppleScript.errorMessage] as? String ?? "Administrator command failed.")
        }
    }

    private static func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}
