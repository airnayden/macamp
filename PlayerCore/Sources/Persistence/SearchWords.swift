import Foundation

public extension String {
    /// The words of a text in the form two of them are compared in: without case, accents
    /// or apostrophes, so that "dont" is found in "Don’t" and "щурците" in "Щурците".
    var searchWords: [String] {
        folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .filter { !"'’‘ʼ`´".contains($0) }
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
    }
}
