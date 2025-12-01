import Foundation

final class ProfanityDetector {
    static let shared = ProfanityDetector()

    private init() {}

    private let ChineseWords: [String] = [
        "操",
        "草",
        "妈的",
        "他妈的",
        "傻逼",
        "垃圾",
        "干你",
        "滚蛋"
    ]

    private let EnglishWords: [String] = [
        "fuck",
        "shit",
        "asshole",
        "bitch",
        "bastard",
        "damn",
        "crap",
        "dick"
    ]

    func count(in text: String) -> [String: Int] {
        var counts: [String: Int] = [:]
        let lower = text.lowercased()
        for word in ChineseWords {
            let value = occurrences(of: word.lowercased(), in: lower)
            if value > 0 { counts[word] = value }
        }
        for word in EnglishWords {
            let value = occurrences(of: word.lowercased(), in: lower)
            if value > 0 { counts[word] = (counts[word] ?? 0) + value }
        }
        return counts
    }

    func count(in text: String, language: LanguageOption) -> [String: Int] {
        var counts: [String: Int] = [:]
        let lower = text.lowercased()
        switch language {
        case .Chinese:
            for word in ChineseWords {
                let value = occurrences(of: word.lowercased(), in: lower)
                if value > 0 { counts[word] = value }
            }
        case .English:
            for word in EnglishWords {
                let value = occurrences(of: word.lowercased(), in: lower)
                if value > 0 { counts[word] = value }
            }
        case .Both:
            counts = count(in: text)
        }
        return counts
    }

    func words(for option: LanguageOption) -> [String] {
        switch option {
        case .Chinese:
            return ChineseWords
        case .English:
            return EnglishWords
        case .Both:
            return ChineseWords + EnglishWords
        }
    }

    private func occurrences(of needle: String, in haystack: String) -> Int {
        var startIndex = haystack.startIndex
        var total = 0
        while startIndex < haystack.endIndex,
              let range = haystack.range(of: needle, options: [], range: startIndex..<haystack.endIndex) {
            total += 1
            startIndex = range.upperBound
        }
        return total
    }
}
