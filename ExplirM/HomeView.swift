import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var player: PlayerManager

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                header

                if player.isLoading && player.tracks.isEmpty {
                    loadingCard
                } else if player.tracks.isEmpty {
                    emptyCard
                } else {
                    albumsSection
                    tracksSection
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            HStack(spacing: 10) {
                Text("EM")
                    .font(.system(size: 21, weight: .heavy))
                    .italic()
                    .foregroundColor(Theme.ink)
                    .frame(width: 50, height: 40)
                Text("7.77.41")
                    .font(.system(size: 13, weight: .heavy))
                    .italic()
                    .foregroundColor(Theme.ink)
                    .padding(.horizontal, 10)
                    .frame(height: 26)
                    .background(
                        Capsule()
                            .fill(Color.white)
                            .overlay(Capsule().stroke(Theme.line.opacity(0.8), lineWidth: 1.2))
                    )
                Spacer()
            }
            .padding(.horizontal, 12)
            .frame(height: 52)
            .glassCard(radius: 26)

            Image(systemName: "gearshape")
                .font(.system(size: 19, weight: .semibold))
                .foregroundColor(Theme.green)
                .frame(width: 48, height: 48)
                .glassCard(radius: 24)
        }
    }

    private var loadingCard: some View {
        HStack(spacing: 10) {
            ProgressView()
            Text("Загрузка библиотеки…")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(Theme.muted)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 18)
    }

    private var emptyCard: some View {
        Text(player.errorText ?? "Пока нет треков")
            .font(.system(size: 14, weight: .semibold))
            .foregroundColor(Theme.muted)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 18)
    }

    @ViewBuilder
    private var albumsSection: some View {
        if !player.albums.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Альбомы")
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundColor(Theme.ink)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(Array(player.albums.prefix(12))) { album in
                            albumCard(album)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private func albumCard(_ album: Album) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            CoverView(url: APIClient.coverURL(album.cover_url), size: 126, radius: 16)
            Text(album.name)
                .font(.system(size: 13.5, weight: .bold))
                .foregroundColor(Theme.ink)
                .lineLimit(1)
            Text(album.artists ?? "Исполнитель")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(Theme.muted)
                .lineLimit(1)
        }
        .frame(width: 126, alignment: .leading)
    }

    private var tracksSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Треки")
                .font(.system(size: 17, weight: .heavy))
                .foregroundColor(Theme.ink)
            LazyVStack(spacing: 8) {
                ForEach(Array(player.tracks.prefix(30))) { track in
                    TrackRowView(
                        track: track,
                        isCurrent: player.current?.id == track.id,
                        isPlaying: player.isPlaying && player.current?.id == track.id,
                        isLiked: player.isLiked(track.id),
                        onTap: { player.play(track) },
                        onLike: { player.toggleLike(track.id) }
                    )
                }
            }
        }
    }
}
