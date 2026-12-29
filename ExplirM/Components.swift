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
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(tag.borderColor, lineWidth: 1.2)
            )
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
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
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(
                    LinearGradient(
                        gradient: Gradient(colors: [theme.c.coverBlue, theme.c.coverBlueDark]),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Text("EM")
                .font(.system(size: max(10, size * 0.28), weight: .heavy))
                .italic()
                .foregroundColor(Color.white.opacity(0.92))
            if let url = url {
                AsyncImage(url: url) { phase in
                    if case .success(let image) = phase {
                        image
                            .resizable()
                            .scaledToFill()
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
                .stroke(Color(red: 0.15, green: 0.29, blue: 0.56).opacity(0.75), lineWidth: 1.2)
        )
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
            Image(systemName: isLiked ? "star.fill" : "star")
                .font(.system(size: size, weight: .semibold))
                .foregroundColor(isLiked ? theme.c.ink : theme.c.muted.opacity(0.8))
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Строка трека

struct TrackRowView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var library: LibraryStore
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

            if let onLike = onLike {
                StarButton(isLiked: isLiked, size: 18, action: onLike)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .glassCard(radius: 18)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(isCurrent ? theme.c.green.opacity(0.7) : Color.clear, lineWidth: 1.5)
        )
        .contextMenu {
            if let onLike = onLike {
                Button {
                    onLike()
                } label: {
                    Label(isLiked ? "Убрать из избранного" : "В избранное", systemImage: isLiked ? "star.slash" : "star")
                }
            }
            if let onDislike = onDislike {
                Button {
                    onDislike()
                } label: {
                    Label(isDisliked ? "Убрать из дизлайков" : "Не нравится", systemImage: "hand.thumbsdown")
                }
            }
            if let onAddToPlaylist = onAddToPlaylist {
                Button {
                    onAddToPlaylist()
                } label: {
                    Label("В плейлист…", systemImage: "text.badge.plus")
                }
            }
            if let onRemove = onRemove {
                Button(role: .destructive) {
                    onRemove()
                } label: {
                    Label("Убрать", systemImage: "trash")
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
        }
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
        if let dragging = draggingFraction {
            return CGFloat(max(0, min(1, dragging)))
        }
        guard duration > 0 else { return 0 }
        return CGFloat(max(0, min(1, current / duration)))
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let barHeight: CGFloat = 10
            let filled = max(0, min(width, width * fraction))
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(theme.c.muted.opacity(0.25))
                    .frame(height: barHeight)
                Capsule()
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [theme.c.greenLight, theme.c.green]),
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: filled, height: barHeight)
                Circle()
                    .fill(Color.white)
                    .overlay(Circle().stroke(theme.c.green, lineWidth: 2))
                    .frame(width: 18, height: 18)
                    .shadow(color: Color.black.opacity(0.2), radius: 2, x: 0, y: 1)
                    .offset(x: filled - 9)
            }
            .frame(width: width, height: 24)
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
                        if duration > 0 {
                            onSeek(position * duration)
                        }
                    }
            )
        }
        .frame(height: 24)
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
        HStack(spacing: 10) {
            ProgressView()
            Text(text)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(theme.c.muted)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 18)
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
