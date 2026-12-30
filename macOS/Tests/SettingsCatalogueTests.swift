import Foundation
@testable import MacAMP
import Testing

@Suite("Settings catalogue")
struct SettingsCatalogueTests {
    @Test("every setting has a name of its own to be found by, and every page has settings")
    func ids() {
        #expect(Set(Setting.all.map(\.id)).count == Setting.all.count)
        for section in SettingsSection.allCases {
            #expect(Setting.all.contains { $0.section == section }, "\(section) is empty")
        }
    }

    @Test("nothing typed is no search at all, which is not the same as nothing found")
    func emptySearch() {
        #expect(Setting.matching("") == nil)
        #expect(Setting.matching("  ") == nil)
        #expect(Setting.matching("qqqq")?.isEmpty == true)
    }

    @Test("a setting is found by the beginning of any word in its name, its line or its page")
    func matches() {
        let one = Setting(.look, "one", "Dim the picture", "While a list is browsed", words: "darker")
        let two = Setting(.look, "two", "Night drive")
        let all = [one, two]
        #expect(Setting.matching("pict", in: all) == [one])
        #expect(Setting.matching("BROWS", in: all) == [one])
        #expect(Setting.matching("dark", in: all) == [one])
        #expect(Setting.matching("ture", in: all) == []) // the end of a word is not its beginning
        #expect(Setting.matching("night dr", in: all) == [two])
        #expect(Setting.matching("night picture", in: all) == []) // every word has to fit
        let page = String(localized: SettingsSection.look.title)
        #expect(Setting.matching(page, in: all) == [one, two])
    }

    @Test(
        "the phone remote is found by the words people have for it",
        arguments: ["phone", "wifi", "qr", "browser", "remote"]
    )
    func phoneRemote(_ word: String) {
        #expect(Setting.matching(word)?.contains(.useRemote) == true)
    }

    @Test("the way in from outside is found by the name of the app it needs")
    func tailscale() {
        #expect(Setting.matching("tailscale") == [.awayFromHome])
    }

    @Test("a control stands beside its words until they would be left with too little room")
    func besideOrBelow() {
        #expect(BesideOrBelow.fitsBeside(width: 560, control: 200))
        #expect(BesideOrBelow.fitsBeside(width: 326, control: 100))
        #expect(!BesideOrBelow.fitsBeside(width: 325, control: 100))
    }
}
