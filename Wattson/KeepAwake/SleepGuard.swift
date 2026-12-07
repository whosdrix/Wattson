import Foundation

/// Turns sleep back on if Wattson dies while closed-lid mode has sleep disabled.
///
/// A small shell process watches Wattson's pid. It is not killed with the app (it is
/// reparented to launchd), so after a crash, force quit or `kill -9` it runs
/// `sudo -n pmset -a disablesleep 0` through the admin helper within a few seconds.
/// On a normal stop Wattson restores sleep itself and ends the guard first.
final class SleepGuard {
    private var process: Process?

    var isRunning: Bool { process?.isRunning ?? false }

    func arm() {
        guard !isRunning else { return }
        let script = """
        while /bin/kill -0 "$1" 2>/dev/null; do /bin/sleep 2; done
        /usr/bin/sudo -n /usr/bin/pmset -a disablesleep 0
        """
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", script, "wattson-sleep-guard", String(getpid())]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            self.process = process
        } catch {
            self.process = nil
        }
    }

    func disarm() {
        guard let process else { return }
        if process.isRunning { process.terminate() }
        self.process = nil
    }
}
