import SwiftUI
import AVKit

struct VerticalVideoPlayerView: View {
    @State private var selectedVideoURL: URL?
    @State private var player: AVPlayer?
    @State private var showPicker = false
    @State private var profanityCounts: [String: Int] = [:]
    @State private var isRecognizing = false
    @State private var languageOption: LanguageOption = .Both
    @State private var recognizedText: String = ""
    @State private var transcriptFileURL: URL?
    @State private var showTranscript = false
    @State private var audioFileURL: URL?
    @State private var recognitionTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            if let player {
                VideoPlayer(player: player)
                    .aspectRatio(9.0/16.0, contentMode: .fill)
                    .onAppear { player.play() }
                    .overlay(overlayView, alignment: .top)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else {
                ZStack {
                    LinearGradient(colors: [.black.opacity(0.8), .black.opacity(0.4)], startPoint: .top, endPoint: .bottom)
                    VStack(spacing: 24) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .fill(.thinMaterial)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                                        .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
                                )
                                .shadow(color: .black.opacity(0.25), radius: 24, x: 0, y: 14)
                            VStack(spacing: 16) {
                                Image(systemName: "play.rectangle.fill")
                                    .font(.system(size: 56, weight: .bold))
                                    .foregroundStyle(.white, .blue)
                                Text("Pick a vertical video to play")
                                    .font(.title3.weight(.semibold))
                                Text("Supports .mp4/.mov, auto speech detection")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                Button {
                                    showPicker = true
                                } label: {
                                    Text("Pick Video")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(.blue)
                            }
                            .padding(24)
                        }
                        .padding(.horizontal, 24)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .transition(.opacity.combined(with: .scale))
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: player != nil)
        .onChange(of: languageOption) { _ in
            reRecognizeForLanguageChange()
        }
        .sheet(isPresented: $showPicker) {
            VideoPickerView { url in
                selectedVideoURL = url
                let newPlayer = PlayerFactory.make(url: url)
                withAnimation(.spring()) {
                    player = newPlayer
                    showPicker = false
                }
                startRecognition(for: url)
            }
        }
    }

    private var overlayView: some View {
        GeometryReader { proxy in
            HStack {
                Spacer()
                VStack(spacing: 12) {
                    HStack(spacing: 12) {
                        Button {
                            player?.pause()
                            withAnimation(.spring()) {
                                player = nil
                                selectedVideoURL = nil
                                profanityCounts = [:]
                                showPicker = true
                            }
                        } label: {
                            Label("Back", systemImage: "chevron.left")
                                .font(.headline)
                        }
                        .buttonStyle(.borderedProminent)
                        Spacer()
                    }
                    Picker("Language", selection: $languageOption) {
                        Text("Chinese").tag(LanguageOption.Chinese)
                        Text("English").tag(LanguageOption.English)
                        Text("Both").tag(LanguageOption.Both)
                    }
                    .pickerStyle(.segmented)
                    .disabled(isRecognizing)
                    if isRecognizing {
                        ProgressView("Recognizing…")
                            .tint(.orange)
                    } else if !profanityCounts.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            let total = profanityCounts.values.reduce(0, +)
                            let maxValue = profanityCounts.values.max() ?? 1
                            HStack {
                                Button {
                                    showTranscript = true
                                } label: {
                                    Label("View Transcript", systemImage: "doc.text.magnifyingglass")
                                }
                                .buttonStyle(.bordered)
                                Spacer()
                            }
                            HStack(spacing: 8) {
                                Label("Profanity Alert", systemImage: "exclamationmark.triangle.fill")
                                    .foregroundStyle(.white, .yellow)
                                    .font(.title3.weight(.semibold))
                                Spacer()
                                Text("Hits \(total)")
                                    .font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(
                                        LinearGradient(colors: [.pink, .orange], startPoint: .leading, endPoint: .trailing)
                                    )
                                    .clipShape(Capsule())
                                    .foregroundColor(.white)
                            }
                            VStack(alignment: .leading, spacing: 8) {
                                ForEach(profanityCounts.sorted(by: { $0.value > $1.value }).prefix(3), id: \.key) { item in
                                    HStack {
                                        Text(item.key)
                                            .font(.headline)
                                        Spacer()
                                        Text("\(item.value)")
                                            .font(.subheadline)
                                            .foregroundColor(.secondary)
                                    }
                                    ProgressView(value: Double(item.value), total: Double(maxValue))
                                        .tint(severityColor(item.value))
                                }
                            }
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 12)], spacing: 12) {
                                ForEach(profanityCounts.sorted(by: { $0.value > $1.value }), id: \.key) { item in
                                    CountBadge(word: item.key, count: item.value)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)
                .padding(.bottom, 12)
                .background(.thinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.1), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.2), radius: 16, x: 0, y: 10)
                .frame(maxWidth: min(proxy.size.width - 24, 360))
                Spacer()
            }
            .padding(.horizontal, 12)
        }
        .sheet(isPresented: $showTranscript) {
            TranscriptPanelView(text: recognizedText, languageOption: languageOption)
        }
    }

    private func startRecognition(for url: URL) {
        recognitionTask?.cancel()
        SpeechRecognizerService.shared.cancelActiveRecognition()
        isRecognizing = true
        let task = Task {
            do {
                let audioURL = try await AudioExtractor.exportAudio(from: url)
                audioFileURL = audioURL
                let result = try await SpeechRecognizerService.shared.recognizeResult(audioURL: audioURL, option: languageOption)
                recognizedText = result.text
                transcriptFileURL = try? TextFileStore.save(text: result.text)
                withAnimation(.spring()) {
                    profanityCounts = result.counts
                }
            } catch {
                profanityCounts = [:]
            }
            isRecognizing = false
        }
        recognitionTask = task
    }

    private func reRecognizeForLanguageChange() {
        guard let audioURL = audioFileURL else { return }
        recognitionTask?.cancel()
        SpeechRecognizerService.shared.cancelActiveRecognition()
        isRecognizing = true
        let task = Task {
            do {
                let result = try await SpeechRecognizerService.shared.recognizeResult(audioURL: audioURL, option: languageOption)
                recognizedText = result.text
                transcriptFileURL = try? TextFileStore.save(text: result.text)
                withAnimation(.spring()) {
                    profanityCounts = result.counts
                }
            } catch {
                isRecognizing = false
            }
            isRecognizing = false
        }
        recognitionTask = task
    }

    private func severityColor(_ count: Int) -> Color {
        if count >= 6 { return .red }
        if count >= 3 { return .orange }
        return .yellow
    }
}

struct CountBadge: View {
    var word: String
    var count: Int
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .foregroundStyle(.white, accent)
            Text(word)
                .font(.callout.weight(.semibold))
                .foregroundColor(.white)
            Spacer(minLength: 0)
            Text("\(count)")
                .font(.footnote.weight(.bold))
                .foregroundColor(.white.opacity(0.9))
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(gradient)
        .clipShape(Capsule())
    }
    private var accent: Color {
        if count >= 6 { return .red }
        if count >= 3 { return .orange }
        return .yellow
    }
    private var gradient: LinearGradient {
        if count >= 6 {
            return LinearGradient(colors: [.red.opacity(0.9), .pink.opacity(0.8)], startPoint: .leading, endPoint: .trailing)
        } else if count >= 3 {
            return LinearGradient(colors: [.orange.opacity(0.9), .yellow.opacity(0.8)], startPoint: .leading, endPoint: .trailing)
        } else {
            return LinearGradient(colors: [.yellow.opacity(0.9), .green.opacity(0.7)], startPoint: .leading, endPoint: .trailing)
        }
    }
    private var symbol: String {
        if count >= 6 { return "flame.fill" }
        if count >= 3 { return "exclamationmark.triangle.fill" }
        return "bolt.fill"
    }
}
