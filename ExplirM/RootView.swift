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
    @ObservedObject private var notifications = NotificationManager.shared
    @Environment(\.scenePhase) private var scenePhase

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
        .overlay {
            notificationPermissionPrompt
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
        .onReceive(NotificationCenter.default.publisher(for: .explirInAppNotify)) { note in
            if let text = note.object as? String { session.showToast(text) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .explirOpenUpdateDetails)) { note in
            openUpdateDetails(release: note.object as? String)
        }
        .onReceive(NotificationCenter.default.publisher(for: .explirOpenPackageInfo)) { _ in
            openPackageInfo()
        }
        .onOpenURL { url in
            handleOpenURL(url)
        }
        .task { @MainActor in
            if !didBootstrap {
                didBootstrap = true
                NotificationManager.shared.configure()
                ExpiryManager.shared.bootstrap()
                theme.syncAppIcon()
                await library.load()
                await session.bootstrap()
                player.restoreLastPlayed(from: library.tracks)
                applyAudio()
                player.settingsDidChange()
                player.consumeWidgetCommand()
                ExplirNotify.checkUpdateAndNotify()
                if let release = notifications.takePendingUpdate() {
                    openUpdateDetails(release: release)
                } else if notifications.takePendingPackage() {
                    openPackageInfo()
                }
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
        .onChange(of: theme.mediaword) { _ in player.settingsDidChange() }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                ExpiryManager.shared.refresh(force: true)
                ExpiryManager.shared.scheduleNotificationsIfNeeded()
                player.consumeWidgetCommand()
                ExplirNotify.checkUpdateAndNotify()
            }
        }
    }

    private func applyAudio() {
        player.applyAudio(
            gainDB: theme.bass,
            mono: theme.playbackMono,
            bands: [theme.eqLow, theme.eqMidLow, theme.eqMid, theme.eqMidHigh, theme.eqHigh]
        )
    }

    // MARK: - Переходы из уведомлений и виджетов

    private func openUpdateDetails(release: String?) {
        tab = .profile
        paths[.profile] = [.settings(.update)]
        ActionLog.log("Переход в сведения об обновлении", category: "navigation", details: ["release": release ?? ""])
        Task { @MainActor in
            let check = await APIClient.shared.checkClientUpdate()
            if let info = check.info {
                paths[.profile] = [.settings(.update), .updateDetails(info)]
            }
        }
    }

    private func openPackageInfo() {
        tab = .profile
        paths[.profile] = [.packageInfo]
    }

    private func handleOpenURL(_ url: URL) {
        guard url.scheme?.lowercased() == "explirm" else { return }
        let host = (url.host ?? "").lowercased()
        if host == "package" {
            openPackageInfo()
            return
        }
        if host == "nowplaying" {
            if player.current != nil { showFullPlayer = true }
            return
        }
        if host == "widget" {
            let cmd = url.lastPathComponent.lowercased()
            if player.current == nil { player.restoreLastPlayed(from: library.tracks) }
            switch cmd {
            case "toggleplay":
                if player.current != nil { player.togglePlay() }
            case "next":
                if player.current != nil { player.next() }
            case "previous":
                if player.current != nil { player.previous() }
            default:
                break
            }
        }
    }

    @ViewBuilder
    private var notificationPermissionPrompt: some View {
        if notifications.showPermissionPrompt {
            ZStack {
                Color.black.opacity(0.46)
                    .ignoresSafeArea()
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 10) {
                        ZStack {
                            Circle().fill(theme.accent.opacity(0.16)).frame(width: 42, height: 42)
                            Image(systemName: "bell.badge.fill")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(theme.accent)
                        }
                        Text("Уведомления")
                            .font(.system(size: 22, weight: .black))
                            .foregroundColor(theme.c.ink)
                        Spacer(minLength: 0)
                    }

                    Text("Необходимы уведомления для следующих функций:")
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundColor(theme.c.ink)
                        .fixedSize(horizontal: false, vertical: true)

                    VStack(alignment: .leading, spacing: 8) {
                        notificationFeatureRow("1", "Уведомление об обновлении")
                        notificationFeatureRow("2", "Уведомление «Пора перезалить приложение»")
                        notificationFeatureRow("3", "Уведомление о скачивании трека")
                        notificationFeatureRow("4", "Уведомление о новых треках/альбомах")
                    }

                    HStack(spacing: 10) {
                        Button {
                            allowNotifications()
                        } label: {
                            Text("Разрешить")
                                .font(.system(size: 15, weight: .heavy))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 46)
                                .background(RoundedRectangle(cornerRadius: 23, style: .continuous).fill(theme.accent))
                        }
                        .buttonStyle(.plain)

                        Button {
                            denyNotifications()
                        } label: {
                            Text("Отказать")
                                .font(.system(size: 15, weight: .heavy))
                                .foregroundColor(theme.c.ink)
                                .frame(maxWidth: .infinity)
                                .frame(height: 46)
                                .background(RoundedRectangle(cornerRadius: 23, style: .continuous).fill(theme.c.muted.opacity(0.18)))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 2)
                }
                .padding(20)
                .frame(maxWidth: 360)
                .background(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(theme.c.cardTop)
                        .overlay(
                            RoundedRectangle(cornerRadius: 26, style: .continuous)
                                .stroke(theme.c.cardBorder.opacity(0.6), lineWidth: 1)
                        )
                        .shadow(color: Color.black.opacity(0.25), radius: 30, x: 0, y: 14)
                )
                .padding(.horizontal, 20)
            }
            .transition(.opacity)
            .zIndex(200)
        }
    }

    private func notificationFeatureRow(_ number: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Text(number)
                .font(.system(size: 11, weight: .black))
                .foregroundColor(theme.accent)
                .frame(width: 22, height: 22)
                .background(Circle().fill(theme.accent.opacity(0.12)))
            Text(text)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundColor(theme.c.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    private func allowNotifications() {
        theme.notifyBackground = true
        notifications.answerPrompt(allow: true)
        ExpiryManager.shared.scheduleNotificationsIfNeeded()
        ExplirNotify.checkUpdateAndNotify()
    }

    private func denyNotifications() {
        theme.notifyBackground = false
        notifications.answerPrompt(allow: false)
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
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
            if library.batchActive {
                batchBanner
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .padding(.top, 72)
        .animation(theme.anim(.explirSoft), value: session.toast)
        .animation(theme.anim(.explirSoft), value: library.batchActive)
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
                        .animation(.linear(duration: 0.25), value: library.batchDone)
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
                onRoute: { route in path.append(route) },
                onReset: { confirmReset = true }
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
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(theme.anim(.explirSoft), value: player.current != nil)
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

// MARK: - Верхняя панель с нативным Liquid Glass меню

struct TopBar: View {
    @EnvironmentObject private var theme: ThemeStore
    let canGoBack: Bool
    let onBack: () -> Void
    let onRoute: (Route) -> Void
    let onReset: () -> Void

    var body: some View {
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
                    .buttonStyle(ExplirButtonStyle(animated: theme.animations))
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

                Menu {
                    Button {
                        onRoute(.settings(.memory))
                    } label: {
                        Label("Память", systemImage: "memorychip")
                    }
                    Button {
                        onRoute(.settings(.downloads))
                    } label: {
                        Label("Скачанные треки", systemImage: "arrow.down.circle")
                    }
                    Button {
                        onRoute(.settings(.client))
                    } label: {
                        Label("Настройки клиента", systemImage: "slider.horizontal.3")
                    }
                    Button {
                        onRoute(.settings(.update))
                    } label: {
                        Label("Обновления для клиента", systemImage: "arrow.triangle.2.circlepath")
                    }
                    Divider()
                    Button(role: .destructive) {
                        onReset()
                    } label: {
                        Label("Сбросить данные", systemImage: "trash")
                    }
                    Button {
                        onRoute(.packageInfo)
                    } label: {
                        Label("Версия: \(AppInfo.version)", systemImage: "info.circle")
                    }
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(theme.accent)
                        .frame(width: 54, height: 54)
                        .contentShape(Rectangle())
                }
                .buttonStyle(ExplirButtonStyle(animated: theme.animations))
                .glassPill(radius: 27, interactive: true)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .padding(.bottom, 4)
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
}
