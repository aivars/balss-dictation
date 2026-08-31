import Foundation
import Testing
@testable import BalssCommunity
@testable import BalssCore

@Test
func legacyConfigurationIsCopiedWithoutRemovingOriginals() throws {
    let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("balss-migration-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: root) }
    let legacy = root.appendingPathComponent("parrot")
    let destination = root.appendingPathComponent("balss")
    try FileManager.default.createDirectory(at: legacy, withIntermediateDirectories: true)
    let languageData = Data("{\"monitoredCodes\":[\"en\",\"lv\"]}".utf8)
    let source = legacy.appendingPathComponent("languages.json")
    try languageData.write(to: source)

    let copied = try LegacyMigration.copyConfigurationIfNeeded(
        from: legacy,
        to: destination
    )

    let migrated = destination.appendingPathComponent("languages.json")
    #expect(copied == [migrated])
    #expect(try Data(contentsOf: migrated) == languageData)
    #expect(try Data(contentsOf: source) == languageData)
    #expect(try permissions(at: destination) == PrivateStorage.directoryPermissions)
    #expect(try permissions(at: migrated) == PrivateStorage.filePermissions)
}

@Test
func legacyMigrationNeverOverwritesBalssConfiguration() throws {
    let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("balss-migration-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: root) }
    let legacy = root.appendingPathComponent("parrot")
    let destination = root.appendingPathComponent("balss")
    try FileManager.default.createDirectory(at: legacy, withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
    try Data("old".utf8).write(to: legacy.appendingPathComponent("corrections.json"))
    let current = destination.appendingPathComponent("corrections.json")
    try Data("current".utf8).write(to: current)

    let copied = try LegacyMigration.copyConfigurationIfNeeded(
        from: legacy,
        to: destination
    )

    #expect(copied.isEmpty)
    #expect(try Data(contentsOf: current) == Data("current".utf8))
}

private func permissions(at url: URL) throws -> Int {
    let value = try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions]
    return (value as? NSNumber)?.intValue ?? -1
}
