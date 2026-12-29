import SwiftUI
import UIKit
import Combine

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
    case accountMenu
    case accountSettings
    case auth(Bool)
    case allAlbums
    case allSingles
    case settings(SettingsPage)
    case packageInfo
    case updateDetails(UpdateInfo)
}

struct RootView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerManager

    @State private var tab: AppTab = .home
    @State private var paths: [AppTab: [Route]] = [:]
    @State private var didBootstrap = false
    @State private var playlistTarget: Track?
    @State private var showFullPlayer = false

    var body: some View {
        ZStack {
            AppBackground()
            TabView(selection: $tab) {
                tabRoot(.home) { path in HomeView(path: path) }
                tabRoot(.search) { path in SearchView(path: path) }
                tabRoot(.playlists) { path in PlaylistsView(path: path) }
                tabRoot(.profile) { path in ProfileView(path: path) }
            }
            .tint(theme.accent)
        }
        .overlay(alignment: .top) {
            topNotifications
        }
        .sheet(item: $playlistTarget) { track in
            AddToPlaylistView(track: track)
                .environmentObject(theme)
                .environmentObject(session)
                .environmentObject(library)
                .environmentObject(player)
        }
        .fullScreenCover(isPresented: $showFullPlayer) {
            FullPlayerView()
                .environmentObject(theme)
                .environmentObject(session)
                .environmentObject(library)
                .environmentObject(player)
        }
        .onReceive(NotificationCenter.default.publisher(for: .presentAddToPlaylist)) { note in
            if let t = note.object as? Track { playlistTarget = t }
        }
        .task { @MainActor in
            if !didBootstrap {
                didBootstrap = true
                await library.load()
                await session.bootstrap()
                player.restoreLastPlayed(from: library.tracks)
                applyAudio()
            }
        }
        .onChange(of: player.current?.id) { _ in
            if player.hasPlayed, let track = player.current {
                Task { await session.recordPlay(track) }
            }
        }
        .onChange(of: theme.bass) { _ in applyAudio() }
        .onChange(of: theme.playbackMono) { _ in applyAudio() }
        .onChange(of: theme.eqLow) { _ in applyAudio() }
        .onChange(of: theme.eqMidLow) { _ in applyAudio() }
        .onChange(of: theme.eqMid) { _ in applyAudio() }
        .onChange(of: theme.eqMidHigh) { _ in applyAudio() }
        .onChange(of: theme.eqHigh) { _ in applyAudio() }
    }

    private func applyAudio() {
        player.applyAudio(
            gainDB: theme.bass,
            mono: theme.playbackMono,
            bands: [theme.eqLow, theme.eqMidLow, theme.eqMid, theme.eqMidHigh, theme.eqHigh]
        )
    }

    private func bindingFor(_ t: AppTab) -> Binding<[Route]> {
        Binding(get: { paths[t] ?? [] }, set: { paths[t] = $0 })
    }

    @ViewBuilder
    private func tabRoot<Content: View>(_ item: AppTab, @ViewBuilder content: @escaping (Binding<[Route]>) -> Content) -> some View {
        let b = bindingFor(item)
        TabStack(item: item, path: b, showFullPlayer: $showFullPlayer) { content(b) }
            .tabItem { Label(item.title, systemImage: item.icon) }
            .tag(item)
    }

    @ViewBuilder
    private var topNotifications: some View {
        VStack(spacing: 8) {
            if let toast = session.toast {
                Text(toast)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(theme.c.ink)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .glassPill(radius: 22)
                    .transition(.opacity)
            }
            if library.batchActive {
                batchBanner
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .padding(.top, 72)
        .animation(.easeInOut(duration: 0.2), value: session.toast)
        .animation(.easeInOut(duration: 0.2), value: library.batchActive)
    }

    private var batchBanner: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "arrow.down.circle.fill")
                    .foregroundColor(theme.accent)
                Text("Скачивание \(library.batchDone) из \(library.batchTotal)")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                Spacer()
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.c.muted.opacity(0.25))
                    Capsule()
                        .fill(theme.accent)
                        .frame(width: max(0, geo.size.width * CGFloat(library.batchTotal > 0 ? Double(library.batchDone) / Double(library.batchTotal) : 0)))
                }
            }
            .frame(height: 4)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(width: 290)
        .glassPill(radius: 18)
    }
}

// MARK: - Корень вкладки

struct TabStack<Content: View>: View {
    let item: AppTab
    @Binding var path: [Route]
    @Binding var showFullPlayer: Bool
    let content: Content

    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerManager

    @State private var showMenu = false
    @State private var confirmReset = false

    init(item: AppTab, path: Binding<[Route]>, showFullPlayer: Binding<Bool>, @ViewBuilder content: () -> Content) {
        self.item = item
        self._path = path
        self._showFullPlayer = showFullPlayer
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            TopBar(
                canGoBack: !path.isEmpty,
                onBack: { if !path.isEmpty { path.removeLast() } },
                onMenuToggle: { withAnimation(.easeInOut(duration: 0.2)) { showMenu.toggle() } },
                menuOpen: showMenu,
                onSelect: { route in
                    showMenu = false
                    if let route = route { path.append(route) }
                },
                onReset: {
                    showMenu = false
                    confirmReset = true
                }
            )
            .zIndex(20)

            NavigationStack(path: $path) {
                content
                    .navigationDestination(for: Route.self) { route in
                        RouteView(route: route, path: $path)
                    }
                    .toolbar(.hidden, for: .navigationBar)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if player.current != nil {
                    MiniPlayerBar(onTap: { showFullPlayer = true })
                        .padding(.horizontal, 10)
                        .padding(.bottom, 4)
                }
            }
        }
        .alert("Сбросить данные?", isPresented: $confirmReset) {
            Button("Сбросить", role: .destructive) { resetData() }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Будут удалены скачанные треки, настройки, сессия и все локальные данные клиента.")
        }
    }

    private func resetData() {
        library.resetLibrary()
        theme.resetToDefaults()
        Task {
            await session.resetAll()
            await library.load(force: true)
        }
    }
}

// MARK: - Верхняя панель с раскрывающимся меню

struct TopBar: View {
    @EnvironmentObject private var theme: ThemeStore
    let canGoBack: Bool
    let onBack: () -> Void
    let onMenuToggle: () -> Void
    let menuOpen: Bool
    let onSelect: (Route?) -> Void
    let onReset: () -> Void

    var body: some View {
        ZStack(alignment: .topTrailing) {
            GlassGroup(spacing: 12) {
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
                        .glassPill(radius: 24, interactive: true)
                    }

                    HStack {
                        Spacer()
                        logoView
                        Spacer()
                    }
                    .frame(height: 54)
                    .frame(maxWidth: .infinity)
                    .glassPill(radius: 27)

                    Button(action: onMenuToggle) {
                        Image(systemName: "gearshape")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundColor(theme.accent)
                            .frame(width: 54, height: 54)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .glassPill(radius: 27, interactive: true)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 12)
            .padding(.top, 6)
            .padding(.bottom, 4)

            if menuOpen {
                VStack(spacing: 0) {
                    menuRow("Память", "memorychip") { onSelect(.settings(.memory)) }
                    menuRow("Скачанные треки", "arrow.down.circle") { onSelect(.settings(.downloads)) }
                    menuRow("Настройки клиента", "slider.horizontal.3") { onSelect(.settings(.client)) }
                    menuRow("Обновления для клиента", "arrow.triangle.2.circlepath") { onSelect(.settings(.update)) }
                    Divider().padding(.horizontal, 12)
                    menuRow("Сбросить данные", "trash") { onReset() }
                    Button {
                        onSelect(.packageInfo)
                    } label: {
                        HStack {
                            Text("Версия:")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(theme.c.ink)
                            Spacer()
                            Text(AppInfo.version)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(theme.c.muted)
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 46)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .frame(width: 262)
                .glassCard(radius: 20)
                .padding(.trailing, 12)
                .padding(.top, 66)
                .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .topTrailing)))
                .zIndex(30)
            }
        }
    }

    private var logoView: some View {
        Group {
            if UIImage(named: "EMLogo") != nil {
                Image("EMLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 22)
            } else {
                Text("EM")
                    .font(.system(size: 25, weight: .black))
                    .italic()
                    .foregroundColor(theme.c.ink)
            }
        }
    }

    private func menuRow(_ title: String, _ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(theme.accent)
                    .frame(width: 22)
                Text(title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(theme.c.ink)
                Spacer()
            }
            .padding(.horizontal, 14)
            .frame(height: 46)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
