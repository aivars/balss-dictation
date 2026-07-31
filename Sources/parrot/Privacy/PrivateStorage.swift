import Foundation

/// Paths and permissions for files that may contain dictated text or audio.
///
/// The enclosing directory is the primary privacy boundary: even if another
/// process recreates a file with a permissive umask, a `0700` parent keeps it
/// inaccessible to other users. Files are also tightened to `0600` so they
/// remain private if moved elsewhere later.
enum PrivateStorage {
    static let directoryPermissions = 0o700
    static let filePermissions = 0o600

    static var logsDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/parrot", isDirectory: true)
    }

    static var standardOutputLogURL: URL {
        logsDirectory.appendingPathComponent("parrot.out.log")
    }

    static var standardErrorLogURL: URL {
        logsDirectory.appendingPathComponent("parrot.err.log")
    }

    static var cacheDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Caches/parrot", isDirectory: true)
    }

    static var debugWAVURL: URL {
        cacheDirectory.appendingPathComponent("parrot-last.wav")
    }

    static func preparePrivateDirectory(_ url: URL) throws {
        try FileManager.default.createDirectory(
            at: url,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: directoryPermissions]
        )
        try FileManager.default.setAttributes(
            [.posixPermissions: directoryPermissions],
            ofItemAtPath: url.path
        )
    }

    static func preparePrivateFile(_ url: URL) throws {
        try preparePrivateDirectory(url.deletingLastPathComponent())
        if !FileManager.default.fileExists(atPath: url.path) {
            guard FileManager.default.createFile(
                atPath: url.path,
                contents: nil,
                attributes: [.posixPermissions: filePermissions]
            ) else {
                throw PrivateStorageError.couldNotCreate(url.path)
            }
        }
        try secureExistingFile(url)
    }

    static func secureExistingFile(_ url: URL) throws {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        guard attributes[.type] as? FileAttributeType == .typeRegular else {
            throw PrivateStorageError.notARegularFile(url.path)
        }
        try FileManager.default.setAttributes(
            [.posixPermissions: filePermissions],
            ofItemAtPath: url.path
        )
    }
}

private enum PrivateStorageError: LocalizedError {
    case couldNotCreate(String)
    case notARegularFile(String)

    var errorDescription: String? {
        switch self {
        case .couldNotCreate(let path):
            return "could not create private file at \(path)"
        case .notARegularFile(let path):
            return "refusing to use non-regular private file at \(path)"
        }
    }
}
