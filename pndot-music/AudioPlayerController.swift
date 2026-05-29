import AVFoundation
import Cocoa

enum PlaybackRepeatMode: String, Codable {
    case off
    case all
    case one
}

final class AudioPlayerController: NSObject {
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
    private var isLoadingTrack = false
    private var player: AVPlayer?
    private var currentItemEndObserver: NSObjectProtocol?
    private var loadedDuration: TimeInterval = 0
    private(set) var currentTrack: MusicTrack?
    private(set) var queue: [MusicTrack] = []
    private(set) var errorMessage: String?
    private(set) var repeatMode: PlaybackRepeatMode = .off
    private(set) var isShuffleEnabled = false
    private(set) var volume: Float = 0.78
    private(set) var outputDeviceName = L10n.text("topbar.device.system")
    private(set) var isAirPlayEnabled = false
    private var lastNonZeroVolume: Float = 0.78
    private var currentIndex: Int?

    var isPlaying: Bool {
        player?.rate != 0
    }

    var duration: TimeInterval {
        if loadedDuration > 0 {
            return loadedDuration
        }
        guard let seconds = player?.currentItem?.duration.seconds, seconds.isFinite, seconds > 0 else {
            return 0
        }
        return seconds
    }

    var currentTime: TimeInterval {
        guard let seconds = player?.currentTime().seconds, seconds.isFinite, seconds > 0 else {
            return 0
        }
        return seconds
    }

    var progress: CGFloat {
        guard duration > 0 else { return 0 }
        return max(0, min(1, CGFloat(currentTime / duration)))
    }

    private override init() {
        super.init()
    }

    deinit {
        removeCurrentItemEndObserver()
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
        guard !isLoadingTrack else { return }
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

        if isPlaying {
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
        let clampedProgress = max(0, min(1, progress))
        guard duration > 0 else { return }
        let targetTime = duration * TimeInterval(clampedProgress)
        seek(to: targetTime, shouldResume: isPlaying)
        savePlaybackState(wasPlaying: isPlaying)
        notifyChanged()
    }

    func seek(by seconds: TimeInterval) {
        guard duration > 0 else { return }
        let targetTime = max(0, min(duration, currentTime + seconds))
        seek(to: targetTime, shouldResume: isPlaying)
        savePlaybackState(wasPlaying: isPlaying)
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

    func setOutputDeviceName(_ name: String) {
        outputDeviceName = name
        notifyChanged()
    }

    func toggleAirPlay() {
        isAirPlayEnabled.toggle()
        notifyChanged()
    }

    func removeCurrentTrackFromLibrary() {
        guard let currentTrack else { return }
        let removingCurrentTrackID = currentTrack.id
        MusicLibraryStore.shared.deleteTrack(removingCurrentTrackID)
        queue.removeAll { $0.id == removingCurrentTrackID }
        if queue.isEmpty {
            finishPlayback()
        } else {
            let nextIndex = min(currentIndex ?? 0, queue.count - 1)
            currentIndex = nextIndex
            start(queue[nextIndex])
        }
    }

    private func start(_ track: MusicTrack) {
        load(track, shouldPlay: true, position: 0)
    }

    private func load(_ track: MusicTrack, shouldPlay: Bool, position: TimeInterval) {
        guard !isLoadingTrack else { return }
        isLoadingTrack = true
        currentTrack = track
        errorMessage = nil
        player?.pause()
        player = nil
        loadedDuration = 0
        removeCurrentItemEndObserver()

        let url = track.fileURL
        guard FileManager.default.fileExists(atPath: url.path) else {
            errorMessage = L10n.text("player.error.missing")
            isLoadingTrack = false
            notifyChanged()
            return
        }

        let asset = AVURLAsset(url: url)
        asset.loadValuesAsynchronously(forKeys: ["duration", "playable"]) { [weak self] in
            DispatchQueue.main.async {
                guard let self else { return }
                var error: NSError?
                guard asset.statusOfValue(forKey: "playable", error: &error) == .loaded, asset.isPlayable else {
                    self.errorMessage = String(format: L10n.text("player.error.unsupported"), track.fileExtension)
                    self.isLoadingTrack = false
                    self.notifyChanged()
                    return
                }

                let durationSeconds = asset.duration.seconds
                if durationSeconds.isFinite, durationSeconds > 0 {
                    self.loadedDuration = durationSeconds
                }

                let item = AVPlayerItem(asset: asset)
                let newPlayer = AVPlayer(playerItem: item)
                newPlayer.volume = self.volume
                self.player = newPlayer
                self.observeEnd(of: item)

                let restoredPosition = self.duration > 0 ? min(max(0, position), self.duration) : max(0, position)
                if restoredPosition > 0 {
                    self.seek(to: restoredPosition, shouldResume: shouldPlay) { [weak self, weak newPlayer] in
                        guard let self, self.player === newPlayer else { return }
                        if shouldPlay {
                            newPlayer?.play()
                        }
                        self.isLoadingTrack = false
                        self.notifyChanged()
                    }
                } else {
                    if shouldPlay {
                        newPlayer.play()
                    }
                    self.isLoadingTrack = false
                    self.notifyChanged()
                }
            }
        }
    }

    private func seek(to seconds: TimeInterval, shouldResume: Bool, completion: (() -> Void)? = nil) {
        guard let player else {
            completion?()
            return
        }
        let target = CMTime(seconds: max(0, seconds), preferredTimescale: 600)
        player.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero) { [weak player] _ in
            if shouldResume {
                player?.play()
            }
            DispatchQueue.main.async {
                completion?()
            }
        }
    }

    private func observeEnd(of item: AVPlayerItem) {
        currentItemEndObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            self?.playerDidFinishPlaying(successfully: true)
        }
    }

    private func removeCurrentItemEndObserver() {
        if let currentItemEndObserver {
            NotificationCenter.default.removeObserver(currentItemEndObserver)
            self.currentItemEndObserver = nil
        }
    }

    private func playerDidFinishPlaying(successfully flag: Bool) {
        if flag, repeatMode == .one, let currentTrack {
            start(currentTrack)
        } else if flag {
            playNext()
        } else {
            notifyChanged()
        }
    }

    private func finishPlayback() {
        player?.pause()
        player = nil
        loadedDuration = 0
        removeCurrentItemEndObserver()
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
