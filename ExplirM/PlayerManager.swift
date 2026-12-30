import Foundation
import AVFoundation
import MediaPlayer
import Combine
import UIKit
import MediaToolbox
import AudioToolbox

// MARK: - Звуковые эффекты (эквалайзер, моно, усиление)

final class AudioFX {
    static let shared = AudioFX()
    var gainDB: Double = 0
    var mono: Bool = false
    var bandGains: [Double] = [0, 0, 0, 0, 0]

    var isActive: Bool {
        if abs(gainDB) > 0.05 || mono { return true }
        for g in bandGains where abs(g) > 0.05 { return true }
        return false
    }

    private init() {}
}

private final class FXTapState {
    var sampleRate: Double = 44100
    var channels: Int = 2
    var isFloat32: Bool = false
    var isNonInterleaved: Bool = true
    var coeffs: [[Double]] = Array(repeating: [1, 0, 0, 0, 0], count: 5)
    var lastGains: [Double] = [999, 999, 999, 999, 999]
    // [band][channel][x1,x2,y1,y2]
    var st: [[[Double]]] = Array(repeating: Array(repeating: [0, 0, 0, 0], count: 2), count: 5)

    func prepare(_ format: AudioStreamBasicDescription) {
        let rate = format.mSampleRate > 0 ? format.mSampleRate : 44100
        if abs(rate - sampleRate) > 1 {
            sampleRate = max(rate, 8000)
            lastGains = [999, 999, 999, 999, 999]
            st = Array(repeating: Array(repeating: [0, 0, 0, 0], count: 2), count: 5)
        }
        channels = max(1, Int(format.mChannelsPerFrame))
        isFloat32 = format.mFormatID == kAudioFormatLinearPCM
            && (format.mFormatFlags & kAudioFormatFlagIsFloat) != 0
            && format.mBitsPerChannel == 32
            && format.mBytesPerPacket > 0
        isNonInterleaved = (format.mFormatFlags & kAudioFormatFlagIsNonInterleaved) != 0
    }

    func updateCoeffs(_ gains: [Double]) {
        if gains == lastGains { return }
        lastGains = gains
        let freqs: [Double] = [60, 230, 910, 3600, 14000]
        let q = 1.4
        for i in 0..<5 {
            let g = gains.count > i ? gains[i] : 0
            if abs(g) < 0.05 {
                coeffs[i] = [1, 0, 0, 0, 0]
                continue
            }
            let A = pow(10.0, g / 40.0)
            let w0 = 2.0 * Double.pi * min(freqs[i], sampleRate * 0.45) / sampleRate
            let alpha = sin(w0) / (2.0 * q)
            let cw = cos(w0)
            let b0 = 1 + alpha * A
            let b1 = -2 * cw
            let b2 = 1 - alpha * A
            let a0 = 1 + alpha / A
            let a1 = -2 * cw
            let a2 = 1 - alpha / A
            coeffs[i] = [b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0]
        }
    }

    @inline(__always)
    private func processSample(_ input: Double, channel: Int) -> Double {
        var x = input
        let ch = channel < 2 ? channel : 0
        for b in 0..<5 {
            let cf = coeffs[b]
            if cf[0] == 1 && cf[1] == 0 && cf[2] == 0 && cf[3] == 0 && cf[4] == 0 { continue }
            var s = st[b][ch]
            let y = cf[0] * x + cf[1] * s[0] + cf[2] * s[1] - cf[3] * s[2] - cf[4] * s[3]
            s[1] = s[0]
            s[0] = x
            s[3] = s[2]
            s[2] = y
            st[b][ch] = s
            x = y
        }
        return x
    }

    func process(_ bufferList: UnsafeMutablePointer<AudioBufferList>, frames: Int) {
        guard isFloat32, frames > 0 else { return }
        let abl = UnsafeMutableAudioBufferListPointer(bufferList)
        let fx = AudioFX.shared
        updateCoeffs(fx.bandGains)
        let gain = pow(10.0, fx.gainDB / 20.0)

        if isNonInterleaved {
            let count = min(abl.count, max(1, channels))
            guard count > 0 else { return }
            if fx.mono && count >= 2,
               let raw0 = abl[0].mData, let raw1 = abl[1].mData {
                let p0 = raw0.assumingMemoryBound(to: Float.self)
                let p1 = raw1.assumingMemoryBound(to: Float.self)
                for n in 0..<frames {
                    let m = (p0[n] + p1[n]) * 0.5
                    p0[n] = m
                    p1[n] = m
                }
            }
            for c in 0..<count {
                guard let raw = abl[c].mData else { continue }
                let p = raw.assumingMemoryBound(to: Float.self)
                for n in 0..<frames {
                    let y = processSample(Double(p[n]), channel: c)
                    let out = y * gain
                    p[n] = Float(max(-1.0, min(1.0, out)))
                }
            }
        } else {
            guard abl.count >= 1, let raw = abl[0].mData else { return }
            let p = raw.assumingMemoryBound(to: Float.self)
            let chCount = max(1, Int(abl[0].mNumberChannels))
            if fx.mono && chCount > 1 {
                for n in 0..<frames {
                    let base = n * chCount
                    var sum: Float = 0
                    for c in 0..<chCount { sum += p[base + c] }
                    let m = sum / Float(chCount)
                    for c in 0..<chCount { p[base + c] = m }
                }
            }
            for n in 0..<frames {
                let base = n * chCount
                for c in 0..<chCount {
                    let y = processSample(Double(p[base + c]), channel: c)
                    let out = y * gain
                    p[base + c] = Float(max(-1.0, min(1.0, out)))
                }
            }
        }
    }
}

private func explirTapInit(_ tap: MTAudioProcessingTap, _ clientInfo: UnsafeMutableRawPointer?, _ tapStorageOut: UnsafeMutablePointer<UnsafeMutableRawPointer?>) {
    tapStorageOut.pointee = Unmanaged.passRetained(FXTapState()).toOpaque()
}

private func explirTapFinalize(_ tap: MTAudioProcessingTap) {
    let storage = MTAudioProcessingTapGetStorage(tap)
    Unmanaged<FXTapState>.fromOpaque(storage).release()
}

private func explirTapPrepare(_ tap: MTAudioProcessingTap, _ maxFrames: CMItemCount, _ processingFormat: UnsafePointer<AudioStreamBasicDescription>) {
    let storage = MTAudioProcessingTapGetStorage(tap)
    let state = Unmanaged<FXTapState>.fromOpaque(storage).takeUnretainedValue()
    state.prepare(processingFormat.pointee)
}

private func explirTapUnprepare(_ tap: MTAudioProcessingTap) {}

private func explirTapProcess(_ tap: MTAudioProcessingTap, _ numberFrames: CMItemCount, _ flags: MTAudioProcessingTapFlags, _ bufferList: UnsafeMutablePointer<AudioBufferList>, _ numberFramesOut: UnsafeMutablePointer<CMItemCount>, _ flagsOut: UnsafeMutablePointer<MTAudioProcessingTapFlags>) {
    var srcFlags = MTAudioProcessingTapFlags()
    var outFrames = CMItemCount(0)
    let status = MTAudioProcessingTapGetSourceAudio(tap, numberFrames, bufferList, &srcFlags, nil, &outFrames)
    flagsOut.pointee = srcFlags
    guard status == noErr else {
        numberFramesOut.pointee = 0
        return
    }
    numberFramesOut.pointee = outFrames
    let storage = MTAudioProcessingTapGetStorage(tap)
    let state = Unmanaged<FXTapState>.fromOpaque(storage).takeUnretainedValue()
    state.process(bufferList, frames: Int(outFrames))
}

// MARK: - Менеджер плеера

enum RepeatMode: String {
    case off
    case all
    case one
}

private func explirWidgetDarwinCallback(
    _ center: CFNotificationCenter?,
    _ observer: UnsafeMutableRawPointer?,
    _ name: CFNotificationName?,
    _ object: UnsafeRawPointer?,
    _ info: CFDictionary?
) {
    guard let observer = observer else { return }
    let manager = Unmanaged<PlayerManager>.fromOpaque(observer).takeUnretainedValue()
    Task { @MainActor in
        manager.consumeWidgetCommand()
    }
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

    private(set) var player = AVPlayer()
    private var crossfadePlayer = AVPlayer()

    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var failObserver: NSObjectProtocol?
    private var statusObserver: NSKeyValueObservation?
    private var artTask: Task<Void, Never>?
    private var itemTask: Task<Void, Never>?
    private var fadeTask: Task<Void, Never>?
    private var prefetchTask: Task<Void, Never>?
    private var lyricsTask: Task<Void, Never>?
    private var currentIndex: Int = -1
    private var lastSyncedSecond: Int = -1
    private var fallbackTracks = Set<String>()
    private var loadGeneration: Int = 0

    // prefetch
    private var prefetchTrackID: String?
    private var prefetchFileURL: URL?

    // crossfade (2 / 3 / 5 секунд)
    private var isCrossfading = false
    private var crossfadeNextIndex: Int?
    private var crossfadeNextTrack: Track?
    private var crossfadeTask: Task<Void, Never>?
    private var crossfadePrepareTask: Task<Void, Never>?
    private var preparedCrossfadeTrackID: String?
    private var preparedCrossfadeIndex: Int?
    private var preparedCrossfadeItem: AVPlayerItem?
    private var preparedCrossfadeGeneration: Int = 0

    // mediaword
    private var lyricLines: [LyricLine] = []
    private var lyricsForTrack: String?
    private var lastMediawordText: String = ""

    // widget / shared state
    private var widgetCoverTrackID: String?
    private var widgetCoverData: Data?
    private var lastPublishedWidgetSnapshot: SharedNowPlayingSnapshot?
    private var lastWidgetCommandNonce: Double = 0

    private let defaults = UserDefaults.standard
    private let lastTrackKey = "explirm_last_track"
    private let lastPosKey = "explirm_last_pos"
    private let lastDurKey = "explirm_last_dur"
    private let queueIDsKey = "explirm_queue_ids"

    init() {
        configureAudioSession()
        setupRemoteCommands()

        if let rawRepeat = defaults.string(forKey: "explirm_repeat"), let m = RepeatMode(rawValue: rawRepeat) {
            repeatMode = m
        }
        shuffleEnabled = defaults.bool(forKey: "explirm_shuffle")

        timeObserver = makeTimeObserver(for: player)
        lastWidgetCommandNonce = defaults.double(forKey: "explir_widget_last_nonce")
        registerWidgetCommands()
        publishWidgetNowPlaying()

        endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main) { [weak self] note in
            Task { @MainActor in
                guard let self = self, !self.isCrossfading else { return }
                if let item = note.object as? AVPlayerItem, item !== self.player.currentItem { return }
                self.handleEnded()
            }
        }

        failObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemFailedToPlayToEndTime, object: nil, queue: .main) { [weak self] note in
            Task { @MainActor in
                guard let self = self else { return }
                let err = (note.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? Error)?.localizedDescription
                self.isBuffering = false
                self.isPlaying = false
                self.errorMessage = "Ошибка воспроизведения" + (err.map { ": \($0)" } ?? "")
                if let cur = self.current { ActionLog.log("Ошибка воспроизведения \(cur.id): \(err ?? "unknown")") }
            }
        }
    }

    // MARK: - Настройки (из UserDefaults, пишутся ThemeStore)

    private var fastLoadEnabled: Bool { defaults.bool(forKey: "st_fastload") }
    private var crossfadeEnabled: Bool { defaults.bool(forKey: "st_crossfade") }
    private var crossfadeDuration: Double {
        let v = defaults.double(forKey: "st_crossfade_duration")
        return [2.0, 3.0, 5.0].contains(v) ? v : 3.0
    }
    private var mediawordEnabled: Bool { defaults.bool(forKey: "st_mediaword") }

    private func makeTimeObserver(for p: AVPlayer) -> Any {
        let interval = CMTime(seconds: 0.1, preferredTimescale: 600)
        return p.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor in self?.syncTime(time) }
        }
    }

    // MARK: - Виджет: команды и снимок «Сейчас играет»

    private func registerWidgetCommands() {
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        let observer = Unmanaged.passUnretained(self).toOpaque()
        CFNotificationCenterAddObserver(
            center,
            observer,
            explirWidgetDarwinCallback,
            SharedWidgetCommand.darwinNotification as CFString,
            nil,
            .deliverImmediately
        )
    }

    func consumeWidgetCommand() {
        guard let latest = SharedWidgetCommand.latest() else { return }
        if latest.nonce <= lastWidgetCommandNonce { return }
        lastWidgetCommandNonce = latest.nonce
        defaults.set(latest.nonce, forKey: "explir_widget_last_nonce")
        ActionLog.log("Команда из виджета", category: "widget", details: ["command": latest.command.rawValue])
        switch latest.command {
        case .togglePlay:
            if current == nil { resumeLastPlayed() } else { togglePlay() }
        case .next:
            next()
        case .previous:
            previous()
        }
    }

    private func publishWidgetNowPlaying() {
        let snapshot: SharedNowPlayingSnapshot
        if let cur = current {
            let cover = widgetCoverTrackID == cur.id ? widgetCoverData : nil
            snapshot = SharedNowPlayingSnapshot(
                title: cur.title,
                artist: cur.artist,
                isPlaying: isPlaying,
                hasTrack: true,
                coverData: cover,
                updatedAt: Date().timeIntervalSince1970
            )
        } else {
            snapshot = .empty
        }
        if let old = lastPublishedWidgetSnapshot,
           old.title == snapshot.title,
           old.artist == snapshot.artist,
           old.isPlaying == snapshot.isPlaying,
           old.hasTrack == snapshot.hasTrack,
           old.coverData == snapshot.coverData {
            return
        }
        lastPublishedWidgetSnapshot = snapshot
        SharedNowPlayingStore.save(snapshot)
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
        cancelCrossfadeIfNeeded()
        player.pause()
        isPlaying = false
        updateNowPlayingRate()
    }

    // MARK: - Наблюдение за временем

    private func syncTime(_ time: CMTime) {
        let seconds = time.seconds
        if seconds.isFinite { currentTime = max(0, seconds) }
        if let item = player.currentItem {
            let itemDuration = item.duration.seconds
            if itemDuration.isFinite && itemDuration > 0 { duration = itemDuration }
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
            refreshMediaword(force: false)
        }

        // Плавный переход: готовим следующий трек заранее и запускаем crossfade
        // за 2 / 3 / 5 секунд до конца текущего.
        if isPlaying, player.currentItem != nil {
            if crossfadeEnabled, duration > 1.0 {
                let remaining = duration - currentTime
                let cd = crossfadeDuration
                if !isCrossfading {
                    if remaining > 0.02 && remaining <= cd + 6.0 {
                        prepareNextForCrossfadeIfNeeded()
                    }
                    if remaining > 0.02 && remaining <= cd && currentTime > 0.05 {
                        beginCrossfadeIfReady()
                    }
                }
            } else if !crossfadeEnabled {
                cancelCrossfadeIfNeeded()
                if player.volume != 1.0 { player.volume = 1.0 }
            }
        }
    }

    private func updateNowPlayingRate() {
        guard var info = MPNowPlayingInfoCenter.default().nowPlayingInfo else {
            publishWidgetNowPlaying()
            return
        }
        info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
        if duration > 0 { info[MPMediaItemPropertyPlaybackDuration] = duration }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        publishWidgetNowPlaying()
    }

    private func updateNowPlaying(_ track: Track) {
        widgetCoverTrackID = track.id
        widgetCoverData = nil
        publishWidgetNowPlaying()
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
                if let (data, _) = try? await URLSession.shared.data(from: url), let image = UIImage(data: data) {
                    await MainActor.run {
                        guard let self = self, self.current?.id == track.id else { return }
                        var now = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? info
                        now[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
                        MPNowPlayingInfoCenter.default().nowPlayingInfo = now
                        self.widgetCoverTrackID = track.id
                        self.widgetCoverData = data.count <= 350_000 ? data : nil
                        self.publishWidgetNowPlaying()
                    }
                }
            }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        refreshMediaword(force: true)
    }

    // MARK: - MEDIAWORD (текст песни в Now Playing вместо автора)

    func settingsDidChange() {
        if mediawordEnabled {
            if lyricsForTrack != current?.id {
                loadLyricsIfNeeded(for: current)
            } else {
                refreshMediaword(force: true)
            }
        } else {
            lyricsTask?.cancel()
            lyricLines = []
            lastMediawordText = ""
            refreshMediaword(force: true)
        }
    }

    private func loadLyricsIfNeeded(for track: Track?) {
        lyricsTask?.cancel()
        lyricLines = []
        lastMediawordText = ""
        lyricsForTrack = nil
        guard let track = track else {
            refreshMediaword(force: true)
            return
        }
        guard mediawordEnabled else {
            refreshMediaword(force: true)
            return
        }
        guard let url = APIClient.lyricsURL(for: track.id) else {
            refreshMediaword(force: true)
            return
        }
        lyricsForTrack = track.id
        let id = track.id
        lyricsTask = Task { [weak self] in
            var parsed: [LyricLine] = []
            if let (data, resp) = try? await URLSession.shared.data(from: url),
               let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
               let text = String(data: data, encoding: .utf8) {
                parsed = LyricsParser.parse(text)
            }
            await MainActor.run {
                guard let self = self, self.current?.id == id else { return }
                self.lyricLines = parsed
                self.refreshMediaword(force: true)
            }
        }
    }

    private func refreshMediaword(force: Bool) {
        guard let cur = current else { return }
        var subtitle = cur.artist
        if mediawordEnabled {
            let fallback = "\(cur.artist) - ♫N/A"
            if lyricLines.isEmpty {
                subtitle = fallback
            } else {
                let t = currentTime.isFinite ? max(0, currentTime) : 0
                let idx = LyricsParser.lineIndex(lyricLines, at: t)
                if idx >= 0 && idx < lyricLines.count {
                    let line = lyricLines[idx]
                    if line.wordLevel {
                        let wi = LyricsParser.wordIndex(line, at: t)
                        if wi >= 0 && wi < line.tokens.count {
                            let text = line.tokens.prefix(wi + 1).map { $0.text }.joined(separator: " ")
                            subtitle = text.isEmpty ? line.text : text
                        } else {
                            subtitle = line.text
                        }
                    } else {
                        subtitle = line.text
                    }
                } else if let first = lyricLines.first(where: { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
                    subtitle = first.text
                } else {
                    subtitle = fallback
                }
                if subtitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { subtitle = fallback }
            }
        }
        if !force && subtitle == lastMediawordText { return }
        lastMediawordText = subtitle
        var info = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
        info[MPMediaItemPropertyTitle] = cur.title
        info[MPMediaItemPropertyArtist] = subtitle
        if info[MPMediaItemPropertyPlaybackDuration] == nil {
            info[MPMediaItemPropertyPlaybackDuration] = duration > 0 ? duration : cur.durationValue
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    // MARK: - Звуковые настройки

    func applyAudio(gainDB: Double, mono: Bool, bands: [Double]) {
        let wasActive = AudioFX.shared.isActive
        AudioFX.shared.gainDB = gainDB
        AudioFX.shared.mono = mono
        AudioFX.shared.bandGains = bands
        let nowActive = AudioFX.shared.isActive
        if wasActive != nowActive, let cur = current, player.currentItem != nil {
            let pos = currentTime
            let playing = isPlaying
            let hadPlayed = hasPlayed
            load(cur, autoplay: playing, startAt: pos)
            hasPlayed = hadPlayed
        }
        ActionLog.log("Звук: \(Int(gainDB)) дБ, \(mono ? "моно" : "стерео"), эквалайзер \(bands.map { Int($0) })")
    }

    // MARK: - Подготовка элемента воспроизведения

    private func makeTap() -> MTAudioProcessingTap? {
        var callbacks = MTAudioProcessingTapCallbacks(
            version: kMTAudioProcessingTapCallbacksVersion_0,
            clientInfo: nil,
            init: explirTapInit,
            finalize: explirTapFinalize,
            prepare: explirTapPrepare,
            unprepare: explirTapUnprepare,
            process: explirTapProcess
        )
        var tap: MTAudioProcessingTap?
        let st = MTAudioProcessingTapCreate(kCFAllocatorDefault, &callbacks, kMTAudioProcessingTapCreationFlag_PostEffects, &tap)
        return st == noErr ? tap : nil
    }

    private func makeMix(track: AVAssetTrack) -> AVAudioMix? {
        guard let tap = makeTap() else { return nil }
        let params = AVMutableAudioMixInputParameters(track: track)
        params.audioTapProcessor = tap
        let mix = AVMutableAudioMix()
        mix.inputParameters = [params]
        return mix
    }

    private func prefetchedFileURL(id: String) -> URL? {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return caches.appendingPathComponent("ExplirMPrefetch").appendingPathComponent(id + ".mp3")
    }

    private func prepareItem(for track: Track) async -> AVPlayerItem? {
        var asset: AVURLAsset?
        if let local = DownloadStorage.existingURL(id: track.id) {
            asset = AVURLAsset(url: local)
        } else if let pref = prefetchedFileURL(id: track.id), FileManager.default.fileExists(atPath: pref.path) {
            asset = AVURLAsset(url: pref)
        } else if let url = APIClient.streamURL(for: track) {
            asset = AVURLAsset(url: url, options: ["AVURLAssetOutOfBandMIMETypeKey": "audio/mpeg"])
        }
        guard let asset = asset else { return nil }
        let item = AVPlayerItem(asset: asset)
        if AudioFX.shared.isActive, let at = try? await asset.loadTracks(withMediaType: .audio).first, let mix = makeMix(track: at) {
            item.audioMix = mix
        }
        return item
    }

    private func startPrefetchNext() {
        prefetchTask?.cancel()
        guard fastLoadEnabled, let cur = current else { return }
        let nextTrack: Track?
        if queue.count > 1 {
            var idx = currentIndex
            if shuffleEnabled {
                var candidate = currentIndex
                var tries = 0
                while candidate == currentIndex && tries < 12 {
                    candidate = Int.random(in: 0..<queue.count)
                    tries += 1
                }
                idx = candidate
            } else {
                idx = currentIndex + 1
                if idx >= queue.count { idx = repeatMode == .off ? 0 : 0 }
            }
            nextTrack = queue.indices.contains(idx) && queue[idx].id != cur.id ? queue[idx] : nil
        } else {
            nextTrack = nil
        }
        guard let next = nextTrack, next.id != cur.id else { return }
        if DownloadStorage.existingURL(id: next.id) != nil { return }
        if let existing = prefetchedFileURL(id: next.id), FileManager.default.fileExists(atPath: existing.path) {
            prefetchTrackID = next.id
            prefetchFileURL = existing
            return
        }
        guard let url = APIClient.streamURL(for: next) else { return }
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("ExplirMPrefetch", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let dst = dir.appendingPathComponent(next.id + ".mp3")
        let nextID = next.id
        prefetchTrackID = nextID
        prefetchTask = Task { [weak self] in
            do {
                let (tmp, resp) = try await URLSession.shared.download(from: url)
                guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else { return }
                try? FileManager.default.removeItem(at: dst)
                try FileManager.default.moveItem(at: tmp, to: dst)
                await MainActor.run {
                    guard let self = self else { return }
                    if self.current?.id != nextID {
                        self.prefetchFileURL = dst
                        ActionLog.log("Предзагрузка: \(nextID)")
                    }
                }
            } catch {}
        }
    }

    // MARK: - Воспроизведение

    private func startFadeInIfNeeded() {
        fadeTask?.cancel()
        fadeTask = nil
        player.volume = 1.0
    }

    private func nextIndexForAdvance(from idx: Int, auto: Bool) -> Int? {
        let count = queue.count
        guard count > 0 else { return nil }
        if repeatMode == .one { return idx }
        if count == 1 {
            if auto && repeatMode == .off { return nil }
            return 0
        }
        if shuffleEnabled {
            var candidate = idx
            var tries = 0
            while candidate == idx && tries < 12 {
                candidate = Int.random(in: 0..<count)
                tries += 1
            }
            return candidate
        }
        var nextIndex = idx + 1
        if nextIndex >= count {
            if auto && repeatMode == .off { return nil }
            nextIndex = 0
        }
        return max(0, min(count - 1, nextIndex))
    }

    private func attachStatusObserver(for item: AVPlayerItem?, generation: Int) {
        statusObserver?.invalidate()
        statusObserver = nil
        guard let item = item else { return }
        statusObserver = item.observe(\.status, options: [.new]) { [weak self] it, _ in
            if it.status == .failed {
                let d = it.error?.localizedDescription
                Task { @MainActor in
                    guard let self = self, self.loadGeneration == generation, !self.isCrossfading else { return }
                    self.handleRemoteFailure(d)
                }
            }
        }
    }

    private func prepareNextForCrossfadeIfNeeded() {
        guard crossfadeEnabled, let cur = current, !isCrossfading else { return }
        guard let nextIndex = nextIndexForAdvance(from: currentIndex, auto: true), queue.indices.contains(nextIndex) else {
            if !isCrossfading {
                crossfadePrepareTask?.cancel()
                crossfadePrepareTask = nil
                preparedCrossfadeItem = nil
                preparedCrossfadeTrackID = nil
                preparedCrossfadeIndex = nil
            }
            return
        }
        let nextTrack = queue[nextIndex]
        let gen = loadGeneration
        if preparedCrossfadeTrackID == nextTrack.id && preparedCrossfadeIndex == nextIndex && preparedCrossfadeGeneration == gen {
            return
        }
        crossfadePrepareTask?.cancel()
        crossfadePrepareTask = nil
        preparedCrossfadeItem = nil
        preparedCrossfadeTrackID = nextTrack.id
        preparedCrossfadeIndex = nextIndex
        preparedCrossfadeGeneration = gen
        let currentID = cur.id
        crossfadePrepareTask = Task { [weak self] in
            guard let self = self else { return }
            let item = await self.prepareItem(for: nextTrack)
            await MainActor.run {
                guard let self = self,
                      self.loadGeneration == gen,
                      self.current?.id == currentID,
                      self.preparedCrossfadeTrackID == nextTrack.id,
                      self.preparedCrossfadeIndex == nextIndex,
                      self.crossfadeEnabled,
                      self.isPlaying,
                      !self.isCrossfading else { return }
                if let item = item {
                    self.preparedCrossfadeItem = item
                } else {
                    self.preparedCrossfadeTrackID = nil
                    self.preparedCrossfadeIndex = nil
                }
            }
        }
    }

    private func beginCrossfadeIfReady() {
        guard crossfadeEnabled, isPlaying, !isCrossfading, player.currentItem != nil else { return }
        guard let nextIndex = nextIndexForAdvance(from: currentIndex, auto: true), queue.indices.contains(nextIndex) else { return }
        let nextTrack = queue[nextIndex]
        guard preparedCrossfadeItem != nil,
              preparedCrossfadeTrackID == nextTrack.id,
              preparedCrossfadeIndex == nextIndex,
              preparedCrossfadeGeneration == loadGeneration else {
            prepareNextForCrossfadeIfNeeded()
            return
        }
        guard let item = preparedCrossfadeItem else { return }

        isCrossfading = true
        crossfadeNextIndex = nextIndex
        crossfadeNextTrack = nextTrack
        preparedCrossfadeItem = nil
        preparedCrossfadeTrackID = nil
        preparedCrossfadeIndex = nil
        crossfadePrepareTask?.cancel()
        crossfadePrepareTask = nil

        crossfadePlayer.replaceCurrentItem(with: nil)
        crossfadePlayer.replaceCurrentItem(with: item)
        crossfadePlayer.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero)
        crossfadePlayer.volume = 0
        configureAudioSession()
        crossfadePlayer.play()

        let duration = crossfadeDuration
        let steps = max(20, Int(duration * 20))
        let stepNs = UInt64((duration / Double(steps)) * 1_000_000_000.0)
        ActionLog.log("Crossfade старт", category: "player", details: [
            "from": current?.id ?? "",
            "to": nextTrack.id,
            "duration": String(format: "%.1f", duration)
        ])
        crossfadeTask?.cancel()
        crossfadeTask = Task { [weak self] in
            for step in 1...steps {
                try? await Task.sleep(nanoseconds: stepNs)
                if Task.isCancelled { return }
                let progress = Float(step) / Float(steps)
                await MainActor.run {
                    guard let self = self, self.isCrossfading, self.isPlaying else { return }
                    self.player.volume = max(0, 1.0 - progress)
                    self.crossfadePlayer.volume = min(1.0, progress)
                }
            }
            if Task.isCancelled { return }
            await MainActor.run {
                guard let self = self else { return }
                self.finishCrossfade()
            }
        }
    }

    private func finishCrossfade() {
        guard isCrossfading, let nextTrack = crossfadeNextTrack, let nextIndex = crossfadeNextIndex else {
            cancelCrossfadeIfNeeded()
            return
        }
        let oldPlayer = player
        if let obs = timeObserver {
            oldPlayer.removeTimeObserver(obs)
            timeObserver = nil
        }
        let nextPos = crossfadePlayer.currentTime().seconds
        player = crossfadePlayer
        crossfadePlayer = oldPlayer
        oldPlayer.pause()
        oldPlayer.replaceCurrentItem(with: nil)
        oldPlayer.volume = 1.0
        player.volume = 1.0

        isCrossfading = false
        crossfadeTask = nil
        crossfadeNextIndex = nil
        crossfadeNextTrack = nil
        crossfadePrepareTask?.cancel()
        crossfadePrepareTask = nil
        preparedCrossfadeItem = nil
        preparedCrossfadeTrackID = nil
        preparedCrossfadeIndex = nil

        currentIndex = nextIndex
        current = nextTrack
        currentTime = (nextPos.isFinite && nextPos > 0) ? nextPos : 0
        let itemDur = player.currentItem?.duration.seconds ?? nextTrack.durationValue
        duration = (itemDur.isFinite && itemDur > 0) ? itemDur : nextTrack.durationValue
        isPlaying = true
        hasPlayed = true
        isBuffering = false
        errorMessage = nil
        lastSyncedSecond = -1
        timeObserver = makeTimeObserver(for: player)
        attachStatusObserver(for: player.currentItem, generation: loadGeneration)
        defaults.set(nextTrack.id, forKey: lastTrackKey)
        saveQueueIDs()
        updateNowPlaying(nextTrack)
        loadLyricsIfNeeded(for: nextTrack)
        publishWidgetNowPlaying()
        if fastLoadEnabled { startPrefetchNext() }
        ActionLog.log("Crossfade завершён", category: "player", details: [
            "id": nextTrack.id,
            "title": nextTrack.title,
            "position": String(format: "%.2f", currentTime)
        ])
    }

    private func cancelCrossfadeIfNeeded() {
        crossfadeTask?.cancel()
        crossfadeTask = nil
        crossfadePrepareTask?.cancel()
        crossfadePrepareTask = nil
        preparedCrossfadeItem = nil
        preparedCrossfadeTrackID = nil
        preparedCrossfadeIndex = nil
        if isCrossfading {
            isCrossfading = false
            crossfadeNextIndex = nil
            crossfadeNextTrack = nil
            crossfadePlayer.pause()
            crossfadePlayer.replaceCurrentItem(with: nil)
            crossfadePlayer.volume = 1.0
            player.volume = 1.0
        }
    }

    private func load(_ track: Track, autoplay: Bool, startAt: Double = 0) {
        cancelCrossfadeIfNeeded()
        loadGeneration += 1
        let gen = loadGeneration
        itemTask?.cancel()
        fadeTask?.cancel()
        fadeTask = nil
        statusObserver?.invalidate()
        statusObserver = nil
        player.volume = 1.0

        current = track
        currentTime = max(0, startAt)
        duration = track.durationValue
        errorMessage = nil
        lastSyncedSecond = -1
        isBuffering = autoplay
        isPlaying = autoplay
        if autoplay { hasPlayed = true }
        player.replaceCurrentItem(with: nil)
        defaults.set(track.id, forKey: lastTrackKey)
        saveQueueIDs()
        updateNowPlaying(track)
        loadLyricsIfNeeded(for: track)
        ActionLog.log(autoplay ? "Воспроизведение" : "Выбран трек", category: "player", details: [
            "id": track.id,
            "title": track.title,
            "startAt": String(format: "%.2f", startAt)
        ])

        itemTask = Task { [weak self] in
            guard let self = self else { return }
            let item = await self.prepareItem(for: track)
            guard self.loadGeneration == gen else { return }
            guard let item = item else {
                self.isBuffering = false
                self.isPlaying = false
                self.errorMessage = "Некорректная ссылка на трек"
                self.publishWidgetNowPlaying()
                return
            }
            self.attachStatusObserver(for: item, generation: gen)
            self.player.replaceCurrentItem(with: item)
            if startAt > 0 {
                let t = CMTime(seconds: startAt, preferredTimescale: 600)
                _ = await self.player.seek(to: t, toleranceBefore: .zero, toleranceAfter: .zero)
            }
            if self.isPlaying {
                self.configureAudioSession()
                self.player.volume = 1.0
                self.player.play()
                self.isBuffering = true
            } else {
                self.player.volume = 1.0
            }
            self.updateNowPlaying(track)
            self.publishWidgetNowPlaying()
            if self.fastLoadEnabled { self.startPrefetchNext() }
        }
    }

    private func handleRemoteFailure(_ detail: String? = nil) {
        guard let cur = current else {
            isBuffering = false
            isPlaying = false
            return
        }
        if fallbackTracks.contains(cur.id) {
            isBuffering = false
            isPlaying = false
            errorMessage = "Не удалось воспроизвести трек" + (detail.map { ": \($0)" } ?? "")
            ActionLog.log("Не удалось воспроизвести \(cur.id): \(detail ?? "unknown")")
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
        let gen = loadGeneration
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
                guard self.current?.id == expectedId, self.loadGeneration == gen else { return }
                self.statusObserver?.invalidate()
                let asset = AVURLAsset(url: dst)
                let item = AVPlayerItem(asset: asset)
                if AudioFX.shared.isActive, let at = try? await asset.loadTracks(withMediaType: .audio).first, let mix = self.makeMix(track: at) {
                    item.audioMix = mix
                }
                self.player.replaceCurrentItem(with: item)
                if startAt > 0 {
                    let t = CMTime(seconds: startAt, preferredTimescale: 600)
                    _ = await self.player.seek(to: t, toleranceBefore: .zero, toleranceAfter: .zero)
                }
                self.configureAudioSession()
                self.startFadeInIfNeeded()
                self.player.play()
                self.isPlaying = true
                self.hasPlayed = true
                self.isBuffering = false
            } catch {
                if self.current?.id == expectedId {
                    self.isBuffering = false
                    self.isPlaying = false
                    self.errorMessage = "Не удалось воспроизвести трек: \(error.localizedDescription)"
                    self.publishWidgetNowPlaying()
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
        saveQueueIDs()

        if current?.id == track.id {
            if isPlaying {
                cancelCrossfadeIfNeeded()
                player.pause()
                isPlaying = false
                ActionLog.log("Пауза", category: "player", details: ["title": track.title])
                updateNowPlayingRate()
            } else {
                configureAudioSession()
                if player.currentItem == nil {
                    load(track, autoplay: true, startAt: currentTime)
                } else {
                    startFadeInIfNeeded()
                    player.play()
                    isPlaying = true
                    hasPlayed = true
                    ActionLog.log("Продолжение", category: "player", details: ["title": track.title])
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
            cancelCrossfadeIfNeeded()
            player.pause()
            isPlaying = false
            ActionLog.log("Пауза", category: "player")
            updateNowPlayingRate()
        } else {
            configureAudioSession()
            if player.currentItem == nil {
                load(cur, autoplay: true, startAt: currentTime)
            } else {
                cancelCrossfadeIfNeeded()
                player.volume = 1.0
                player.play()
                isPlaying = true
                hasPlayed = true
                ActionLog.log("Воспроизведение продолжено", category: "player")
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
        ActionLog.log("Следующий трек")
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
            if auto && repeatMode == .off {
                isPlaying = false
                updateNowPlayingRate()
                return
            }
            load(cur, autoplay: true, startAt: 0)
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
        ActionLog.log("Предыдущий трек")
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
        cancelCrossfadeIfNeeded()
        player.volume = 1.0
        let upper = duration > 0 ? duration : max(0, seconds)
        let clamped = max(0, min(seconds, upper))
        let time = CMTime(seconds: clamped, preferredTimescale: 600)
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
        currentTime = clamped
        lastSyncedSecond = -1
        updateNowPlayingRate()
        refreshMediaword(force: false)
        ActionLog.log("Перемотка", category: "player", details: ["position": String(format: "%.2f", clamped)])
    }

    // MARK: - Очередь

    private func saveQueueIDs() {
        defaults.set(queue.map { $0.id }, forKey: queueIDsKey)
    }

    func addToQueue(_ track: Track) {
        cancelCrossfadeIfNeeded()
        if current == nil {
            queue = [track]
            currentIndex = 0
            saveQueueIDs()
            load(track, autoplay: false)
            return
        }
        if !queue.contains(where: { $0.id == track.id }) {
            queue.append(track)
            saveQueueIDs()
        }
        ActionLog.log("В очередь: \(track.title)")
    }

    func playAfterCurrent(_ track: Track) {
        cancelCrossfadeIfNeeded()
        if current == nil {
            queue = [track]
            currentIndex = 0
            saveQueueIDs()
            load(track, autoplay: false)
            return
        }
        if let ci = queue.firstIndex(where: { $0.id == current?.id }) {
            queue.removeAll { $0.id == track.id }
            let insertAt = min(ci + 1, queue.count)
            queue.insert(track, at: insertAt)
            if currentIndex >= insertAt { currentIndex += 1 }
        } else if !queue.contains(where: { $0.id == track.id }) {
            queue.append(track)
        }
        saveQueueIDs()
        ActionLog.log("После текущего: \(track.title)")
    }

    func removeFromQueue(_ track: Track) {
        cancelCrossfadeIfNeeded()
        guard let idx = queue.firstIndex(where: { $0.id == track.id }) else { return }
        if queue[idx].id == current?.id { return }
        queue.remove(at: idx)
        if idx < currentIndex { currentIndex -= 1 }
        saveQueueIDs()
    }

    // MARK: - Сохранённый трек (Продолжить)

    func restoreLastPlayed(from tracks: [Track]) {
        guard current == nil else { return }
        guard let id = defaults.string(forKey: lastTrackKey), let track = tracks.first(where: { $0.id == id }) else { return }
        cancelCrossfadeIfNeeded()
        player.volume = 1.0
        let pos = defaults.double(forKey: lastPosKey)
        let dur = defaults.double(forKey: lastDurKey)
        if let ids = defaults.stringArray(forKey: queueIDsKey), !ids.isEmpty {
            var q: [Track] = []
            var seen = Set<String>()
            for tid in ids {
                if let t = tracks.first(where: { $0.id == tid }), !seen.contains(tid) {
                    q.append(t)
                    seen.insert(tid)
                }
            }
            if !q.contains(where: { $0.id == id }) { q.insert(track, at: 0) }
            queue = q
            currentIndex = q.firstIndex(where: { $0.id == id }) ?? 0
        } else {
            queue = [track]
            currentIndex = 0
        }
        current = track
        duration = dur > 0 ? dur : track.durationValue
        currentTime = (duration > 0 && pos < duration - 3) ? max(0, pos) : 0
        hasPlayed = true
        isPlaying = false
        loadGeneration += 1
        let gen = loadGeneration
        itemTask?.cancel()
        itemTask = Task { [weak self] in
            guard let self = self else { return }
            let item = await self.prepareItem(for: track)
            guard self.loadGeneration == gen, self.current?.id == id, self.player.currentItem == nil else { return }
            if let item = item {
                self.player.replaceCurrentItem(with: item)
                if self.currentTime > 0 {
                    _ = await self.player.seek(to: CMTime(seconds: self.currentTime, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
                }
            }
        }
        updateNowPlaying(track)
        loadLyricsIfNeeded(for: track)
    }

    func resumeLastPlayed() {
        guard current != nil else { return }
        configureAudioSession()
        cancelCrossfadeIfNeeded()
        player.volume = 1.0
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

    var stateDescription: String {
        if let err = errorMessage, !err.isEmpty { return "Ошибка: \(err)" }
        if current == nil { return "Нет трека" }
        if isBuffering { return "Буферизация…" }
        if isPlaying { return "Играет" }
        return "Пауза"
    }

    var progress: Double {
        guard duration > 0 else { return 0 }
        return max(0, min(1, currentTime / duration))
    }

    var isShuffled: Bool { shuffleEnabled }
}
