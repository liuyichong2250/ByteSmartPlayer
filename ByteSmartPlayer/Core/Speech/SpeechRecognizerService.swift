import Foundation
import Speech

enum LanguageOption {
    case Chinese
    case English
    case Both
}

struct RecognizeResult {
    let text: String
    let counts: [String: Int]
}

@MainActor
final class SpeechRecognizerService {
    static let shared = SpeechRecognizerService()

    private init() {}

    private var activeTask: SFSpeechRecognitionTask?
    func cancelActiveRecognition() {
        activeTask?.cancel()
    }

    func requestAuthorization() async throws {
        return try await withCheckedThrowingContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                switch status {
                case .authorized:
                    continuation.resume(returning: ())
                default:
                    continuation.resume(throwing: NSError(domain: "SpeechRecognizerService", code: -10))
                }
            }
        }
    }

    func recognize(audioURL: URL, locale: Locale) async throws -> [String: Int] {
        let text = try await recognizeText(audioURL: audioURL, locale: locale)
        let language: LanguageOption = locale.identifier.hasPrefix("zh") ? .Chinese : .English
        return ProfanityDetector.shared.count(in: text, language: language)
    }

    func recognize(audioURL: URL, option: LanguageOption) async throws -> [String: Int] {
        try await requestAuthorization()
        var aggregated: [String: Int] = [:]
        let locales: [Locale]
        switch option {
        case .Chinese:
            locales = [Locale(identifier: "zh-CN")]
        case .English:
            locales = [Locale(identifier: "en-US")]
        case .Both:
            locales = [Locale(identifier: "zh-CN"), Locale(identifier: "en-US")]
        }
        for locale in locales {
            try Task.checkCancellation()
            let text = try await recognizeText(audioURL: audioURL, locale: locale)
            let language: LanguageOption = locale.identifier.hasPrefix("zh") ? .Chinese : .English
            let counts = ProfanityDetector.shared.count(in: text, language: language)
            for (k, v) in counts { aggregated[k] = (aggregated[k] ?? 0) + v }
        }
        return aggregated
    }

    func recognizeResult(audioURL: URL, option: LanguageOption) async throws -> RecognizeResult {
        try await requestAuthorization()
        var texts: [String] = []
        var aggregated: [String: Int] = [:]
        let locales: [Locale]
        switch option {
        case .Chinese:
            locales = [Locale(identifier: "zh-CN")]
        case .English:
            locales = [Locale(identifier: "en-US")]
        case .Both:
            locales = [Locale(identifier: "zh-CN"), Locale(identifier: "en-US")]
        }
        for locale in locales {
            try Task.checkCancellation()
            let text = try await recognizeText(audioURL: audioURL, locale: locale)
            texts.append(text)
            let language: LanguageOption = locale.identifier.hasPrefix("zh") ? .Chinese : .English
            let counts = ProfanityDetector.shared.count(in: text, language: language)
            for (k, v) in counts { aggregated[k] = (aggregated[k] ?? 0) + v }
        }
        let mergedText = texts.joined(separator: "\n")
        return RecognizeResult(text: mergedText, counts: aggregated)
    }

    private func recognizeText(audioURL: URL, locale: Locale) async throws -> String {
        guard let recognizer = SpeechRecognizerFactory.make(locale: locale), recognizer.isAvailable else {
            throw NSError(domain: "SpeechRecognizerService", code: -11)
        }
        let request = SFSpeechURLRecognitionRequest(url: audioURL)
        request.requiresOnDeviceRecognition = false
        request.shouldReportPartialResults = false
        return try await withTaskCancellationHandler(operation: {
            try await withCheckedThrowingContinuation { continuation in
                var task: SFSpeechRecognitionTask?
                task = recognizer.recognitionTask(with: request) { result, error in
                    if let error { continuation.resume(throwing: error); return }
                    guard let result else { return }
                    if Task.isCancelled {
                        task?.cancel()
                        continuation.resume(throwing: CancellationError())
                        return
                    }
                    if result.isFinal {
                        continuation.resume(returning: result.bestTranscription.formattedString)
                    }
                }
                // cancel previous if any, then track current
                self.activeTask?.cancel()
                self.activeTask = task
            }
        }, onCancel: {
            Task { @MainActor in
                self.activeTask?.cancel()
            }
        })
    }
}
