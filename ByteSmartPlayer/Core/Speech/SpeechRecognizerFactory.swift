import Speech

struct SpeechRecognizerFactory {
    static func make(locale: Locale) -> SFSpeechRecognizer? {
        SFSpeechRecognizer(locale: locale)
    }
}
