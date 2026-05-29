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

struct MusicPlaylist: Codable, Equatable {
    let id: String
    var title: String
    var trackIDs: [String]
    let createdAt: Date
}

final class MusicLibraryStore {
    static let shared = MusicLibraryStore()
    static let favoritesPlaylistID = "default-favorites"

    private let tracksKey = "music.library.tracks"
    private let foldersKey = "music.library.folders"
    private let playlistsKey = "music.library.playlists"
    private let favoritesKey = "music.library.favorites"
    private let audioExtensions: Set<String> = ["mp3", "m4a", "aac", "wav", "aiff", "aif", "flac", "ogg", "opus"]

    private(set) var tracks: [MusicTrack] = []
    private(set) var folders: [String] = []
    private(set) var playlists: [MusicPlaylist] = []
    private(set) var favoriteTrackIDs: Set<String> = []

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
        let validURLs = urls.filter { audioExtensions.contains($0.pathExtension.lowercased()) }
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

        DispatchQueue.global(qos: .userInitiated).async { [audioExtensions] in
            let urls = Self.audioFiles(in: standardizedFolder, matching: audioExtensions)
            DispatchQueue.main.async {
                completion(self.importFiles(urls, source: standardizedFolder.lastPathComponent, sourcePath: standardizedFolder.path))
            }
        }
    }

    func tracks(inFolderWithID folderID: String) -> [MusicTrack] {
        tracks.filter { ($0.sourcePath ?? $0.fileURL.deletingLastPathComponent().path) == folderID }
    }

    func tracks(inPlaylist playlistID: String) -> [MusicTrack] {
        if playlistID == Self.favoritesPlaylistID {
            return tracks.filter { favoriteTrackIDs.contains($0.id) }
        }
        guard let playlist = playlists.first(where: { $0.id == playlistID }) else { return [] }
        let lookup = Dictionary(uniqueKeysWithValues: tracks.map { ($0.id, $0) })
        return playlist.trackIDs.compactMap { lookup[$0] }
    }

    private func rememberFolder(_ path: String) {
        guard !folders.contains(path) else { return }
        folders.append(path)
        save()
    }

    func toggleFavorite(_ trackID: String) {
        if favoriteTrackIDs.contains(trackID) {
            favoriteTrackIDs.remove(trackID)
        } else {
            favoriteTrackIDs.insert(trackID)
        }
        save()
        NotificationCenter.default.post(name: .libraryFavoritesDidChange, object: nil)
    }

    func createPlaylist(title: String) -> MusicPlaylist {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let playlist = MusicPlaylist(
            id: UUID().uuidString,
            title: trimmedTitle.isEmpty ? L10n.text("playlists.untitled") : trimmedTitle,
            trackIDs: [],
            createdAt: Date()
        )
        playlists.append(playlist)
        save()
        NotificationCenter.default.post(name: .libraryPlaylistsDidChange, object: nil)
        return playlist
    }

    func addTrack(_ trackID: String, toPlaylist playlistID: String) {
        if playlistID == Self.favoritesPlaylistID {
            favoriteTrackIDs.insert(trackID)
            save()
            NotificationCenter.default.post(name: .libraryFavoritesDidChange, object: nil)
            return
        }

        guard let index = playlists.firstIndex(where: { $0.id == playlistID }) else { return }
        guard !playlists[index].trackIDs.contains(trackID) else { return }
        playlists[index].trackIDs.append(trackID)
        save()
        NotificationCenter.default.post(name: .libraryPlaylistsDidChange, object: nil)
    }

    func removeTrack(_ trackID: String, fromPlaylist playlistID: String) {
        if playlistID == Self.favoritesPlaylistID {
            guard favoriteTrackIDs.remove(trackID) != nil else { return }
            save()
            NotificationCenter.default.post(name: .libraryFavoritesDidChange, object: nil)
            return
        }

        guard let index = playlists.firstIndex(where: { $0.id == playlistID }) else { return }
        let originalCount = playlists[index].trackIDs.count
        playlists[index].trackIDs.removeAll { $0 == trackID }
        guard playlists[index].trackIDs.count != originalCount else { return }
        save()
        NotificationCenter.default.post(name: .libraryPlaylistsDidChange, object: nil)
    }

    func setTrack(_ trackID: String, inPlaylist playlistID: String, included: Bool) {
        if included {
            addTrack(trackID, toPlaylist: playlistID)
        } else {
            removeTrack(trackID, fromPlaylist: playlistID)
        }
    }

    func playlist(_ playlistID: String, contains trackID: String) -> Bool {
        if playlistID == Self.favoritesPlaylistID {
            return favoriteTrackIDs.contains(trackID)
        }
        return playlists.first(where: { $0.id == playlistID })?.trackIDs.contains(trackID) == true
    }

    func isFavorite(_ trackID: String) -> Bool {
        favoriteTrackIDs.contains(trackID)
    }

    func deleteTrack(_ trackID: String) {
        let originalCount = tracks.count
        tracks.removeAll { $0.id == trackID }
        guard tracks.count != originalCount else { return }
        favoriteTrackIDs.remove(trackID)
        for index in playlists.indices {
            playlists[index].trackIDs.removeAll { $0 == trackID }
        }
        save()
        NotificationCenter.default.post(name: .libraryFavoritesDidChange, object: nil)
        NotificationCenter.default.post(name: .libraryPlaylistsDidChange, object: nil)
    }

    private func load() {
        let decoder = JSONDecoder()
        if let data = UserDefaults.standard.data(forKey: tracksKey),
           let decoded = try? decoder.decode([MusicTrack].self, from: data) {
            tracks = decoded
        }
        folders = UserDefaults.standard.stringArray(forKey: foldersKey) ?? []
        if let data = UserDefaults.standard.data(forKey: playlistsKey),
           let decoded = try? decoder.decode([MusicPlaylist].self, from: data) {
            playlists = decoded
        }
        if let array = UserDefaults.standard.stringArray(forKey: favoritesKey) {
            favoriteTrackIDs = Set(array)
        }
    }

    private func save() {
        let encoder = JSONEncoder()
        if let data = try? encoder.encode(tracks) {
            UserDefaults.standard.set(data, forKey: tracksKey)
        }
        if let data = try? encoder.encode(playlists) {
            UserDefaults.standard.set(data, forKey: playlistsKey)
        }
        UserDefaults.standard.set(folders, forKey: foldersKey)
        UserDefaults.standard.set(Array(favoriteTrackIDs), forKey: favoritesKey)
    }

    private func folderDisplayName(for path: String, fallback: String?) -> String {
        let name = URL(fileURLWithPath: path).lastPathComponent
        if !name.isEmpty {
            return name
        }
        return fallback ?? L10n.text("library.importedFiles")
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
