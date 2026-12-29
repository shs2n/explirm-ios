import SwiftUI

// MARK: - TAQ

extension TAQTag {
    var borderColor: Color {
        switch self {
        case .ac, .r: return Color(red: 0.12, green: 0.22, blue: 0.53)
        case .warn: return Color(red: 0.54, green: 0.35, blue: 0.04)
        case .clear: return Color(red: 0.14, green: 0.35, blue: 0.30)
        case .e: return Color(red: 0.56, green: 0.14, blue: 0.19)
        }
    }

    var textColor: Color {
        switch self {
        case .ac, .r: return Color(red: 0.09, green: 0.16, blue: 0.42)
        case .warn: return Color(red: 0.48, green: 0.30, blue: 0.0)
        case .clear: return Color(red: 0.09, green: 0.28, blue: 0.24)
        case .e: return Color(red: 0.48, green: 0.11, blue: 0.15)
        }
    }

    var bgColor: Color {
        switch self {
        case .ac, .r: return Color.white
        case .warn: return Color(red: 1.0, green: 0.97, blue: 0.90)
        case .clear: return Color(red: 0.95, green: 0.99, blue: 0.97)
        case .e: return Color(red: 1.0, green: 0.95, blue: 0.96)
        }
    }
}

struct TAQBadge: View {
    let tag: TAQTag

    var body: some View {
        Text(tag.label)
            .font(.system(size: 10, weight: .heavy))
            .foregroundColor(tag.textColor)
            .padding(.horizontal, 4)
            .frame(minWidth: 20, minHeight: 16)
            .background(tag.bgColor)
            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(tag.borderColor, lineWidth: 1.2))
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
    }
}

// MARK: - Skeleton

struct SkeletonView: View {
    @EnvironmentObject private var theme: ThemeStore
    var radius: CGFloat = 10
    @State private var phase: CGFloat = -1.2

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(theme.c.muted.opacity(theme.c.isDark ? 0.22 : 0.16))
            .overlay(
                GeometryReader { geo in
                    LinearGradient(
                        colors: [Color.clear, Color.white.opacity(theme.c.isDark ? 0.14 : 0.6), Color.clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: max(40, geo.size.width * 0.6))
                    .offset(x: phase * geo.size.width)
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .onAppear {
                guard theme.animations else { return }
                withAnimation(.linear(duration: 1.15).repeatForever(autoreverses: false)) {
                    phase = 1.6
                }
            }
            .onChange(of: theme.animations) { on in
                if on {
                    phase = -1.2
                    withAnimation(.linear(duration: 1.15).repeatForever(autoreverses: false)) {
                        phase = 1.6
                    }
                }
            }
    }
}

struct SkeletonList: View {
    @EnvironmentObject private var theme: ThemeStore
    var count: Int = 4

    var body: some View {
        VStack(spacing: 8) {
            ForEach(0..<count, id: \.self) { _ in
                HStack(spacing: 10) {
                    SkeletonView(radius: 12).frame(width: 50, height: 50)
                    VStack(alignment: .leading, spacing: 6) {
                        SkeletonView(radius: 4).frame(height: 12).frame(maxWidth: 180)
                        SkeletonView(radius: 4).frame(height: 10).frame(maxWidth: 110)
                    }
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .glassCard(radius: 18)
            }
        }
    }
}

// MARK: - Обложка

struct CoverView: View {
    @EnvironmentObject private var theme: ThemeStore
    let url: URL?
    var size: CGFloat = 52
    var radius: CGFloat = 12

    var body: some View {
        ZStack {
            if let url = url {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    case .failure:
                        placeholder
                    case .empty:
                        SkeletonView(radius: radius)
                    @unknown default:
                        placeholder
                    }
                }
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    private var placeholder: some View {
        ZStack {
            LinearGradient(
                gradient: Gradient(colors: [theme.c.coverBlue, theme.c.coverBlueDark]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Text("EM")
                .font(.system(size: max(10, size * 0.28), weight: .heavy))
                .italic()
                .foregroundColor(Color.white.opacity(0.92))
        }
    }
}

// MARK: - Кнопка лайка

struct StarButton: View {
    @EnvironmentObject private var theme: ThemeStore
    let isLiked: Bool
    var size: CGFloat = 20
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isLiked ? "heart.fill" : "heart")
                .font(.system(size: size, weight: .semibold))
                .foregroundColor(isLiked ? theme.c.ink : theme.c.muted.opacity(0.85))
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Контекстное меню трека (работает везде)

struct TrackContextMenuModifier: ViewModifier {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerManager
    let track: Track

    func body(content: Content) -> some View {
        content.contextMenu {
            Button {
                Task { await session.toggleFavorite(track.id, track: track) }
            } label: {
                Label(session.isFavorite(track.id) ? "Убрать из избранного" : "Добавить в избранное", systemImage: session.isFavorite(track.id) ? "heart.slash" : "heart")
            }
            Button {
                Task { await session.toggleDislike(track.id, track: track) }
            } label: {
                Label(session.isDisliked(track.id) ? "Убрать из дизлайков" : "Не нравится", systemImage: "hand.thumbsdown")
            }
            Button {
                NotificationCenter.default.post(name: .presentAddToPlaylist, object: track)
            } label: {
                Label("Добавить в плейлист", systemImage: "text.badge.plus")
            }
            if theme.menuAddQueue {
                Button {
                    player.addToQueue(track)
                } label: {
                    Label("Добавить в очередь", systemImage: "text.line.last.and.arrowtriangle.forward")
                }
            }
            if theme.menuPlayAfter {
                Button {
                    player.playAfterCurrent(track)
                } label: {
                    Label("Проиграть после текущего", systemImage: "play.circle")
                }
            }
            if library.isDownloaded(track.id) {
                Button(role: .destructive) {
                    library.removeDownload(track.id)
                } label: {
                    Label("Удалить загрузку", systemImage: "arrow.down.circle.fill")
                }
            } else {
                Button {
                    Task { _ = await library.download(track) }
                } label: {
                    Label("Скачать", systemImage: "arrow.down.circle")
                }
            }
            if theme.menuShare {
                ShareLink(item: "\(track.title) — \(track.artist)") {
                    Label("Поделиться", systemImage: "square.and.arrow.up")
                }
            }
        }
    }
}

extension View {
    func trackContextMenu(_ track: Track) -> some View {
        modifier(TrackContextMenuModifier(track: track))
    }
}

// MARK: - Строка трека

struct TrackRowView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var player: PlayerManager
    let track: Track
    var isCurrent: Bool = false
    var isPlaying: Bool = false
    var isLiked: Bool = false
    var isDisliked: Bool = false
    var onTap: () -> Void
    var onLike: (() -> Void)? = nil
    var onDislike: (() -> Void)? = nil
    var onAddToPlaylist: (() -> Void)? = nil
    var onRemove: (() -> Void)? = nil

    private var liked: Bool { session.isFavorite(track.id) }
    private var isCur: Bool { isCurrent || player.current?.id == track.id }

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onTap) {
                HStack(spacing: 10) {
                    CoverView(url: APIClient.coverURL(track.cover), size: 50, radius: 12)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text(track.title)
                                .font(.system(size: 14.5, weight: .bold))
                                .foregroundColor(theme.c.ink)
                                .lineLimit(1)
                            if let tag = TAQTag.normalize(track.taq) {
                                TAQBadge(tag: tag)
                            }
                        }
                        Text(track.artist)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(theme.c.muted)
                            .lineLimit(1)
                        if theme.devShowID {
                            Text(track.id)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(theme.c.muted.opacity(0.8))
                        }
                        if theme.devShowState && isCur {
                            Text(player.stateDescription)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(player.errorMessage == nil ? theme.c.green : Color.red)
                                .lineLimit(2)
                        }
                    }
                    Spacer(minLength: 4)
                    Text(formatTime(track.durationValue))
                        .font(.system(size: 12, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(theme.c.muted)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                if let onLike = onLike { onLike() } else { Task { await session.toggleFavorite(track.id, track: track) } }
            } label: {
                Image(systemName: liked ? "heart.fill" : "heart")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(liked ? theme.c.ink : theme.c.muted.opacity(0.85))
                    .frame(width: 34, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .glassCard(radius: 18)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(isCur ? theme.accent.opacity(0.75) : Color.clear, lineWidth: 1.5)
        )
        .trackContextMenu(track)
    }
}

// MARK: - Прогресс-бар с перемоткой

struct PlayerProgressBar: View {
    @EnvironmentObject private var theme: ThemeStore
    let current: Double
    let duration: Double
    let onSeek: (Double) -> Void

    @State private var draggingFraction: Double?

    private var fraction: CGFloat {
        if let dragging = draggingFraction { return CGFloat(max(0, min(1, dragging))) }
        guard duration > 0 else { return 0 }
        return CGFloat(max(0, min(1, current / duration)))
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let barHeight: CGFloat = 8
            let filled = max(0, min(width, width * fraction))
            ZStack(alignment: .leading) {
                Capsule().fill(theme.c.muted.opacity(0.30)).frame(height: barHeight)
                Capsule().fill(theme.accentGradient).frame(width: filled, height: barHeight)
                Circle()
                    .fill(Color.white)
                    .overlay(Circle().stroke(theme.c.green.opacity(0.8), lineWidth: 1.5))
                    .frame(width: 16, height: 16)
                    .shadow(color: Color.black.opacity(0.18), radius: 2, x: 0, y: 1)
                    .offset(x: filled - 8)
            }
            .frame(width: width, height: 22)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let position = Double(max(0, min(1, value.location.x / max(width, 1))))
                        draggingFraction = position
                    }
                    .onEnded { value in
                        let position = Double(max(0, min(1, value.location.x / max(width, 1))))
                        draggingFraction = nil
                        if duration > 0 { onSeek(position * duration) }
                    }
            )
        }
        .frame(height: 22)
    }
}

// MARK: - Заголовок секции

struct SectionHeader: View {
    @EnvironmentObject private var theme: ThemeStore
    let title: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 16, weight: .heavy))
                .foregroundColor(theme.c.ink)
            Spacer()
            if let actionTitle = actionTitle, let action = action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundColor(theme.c.blue)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Пустые состояния

struct EmptyCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 14, weight: .semibold))
            .foregroundColor(theme.c.muted)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 18)
    }
}

struct LoadingCard: View {
    @EnvironmentObject private var theme: ThemeStore
    var text: String = "Загрузка…"

    var body: some View {
        SkeletonList(count: 3)
    }
}

// MARK: - Карточка альбома (горизонтальная)

struct AlbumCardView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var library: LibraryStore
    let album: Album

    var body: some View {
        HStack(spacing: 12) {
            CoverView(url: APIClient.coverURL(album.cover_url), size: 70, radius: 14)
            VStack(alignment: .leading, spacing: 3) {
                Text(album.name)
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                    .lineLimit(1)
                Text((album.artists?.isEmpty == false ? album.artists! : "Исполнитель"))
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                    .lineLimit(1)
                Text("Треков: \(library.albumCount(for: album))")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                    .padding(.top, 4)
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, 8)
        .padding(.trailing, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 18)
    }
}
