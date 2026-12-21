import SwiftUI

struct MiniPlayerBar: View {
    @EnvironmentObject private var player: PlayerManager
    let onTap: () -> Void

    var body: some View {
        if let track = player.current {
            let progress: CGFloat = player.duration > 0
                ? CGFloat(max(0, min(1, player.currentTime / player.duration)))
                : 0
            HStack(spacing: 8) {
                Button(action: onTap) {
                    HStack(spacing: 10) {
                        CoverView(url: APIClient.coverURL(track.cover), size: 42, radius: 10)
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(spacing: 5) {
                                Text(track.title)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(Theme.ink)
                                    .lineLimit(1)
                                if let tag = TAQTag.normalize(track.taq) {
                                    TAQBadge(tag: tag)
                                }
                            }
                            Text(track.artist)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Theme.muted)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                }
                .buttonStyle(.plain)

                Button {
                    player.togglePlay()
                } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(Theme.ink)
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                StarButton(isLiked: player.isLiked(track.id), size: 18) {
                    player.toggleLike(track.id)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .glassCard(radius: 22)
            .overlay(alignment: .bottom) {
                GeometryReader { geo in
                    ZStack(alignment: .bottomLeading) {
                        Rectangle().fill(Color.clear)
                        Capsule()
                            .fill(Theme.green)
                            .frame(width: max(0, geo.size.width * progress), height: 2)
                            .padding(.leading, 14)
                            .padding(.bottom, 3)
                    }
                }
                .frame(height: 8)
                .allowsHitTesting(false)
            }
        }
    }
}

struct FullPlayerView: View {
    @EnvironmentObject private var player: PlayerManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Theme.background
            VStack(spacing: 0) {
                HStack {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 19, weight: .bold))
                            .foregroundColor(Theme.ink)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    Text("Сейчас играет")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(Theme.ink)
                    Spacer()
                    Color.clear.frame(width: 44, height: 44)
                }
                .padding(.horizontal, 12)
                .padding(.top, 4)

                if let track = player.current {
                    Spacer(minLength: 8)

                    CoverView(url: APIClient.coverURL(track.cover), size: 250, radius: 28)
                        .shadow(color: Color.black.opacity(0.18), radius: 16, x: 0, y: 10)
                        .padding(.horizontal, 24)

                    Spacer(minLength: 12)

                    VStack(spacing: 6) {
                        HStack(spacing: 8) {
                            Text(track.title)
                                .font(.system(size: 22, weight: .heavy))
                                .foregroundColor(Theme.ink)
                                .lineLimit(2)
                                .multilineTextAlignment(.center)
                            if let tag = TAQTag.normalize(track.taq) {
                                TAQBadge(tag: tag)
                            }
                        }
                        Text(track.artist)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(Theme.muted)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 24)

                    Spacer(minLength: 10)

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
                        .foregroundColor(Theme.ink)
                    }
                    .padding(.horizontal, 26)

                    HStack(spacing: 34) {
                        Button {
                            player.previous()
                        } label: {
                            Image(systemName: "backward.end.fill")
                                .font(.system(size: 26, weight: .semibold))
                                .foregroundColor(Theme.ink)
                                .frame(width: 54, height: 54)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        Button {
                            player.togglePlay()
                        } label: {
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 30, weight: .bold))
                                .foregroundColor(Theme.ink)
                                .frame(width: 74, height: 74)
                                .background(
                                    Circle()
                                        .fill(
                                            LinearGradient(
                                                gradient: Gradient(colors: [Color.white, Color(white: 0.95)]),
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                )
                                .overlay(Circle().stroke(Theme.green.opacity(0.7), lineWidth: 2))
                                .shadow(color: Color.black.opacity(0.14), radius: 10, x: 0, y: 5)
                        }
                        .buttonStyle(.plain)

                        Button {
                            player.next()
                        } label: {
                            Image(systemName: "forward.end.fill")
                                .font(.system(size: 26, weight: .semibold))
                                .foregroundColor(Theme.ink)
                                .frame(width: 54, height: 54)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 8)

                    HStack(spacing: 16) {
                        StarButton(isLiked: player.isLiked(track.id), size: 22) {
                            player.toggleLike(track.id)
                        }
                        Text(track.albumName)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.muted)
                            .lineLimit(1)
                    }
                    .padding(.top, 10)
                    .padding(.bottom, 16)
                } else {
                    Spacer()
                    Text("Ничего не играет")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(Theme.muted)
                    Spacer()
                }
            }
        }
        .preferredColorScheme(.light)
    }
}
