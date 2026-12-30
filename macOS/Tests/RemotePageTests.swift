import Foundation
@testable import MacAMP
import Testing

/// The page is no Swift, so nothing but these would notice a word or a file that isn't there.
@Suite("Phone remote: the page and its words")
struct RemotePageTests {
    private static let folder = "macOS/Resources/Remote/"

    private func all(_ pattern: Regex<(Substring, Substring)>, in text: String) -> Set<String> {
        Set(text.matches(of: pattern).map { String($0.output.1) })
    }

    @Test("every file the page asks for is one the Mac gives out, and is in the app")
    func files() async throws {
        let page = try Source.text(Self.folder + "index.html"), style = try Source.text(Self.folder + "remote.css")
        let script = try ["remote.js", "parts.js", "link.js"].map { try Source.text(Self.folder + $0) }.joined()
        var wanted = all(/(?:href|src)="(\/[^"]+)"/, in: page)
        wanted.formUnion(all(/url\(['"]?([^'")]+)['"]?\)/, in: style))
        wanted.formUnion(all(/src: '([^']+)'/, in: script))
        wanted.formUnion(all(/from '\.([^']+)'/, in: script))
        wanted.remove("/manifest.webmanifest")
        #expect(wanted.count > 8)
        for path in wanted.filter({ !$0.hasPrefix("#") }) {
            let file = try #require(RemotePage.file(at: path), "\(path) is not given out")
            #expect(await RemotePage.read(file)?.isEmpty == false, "\(path) is not in the app")
        }
    }

    @Test("a file that changed is marked as another one, whatever the version")
    func marks() {
        let one = RemotePage.mark(of: Data("one".utf8)), two = RemotePage.mark(of: Data("two".utf8))
        #expect(one != two && one == RemotePage.mark(of: Data("one".utf8)))
        #expect(one.hasPrefix("\"") && one.hasSuffix("\"") && one.count == 26)
    }

    @Test("everything the page wants to say, the Mac has words for")
    func words() throws {
        let script = try Source.text(Self.folder + "remote.js")
        let known = RemoteWords.all(in: RemoteLanguage(accepted: "en"), mac: "Mac")
        let wanted = all(/words\.([a-zA-Z]+)/, in: script)
        #expect(wanted.count > 40)
        #expect(wanted.subtracting(known.keys).isEmpty)
    }

    @Test("every sign on the page is drawn")
    func signs() throws {
        let page = try Source.text(Self.folder + "index.html")
        let drawn = all(/<symbol id="i-([^"]+)"/, in: page)
        let used = try all(/icon\('([a-z-]+)'/, in: Source.text(Self.folder + "remote.js"))
        #expect(!used.isEmpty && used.subtracting(drawn).isEmpty)
    }

    @Test("nothing on the page needs what the page's own rules forbid")
    func policy() throws {
        let page = try Source.text(Self.folder + "index.html")
        #expect(!page.contains(" style=\"") && !page.contains("<style") && !page.contains(" onclick"))
        #expect(all(/<script([^>]*)>/, in: page).allSatisfy { $0.contains("src=") })
        for file in ["remote.css", "remote.js", "parts.js", "link.js", "index.html"] {
            let text = try Source.text(Self.folder + file)
            #expect(!text.contains("data:image") && !text.contains("https://"), "\(file)")
        }
    }

    @Test("the page speaks the language the phone asks for", arguments: [
        ("de-AT,de;q=0.9,en;q=0.8", "de"), ("fr", "fr"), ("ja,it;q=0.5", "it"), ("ja", "en"), ("en-GB,bg", "en"),
        ("en;q=0.3,ru;q=0.8", "ru"), ("", "en"), ("*", "en"), (";;q=x,,", "en"),
    ])
    func languages(_ accepted: String, _ language: String) {
        #expect(RemoteLanguage(accepted: accepted).locale.identifier == language)
    }

    @Test("every word is there in every language", arguments: ["bg", "de", "es", "fr", "it", "ru"])
    func translated(_ language: String) {
        let english = RemoteWords.all(in: RemoteLanguage(accepted: "en"), mac: "Mac")
        let words = RemoteWords.all(in: RemoteLanguage(accepted: language), mac: "Mac")
        #expect(words["language"] == language)
        // Some words are the same in two languages, but never this many.
        let same = words.filter { english[$0.key] == $0.value }.keys.sorted()
        #expect(same.count < 6, "\(same)")
        // Five tabs share the width of a phone.
        let tabs = ["now", "next", "lists", "find", "sound"].compactMap { words[$0] }
        #expect(tabs.count == 5 && tabs.joined().count <= 34, "\(tabs)")
    }
}
