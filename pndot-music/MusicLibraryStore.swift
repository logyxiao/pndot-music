import Cocoa

struct MusicTrack: Codable, Equatable {
    let id: String
    let path: String
    let title: String
    let artist: String
    let source: String
    let sourcePath: String?
    let importedAt: Date

    var fileURL: URL {
        URL(fileURLWithPath: path)
    }

    var fileExtension: String {
        fileURL.pathExtension.uppercased()
    }

    enum CodingKeys: String, CodingKey {
        case id
        case path
        case title
        case artist
        case source
        case sourcePath
        case importedAt
    }

    init(id: String, path: String, title: String, artist: String, source: String, sourcePath: String?, importedAt: Date) {
        self.id = id
        self.path = path
        self.title = title
        self.artist = artist
        self.source = source
        self.sourcePath = sourcePath
        self.importedAt = importedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        path = try container.decode(String.self, forKey: .path)
        title = try container.decode(String.self, forKey: .title)
        artist = try container.decode(String.self, forKey: .artist)
        source = try container.decode(String.self, forKey: .source)
        sourcePath = try container.decodeIfPresent(String.self, forKey: .sourcePath)
        importedAt = try container.decode(Date.self, forKey: .importedAt)
    }
}

struct MusicFolderSummary: Equatable {
    let id: String
    let name: String
    let path: String
    let trackCount: Int
    let latestImport: Date?
}

final class MusicLibraryStore {
    static let shared = MusicLibraryStore()

    private(set) var tracks: [MusicTrack] = []
    private(set) var folders: [String] = []

    var folderSummaries: [MusicFolderSummary] {
        let grouped = Dictionary(grouping: tracks) { track in
            track.sourcePath ?? track.fileURL.deletingLastPathComponent().path
        }

        return grouped.map { path, tracks in
            MusicFolderSummary(
                id: path,
                name: folderDisplayName(for: path, fallback: tracks.first?.source),
                path: path,
                trackCount: tracks.count,
                latestImport: tracks.map(\.importedAt).max()
            )
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private init() {
        load()
    }

    func importFiles(_ urls: [URL], source: String? = nil, sourcePath: String? = nil) -> Int {
        let validURLs = urls.filter(MusicLibraryScanner.isSupportedAudioFile)
        guard !validURLs.isEmpty else { return 0 }

        var existingIDs = Set(tracks.map(\.id))
        var imported: [MusicTrack] = []

        for url in validURLs {
            let standardizedURL = url.standardizedFileURL
            let id = standardizedURL.path
            guard !existingIDs.contains(id) else { continue }

            existingIDs.insert(id)
            let parentURL = standardizedURL.deletingLastPathComponent()
            imported.append(MusicTrack(
                id: id,
                path: standardizedURL.path,
                title: standardizedURL.deletingPathExtension().lastPathComponent,
                artist: L10n.text("library.unknownArtist"),
                source: source ?? parentURL.lastPathComponent,
                sourcePath: sourcePath ?? parentURL.path,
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

        DispatchQueue.global(qos: .userInitiated).async {
            let urls = MusicLibraryScanner.audioFiles(in: standardizedFolder)
            DispatchQueue.main.async {
                completion(self.importFiles(urls, source: standardizedFolder.lastPathComponent, sourcePath: standardizedFolder.path))
            }
        }
    }

    func tracks(inFolderWithID folderID: String) -> [MusicTrack] {
        tracks.filter { ($0.sourcePath ?? $0.fileURL.deletingLastPathComponent().path) == folderID }
    }

    private func rememberFolder(_ path: String) {
        guard !folders.contains(path) else { return }
        folders.append(path)
        save()
    }

    func deleteTrack(_ trackID: String) {
        let originalCount = tracks.count
        tracks.removeAll { $0.id == trackID }
        guard tracks.count != originalCount else { return }
        save()
    }

    private func load() {
        let decoder = JSONDecoder()
        if let data = UserDefaults.standard.data(forKey: AppDefaults.Keys.libraryTracks),
           let decoded = try? decoder.decode([MusicTrack].self, from: data) {
            tracks = decoded
        }
        folders = UserDefaults.standard.stringArray(forKey: AppDefaults.Keys.libraryFolders) ?? []
    }

    private func save() {
        let encoder = JSONEncoder()
        if let data = try? encoder.encode(tracks) {
            UserDefaults.standard.set(data, forKey: AppDefaults.Keys.libraryTracks)
        }
        UserDefaults.standard.set(folders, forKey: AppDefaults.Keys.libraryFolders)
    }

    private func folderDisplayName(for path: String, fallback: String?) -> String {
        let name = URL(fileURLWithPath: path).lastPathComponent
        if !name.isEmpty {
            return name
        }
        return fallback ?? L10n.text("library.importedFiles")
    }
}
