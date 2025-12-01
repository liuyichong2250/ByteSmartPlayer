import SwiftUI
import UIKit

struct TranscriptPanelView: View {
    var text: String
    var languageOption: LanguageOption
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                Text(highlighted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
            }
            .navigationTitle("Full Transcript")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private var highlighted: AttributedString {
        let ms = NSMutableAttributedString(string: text)
        let words = ProfanityDetector.shared.words(for: languageOption)
        let lower = (text.lowercased() as NSString)
        for word in words {
            var searchLocation = 0
            let needle = word.lowercased()
            while searchLocation < lower.length {
                let range = lower.range(of: needle, options: [], range: NSRange(location: searchLocation, length: lower.length - searchLocation))
                if range.location == NSNotFound { break }
                ms.addAttribute(.foregroundColor, value: UIColor.red, range: range)
                ms.addAttribute(.backgroundColor, value: UIColor.yellow.withAlphaComponent(0.2), range: range)
                ms.addAttribute(.font, value: UIFont.boldSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .body).pointSize), range: range)
                searchLocation = range.location + range.length
            }
        }
        return AttributedString(ms)
    }
}
