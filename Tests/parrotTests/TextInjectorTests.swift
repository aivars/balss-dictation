import Foundation
import Testing
@testable import parrot

@Test
func textInjectorChunksReconstructOriginalUnicode() {
    let text = String(repeating: "Latvija 🏳️‍🌈 e\u{301} ", count: 12)
    let units = TextInjector.chunks(text).flatMap { $0 }

    #expect(String(decoding: units, as: UTF16.self) == text)
}

@Test
func textInjectorNeverSplitsAnExtendedGrapheme() {
    let accented = "e\u{301}"
    let text = String(repeating: "a", count: 19) + accented + "z"
    let chunks = TextInjector.chunks(text)

    #expect(chunks.count == 2)
    #expect(chunks[0].count == 19)
    #expect(String(decoding: chunks[1], as: UTF16.self) == accented + "z")
}

@Test
func textInjectorPacesEveryChunkAfterTheFirst() {
    var posted: [[UniChar]] = []
    var pauses = 0

    TextInjector.deliver(
        String(repeating: "a", count: 45),
        post: { posted.append($0) },
        pause: { pauses += 1 }
    )

    #expect(posted.map(\.count) == [20, 20, 5])
    #expect(pauses == posted.count - 1)
}
