import Foundation
@preconcurrency import AVFoundation

struct AudioExtractor {
    private final class ExportSessionBox: @unchecked Sendable {
        let session: AVAssetExportSession
        init(_ session: AVAssetExportSession) { self.session = session }
    }
    static func exportAudio(from videoURL: URL) async throws -> URL {
        let asset = AVURLAsset(url: videoURL)
        let duration = try await asset.load(.duration)
        let outputURL = try makeTempURL()
        if #available(iOS 18.0, *) {
            guard let exportSession = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
                throw NSError(domain: "AudioExtractor", code: -1)
            }
            exportSession.timeRange = CMTimeRange(start: .zero, duration: duration)
            try await exportSession.export(to: outputURL, as: .m4a)
            return outputURL
        } else {
            return try await legacyExport(asset: asset, duration: duration, outputURL: outputURL)
        }
    }

    private static func makeTempURL() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
        let name = UUID().uuidString + ".m4a"
        let url = dir.appendingPathComponent(name)
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
        return url
    }

    @available(iOS, introduced: 16.0, obsoleted: 18.0)
    @MainActor
    private static func legacyExport(asset: AVURLAsset, duration: CMTime, outputURL: URL) async throws -> URL {
        guard let exportSession = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
            throw NSError(domain: "AudioExtractor", code: -1)
        }
        exportSession.outputURL = outputURL
        exportSession.outputFileType = .m4a
        exportSession.timeRange = CMTimeRange(start: .zero, duration: duration)
        let box = ExportSessionBox(exportSession)
        return try await withCheckedThrowingContinuation { continuation in
            box.session.exportAsynchronously {
                switch box.session.status {
                case .completed:
                    continuation.resume(returning: outputURL)
                case .failed, .cancelled:
                    continuation.resume(throwing: box.session.error ?? NSError(domain: "AudioExtractor", code: -2))
                default:
                    continuation.resume(throwing: NSError(domain: "AudioExtractor", code: -3))
                }
            }
        }
    }
}
