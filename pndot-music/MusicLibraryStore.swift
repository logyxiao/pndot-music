import Cocoa

struct MusicTrack: Codable, Equatable {
    let id: String
    let path: String
    let title: String
    let artist: String
    let source: String
    let importedAt: Date

    var fileURL: URL {
        URL(fileURLWithPath: path)
    }

    var fileExtension: String {
        fileURL.pathExtension.uppercased()
    }
}

final class MusicLibraryStore {
    static let shared = MusicLibraryStore()

    private let tracksKey = "music.library.tracks"
    private let foldersKey = "music.library.folders"
    private let audioExtensions: Set<String> = ["mp3", "m4a", "aac", "wav", "aiff", "aif", "flac"]

    private(set) var tracks: [MusicTrack] = []
    private(set) var folders: [String] = []

    private init() {
        load()
    }

    func importFiles(_ urls: [URL], source: String? = nil) -> Int {
        let validURLs = urls.filter { audioExtensions.contains($0.pathExtension.lowercased()) }
        guard !validURLs.isEmpty else { return 0 }

        var existingIDs = Set(tracks.map(\.id))
        var imported: [MusicTrack] = []

        for url in validURLs {
            let standardizedURL = url.standardizedFileURL
            let id = standardizedURL.path
            guard !existingIDs.contains(id) else { continue }

            existingIDs.insert(id)
            imported.append(MusicTrack(
                id: id,
                path: standardizedURL.path,
                title: standardizedURL.deletingPathExtension().lastPathComponent,
                artist: L10n.text("library.unknownArtist"),
                source: source ?? standardizedURL.deletingLastPathComponent().lastPathComponent,
                importedAt: Date()
            ))
        }

        guard !imported.isEmpty else { return 0 }
        tracks.append(contentsOf: imported)
        tracks.sort { $0.importedAt > $1.importedAt }
        save()
        return imported.count
    }

    func addFolder(_ folderURL: URL, completion: @escaping (Int) -> Void) {
        let standardizedFolder = folderURL.standardizedFileURL
        rememberFolder(standardizedFolder.path)

        DispatchQueue.global(qos: .userInitiated).async { [audioExtensions] in
            let urls = Self.audioFiles(in: standardizedFolder, matching: audioExtensions)
            DispatchQueue.main.async {
                completion(self.importFiles(urls, source: standardizedFolder.lastPathComponent))
            }
        }
    }

    private func rememberFolder(_ path: String) {
        guard !folders.contains(path) else { return }
        folders.append(path)
        save()
    }

    private func load() {
        let decoder = JSONDecoder()
        if let data = UserDefaults.standard.data(forKey: tracksKey),
           let decoded = try? decoder.decode([MusicTrack].self, from: data) {
            tracks = decoded
        }
        folders = UserDefaults.standard.stringArray(forKey: foldersKey) ?? []
    }

    private func save() {
        let encoder = JSONEncoder()
        if let data = try? encoder.encode(tracks) {
            UserDefaults.standard.set(data, forKey: tracksKey)
        }
        UserDefaults.standard.set(folders, forKey: foldersKey)
    }

    private static func audioFiles(in folderURL: URL, matching extensions: Set<String>) -> [URL] {
        let keys: [URLResourceKey] = [.isRegularFileKey, .isHiddenKey]
        guard let enumerator = FileManager.default.enumerator(
            at: folderURL,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            return []
        }

        var urls: [URL] = []
        for case let url as URL in enumerator {
            guard extensions.contains(url.pathExtension.lowercased()) else { continue }
            let values = try? url.resourceValues(forKeys: Set(keys))
            guard values?.isRegularFile == true, values?.isHidden != true else { continue }
            urls.append(url)
        }
        return urls
    }
}
