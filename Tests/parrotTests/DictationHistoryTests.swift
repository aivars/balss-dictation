import Foundation
import Testing
@testable import parrot

@Test
func dictationHistoryKeepsNewestTenEntriesInMemory() {
    var history = DictationHistory()

    for index in 0..<12 {
        history.add(
            text: "dictation \(index)",
            languageCode: index.isMultiple(of: 2) ? "en" : "lv",
            createdAt: Date(timeIntervalSince1970: TimeInterval(index))
        )
    }

    #expect(history.entries.count == DictationHistory.capacity)
    #expect(history.entries.first?.text == "dictation 11")
    #expect(history.entries.last?.text == "dictation 2")
}

@Test
func dictationHistoryPreservesLanguageTimeAndCharacterCount() throws {
    var history = DictationHistory()
    let date = Date(timeIntervalSince1970: 42)

    let addedEntry = history.add(
        text: "Sveiki!",
        languageCode: "lv",
        createdAt: date
    )
    let entry = try #require(addedEntry)

    #expect(entry.languageCode == "lv")
    #expect(entry.createdAt == date)
    #expect(entry.characterCount == 7)
}

@Test
func emptyDictationsAreNotAddedToRecoveryHistory() {
    var history = DictationHistory()

    #expect(history.add(text: "", languageCode: "en") == nil)
    #expect(history.entries.isEmpty)
}

@Test
func dictationHistoryCanBeClearedImmediately() {
    var history = DictationHistory()
    history.add(text: "private search", languageCode: "en")

    history.removeAll()

    #expect(history.entries.isEmpty)
}
