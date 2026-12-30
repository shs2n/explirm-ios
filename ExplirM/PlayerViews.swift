import SwiftUI
import UIKit

// MARK: - Мини-плеер

struct MiniPlayerBar: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var player: PlayerManager
    let onTap: () -> Void

    var body: some View {
        if let track = player.current {
            GeometryReader { geo in
                let w = geo.size.width
                let progress = CGFloat(max(0, min(1, player.progress)))
                ZStack(alignment: .leading) {
                    // Заполнение плашки — мягкая жидкостная заливка, обрезанная формой капсулы.
                    if theme.miniPlayerStyle == .fill {
                        LinearGradient(
                            colors: [theme.accent.opacity(0.58), theme.accent.opacity(0.20)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: max(0, w * progress), height: 58)
                        .animation(theme.animations ? .linear(duration: 0.25) : nil, value: player.progress)
                        .allowsHitTesting(false)
                    }

                    HStack(spacing: 8) {
                        Button(action: onTap) {
                            HStack(spacing: 10) {
                                CoverView(url: APIClient.coverURL(track.cover), size: 42, radius: 11)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(track.title)
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(theme.c.ink)
                                        .lineLimit(1)
                                    Text(track.artist)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(theme.c.muted)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 0)
                                Text(formatTime(player.currentTime > 0 ? player.currentTime : 0))
                                    .font(.system(size: 12, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundColor(theme.c.muted)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        Button {
                            player.togglePlay()
                        } label: {
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(theme.c.ink)
                                .frame(width: 38, height: 38)
                                .background(Circle().fill(theme.accent.opacity(0.14)))
                                .contentShape(Circle())
                        }
                        .buttonStyle(ExplirButtonStyle(animated: theme.animations))

                        Button {
                            Task { await session.toggleFavorite(track.id, track: track) }
                        } label: {
                            Image(systemName: session.isFavorite(track.id) ? "heart.fill" : "heart")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(theme.c.ink)
                                .frame(width: 34, height: 40)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(ExplirButtonStyle(animated: theme.animations))
                    }
                    .padding(.horizontal, 10)
                }
                .frame(width: w, height: 58)
                .glassPill(radius: 29)
                .clipShape(Capsule())
                .overlay(alignment: .bottomLeading) {
                    if theme.miniPlayerStyle == .strip {
                        Capsule()
                            .fill(theme.accent)
                            .frame(width: max(0, w * progress), height: 2.5)
                            .padding(.leading, 18)
                            .padding(.bottom, 4)
                            .animation(theme.animations ? .linear(duration: 0.25) : nil, value: player.progress)
                            .allowsHitTesting(false)
                    }
                }
                .contentShape(Capsule())
                .trackContextMenu(track)
            }
            .frame(height: 58)
        }
    }
}

// MARK: - Полноэкранный плеер

enum LyricStatus {
    case loading
    case available
    case unavailable
}

struct FullPlayerView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerManager
    @Environment(\.dismiss) private var dismiss

    @State private var showQueue = false
    @State private var showText = false
    @State private var showMuzarBig = false
    @State private var appeared = false
    @State private var lyricLines: [LyricLine] = []
    @State private var lyricStatus: LyricStatus = .unavailable
    @State private var lyricTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            AppBackground()
            GeometryReader { geo in
                VStack(spacing: 0) {
                    topBar
                    if let track = player.current {
                        ZStack {
                            if showQueue {
                                queueContent(track)
                                    .transition(.move(edge: .trailing).combined(with: .opacity))
                            } else {
                                playerContent(track, size: geo.size)
                                    .transition(.move(edge: .leading).combined(with: .opacity))
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .animation(theme.anim(), value: showQueue)
                    } else {
                        Spacer()
                        Text("Ничего не играет")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(theme.c.muted)
                        Spacer()
                    }
                }
                .padding(.horizontal, 20)
                .opacity(appeared ? 1 : 0)
                .scaleEffect(appeared ? 1 : 0.97)
            }
        }
        .preferredColorScheme(theme.colorScheme)
        .onAppear {
            loadLyrics()
            if theme.animations {
                withAnimation(.explirSmooth) { appeared = true }
            } else {
                appeared = true
            }
        }
        .onChange(of: player.current?.id) { _ in
            loadLyrics()
        }
        .onDisappear { lyricTask?.cancel() }
        .fullScreenCover(isPresented: $showMuzarBig) {
            MuzarBigView()
                .environmentObject(theme)
                .environmentObject(session)
                .environmentObject(library)
                .environmentObject(player)
        }
    }

    // MARK: Верхняя панель (выход, ручка, очередь)

    private var topBar: some View {
        HStack(spacing: 8) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(theme.c.ink)
                    .frame(width: 46, height: 46)
                    .contentShape(Rectangle())
            }
            .buttonStyle(ExplirButtonStyle(animated: theme.animations))
            .glassPill(radius: 23, interactive: true)
            .accessibilityLabel("Закрыть плеер")

            Spacer(minLength: 0)
            Capsule()
                .fill(theme.c.muted.opacity(0.40))
                .frame(width: 54, height: 5)
            Spacer(minLength: 0)

            Button {
                withAnimation(theme.anim()) { showQueue.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: showQueue ? "chevron.left" : "list.bullet")
                        .font(.system(size: 13, weight: .bold))
                    Text(showQueue ? "К плееру" : "Очередь")
                        .font(.system(size: 13, weight: .heavy))
                }
                .foregroundColor(theme.c.ink)
                .padding(.horizontal, 12)
                .frame(height: 46)
                .contentShape(Rectangle())
            }
            .buttonStyle(ExplirButtonStyle(animated: theme.animations))
            .glassPill(radius: 23, interactive: true)
        }
        .padding(.top, 8)
        .padding(.bottom, 8)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 20)
                .onEnded { value in
                    if value.translation.height > 90 { dismiss() }
                }
        )
    }

    // MARK: Основной экран

    private func playerContent(_ track: Track, size: CGSize) -> some View {
        let side = min(size.width - 40, min(320, max(180, size.height * 0.37)))
        return VStack(spacing: 0) {
            Spacer(minLength: 4)

            ZStack {
                CoverView(url: APIClient.coverURL(track.cover), size: side, radius: 28)
                if showText {
                    lyricsOverlay(track, side: side)
                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                }
            }
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .shadow(color: Color.black.opacity(0.14), radius: 18, x: 0, y: 10)
            .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .trackContextMenu(track)
            .animation(theme.anim(.explirSoft), value: showText)

            Spacer(minLength: 12)

            infoRow(track)

            Spacer(minLength: 10)

            progressBlock(track)

            mainDesk(compact: false)
                .padding(.top, 10)

            stepDesk(track)
                .padding(.top, 12)

            if let err = player.errorMessage {
                Text(err)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Color(red: 0.75, green: 0.18, blue: 0.18))
                    .multilineTextAlignment(.center)
                    .padding(.top, 6)
            }

            if theme.devShowState {
                Text(player.stateDescription)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(player.errorMessage == nil ? theme.c.muted : Color.red)
                    .padding(.top, 4)
            }

            Spacer(minLength: 8)
        }
    }

    private func infoRow(_ track: Track) -> some View {
        HStack(spacing: 12) {
            artistAvatar(track, size: 54)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(track.title)
                        .font(.system(size: 18, weight: .heavy))
                        .foregroundColor(theme.c.ink)
                        .lineLimit(2)
                    if let tag = TAQTag.normalize(track.taq) {
                        TAQBadge(tag: tag)
                    }
                }
                Text(track.artist)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(theme.c.muted)
                    .lineLimit(1)
                if theme.devShowID {
                    Text(track.id)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(theme.c.muted.opacity(0.8))
                }
            }
            Spacer(minLength: 4)
            Button {
                Task { await session.toggleFavorite(track.id, track: track) }
            } label: {
                Image(systemName: session.isFavorite(track.id) ? "heart.fill" : "heart")
                    .font(.system(size: 23, weight: .bold))
                    .foregroundColor(theme.c.ink)
                    .frame(width: 40, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(ExplirButtonStyle(animated: theme.animations))
        }
    }

    private func artistAvatar(_ track: Track, size: CGFloat) -> some View {
        let photo = library.artists.first(where: {
            $0.name.caseInsensitiveCompare(track.artist) == .orderedSame || track.artist.localizedCaseInsensitiveContains($0.name)
        })?.photo
        return ZStack {
            Circle().fill(Color.white)
            if let url = APIClient.coverURL(photo) {
                AsyncImage(url: url) { phase in
                    if case .success(let img) = phase {
                        img.resizable().scaledToFill()
                    } else {
                        Color.clear
                    }
                }
            } else if let first = track.artist.first {
                Text(String(first).uppercased())
                    .font(.system(size: size * 0.4, weight: .heavy))
                    .foregroundColor(Color.black.opacity(0.55))
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().stroke(theme.c.line, lineWidth: 1))
    }

    private func progressBlock(_ track: Track) -> some View {
        VStack(spacing: 6) {
            PlayerProgressBar(current: player.currentTime, duration: player.duration > 0 ? player.duration : track.durationValue) { seconds in
                player.seek(to: seconds)
            }
            HStack {
                Text(formatTime(player.currentTime))
                Spacer()
                Text(formatTime(player.duration > 0 ? player.duration : track.durationValue))
            }
            .font(.system(size: 12, weight: .bold))
            .monospacedDigit()
            .foregroundColor(theme.c.ink)
        }
    }

    // MARK: MainDesk

    private func mainDesk(compact: Bool) -> some View {
        HStack(spacing: 0) {
            Button {
                player.shuffleEnabled.toggle()
            } label: {
                Image(systemName: "shuffle")
                    .font(.system(size: compact ? 17 : 20, weight: .bold))
                    .foregroundColor(player.shuffleEnabled ? theme.accent : theme.c.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .contentShape(Rectangle())
            }
            .buttonStyle(ExplirButtonStyle(animated: theme.animations))

            Button {
                player.previous()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: compact ? 24 : 30, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .contentShape(Rectangle())
            }
            .buttonStyle(ExplirButtonStyle(animated: theme.animations))

            Button {
                player.togglePlay()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: compact ? 20 : 26, weight: .bold))
                    .foregroundColor(theme.c.ink)
                    .frame(width: compact ? 52 : 64, height: compact ? 52 : 64)
                    .contentShape(Circle())
            }
            .buttonStyle(ExplirButtonStyle(animated: theme.animations))
            .glassPill(radius: compact ? 26 : 32, interactive: true)
            .frame(width: compact ? 62 : 78, height: compact ? 62 : 78)

            Button {
                player.next()
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: compact ? 24 : 30, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .contentShape(Rectangle())
            }
            .buttonStyle(ExplirButtonStyle(animated: theme.animations))

            Button {
                switch player.repeatMode {
                case .off: player.repeatMode = .all
                case .all: player.repeatMode = .one
                case .one: player.repeatMode = .off
                }
            } label: {
                Image(systemName: player.repeatMode == .one ? "repeat.1" : "repeat")
                    .font(.system(size: compact ? 17 : 20, weight: .bold))
                    .foregroundColor(player.repeatMode == .off ? theme.c.ink : theme.accent)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .contentShape(Rectangle())
            }
            .buttonStyle(ExplirButtonStyle(animated: theme.animations))
        }
    }

    // MARK: StepDesk

    private func stepDesk(_ track: Track) -> some View {
        HStack(spacing: 12) {
            Button {
                Task {
                    if library.isDownloaded(track.id) {
                        library.removeDownload(track.id)
                    } else {
                        _ = await library.download(track)
                    }
                }
            } label: {
                Image(systemName: library.isDownloaded(track.id) ? "checkmark.circle.fill" : "arrow.down.to.line")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(theme.c.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .contentShape(Rectangle())
            }
            .buttonStyle(ExplirButtonStyle(animated: theme.animations))
            .glassPill(radius: 16, interactive: true)

            Button {
                toggleText()
            } label: {
                ZStack {
                    if showText && lyricStatus == .available {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Color(red: 0.62, green: 0.52, blue: 0.08).opacity(0.75))
                    }
                    Text("T")
                        .font(.system(size: 22, weight: .heavy))
                        .italic()
                        .foregroundColor(lyricStatus == .available ? theme.c.ink : theme.c.muted.opacity(0.55))
                }
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .contentShape(Rectangle())
            }
            .buttonStyle(ExplirButtonStyle(animated: theme.animations))
            .glassPill(radius: 16, interactive: lyricStatus == .available)
            .disabled(lyricStatus != .available)

            Button {
                showMuzarBig = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "play.rectangle")
                        .font(.system(size: 16, weight: .bold))
                    Text("MuzarBig")
                        .font(.system(size: 13, weight: .heavy))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .foregroundColor(theme.c.ink)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .contentShape(Rectangle())
            }
            .buttonStyle(ExplirButtonStyle(animated: theme.animations))
            .glassPill(radius: 16, interactive: true)
        }
    }

    private func toggleText() {
        guard lyricStatus == .available else { return }
        withAnimation(theme.anim(.explirSoft)) {
            showText.toggle()
        }
    }

    // MARK: Текст песни

    private func loadLyrics() {
        lyricTask?.cancel()
        guard let track = player.current else {
            lyricLines = []
            lyricStatus = .unavailable
            showText = false
            return
        }
        lyricLines = []
        lyricStatus = .loading
        guard let url = APIClient.lyricsURL(for: track.id) else {
            lyricStatus = .unavailable
            return
        }
        let id = track.id
        lyricTask = Task {
            do {
                let (data, resp) = try await URLSession.shared.data(from: url)
                if Task.isCancelled { return }
                let ok = (resp as? HTTPURLResponse).map { (200...299).contains($0.statusCode) } ?? false
                let text = ok ? (String(data: data, encoding: .utf8) ?? "") : ""
                let parsed = LyricsParser.parse(text)
                await MainActor.run {
                    guard self.player.current?.id == id else { return }
                    if parsed.isEmpty {
                        self.lyricStatus = .unavailable
                        self.showText = false
                    } else {
                        self.lyricLines = parsed
                        self.lyricStatus = .available
                    }
                }
            } catch {
                await MainActor.run {
                    if self.player.current?.id == id {
                        self.lyricStatus = .unavailable
                        self.showText = false
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func lyricsOverlay(_ track: Track, side: CGFloat) -> some View {
        if lyricStatus == .loading {
            VStack(spacing: 10) {
                Spacer()
                SkeletonView(radius: 6).frame(height: 18).frame(maxWidth: side * 0.6)
                SkeletonView(radius: 6).frame(height: 18).frame(maxWidth: side * 0.78)
                SkeletonView(radius: 6).frame(height: 18).frame(maxWidth: side * 0.7)
                Spacer()
            }
            .padding(.horizontal, 20)
            .frame(width: side, height: side)
            .background(Color(red: 0.40, green: 0.40, blue: 0.42).opacity(0.84))
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        } else if lyricStatus == .available {
            TimelineView(.periodic(from: Date(), by: 0.06)) { _ in
                let t = player.player.currentTime().seconds
                let time = t.isFinite ? max(0, t) : 0
                let idx = LyricsParser.lineIndex(lyricLines, at: time)
                let cur = (idx >= 0 && idx < lyricLines.count) ? lyricLines[idx] : nil
                let prev = idx > 0 ? lyricLines[idx - 1].text : ""
                VStack(spacing: 12) {
                    Spacer(minLength: 0)
                    if !prev.isEmpty {
                        Text(prev)
                            .font(.system(size: side * 0.065, weight: .heavy))
                            .foregroundColor(.white.opacity(0.55))
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                    }
                    if let cur = cur {
                        if cur.wordLevel {
                            let wi = LyricsParser.wordIndex(cur, at: time)
                            highlightedLine(cur, wi: wi, size: side * 0.09)
                                .multilineTextAlignment(.center)
                        } else {
                            Text(cur.text)
                                .font(.system(size: side * 0.09, weight: .heavy))
                                .foregroundColor(.white)
                                .multilineTextAlignment(.center)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 18)
                .frame(width: side, height: side)
                .background(Color(red: 0.40, green: 0.40, blue: 0.42).opacity(0.84))
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            }
        }
    }

    private func highlightedLine(_ line: LyricLine, wi: Int, size: CGFloat) -> some View {
        var out = Text("")
        for (i, tok) in line.tokens.enumerated() {
            let piece = (i == line.tokens.count - 1 ? tok.text : tok.text + " ")
            out = out + Text(piece).foregroundColor(i <= wi ? Color.white : Color.white.opacity(0.45))
        }
        return out.font(.system(size: size, weight: .heavy))
    }

    // MARK: Очередь

    private func queueContent(_ track: Track) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                CoverView(url: APIClient.coverURL(track.cover), size: 92, radius: 18)
                VStack(alignment: .leading, spacing: 3) {
                    Text(track.title)
                        .font(.system(size: 19, weight: .heavy))
                        .foregroundColor(theme.c.ink)
                        .lineLimit(2)
                    Text(track.artist)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(theme.c.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Button {
                    Task { await session.toggleFavorite(track.id, track: track) }
                } label: {
                    Image(systemName: session.isFavorite(track.id) ? "heart.fill" : "heart")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(theme.c.ink)
                        .frame(width: 40, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(ExplirButtonStyle(animated: theme.animations))
            }

            progressBlock(track)
                .padding(.top, 10)

            mainDesk(compact: true)
                .padding(.top, 8)

            Rectangle()
                .fill(theme.c.line.opacity(0.6))
                .frame(height: 1)
                .padding(.top, 10)

            if player.queue.isEmpty {
                Spacer()
                Text("Очередь пуста")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(theme.c.muted)
                Spacer()
            } else {
                HStack {
                    Text("В очереди: \(player.queue.count)")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundColor(theme.c.muted)
                    Spacer()
                }
                .padding(.top, 10)
                .padding(.horizontal, 4)

                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 8) {
                        ForEach(Array(player.queue.enumerated()), id: \.offset) { _, q in
                            queueRow(q)
                        }
                    }
                    .padding(.top, 8)
                    .padding(.bottom, 16)
                    .animation(theme.anim(.explirSoft), value: player.queue.count)
                }
            }
        }
    }

    private func queueRow(_ q: Track) -> some View {
        Button {
            player.play(q, in: player.queue)
        } label: {
            HStack(spacing: 10) {
                CoverView(url: APIClient.coverURL(q.cover), size: 50, radius: 10)
                VStack(alignment: .leading, spacing: 2) {
                    Text(q.title)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(theme.c.ink)
                        .lineLimit(1)
                    Text(q.artist)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(theme.c.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                if player.current?.id == q.id {
                    Image(systemName: player.isPlaying ? "waveform" : "pause.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(theme.accent)
                }
                Button {
                    Task { await session.toggleFavorite(q.id, track: q) }
                } label: {
                    Image(systemName: session.isFavorite(q.id) ? "heart.fill" : "heart")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(theme.c.ink)
                        .frame(width: 34, height: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 16)
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(player.current?.id == q.id ? theme.accent.opacity(0.8) : Color.clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(ExplirButtonStyle(animated: theme.animations))
        .trackContextMenu(q)
    }
}

// MARK: - MuzarBig HorizontalView

struct MuzarBigView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerManager
    @Environment(\.dismiss) private var dismiss

    @State private var isDark = false
    @State private var didInitTheme = false
    @State private var menuOpen = false
    @State private var showInfo = false
    @State private var showQueue = false
    @State private var showText = false
    @State private var lyricLines: [LyricLine] = []
    @State private var lyricStatus: LyricStatus = .unavailable
    @State private var lyricTask: Task<Void, Never>?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.ignoresSafeArea()
                landscape(width: geo.size.width, height: geo.size.height, insets: geo.safeAreaInsets)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .onAppear {
            if !didInitTheme {
                didInitTheme = true
                isDark = theme.appearance != .light
            }
            OrientationManager.shared.setLandscape(true)
            loadLyrics()
            ActionLog.log("MuzarBig открыт", category: "ui", details: ["orientation": "landscape"])
        }
        .onDisappear {
            lyricTask?.cancel()
            OrientationManager.shared.setLandscape(false)
            ActionLog.log("MuzarBig закрыт", category: "ui", details: ["orientation": "portrait"])
        }
        .onChange(of: player.current?.id) { _ in loadLyrics() }
    }

    // MARK: Landscape layout (реальная альбомная ориентация + safe area)

    @ViewBuilder
    private func landscape(width: CGFloat, height: CGFloat, insets: EdgeInsets) -> some View {
        let leftPad = max(20, insets.leading + 16)
        let rightPad = max(16, insets.trailing + 16)
        let topPad = max(10, insets.top + 10)
        let bottomPad = max(10, insets.bottom + 10)
        let contentH = max(240, height - topPad - bottomPad)
        let contentW = max(320, width - leftPad - rightPad)
        ZStack {
            muzarBackground
            if let track = player.current {
                HStack(alignment: .top, spacing: 0) {
                    leftColumn(track, height: contentH)
                        .frame(width: max(250, min(390, contentW * 0.35)), alignment: .leading)
                    centerArea(track)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    rightColumn(height: contentH)
                        .padding(.trailing, 0)
                }
                .padding(.leading, leftPad)
                .padding(.trailing, rightPad)
                .padding(.top, topPad)
                .padding(.bottom, bottomPad)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                Text("Ничего не играет")
                    .font(.system(size: 20, weight: .heavy))
                    .foregroundColor(.white)
            }

            if menuOpen {
                menuPanel
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .padding(.leading, leftPad)
                    .padding(.bottom, bottomPad)
                    .transition(.move(edge: .leading).combined(with: .opacity))
                    .zIndex(5)
            }

            if showInfo {
                infoPanel
                    .transition(.scale(scale: 0.92).combined(with: .opacity))
                    .zIndex(10)
            }
        }
        .animation(theme.anim(), value: menuOpen)
        .animation(theme.anim(.explirSoft), value: showInfo)
        .animation(theme.anim(.explirSoft), value: showQueue)
        .animation(theme.anim(.explirSoft), value: showText)
        .animation(theme.anim(.explirSoft), value: isDark)
    }

    private var muzarBackground: some View {
        Group {
            if isDark {
                LinearGradient(
                    colors: [Color.black, Color(red: 0.03, green: 0.03, blue: 0.03)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            } else {
                LinearGradient(
                    colors: [
                        Color(red: 0.86, green: 0.03, blue: 0.04),
                        Color(red: 0.55, green: 0.0, blue: 0.02),
                        Color(red: 0.24, green: 0.0, blue: 0.01)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
        .ignoresSafeArea()
    }

    private func leftColumn(_ track: Track, height: CGFloat) -> some View {
        let coverSize = min(140, max(92, height * 0.35))
        let handleHeight = min(110, max(64, height * 0.29))
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 14) {
                muzarCover(url: APIClient.coverURL(track.cover), size: coverSize, radius: coverSize * 0.185)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .top, spacing: 8) {
                        Text(track.title)
                            .font(.system(size: 24, weight: .heavy))
                            .foregroundColor(.white)
                            .lineLimit(2)
                            .minimumScaleFactor(0.65)
                            .fixedSize(horizontal: false, vertical: true)
                        Button {
                            Task { await session.toggleFavorite(track.id, track: track) }
                        } label: {
                            Image(systemName: session.isFavorite(track.id) ? "heart.fill" : "heart")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundColor(.white.opacity(session.isFavorite(track.id) ? 1 : 0.85))
                        }
                        .buttonStyle(.plain)
                    }
                    Text(track.artist)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white.opacity(0.92))
                        .lineLimit(2)
                    if theme.devShowID {
                        Text(track.id)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.white.opacity(0.6))
                    }
                    if theme.devShowState {
                        Text(player.stateDescription)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.white.opacity(0.85))
                    }
                }
                Spacer(minLength: 0)
            }
            .trackContextMenu(track)

            // SideDesk: единственная кнопка — Очередь
            Button {
                withAnimation(theme.anim(.explirSoft)) { showQueue.toggle() }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "rectangle.split.2x1")
                        .font(.system(size: 15, weight: .bold))
                    if showQueue {
                        Text("Очередь")
                            .font(.system(size: 14, weight: .bold))
                    }
                }
                .foregroundColor(.white)
                .padding(.horizontal, showQueue ? 14 : 0)
                .frame(width: showQueue ? nil : 44, height: 44)
                .background(Capsule().fill(showQueue ? Color.black.opacity(0.28) : Color.white.opacity(0.10)))
                .overlay(Capsule().stroke(Color.white.opacity(0.45), lineWidth: 1))
                .contentShape(Capsule())
            }
            .buttonStyle(ExplirButtonStyle(animated: theme.animations))
            .accessibilityLabel("Очередь")

            Spacer(minLength: 0)

            // Полоска-ручка: нажатие открывает меню MuzarBig
            HStack(alignment: .bottom, spacing: 8) {
                Button {
                    withAnimation(theme.anim()) { menuOpen.toggle() }
                } label: {
                    Capsule()
                        .fill(Color.white)
                        .frame(width: 10, height: handleHeight)
                        .frame(width: 36, height: handleHeight + 16, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Меню MuzarBig")

                Text(formatTime(player.currentTime))
                    .font(.system(size: 13, weight: .bold))
                    .monospacedDigit()
                    .foregroundColor(isDark ? Color.white : Color.black)
                    .padding(.bottom, 2)
            }
        }
        .padding(.leading, 0)
        .padding(.top, 0)
        .padding(.bottom, 0)
    }

    private func muzarCover(url: URL?, size: CGFloat, radius: CGFloat) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Color.white)
            if let url = url {
                AsyncImage(url: url) { phase in
                    if case .success(let image) = phase {
                        image.resizable().scaledToFill()
                    } else {
                        Color.clear
                    }
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .stroke(Color.white.opacity(0.25), lineWidth: 1)
        )
    }

    // MARK: Текст + очередь

    @ViewBuilder
    private func centerArea(_ track: Track) -> some View {
        HStack(alignment: .center, spacing: 14) {
            if showText && lyricStatus == .available {
                mzLyrics
                    .frame(maxWidth: showQueue ? 220 : 340)
                    .transition(.opacity.combined(with: .move(edge: .leading)))
            }
            if showQueue {
                mzQueue
                    .frame(width: 250)
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            }
            if !showText && !showQueue {
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 8)
    }

    private var mzLyrics: some View {
        TimelineView(.periodic(from: Date(), by: 0.08)) { _ in
            let t = player.player.currentTime().seconds
            let time = t.isFinite ? max(0, t) : 0
            let idx = LyricsParser.lineIndex(lyricLines, at: time)
            VStack(spacing: 10) {
                Spacer(minLength: 0)
                if idx >= 0 && idx < lyricLines.count {
                    let cur = lyricLines[idx]
                    if cur.wordLevel {
                        let wi = LyricsParser.wordIndex(cur, at: time)
                        mzHighlightedLine(cur, wi: wi)
                    } else {
                        Text(cur.text)
                            .font(.system(size: 36, weight: .heavy))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                            .lineLimit(4)
                            .minimumScaleFactor(0.5)
                    }
                    if idx + 1 < lyricLines.count {
                        Text(lyricLines[idx + 1].text)
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(.white.opacity(0.35))
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.6)
                    }
                } else if !lyricLines.isEmpty {
                    Text(lyricLines[0].text)
                        .font(.system(size: 32, weight: .heavy))
                        .foregroundColor(.white.opacity(0.6))
                        .multilineTextAlignment(.center)
                        .lineLimit(4)
                        .minimumScaleFactor(0.5)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 8)
        }
    }

    private func mzHighlightedLine(_ line: LyricLine, wi: Int) -> some View {
        var out = Text("")
        for (i, tok) in line.tokens.enumerated() {
            let piece = (i == line.tokens.count - 1 ? tok.text : tok.text + " ")
            out = out + Text(piece).foregroundColor(i <= wi ? Color.white : Color.white.opacity(0.35))
        }
        return out
            .font(.system(size: 36, weight: .heavy))
            .multilineTextAlignment(.center)
            .lineLimit(4)
            .minimumScaleFactor(0.5)
    }

    private var mzQueue: some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 8) {
                ForEach(Array(player.queue.enumerated()), id: \.offset) { _, q in
                    mzQueueCard(q)
                }
            }
            .padding(.vertical, 4)
            .animation(theme.anim(.explirSoft), value: player.queue.count)
        }
    }

    private func mzQueueCard(_ q: Track) -> some View {
        Button {
            player.play(q, in: player.queue)
        } label: {
            HStack(spacing: 10) {
                muzarCover(url: APIClient.coverURL(q.cover), size: 40, radius: 11)
                VStack(alignment: .leading, spacing: 2) {
                    Text(q.title)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Text(q.artist)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white.opacity(0.75))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if player.current?.id == q.id {
                    Image(systemName: player.isPlaying ? "waveform" : "pause.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white.opacity(0.9))
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.22))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(player.current?.id == q.id ? Color.white.opacity(0.85) : Color.white.opacity(0.28), lineWidth: 1)
            )
        }
        .buttonStyle(ExplirButtonStyle(animated: theme.animations))
        .trackContextMenu(q)
    }

    // MARK: MainTab (6 кнопок)

    private func rightColumn(height: CGFloat) -> some View {
        let spacing: CGFloat = 6
        let btnH = min(50, max(36, (height - spacing * 5) / 6))
        return VStack(spacing: spacing) {
            mzButton(active: player.repeatMode != .off, disabled: false, height: btnH, action: { cycleRepeat() }) {
                Image(systemName: player.repeatMode == .one ? "repeat.1" : "repeat")
                    .font(.system(size: min(20, btnH * 0.42), weight: .bold))
            }
            mzButton(active: showText, disabled: lyricStatus != .available, height: btnH, action: { toggleMzText() }) {
                Text("T")
                    .font(.system(size: min(24, btnH * 0.5), weight: .heavy))
                    .italic()
            }
            mzButton(active: false, disabled: false, height: btnH, action: { player.togglePlay() }) {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: min(22, btnH * 0.46), weight: .bold))
            }
            mzButton(active: false, disabled: false, height: btnH, action: { player.next() }) {
                Image(systemName: "chevron.right")
                    .font(.system(size: min(24, btnH * 0.5), weight: .heavy))
            }
            mzButton(active: false, disabled: false, height: btnH, action: { player.previous() }) {
                Image(systemName: "chevron.left")
                    .font(.system(size: min(24, btnH * 0.5), weight: .heavy))
            }
            mzButton(active: player.shuffleEnabled, disabled: false, height: btnH, action: { player.shuffleEnabled.toggle() }) {
                Image(systemName: "shuffle")
                    .font(.system(size: min(20, btnH * 0.42), weight: .bold))
            }
        }
    }

    private func mzButton<L: View>(active: Bool, disabled: Bool, height: CGFloat = 50, action: @escaping () -> Void, @ViewBuilder label: () -> L) -> some View {
        Button(action: { if !disabled { action() } }) {
            ZStack {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(active ? Color(red: 0.62, green: 0.54, blue: 0.10).opacity(0.92) : (isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.20)))
                    .overlay(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .stroke(Color.white.opacity(active ? 0.85 : 0.30), lineWidth: 1)
                    )
                label()
                    .foregroundColor(disabled ? Color.white.opacity(0.35) : Color.white)
            }
            .frame(width: 54, height: height)
            .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        }
        .buttonStyle(ExplirButtonStyle(animated: theme.animations))
        .disabled(disabled)
    }

    private func cycleRepeat() {
        switch player.repeatMode {
        case .off: player.repeatMode = .all
        case .all: player.repeatMode = .one
        case .one: player.repeatMode = .off
        }
    }

    private func toggleMzText() {
        guard lyricStatus == .available else { return }
        withAnimation(theme.anim(.explirSoft)) { showText.toggle() }
    }

    // MARK: Меню (открывается по полоске)

    private var menuPanel: some View {
        HStack(spacing: 10) {
            mzMenuButton(icon: isDark ? "sun.max.fill" : "moon.fill") {
                withAnimation(theme.anim(.explirSoft)) { isDark.toggle() }
            }
            mzMenuButton(icon: "star.fill") {
                withAnimation(theme.anim(.explirSoft)) {
                    menuOpen = false
                    showInfo = true
                }
            }
            mzMenuButton(icon: "power") {
                dismiss()
            }
            mzMenuButton(icon: "chevron.left") {
                withAnimation(theme.anim()) { menuOpen = false }
            }
        }
        .padding(9)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.black.opacity(0.12), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.28), radius: 16, x: 0, y: 6)
    }

    private func mzMenuButton(icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                Circle().fill(Color.white)
                Circle().stroke(Color.gray.opacity(0.45), lineWidth: 1)
                Image(systemName: icon)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(.black)
            }
            .frame(width: 54, height: 54)
        }
        .buttonStyle(ExplirButtonStyle(animated: theme.animations))
    }

    private var infoPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("MuzarBig")
                    .font(.system(size: 26, weight: .black))
                    .foregroundColor(.black)
                Spacer()
                Button {
                    withAnimation(theme.anim(.explirSoft)) { showInfo = false }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.black)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(Color.black.opacity(0.08)))
                }
                .buttonStyle(.plain)
            }
            Text("Горизонтальный режим плеера ExplirM · \(AppInfo.version)")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.black.opacity(0.82))
            Text("MainTab: повтор, показ текста, стоп/играть, дальше, назад, в перемешку.\nSideDesk: очередь.\nПолоска слева внизу открывает это меню.")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.black.opacity(0.65))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(width: 330)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Color.white))
        .shadow(color: Color.black.opacity(0.3), radius: 20, x: 0, y: 8)
    }

    // MARK: Текст песни

    private func loadLyrics() {
        lyricTask?.cancel()
        guard let track = player.current else {
            lyricLines = []
            lyricStatus = .unavailable
            showText = false
            return
        }
        lyricLines = []
        lyricStatus = .loading
        guard let url = APIClient.lyricsURL(for: track.id) else {
            lyricStatus = .unavailable
            return
        }
        let id = track.id
        lyricTask = Task {
            do {
                let (data, resp) = try await URLSession.shared.data(from: url)
                if Task.isCancelled { return }
                let ok = (resp as? HTTPURLResponse).map { (200...299).contains($0.statusCode) } ?? false
                let text = ok ? (String(data: data, encoding: .utf8) ?? "") : ""
                let parsed = LyricsParser.parse(text)
                await MainActor.run {
                    guard self.player.current?.id == id else { return }
                    if parsed.isEmpty {
                        self.lyricStatus = .unavailable
                        self.showText = false
                    } else {
                        self.lyricLines = parsed
                        self.lyricStatus = .available
                    }
                }
            } catch {
                await MainActor.run {
                    if self.player.current?.id == id {
                        self.lyricStatus = .unavailable
                        self.showText = false
                    }
                }
            }
        }
    }
}
