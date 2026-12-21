import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case home
    case search
    case playlists
    case profile

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Главная"
        case .search: return "Поиск"
        case .playlists: return "Плейлисты"
        case .profile: return "Я"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house"
        case .search: return "magnifyingglass"
        case .playlists: return "square.stack"
        case .profile: return "person"
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var player: PlayerManager
    @State private var tab: AppTab = .home
    @State private var showFullPlayer = false

    var body: some View {
        ZStack {
            Theme.background
            VStack(spacing: 0) {
                Group {
                    switch tab {
                    case .home:
                        HomeView()
                    case .search:
                        SearchView()
                    case .playlists:
                        PlaylistsView()
                    case .profile:
                        ProfileView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if player.current != nil {
                    MiniPlayerBar(onTap: { showFullPlayer = true })
                        .padding(.horizontal, 12)
                        .padding(.bottom, 8)
                }

                TabBarView(tab: $tab)
            }
        }
        .task {
            await player.load()
        }
        .fullScreenCover(isPresented: $showFullPlayer) {
            FullPlayerView()
                .environmentObject(player)
        }
        .preferredColorScheme(.light)
    }
}

struct TabBarView: View {
    @Binding var tab: AppTab

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { item in
                Button {
                    tab = item
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: item.icon)
                            .font(.system(size: 19, weight: tab == item ? .semibold : .regular))
                        Text(item.title)
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundColor(tab == item ? Theme.green : Theme.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(
                    LinearGradient(
                        gradient: Gradient(colors: [Color.white, Color(red: 0.97, green: 0.97, blue: 0.98)]),
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .stroke(Theme.line.opacity(0.8), lineWidth: 1.2)
                )
                .shadow(color: Color.black.opacity(0.10), radius: 10, x: 0, y: 4)
        )
        .padding(.horizontal, 14)
        .padding(.bottom, 6)
    }
}
