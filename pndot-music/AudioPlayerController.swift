import AVFoundation
import Cocoa

enum PlaybackRepeatMode: String, Codable {
    case off
    case all
    case one
}

final class AudioPlayerController: NSObject, AVAudioPlayerDelegate {
    static let shared = AudioPlayerController()

    private struct PersistedPlaybackState: Codable {
        let trackID: String
        let queueIDs: [String]
        let currentTime: TimeInterval
        let volume: Float
        let repeatMode: PlaybackRepeatMode
        let isShuffleEnabled: Bool
        let wasPlaying: Bool
    }

    private let playbackStateKey = "player.playback.state"
    private var player: AVAudioPlayer?
    private(set) var currentTrack: MusicTrack?
    private(set) var queue: [MusicTrack] = []
    private(set) var errorMessage: String?
    private(set) var repeatMode: PlaybackRepeatMode = .off
    private(set) var isShuffleEnabled = false
    private(set) var volume: Float = 0.78
    private var lastNonZeroVolume: Float = 0.78
    private var currentIndex: Int?

    var isPlaying: Bool {
        player?.isPlaying == true
    }

    var duration: TimeInterval {
        player?.duration ?? 0
    }

    var currentTime: TimeInterval {
        player?.currentTime ?? 0
    }

    var progress: CGFloat {
        guard duration > 0 else { return 0 }
        return max(0, min(1, CGFloat(currentTime / duration)))
    }

    private override init() {
        super.init()
    }

    func restorePlaybackState(from tracks: [MusicTrack]) {
        guard currentTrack == nil,
              let data = UserDefaults.standard.data(forKey: playbackStateKey),
              let state = try? JSONDecoder().decode(PersistedPlaybackState.self, from: data) else {
            return
        }

        let lookup = Dictionary(uniqueKeysWithValues: tracks.map { ($0.id, $0) })
        guard let restoredTrack = lookup[state.trackID] else { return }
        let restoredQueue = state.queueIDs.compactMap { lookup[$0] }
        queue = restoredQueue.isEmpty ? [restoredTrack] : restoredQueue
        currentIndex = queue.firstIndex { $0.id == restoredTrack.id }
        volume = max(0, min(1, state.volume))
        if volume > 0.01 {
            lastNonZeroVolume = volume
        }
        repeatMode = state.repeatMode
        isShuffleEnabled = state.isShuffleEnabled
        load(restoredTrack, shouldPlay: state.wasPlaying, position: state.currentTime)
    }

    func persistPlaybackState() {
        savePlaybackState(wasPlaying: isPlaying)
    }

    func play(_ track: MusicTrack, in tracks: [MusicTrack]) {
        queue = tracks
        currentIndex = tracks.firstIndex { $0.id == track.id }
        start(track)
    }

    func playQueueItem(_ track: MusicTrack) {
        guard !queue.isEmpty else {
            play(track, in: [track])
            return
        }
        currentIndex = queue.firstIndex { $0.id == track.id }
        start(track)
    }

    func togglePlayPause() {
        guard let player else {
            if let currentTrack {
                start(currentTrack)
            }
            return
        }

        if player.isPlaying {
            player.pause()
        } else {
            player.play()
        }
        errorMessage = nil
        notifyChanged()
    }

    func playNext() {
        guard !queue.isEmpty else { return }
        let index = currentIndex ?? queue.firstIndex { $0.id == currentTrack?.id } ?? 0
        let nextIndex: Int
        if isShuffleEnabled, queue.count > 1 {
            nextIndex = randomQueueIndex(excluding: index)
        } else if queue.indices.contains(index + 1) {
            nextIndex = index + 1
        } else if repeatMode == .all {
            nextIndex = 0
        } else {
            finishPlayback()
            return
        }
        currentIndex = nextIndex
        start(queue[nextIndex])
    }

    func playPrevious() {
        guard !queue.isEmpty else { return }
        let index = currentIndex ?? queue.firstIndex { $0.id == currentTrack?.id } ?? 0
        if currentTime > 3 {
            seek(toProgress: 0)
            return
        }

        let previousIndex: Int
        if queue.indices.contains(index - 1) {
            previousIndex = index - 1
        } else if repeatMode == .all {
            previousIndex = max(queue.count - 1, 0)
        } else {
            seek(toProgress: 0)
            return
        }
        currentIndex = previousIndex
        start(queue[previousIndex])
    }

    func seek(toProgress progress: CGFloat) {
        guard let player, player.duration > 0 else { return }
        player.currentTime = player.duration * TimeInterval(max(0, min(1, progress)))
        savePlaybackState(wasPlaying: player.isPlaying)
        notifyChanged()
    }

    func setVolume(_ volume: Float) {
        self.volume = max(0, min(1, volume))
        if self.volume > 0.01 {
            lastNonZeroVolume = self.volume
        }
        player?.volume = self.volume
        savePlaybackState(wasPlaying: isPlaying)
        notifyChanged()
    }

    func toggleMute() {
        if volume > 0.01 {
            lastNonZeroVolume = volume
            setVolume(0)
        } else {
            setVolume(max(lastNonZeroVolume, 0.35))
        }
    }

    func toggleShuffle() {
        isShuffleEnabled.toggle()
        notifyChanged()
    }

    func cycleRepeatMode() {
        switch repeatMode {
        case .off:
            repeatMode = .all
        case .all:
            repeatMode = .one
        case .one:
            repeatMode = .off
        }
        notifyChanged()
    }

    private func start(_ track: MusicTrack) {
        load(track, shouldPlay: true, position: 0)
    }

    private func load(_ track: MusicTrack, shouldPlay: Bool, position: TimeInterval) {
        currentTrack = track
        errorMessage = nil
        player?.stop()
        player = nil

        let url = track.fileURL
        guard FileManager.default.fileExists(atPath: url.path) else {
            errorMessage = L10n.text("player.error.missing")
            notifyChanged()
            return
        }

        do {
            let newPlayer = try AVAudioPlayer(contentsOf: url)
            newPlayer.delegate = self
            newPlayer.volume = volume
            newPlayer.prepareToPlay()
            if position > 0, newPlayer.duration > 0 {
                newPlayer.currentTime = min(max(0, position), newPlayer.duration)
            }
            if shouldPlay {
                newPlayer.play()
            }
            player = newPlayer
        } catch {
            errorMessage = String(format: L10n.text("player.error.unsupported"), track.fileExtension)
        }
        savePlaybackState(wasPlaying: isPlaying)
        notifyChanged()
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        if flag, repeatMode == .one, let currentTrack {
            start(currentTrack)
        } else if flag {
            playNext()
        } else {
            notifyChanged()
        }
    }

    private func finishPlayback() {
        player?.stop()
        player = nil
        savePlaybackState(wasPlaying: false)
        notifyChanged()
    }

    private func randomQueueIndex(excluding currentIndex: Int) -> Int {
        var indexes = Array(queue.indices)
        indexes.removeAll { $0 == currentIndex }
        return indexes.randomElement() ?? currentIndex
    }

    private func notifyChanged() {
        savePlaybackState(wasPlaying: isPlaying)
        NotificationCenter.default.post(name: .audioPlaybackDidChange, object: self)
    }

    private func savePlaybackState(wasPlaying: Bool) {
        guard let currentTrack else { return }
        let state = PersistedPlaybackState(
            trackID: currentTrack.id,
            queueIDs: queue.map(\.id),
            currentTime: currentTime,
            volume: volume,
            repeatMode: repeatMode,
            isShuffleEnabled: isShuffleEnabled,
            wasPlaying: wasPlaying
        )
        if let data = try? JSONEncoder().encode(state) {
            UserDefaults.standard.set(data, forKey: playbackStateKey)
        }
    }
}
