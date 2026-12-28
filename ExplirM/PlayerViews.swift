import SwiftUI

// MARK: - Мини-плеер

struct MiniPlayerBar: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var player: PlayerManager
    let onTap: () -> Void

    var body: some View {
        if let track = player.current {
            let progress: CGFloat = CGFloat(player.progress)
            HStack(spacing: 8) {
                Button(action: onTap) {
                    HStack(spacing: 10) {
                        CoverView(url: APIClient.coverURL(track.cover), size: 42, radius: 10)
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(spacing: 5) {
                                Text(track.title)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(theme.c.ink)
                                    .lineLimit(1)
                                if let tag = TAQTag.normalize(track.taq) {
                                    TAQBadge(tag: tag)
                                }
                            }
                            Text(track.artist)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(theme.c.muted)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        Text(formatTime(player.currentTime > 0 ? player.currentTime : track.durationValue))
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
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(theme.c.ink)
                        .frame(width: 42, height: 42)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .glassPill(radius: 21)

                StarButton(isLiked: session.isFavorite(track.id), size: 18) {
                    Task { await session.toggleFavorite(track.id) }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .glassPill(radius: 30)
            .overlay(alignment: .bottom) {
                GeometryReader { geo in
                    ZStack(alignment: .bottomLeading) {
                        Rectangle().fill(Color.clear)
                        Capsule()
                            .fill(theme.c.green)
                            .frame(width: max(0, geo.size.width * progress), height: 2)
                            .padding(.leading, 16)
                            .padding(.bottom, 4)
                    }
                }
                .frame(height: 8)
                .allowsHitTesting(false)
            }
        }
    }
}

// MARK: - Полноэкранный плеер

struct FullPlayerView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerManager
    @Environment(\.dismiss) private var dismiss

    @State private var showQueue = false

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 0) {
                topBar

                if let track = player.current {
                    Spacer(minLength: 8)

                    CoverView(url: APIClient.coverURL(track.cover), size: 250, radius: 28)
                        .shadow(color: Color.black.opacity(0.18), radius: 16, x: 0, y: 10)
                        .padding(.horizontal, 24)

                    Spacer(minLength: 12)

                    infoBlock(track)

                    Spacer(minLength: 10)

                    progressBlock

                    controlsBlock

                    modesBlock

                    if let err = player.errorMessage {
                        Text(err)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Color(red: 0.75, green: 0.18, blue: 0.18))
                            .padding(.top, 4)
                    }

                    Spacer(minLength: 8)
                } else {
                    Spacer()
                    Text("Ничего не играет")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(theme.c.muted)
                    Spacer()
                }
            }
        }
        .preferredColorScheme(theme.colorScheme)
        .sheet(isPresented: $showQueue) {
            QueueSheet()
                .environmentObject(theme)
                .environmentObject(session)
                .environmentObject(player)
        }
    }

    private var topBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundColor(theme.c.ink)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer()

            Text("Сейчас играет")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(theme.c.ink)

            Spacer()

            Button {
                showQueue = true
            } label: {
                Image(systemName: "list.bullet")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(theme.c.green)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
    }

    private func infoBlock(_ track: Track) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    Text(track.title)
                        .font(.system(size: 22, weight: .heavy))
                        .foregroundColor(theme.c.ink)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                    if let tag = TAQTag.normalize(track.taq) {
                        TAQBadge(tag: tag)
                    }
                }
                Text(track.artist)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(theme.c.muted)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)

            StarButton(isLiked: session.isFavorite(track.id), size: 22) {
                Task { await session.toggleFavorite(track.id) }
            }
        }
        .padding(.horizontal, 24)
    }

    private var progressBlock: some View {
        VStack(spacing: 6) {
            PlayerProgressBar(current: player.currentTime, duration: player.duration) { seconds in
                player.seek(to: seconds)
            }
            HStack {
                Text(formatTime(player.currentTime))
                Spacer()
                Text(formatTime(player.duration))
            }
            .font(.system(size: 13, weight: .semibold))
            .monospacedDigit()
            .foregroundColor(theme.c.ink)
        }
        .padding(.horizontal, 26)
    }

    private var controlsBlock: some View {
        HStack(spacing: 26) {
            if let track = player.current {
                Button {
                    Task { await session.toggleDislike(track.id) }
                } label: {
                    Image(systemName: "hand.thumbsdown")
                        .font(.system(size: 21, weight: .semibold))
                        .foregroundColor(session.isDisliked(track.id) ? theme.c.blue : theme.c.muted)
                        .frame(width: 46, height: 46)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            Button {
                player.previous()
            } label: {
                Image(systemName: "backward.end.fill")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundColor(theme.c.ink)
                    .frame(width: 50, height: 50)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                player.togglePlay()
            } label: {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                gradient: Gradient(colors: [theme.c.cardTop, theme.c.cardBottom]),
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 74, height: 74)
                        .overlay(Circle().stroke(theme.c.green.opacity(0.7), lineWidth: 2))
                        .shadow(color: Color.black.opacity(0.14), radius: 10, x: 0, y: 5)
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 29, weight: .bold))
                        .foregroundColor(theme.c.ink)
                }
            }
            .buttonStyle(.plain)

            Button {
                player.next()
            } label: {
                Image(systemName: "forward.end.fill")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundColor(theme.c.ink)
                    .frame(width: 50, height: 50)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                showQueue = true
            } label: {
                Image(systemName: "text.line.first.and.arrowtriangle.forward")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundColor(theme.c.muted)
                    .frame(width: 46, height: 46)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 12)
    }

    private var modesBlock: some View {
        HStack(spacing: 30) {
            Button {
                player.shuffleEnabled.toggle()
            } label: {
                Image(systemName: "shuffle")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(player.shuffleEnabled ? theme.c.green : theme.c.muted)
                    .frame(width: 44, height: 44)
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
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(player.repeatMode == .off ? theme.c.muted : theme.c.green)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                showQueue = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "music.note.list")
                    Text("Очередь")
                        .font(.system(size: 13, weight: .bold))
                }
                .foregroundColor(theme.c.muted)
                .frame(height: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 6)
        .padding(.bottom, 10)
    }
}

// MARK: - Очередь

struct QueueSheet: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var player: PlayerManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            AppBackground()
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Очередь · \(player.queue.count)")
                        .font(.system(size: 20, weight: .heavy))
                        .foregroundColor(theme.c.ink)
                    Spacer()
                    Button("Закрыть") { dismiss() }
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(theme.c.blue)
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)

                if player.queue.isEmpty {
                    EmptyCard(text: "Очередь пуста")
                        .padding(.horizontal, 16)
                } else {
                    ScrollView(showsIndicators: false) {
                        LazyVStack(spacing: 8) {
                            ForEach(Array(player.queue.enumerated()), id: \.element.id) { index, track in
                                Button {
                                    player.play(track, in: player.queue)
                                    dismiss()
                                } label: {
                                    HStack(spacing: 10) {
                                        if player.current?.id == track.id {
                                            Image(systemName: player.isPlaying ? "waveform" : "play.fill")
                                                .font(.system(size: 14, weight: .bold))
                                                .foregroundColor(theme.c.green)
                                                .frame(width: 22)
                                        } else {
                                            Text("\(index + 1)")
                                                .font(.system(size: 13, weight: .bold))
                                                .foregroundColor(theme.c.muted)
                                                .frame(width: 22)
                                        }
                                        CoverView(url: APIClient.coverURL(track.cover), size: 42, radius: 10)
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
                                        Text(formatTime(track.durationValue))
                                            .font(.system(size: 12, weight: .bold))
                                            .monospacedDigit()
                                            .foregroundColor(theme.c.muted)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 8)
                                    .glassCard(radius: 16)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 16)
                    }
                }
            }
        }
        .preferredColorScheme(theme.colorScheme)
    }
}
