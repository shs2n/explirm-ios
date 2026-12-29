import Foundation
import AVFoundation
import MediaPlayer
import Combine
import UIKit

enum RepeatMode: String {
    case off
    case all
    case one
}

@MainActor
final class PlayerManager: ObservableObject {
    @Published var current: Track?
    @Published var queue: [Track] = []
    @Published var isPlaying = false
    @Published var currentTime: Double = 0
    @Published var duration: Double = 0
    @Published var isBuffering = false
    @Published var hasPlayed = false
    @Published var errorMessage: String?

    @Published var shuffleEnabled: Bool = false {
        didSet { UserDefaults.standard.set(shuffleEnabled, forKey: "explirm_shuffle") }
    }

    @Published var repeatMode: RepeatMode = .off {
        didSet { UserDefaults.standard.set(repeatMode.rawValue, forKey: "explirm_repeat") }
    }

    let player = AVPlayer()

    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var failObserver: NSObjectProtocol?
    private var statusObserver: NSKeyValueObservation?
    private var artTask: Task<Void, Never>?
    private var currentIndex: Int = -1
    private var lastSyncedSecond: Int = -1
    private var fallbackTracks = Set<String>()

    private let defaults = UserDefaults.standard
    private let lastTrackKey = "explirm_last_track"
    private let lastPosKey = "explirm_last_pos"
    private let lastDurKey = "explirm_last_dur"

    init() {
        configureAudioSession()
        setupRemoteCommands()

        if let rawRepeat = defaults.string(forKey: "explirm_repeat"), let m = RepeatMode(rawValue: rawRepeat) {
            repeatMode = m
        }
        shuffleEnabled = defaults.bool(forKey: "explirm_shuffle")

        let interval = CMTime(seconds: 0.25, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor in self?.syncTime(time) }
        }

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.handleEnded() }
        }

        failObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.isBuffering = false
                self?.isPlaying = false
                self?.errorMessage = "Ошибка воспроизведения"
            }
        }
    }

    // MARK: - Audio session и пульт

    private func configureAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
        } catch {}
    }

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.isEnabled = true
        center.pauseCommand.isEnabled = true
        center.togglePlayPauseCommand.isEnabled = true
        center.nextTrackCommand.isEnabled = true
        center.previousTrackCommand.isEnabled = true
        center.changePlaybackPositionCommand.isEnabled = true

        _ = center.playCommand.addTarget { [weak self] _ -> MPRemoteCommandHandlerStatus in
            Task { @MainActor in self?.remotePlay() }
            return .success
        }
        _ = center.pauseCommand.addTarget { [weak self] _ -> MPRemoteCommandHandlerStatus in
            Task { @MainActor in self?.remotePause() }
            return .success
        }
        _ = center.togglePlayPauseCommand.addTarget { [weak self] _ -> MPRemoteCommandHandlerStatus in
            Task { @MainActor in self?.togglePlay() }
            return .success
        }
        _ = center.nextTrackCommand.addTarget { [weak self] _ -> MPRemoteCommandHandlerStatus in
            Task { @MainActor in self?.next() }
            return .success
        }
        _ = center.previousTrackCommand.addTarget { [weak self] _ -> MPRemoteCommandHandlerStatus in
            Task { @MainActor in self?.previous() }
            return .success
        }
        _ = center.changePlaybackPositionCommand.addTarget { [weak self] event -> MPRemoteCommandHandlerStatus in
            guard let e = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            let pos = e.positionTime
            Task { @MainActor in self?.seek(to: pos) }
            return .success
        }
    }

    private func remotePlay() {
        guard current != nil else { return }
        configureAudioSession()
        player.play()
        isPlaying = true
        hasPlayed = true
        updateNowPlayingRate()
    }

    private func remotePause() {
        player.pause()
        isPlaying = false
        updateNowPlayingRate()
    }

    // MARK: - Наблюдение за временем

    private func syncTime(_ time: CMTime) {
        let seconds = time.seconds
        if seconds.isFinite {
            currentTime = max(0, seconds)
        }
        if let item = player.currentItem {
            let itemDuration = item.duration.seconds
            if itemDuration.isFinite && itemDuration > 0 {
                duration = itemDuration
            }
        }

        isBuffering = player.timeControlStatus == .waitingToPlayAtSpecifiedRate

        if hasPlayed, let cur = current {
            defaults.set(currentTime, forKey: lastPosKey)
            defaults.set(duration > 0 ? duration : cur.durationValue, forKey: lastDurKey)
        }

        let sec = Int(currentTime)
        if sec != lastSyncedSecond {
            lastSyncedSecond = sec
            updateNowPlayingRate()
        }
    }

    private func updateNowPlayingRate() {
        guard var info = MPNowPlayingInfoCenter.default().nowPlayingInfo else { return }
        info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
        if duration > 0 { info[MPMediaItemPropertyPlaybackDuration] = duration }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func updateNowPlaying(_ track: Track) {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyAlbumTitle: track.albumName,
            MPMediaItemPropertyPlaybackDuration: duration > 0 ? duration : track.durationValue,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]

        if let url = APIClient.coverURL(track.cover) {
            artTask?.cancel()
            artTask = Task { [weak self] in
                if let (data, _) = try? await URLSession.shared.data(from: url),
                   let image = UIImage(data: data) {
                    await MainActor.run {
                        guard let self = self, self.current?.id == track.id else { return }
                        var now = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? info
                        now[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
                        MPNowPlayingInfoCenter.default().nowPlayingInfo = now
                    }
                }
            }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    // MARK: - Воспроизведение

    private func buildItem(for track: Track) -> AVPlayerItem? {
        if let local = DownloadStorage.existingURL(id: track.id) {
            return AVPlayerItem(url: local)
        }
        guard let url = APIClient.streamURL(for: track) else { return nil }
        let options: [String: Any] = ["AVURLAssetOutOfBandMIMETypeKey": "audio/mpeg"]
        let asset = AVURLAsset(url: url, options: options)
        return AVPlayerItem(asset: asset)
    }

    func applyBass(_ db: Double) {
        let gain = pow(10.0, db / 20.0)
        player.volume = Float(max(0.0, min(1.0, gain)))
    }

    private func load(_ track: Track, autoplay: Bool, startAt: Double = 0) {
        guard let item = buildItem(for: track) else {
            errorMessage = "Некорректная ссылка на трек"
            return
        }
        current = track
        currentTime = max(0, startAt)
        duration = track.durationValue
        errorMessage = nil
        lastSyncedSecond = -1

        statusObserver?.invalidate()
        statusObserver = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            Task { @MainActor in
                if item.status == .failed {
                    self?.handleRemoteFailure()
                }
            }
        }

        player.replaceCurrentItem(with: item)
        if startAt > 0 {
            let t = CMTime(seconds: startAt, preferredTimescale: 600)
            player.seek(to: t, toleranceBefore: .zero, toleranceAfter: .zero)
        }

        if autoplay {
            configureAudioSession()
            player.play()
            isPlaying = true
            hasPlayed = true
            isBuffering = true
            defaults.set(track.id, forKey: lastTrackKey)
        } else {
            isPlaying = false
        }
        updateNowPlaying(track)
    }

    private func handleRemoteFailure() {
        guard let cur = current else {
            isBuffering = false
            isPlaying = false
            return
        }
        if fallbackTracks.contains(cur.id) {
            isBuffering = false
            isPlaying = false
            errorMessage = "Не удалось воспроизвести трек"
            return
        }
        fallbackTracks.insert(cur.id)
        guard let url = APIClient.streamURL(for: cur) else {
            isBuffering = false
            isPlaying = false
            errorMessage = "Некорректная ссылка на трек"
            return
        }
        isBuffering = true
        errorMessage = nil
        let expectedId = cur.id
        let startAt = currentTime
        Task { [weak self] in
            guard let self = self else { return }
            do {
                let (tmp, resp) = try await URLSession.shared.download(from: url)
                guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                    throw URLError(.badServerResponse)
                }
                let dst = FileManager.default.temporaryDirectory.appendingPathComponent(expectedId + ".mp3")
                try? FileManager.default.removeItem(at: dst)
                try FileManager.default.moveItem(at: tmp, to: dst)
                guard self.current?.id == expectedId else { return }
                self.statusObserver?.invalidate()
                let item = AVPlayerItem(url: dst)
                self.player.replaceCurrentItem(with: item)
                if startAt > 0 {
                    let t = CMTime(seconds: startAt, preferredTimescale: 600)
                    _ = await self.player.seek(to: t, toleranceBefore: .zero, toleranceAfter: .zero)
                }
                self.configureAudioSession()
                self.player.play()
                self.isPlaying = true
                self.hasPlayed = true
                self.isBuffering = false
            } catch {
                if self.current?.id == expectedId {
                    self.isBuffering = false
                    self.isPlaying = false
                    self.errorMessage = "Не удалось воспроизвести трек"
                }
            }
        }
    }

    func play(_ track: Track, in list: [Track]? = nil) {
        if track.blocked == true {
            errorMessage = track.blockReason?.isEmpty == false ? (track.blockReason ?? "Трек заблокирован") : "Трек заблокирован"
            return
        }
        if let list = list, let idx = list.firstIndex(where: { $0.id == track.id }) {
            queue = list
            currentIndex = idx
        } else if let idx = queue.firstIndex(where: { $0.id == track.id }) {
            currentIndex = idx
        } else {
            queue = [track]
            currentIndex = 0
        }

        if current?.id == track.id {
            if isPlaying {
                player.pause()
                isPlaying = false
                updateNowPlayingRate()
            } else {
                configureAudioSession()
                if player.currentItem == nil {
                    load(track, autoplay: true, startAt: currentTime)
                } else {
                    player.play()
                    isPlaying = true
                    hasPlayed = true
                    updateNowPlayingRate()
                }
            }
            return
        }
        load(track, autoplay: true)
    }

    func togglePlay() {
        guard let cur = current else { return }
        if isPlaying {
            player.pause()
            isPlaying = false
            updateNowPlayingRate()
        } else {
            configureAudioSession()
            if player.currentItem == nil {
                load(cur, autoplay: true, startAt: currentTime)
            } else {
                player.play()
                isPlaying = true
                hasPlayed = true
                updateNowPlayingRate()
            }
        }
    }

    private func handleEnded() {
        if repeatMode == .one, let cur = current {
            load(cur, autoplay: true, startAt: 0)
            return
        }
        advance(auto: true)
    }

    func next() {
        advance(auto: false)
    }

    private func advance(auto: Bool) {
        guard let cur = current else { return }
        let count = queue.count
        if count == 0 {
            load(cur, autoplay: false, startAt: 0)
            return
        }
        if count == 1 {
            if auto {
                if repeatMode == .off {
                    isPlaying = false
                    updateNowPlayingRate()
                    return
                }
                load(cur, autoplay: true, startAt: 0)
            } else {
                load(cur, autoplay: true, startAt: 0)
            }
            return
        }

        var nextIndex = currentIndex + 1
        if shuffleEnabled {
            var candidate = currentIndex
            var tries = 0
            while candidate == currentIndex && tries < 12 {
                candidate = Int.random(in: 0..<count)
                tries += 1
            }
            nextIndex = candidate
        } else if nextIndex >= count {
            if auto && repeatMode == .off {
                isPlaying = false
                updateNowPlayingRate()
                return
            }
            nextIndex = 0
        }
        nextIndex = max(0, min(count - 1, nextIndex))
        currentIndex = nextIndex
        load(queue[currentIndex], autoplay: true, startAt: 0)
    }

    func previous() {
        guard let cur = current else { return }
        if currentTime > 3 {
            seek(to: 0)
            return
        }
        let count = queue.count
        if count <= 1 {
            seek(to: 0)
            return
        }
        let prevIndex = (currentIndex - 1 + count) % count
        currentIndex = prevIndex
        load(queue[prevIndex], autoplay: true, startAt: 0)
    }

    func seek(to seconds: Double) {
        let upper = duration > 0 ? duration : max(0, seconds)
        let clamped = max(0, min(seconds, upper))
        let time = CMTime(seconds: clamped, preferredTimescale: 600)
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
        currentTime = clamped
        lastSyncedSecond = -1
        updateNowPlayingRate()
    }

    // MARK: - Сохранённый трек (Продолжить)

    func restoreLastPlayed(from tracks: [Track]) {
        guard current == nil else { return }
        guard let id = defaults.string(forKey: lastTrackKey),
              let track = tracks.first(where: { $0.id == id }) else { return }
        let pos = defaults.double(forKey: lastPosKey)
        let dur = defaults.double(forKey: lastDurKey)
        queue = [track]
        currentIndex = 0
        current = track
        duration = dur > 0 ? dur : track.durationValue
        currentTime = (duration > 0 && pos < duration - 3) ? max(0, pos) : 0
        hasPlayed = true
        isPlaying = false
        if let item = buildItem(for: track) {
            player.replaceCurrentItem(with: item)
            if currentTime > 0 {
                player.seek(to: CMTime(seconds: currentTime, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
            }
        }
        updateNowPlaying(track)
    }

    func resumeLastPlayed() {
        guard current != nil else { return }
        configureAudioSession()
        player.play()
        isPlaying = true
        hasPlayed = true
        updateNowPlayingRate()
    }

    var continueInfo: (track: Track, position: Double, duration: Double)? {
        guard let cur = current, hasPlayed else { return nil }
        let d = duration > 0 ? duration : cur.durationValue
        return (cur, currentTime, d)
    }

    var progress: Double {
        guard duration > 0 else { return 0 }
        return max(0, min(1, currentTime / duration))
    }

    var isShuffled: Bool { shuffleEnabled }
}
