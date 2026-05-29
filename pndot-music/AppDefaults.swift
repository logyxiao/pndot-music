import Foundation

enum AppDefaults {
    enum Keys {
        static let language = "app.language"
        static let theme = "app.theme"

        static let playbackState = "player.playback.state"
        static let lyricsTimeOffset = "player.lyrics.timeOffset"

        static let libraryTracks = "music.library.tracks"
        static let libraryFolders = "music.library.folders"

        static let floatingLyricsFrame = "floatingLyrics.window.frame"
        static let floatingLyricsPinned = "floatingLyrics.window.pinned"
        static let floatingLyricsVisible = "floatingLyrics.window.visible"
    }
}
