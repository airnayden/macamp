// HalvedEmoji — restores emoji that another program cut in half when it wrote the tags.
//
// Emoji live above U+FFFF, and some download tools keep only the lower 16 bits of a character:
// 🔥 (U+1F525) is stored as U+F525, which is no character at all and shows as an empty box, and
// 🤣 (U+1F923) as U+F923, which is a Chinese one. What is missing is always the same, so the
// emoji can be told from its lower half.
//
// This has to happen BEFORE the text is normalised: that turns U+F923 into the common U+85CD,
// and the emoji is gone for good.
//
// This file imports only Foundation; it MUST NOT import AppKit or UIKit (PlayerCore
// portability invariant).
import Foundation

/// Finds and mends emoji that lost their upper half.
public enum HalvedEmoji {
    /// `text` with every halved emoji made whole. Any other text comes back as it is.
    public static func mended(_ text: String) -> String {
        guard mayHoldHalves(text) else { return text }
        let scalars = Array(text.unicodeScalars)
        let mendsIdeographs = canMendIdeographs(in: scalars)
        var mended = String.UnicodeScalarView()
        for scalar in scalars {
            let isHalf = privateUse.contains(scalar.value)
                || (mendsIdeographs && compatibilityIdeographs.contains(scalar.value))
            mended.append(isHalf ? wholeEmoji(for: scalar) ?? scalar : scalar)
        }
        return String(mended)
    }

    /// Whether ``mended(_:)`` would change `text`.
    public static func isIn(_ text: String?) -> Bool {
        guard let text, mayHoldHalves(text) else { return false }
        return mended(text).unicodeScalars.elementsEqual(text.unicodeScalars) == false
    }

    /// Characters without a meaning of their own; no real title holds one.
    private static let privateUse: ClosedRange<UInt32> = 0xE000 ... 0xF8FF
    /// Chinese characters kept for old Korean and Japanese texts. Rare, but real.
    private static let compatibilityIdeographs: ClosedRange<UInt32> = 0xF900 ... 0xFAFF

    /// Both ranges start with one of two bytes in UTF-8, which most texts don't hold at all.
    private static func mayHoldHalves(_ text: String) -> Bool {
        text.utf8.contains { $0 == 0xEE || $0 == 0xEF }
    }

    private static func wholeEmoji(for scalar: Unicode.Scalar) -> Unicode.Scalar? {
        guard let whole = Unicode.Scalar(scalar.value + 0x10000), whole.properties.isEmoji else { return nil }
        return whole
    }

    /// An old Chinese character is taken for half an emoji only in a text that is not written
    /// in Chinese, Japanese or Korean, and that holds something else to tell by.
    private static func canMendIdeographs(in scalars: [Unicode.Scalar]) -> Bool {
        var hasOtherText = false
        for scalar in scalars where !compatibilityIdeographs.contains(scalar.value) {
            switch scalar.value {
            case 0x1100 ... 0x11FF, 0x3040 ... 0x31FF, 0x3400 ... 0x9FFF, 0xAC00 ... 0xD7FF, 0x20000 ... 0x3FFFF:
                return false
            default:
                hasOtherText = hasOtherText || scalar.properties.isAlphabetic || privateUse.contains(scalar.value)
            }
        }
        return hasOtherText
    }
}
