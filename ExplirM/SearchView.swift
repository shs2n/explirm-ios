import SwiftUI

struct SearchView: View {
    @EnvironmentObject private var player: PlayerManager
    @State private var query = ""

    private var filtered: [Track] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty { return player.tracks }
        return player.tracks.filter { track in
            track.title.localizedCaseInsensitiveContains(q)
                || track.artist.localizedCaseInsensitiveContains(q)
                || track.albumName.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Theme.muted)
                TextField("Поиск треков и исполнителей", text: $query)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.ink)
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(Theme.muted)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .frame(height: 48)
            .glassCard(radius: 24)
            .padding(.horizontal, 14)
            .padding(.top, 8)

            if filtered.isEmpty {
                Spacer()
                Text("Ничего не найдено")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.muted)
                Spacer()
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 8) {
                        ForEach(filtered) { track in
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
                    .padding(.horizontal, 14)
                    .padding(.bottom, 12)
                }
            }
        }
    }
}
