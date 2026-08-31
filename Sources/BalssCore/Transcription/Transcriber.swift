import Foundation

public struct Transcript: Sendable {
    public let text: String
    public let languageCode: String?

    public init(text: String, languageCode: String?) {
        self.text = text
        self.languageCode = languageCode
    }
}

public protocol Transcriber {
    var modelID: String { get }
    func transcribe(_ audio: [Float]) async throws -> Transcript
}
