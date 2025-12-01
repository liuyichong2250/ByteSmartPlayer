import Foundation

struct TextFileStore {
    static func save(text: String, fileName: String = UUID().uuidString + ".txt") throws -> URL {
        let url = try makeDocumentsURL(fileName: fileName)
        let data = Data(text.utf8)
        try data.write(to: url, options: .atomic)
        return url
    }

    static func load(url: URL) throws -> String {
        let data = try Data(contentsOf: url)
        return String(decoding: data, as: UTF8.self)
    }

    private static func makeDocumentsURL(fileName: String) throws -> URL {
        guard let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            throw NSError(domain: "TextFileStore", code: -1)
        }
        let url = dir.appendingPathComponent(fileName)
        return url
    }
}
