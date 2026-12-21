import SwiftUI

struct PlaylistsView: View {
    @EnvironmentObject private var player: PlayerManager

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Плейлисты")
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundColor(Theme.ink)
                    .padding(.top, 8)

                if player.likedTracks.isEmpty {
                    Text("Пока нет любимых треков. Отмечайте звёздочкой — они появятся здесь.")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Theme.muted)
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassCard(radius: 18)
                } else {
                    Text("Избранное · \(player.likedTracks.count)")
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundColor(Theme.ink)
                    LazyVStack(spacing: 8) {
                        ForEach(player.likedTracks) { track in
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

                Text("Пользовательские плейлисты и синхронизация с аккаунтом — в следующих обновлениях.")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.muted)
                    .padding(.top, 4)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 12)
        }
    }
}
