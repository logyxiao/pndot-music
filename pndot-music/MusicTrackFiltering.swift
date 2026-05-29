import Foundation

struct MusicTrackFiltering {
    static func filteredTracks(_ tracks: [MusicTrack], query: String) -> [MusicTrack] {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuery.isEmpty else { return tracks }
        return tracks.filter { matches($0, query: trimmedQuery) }
    }

    static func matches(_ track: MusicTrack, query: String) -> Bool {
        track.title.localizedCaseInsensitiveContains(query)
            || track.artist.localizedCaseInsensitiveContains(query)
            || track.source.localizedCaseInsensitiveContains(query)
            || track.fileExtension.localizedCaseInsensitiveContains(query)
            || track.path.localizedCaseInsensitiveContains(query)
    }
}
