import ArgumentParser
import Foundation

/// Manage Balss's LaunchAgent so the menu-bar app starts at login.
struct Install: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Install or remove the launch-at-login LaunchAgent."
    )

    @Flag(name: .long, help: "Register Balss to start at login.")
    var launchAtLogin: Bool = false

    @Flag(name: .long, help: "Remove the launch-at-login agent.")
    var uninstall: Bool = false

    func run() throws {
        if launchAtLogin == uninstall {
            FileHandle.standardError.write(Data(
                "specify exactly one of --launch-at-login or --uninstall\n".utf8
            ))
            throw ExitCode(64)
        }

        if uninstall {
            try removeAgent()
        } else {
            try writeAgent()
        }
    }

    // MARK: -

    private static let label = ProductIdentity.launchAgentLabel
    private static let legacyLabel = "com.digimata.parrot"

    private var plistURL: URL {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return home
            .appendingPathComponent("Library/LaunchAgents", isDirectory: true)
            .appendingPathComponent("\(Self.label).plist")
    }

    private func writeAgent() throws {
        try removeLegacyAgentIfPresent()
        let binary = try resolveBinaryPath()
        let standardOutput = PrivateStorage.standardOutputLogURL
        let standardError = PrivateStorage.standardErrorLogURL
        try PrivateStorage.preparePrivateFile(standardOutput)
        try PrivateStorage.preparePrivateFile(standardError)

        let plist = Self.agentPropertyList(
            binary: binary,
            standardOutput: standardOutput,
            standardError: standardError
        )

        let url = plistURL
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try PropertyListSerialization.data(
            fromPropertyList: plist,
            format: .xml,
            options: 0
        )
        try data.write(to: url, options: .atomic)

        // Best-effort bootstrap; ignore failure if already loaded.
        _ = runLaunchctl(["bootout", "gui/\(uid())", url.path])
        let result = runLaunchctl(["bootstrap", "gui/\(uid())", url.path])
        if result.status != 0 {
            FileHandle.standardError.write(Data(
                "warning: launchctl bootstrap exited \(result.status):\n\(result.stderr)\n".utf8
            ))
        }

        print("✓ launch-at-login installed")
        print("  plist:  \(url.path)")
        print("  binary: \(binary)")
        print("  logs:   \(standardOutput.path), \(standardError.path)")

        let legacy = DoctorReport.legacyPrivacyArtifactPaths.filter {
            FileManager.default.fileExists(atPath: $0)
        }
        if !legacy.isEmpty {
            print("  privacy: old /tmp artifacts remain; run `balss doctor` for cleanup paths")
        }
    }

    static func agentPropertyList(
        binary: String,
        standardOutput: URL = PrivateStorage.standardOutputLogURL,
        standardError: URL = PrivateStorage.standardErrorLogURL
    ) -> [String: Any] {
        [
            "Label": Self.label,
            "ProgramArguments": [binary, "run", "--skip-doctor"],
            "RunAtLoad": true,
            "KeepAlive": ["SuccessfulExit": false] as [String: Any],
            "ProcessType": "Interactive",
            "StandardOutPath": standardOutput.path,
            "StandardErrorPath": standardError.path,
        ]
    }

    private func removeAgent() throws {
        let url = plistURL
        if FileManager.default.fileExists(atPath: url.path) {
            _ = runLaunchctl(["bootout", "gui/\(uid())", url.path])
            try FileManager.default.removeItem(at: url)
            print("✓ launch-at-login removed")
        } else {
            print("nothing to remove (no agent at \(url.path))")
        }
        try removeLegacyAgentIfPresent()
    }

    private func resolveBinaryPath() throws -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let candidates = [
            Bundle.main.executableURL?.path,
            "/Applications/Balss.app/Contents/MacOS/balss",
            "\(home)/Applications/Balss.app/Contents/MacOS/balss",
            "/usr/local/bin/balss",
        ].compactMap { $0 }
        if let candidate = candidates.first(where: {
            FileManager.default.isExecutableFile(atPath: $0)
                && !$0.contains("/.build/")
        }) {
            return candidate
        }

        // Development fallback: honor the executable that invoked the command.
        let argv0 = CommandLine.arguments.first ?? "balss"
        if argv0.hasPrefix("/"), FileManager.default.isExecutableFile(atPath: argv0) {
            FileHandle.standardError.write(Data(
                "note: installed Balss app not found; using \(argv0)\n".utf8
            ))
            return argv0
        }
        FileHandle.standardError.write(Data(
            "couldn't locate Balss. Install Balss.app first, then try again.\n".utf8
        ))
        throw ExitCode(1)
    }

    private func removeLegacyAgentIfPresent() throws {
        let legacyURL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents", isDirectory: true)
            .appendingPathComponent("\(Self.legacyLabel).plist")
        guard FileManager.default.fileExists(atPath: legacyURL.path) else { return }
        _ = runLaunchctl(["bootout", "gui/\(uid())", legacyURL.path])
        try FileManager.default.removeItem(at: legacyURL)
        print("✓ removed the former Parrot launch-at-login agent")
    }

    private func uid() -> uid_t { getuid() }

    private func runLaunchctl(_ args: [String]) -> (status: Int32, stderr: String) {
        let task = Process()
        task.launchPath = "/bin/launchctl"
        task.arguments = args
        let errPipe = Pipe()
        task.standardError = errPipe
        task.standardOutput = Pipe()
        do {
            try task.run()
        } catch {
            return (-1, "\(error)")
        }
        task.waitUntilExit()
        let err = String(
            data: errPipe.fileHandleForReading.readDataToEndOfFile(),
            encoding: .utf8
        ) ?? ""
        return (task.terminationStatus, err)
    }
}
