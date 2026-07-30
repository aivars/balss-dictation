import Foundation

struct Transcript: Sendable {
    let text: String
    let languageCode: String?
}

protocol Transcriber {
    var modelID: String { get }
    func transcribe(_ audio: [Float]) async throws -> Transcript
}
