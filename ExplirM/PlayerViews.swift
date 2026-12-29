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
                ZStack(alignment: .leading) {
                    if theme.miniPlayerStyle == .fill {
                        Capsule(style: .continuous)
                            .fill(theme.accent.opacity(0.24))
                            .frame(width: max(0, geo.size.width * CGFloat(player.progress)))
                    }
                    HStack(spacing: 8) {
                        Button(action: onTap) {
                            HStack(spacing: 10) {
                                CoverView(url: APIClient.coverURL(track.cover), size: 42, radius: 10)
                                VStack(alignment: .leading, spacing: 1) {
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
                                .frame(width: 40, height: 40)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .glassPill(radius: 20, interactive: true)

                        Button {
                            Task { await session.toggleFavorite(track.id, track: track) }
                        } label: {
                            Image(systemName: session.isFavorite(track.id) ? "heart.fill" : "heart")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(theme.c.ink)
                                .frame(width: 34, height: 40)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 10)
                }
                .frame(width: geo.size.width, height: 56)
                .glassPill(radius: 28)
                .overlay(alignment: .bottomLeading) {
                    if theme.miniPlayerStyle == .strip {
                        Capsule()
                            .fill(theme.accent)
                            .frame(width: max(0, geo.size.width * CGFloat(player.progress)), height: 2.5)
                            .padding(.leading, 16)
                            .padding(.bottom, 5)
                    }
                }
            }
            .frame(height: 56)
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
    @State private var lyricLines: [LyricLine] = []
    @State private var lyricStatus: LyricStatus = .unavailable
    @State private var lyricTask: Task<Void, Never>?

    private var side: CGFloat {
        min(UIScreen.main.bounds.width - 72, 320)
    }

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 0) {
                topBar
                if let track = player.current {
                    if showQueue {
                        queueContent(track)
                    } else {
                        playerContent(track)
                    }
                } else {
                    Spacer()
                    Text("Ничего не играет")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(theme.c.muted)
                    Spacer()
                }
            }
            .padding(.horizontal, 20)
        }
        .preferredColorScheme(theme.colorScheme)
        .onAppear { loadLyrics() }
        .onChange(of: player.current?.id) { _ in
            loadLyrics()
        }
        .onDisappear { lyricTask?.cancel() }
    }

    // MARK: Верхняя панель

    private var topBar: some View {
        ZStack {
            Capsule()
                .fill(theme.c.muted.opacity(0.45))
                .frame(width: 84, height: 6)
            HStack {
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.22)) {
                        showQueue.toggle()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "rectangle.split.2x1")
                            .font(.system(size: 13, weight: .bold))
                        Text("Очередь")
                            .font(.system(size: 13, weight: .heavy))
                    }
                    .foregroundColor(theme.c.ink)
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .glassPill(radius: 18, interactive: true)
            }
        }
        .padding(.top, 10)
        .padding(.bottom, 14)
    }

    // MARK: Основной экран

    private func playerContent(_ track: Track) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 2)

            ZStack {
                CoverView(url: APIClient.coverURL(track.cover), size: side, radius: 28)
                if showText {
                    lyricsOverlay(track)
                }
            }
            .frame(width: side, height: side)
            .clipped()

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

            Spacer(minLength: 8)
        }
    }

    private func infoRow(_ track: Track) -> some View {
        HStack(spacing: 12) {
            artistAvatar(track, size: 54)
            VStack(alignment: .leading, spacing: 2) {
                Text(track.title)
                    .font(.system(size: 18, weight: .heavy))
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
                    .font(.system(size: 23, weight: .bold))
                    .foregroundColor(theme.c.ink)
                    .frame(width: 40, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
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
            .buttonStyle(.plain)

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
            .buttonStyle(.plain)

            Button {
                player.togglePlay()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: compact ? 20 : 26, weight: .bold))
                    .foregroundColor(theme.c.ink)
                    .frame(width: compact ? 52 : 64, height: compact ? 52 : 64)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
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
            .buttonStyle(.plain)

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
            .buttonStyle(.plain)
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
            .buttonStyle(.plain)
            .glassPill(radius: 16, interactive: true)

            Button {
                toggleText()
            } label: {
                ZStack {
                    if showText && lyricStatus == .available {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Color(red: 0.86, green: 0.58, blue: 0.36).opacity(0.55))
                    }
                    Text("T")
                        .font(.system(size: 22, weight: .heavy))
                        .italic()
                        .foregroundColor(lyricStatus == .available ? theme.c.ink : theme.c.muted.opacity(0.6))
                }
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .glassPill(radius: 16, interactive: lyricStatus == .available)
            .disabled(lyricStatus != .available)

            Button {
                if let url = URL(string: "https://muzarbig.ru") {
                    UIApplication.shared.open(url)
                }
            } label: {
                Image(systemName: "play.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(theme.c.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .glassPill(radius: 16, interactive: true)
        }
    }

    private func toggleText() {
        guard lyricStatus == .available else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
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
    private func lyricsOverlay(_ track: Track) -> some View {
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
            .background(Color(red: 0.40, green: 0.40, blue: 0.42).opacity(0.82))
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        } else if lyricStatus == .available {
            TimelineView(.periodic(from: Date(), by: 0.06)) { _ in
                let t = player.player.currentTime().seconds
                let idx = LyricsParser.lineIndex(lyricLines, at: t)
                let cur = (idx >= 0 && idx < lyricLines.count) ? lyricLines[idx] : nil
                let prev = idx > 0 ? lyricLines[idx - 1].text : ""
                VStack(spacing: 14) {
                    Spacer(minLength: 0)
                    Text(prev)
                        .font(.system(size: 20, weight: .heavy))
                        .foregroundColor(.white.opacity(0.55))
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                    if let cur = cur {
                        if cur.wordLevel {
                            let wi = LyricsParser.wordIndex(cur, at: t.isFinite ? max(0, t) : 0)
                            highlightedLine(cur, wi: wi)
                                .multilineTextAlignment(.center)
                        } else {
                            Text(cur.text)
                                .font(.system(size: 27, weight: .heavy))
                                .foregroundColor(.white)
                                .multilineTextAlignment(.center)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 20)
                .frame(width: side, height: side)
                .background(Color(red: 0.40, green: 0.40, blue: 0.42).opacity(0.82))
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            }
        }
    }

    private func highlightedLine(_ line: LyricLine, wi: Int) -> some View {
        var out = Text("")
        for (i, tok) in line.tokens.enumerated() {
            let piece = (i == line.tokens.count - 1 ? tok.text : tok.text + " ")
            out = out + Text(piece).foregroundColor(i <= wi ? Color.white : Color.white.opacity(0.45))
        }
        return out.font(.system(size: 27, weight: .heavy))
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
                .buttonStyle(.plain)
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
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 8) {
                        ForEach(Array(player.queue.enumerated()), id: \.offset) { _, q in
                            queueRow(q)
                        }
                    }
                    .padding(.top, 10)
                    .padding(.bottom, 16)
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
        .buttonStyle(.plain)
        .trackContextMenu(q)
    }
}
