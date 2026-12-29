import Persistence
import Testing

@Suite("Words to search by")
struct SearchWordsTests {
    @Test("case, accents and apostrophes make no difference", arguments: [
        ("Don’t Stop", ["dont", "stop"]),
        ("don't", ["dont"]),
        ("Hélène", ["helene"]),
        ("Щурците", ["щурците"]),
        ("AC/DC - T.N.T. (1975)", ["ac", "dc", "t", "n", "t", "1975"]),
        (" … ", []),
        ("", []),
    ])
    func words(text: String, words: [String]) {
        #expect(text.searchWords == words)
    }
}
