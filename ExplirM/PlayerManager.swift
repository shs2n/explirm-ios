import Foundation
import AVFoundation
import Combine

@MainActor
final class PlayerManager: ObservableObject {
    @Published var tracks: [Track] = []
    @Published var albums: [Album] = []
    @Published var current: Track?
    @Published var isPlaying: Bool = false
    @Published var currentTime: Double = 0
    @Published var duration: Double = 0
    @Published var liked: Set<String> = []
    @Published var isLoading: Bool = false
    @Published var errorText: String?

    let player = AVPlayer()
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?

    init() {
        loadLiked()
        configureAudioSession()
        let interval = CMTime(seconds: 0.25, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor in
                self?.syncTime(time)
            }
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleEnded()
            }
        }
    }

    private func configureAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
        } catch {}
    }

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
    }

    private func handleEnded() {
        isPlaying = false
        next()
    }

    func load() async {
        if isLoading { return }
        isLoading = true
        errorText = nil
        do {
            async let loadedTracks = APIClient.shared.fetchTracks()
            async let loadedAlbums = APIClient.shared.fetchAlbums()
            let (tracksResult, albumsResult) = try await (loadedTracks, loadedAlbums)
            tracks = tracksResult
            albums = albumsResult
            restoreLastPlayedIfNeeded()
        } catch {
            if tracks.isEmpty {
                errorText = "Не удалось загрузить библиотеку"
            }
        }
        isLoading = false
    }

    private func restoreLastPlayedIfNeeded() {
        guard current == nil else { return }
        guard let lastId = UserDefaults.standard.string(forKey: "explirm_last_track") else { return }
        guard let track = tracks.first(where: { $0.id == lastId }) else { return }
        current = track
        duration = track.durationValue
        currentTime = 0
    }

    var likedTracks: [Track] {
        tracks.filter { liked.contains($0.id) }
    }

    func isLiked(_ id: String) -> Bool {
        liked.contains(id)
    }

    func toggleLike(_ id: String) {
        if liked.contains(id) {
            liked.remove(id)
        } else {
            liked.insert(id)
        }
        saveLiked()
    }

    private func loadLiked() {
        if let saved = UserDefaults.standard.stringArray(forKey: "explirm_liked") {
            liked = Set(saved)
        }
    }

    private func saveLiked() {
        UserDefaults.standard.set(Array(liked), forKey: "explirm_liked")
    }

    private func start(_ track: Track) {
        guard let url = APIClient.streamURL(for: track) else { return }
        configureAudioSession()
        current = track
        currentTime = 0
        duration = track.durationValue
        UserDefaults.standard.set(track.id, forKey: "explirm_last_track")
        player.replaceCurrentItem(with: AVPlayerItem(url: url))
        player.play()
        isPlaying = true
    }

    func play(_ track: Track) {
        if current?.id == track.id {
            togglePlay()
            return
        }
        start(track)
    }

    func togglePlay() {
        if current == nil {
            if let first = tracks.first {
                start(first)
            }
            return
        }
        if isPlaying {
            player.pause()
            isPlaying = false
        } else {
            configureAudioSession()
            player.play()
            isPlaying = true
        }
    }

    func next() {
        guard !tracks.isEmpty else { return }
        if let currentTrack = current, let index = tracks.firstIndex(where: { $0.id == currentTrack.id }) {
            start(tracks[(index + 1) % tracks.count])
        } else if let first = tracks.first {
            start(first)
        }
    }

    func previous() {
        guard !tracks.isEmpty else { return }
        if let currentTrack = current, let index = tracks.firstIndex(where: { $0.id == currentTrack.id }) {
            start(tracks[(index - 1 + tracks.count) % tracks.count])
        } else if let first = tracks.first {
            start(first)
        }
    }

    func seek(to seconds: Double) {
        let upper = duration > 0 ? duration : max(0, seconds)
        let clamped = max(0, min(seconds, upper))
        let time = CMTime(seconds: clamped, preferredTimescale: 600)
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
        currentTime = clamped
    }
}
