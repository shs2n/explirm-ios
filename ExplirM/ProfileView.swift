import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var player: PlayerManager

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Я")
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundColor(Theme.ink)
                    .padding(.top, 8)

                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    gradient: Gradient(colors: [Theme.coverBlue, Theme.coverBlueDark]),
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        Text("EM")
                            .font(.system(size: 22, weight: .heavy))
                            .italic()
                            .foregroundColor(.white)
                    }
                    .frame(width: 64, height: 64)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Гость")
                            .font(.system(size: 18, weight: .heavy))
                            .foregroundColor(Theme.ink)
                        Text("Локальный профиль")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.muted)
                    }
                    Spacer()
                }
                .padding(14)
                .glassCard(radius: 20)

                HStack(spacing: 10) {
                    statCard(value: "\(player.tracks.count)", title: "Треков")
                    statCard(value: "\(player.liked.count)", title: "В избранном")
                    statCard(value: "\(player.albums.count)", title: "Альбомов")
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("ExplirM iOS")
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundColor(Theme.ink)
                    Text("Версия 7.77.41 · SwiftUI-клиент")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.muted)
                    Text("Данные: m.explir.ru")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.muted)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(radius: 20)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 12)
        }
    }

    private func statCard(value: String, title: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 20, weight: .heavy))
                .foregroundColor(Theme.ink)
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(Theme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .glassCard(radius: 16)
    }
}
