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

enum Route: Hashable {
    case album(String)
    case artist(String)
    case playlist(Int)
    case favorites
    case dislikes
    case account
    case allAlbums
    case allSingles
}

struct RootView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerManager

    @State private var tab: AppTab = .home
    @State private var path: [Route] = []
    @State private var showFullPlayer = false
    @State private var showSettings = false
    @State private var didBootstrap = false

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 0) {
                TopBar(
                    canGoBack: !path.isEmpty,
                    onBack: {
                        if !path.isEmpty { path.removeLast() }
                    },
                    onSettings: { showSettings = true }
                )

                NavigationStack(path: $path) {
                    tabContent
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .navigationDestination(for: Route.self) { route in
                            RouteView(route: route)
                        }
                        .toolbar(.hidden, for: .navigationBar)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if player.current != nil {
                    MiniPlayerBar(onTap: { showFullPlayer = true })
                        .padding(.horizontal, 12)
                        .padding(.bottom, 8)
                }

                TabBarView(tab: $tab) { newTab in
                    tab = newTab
                    path = []
                }
            }
            .overlay(alignment: .top) {
                if let toast = session.toast {
                    Text(toast)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(theme.c.ink)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .glassPill(radius: 22)
                        .padding(.top, 10)
                        .transition(.opacity)
                }
            }
        }
        .task {
            if !didBootstrap {
                didBootstrap = true
                await library.load()
                await session.bootstrap()
                let tracks = library.tracks
                await MainActor.run {
                    player.restoreLastPlayed(from: tracks)
                }
            }
        }
        .onChange(of: player.isPlaying) { playing in
            if playing, let track = player.current {
                Task { await session.recordPlay(track) }
            }
        }
        .onChange(of: player.current?.id) { _ in
            if player.hasPlayed, let track = player.current {
                Task { await session.recordPlay(track) }
            }
        }
        .fullScreenCover(isPresented: $showFullPlayer) {
            FullPlayerView()
                .environmentObject(theme)
                .environmentObject(session)
                .environmentObject(library)
                .environmentObject(player)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .environmentObject(theme)
                .environmentObject(session)
                .environmentObject(library)
                .environmentObject(player)
        }
    }

    @ViewBuilder
    private var tabContent: some View {
        switch tab {
        case .home:
            HomeView(path: $path)
        case .search:
            SearchView(path: $path)
        case .playlists:
            PlaylistsView(path: $path)
        case .profile:
            ProfileView(path: $path)
        }
    }
}

// MARK: - Верхняя панель

struct TopBar: View {
    @EnvironmentObject private var theme: ThemeStore
    let canGoBack: Bool
    let onBack: () -> Void
    let onSettings: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            if canGoBack {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(theme.c.ink)
                        .frame(width: 48, height: 48)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .glassPill(radius: 24)
            }

            HStack(spacing: 10) {
                Text("EM")
                    .font(.system(size: 21, weight: .heavy))
                    .italic()
                    .foregroundColor(theme.c.ink)
                Text("7.77.41")
                    .font(.system(size: 13, weight: .heavy))
                    .italic()
                    .foregroundColor(theme.c.ink)
                    .padding(.horizontal, 10)
                    .frame(height: 26)
                    .background(
                        Capsule()
                            .fill(theme.c.cardTop)
                            .overlay(Capsule().stroke(theme.c.line, lineWidth: 1))
                    )
                Spacer()
            }
            .padding(.horizontal, 14)
            .frame(height: 54)
            .glassPill(radius: 27)

            Button(action: onSettings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundColor(theme.c.green)
                    .frame(width: 54, height: 54)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .glassPill(radius: 27)
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .padding(.bottom, 4)
    }
}

// MARK: - Нижняя навигация

struct TabBarView: View {
    @EnvironmentObject private var theme: ThemeStore
    @Binding var tab: AppTab
    let onSelect: (AppTab) -> Void

    var body: some View {
        HStack(spacing: 2) {
            ForEach(AppTab.allCases) { item in
                Button {
                    onSelect(item)
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.icon)
                            .font(.system(size: 20, weight: tab == item ? .semibold : .regular))
                            .foregroundColor(theme.c.green)
                        Text(item.title)
                            .font(.system(size: 11, weight: tab == item ? .bold : .medium))
                            .foregroundColor(theme.c.ink)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(
                        Group {
                            if tab == item {
                                RoundedRectangle(cornerRadius: 30, style: .continuous)
                                    .fill(theme.c.cardTop.opacity(0.78))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 30, style: .continuous)
                                            .stroke(theme.c.line, lineWidth: 1)
                                    )
                                    .shadow(color: Color.black.opacity(0.08), radius: 5, x: 0, y: 2)
                            }
                        }
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .glassPill(radius: 36)
        .padding(.horizontal, 12)
        .padding(.bottom, 6)
    }
}
