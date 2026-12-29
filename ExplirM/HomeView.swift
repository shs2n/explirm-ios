import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var player: PlayerManager
    @Binding var path: [Route]

    @State private var updateInfo: UpdateInfo?
    @State private var showUpdateSheet = false
    @State private var updateText = ""
    @State private var updateSheetTitle = ""

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                if theme.showUpdateBanner, let info = updateInfo {
                    updateBanner(info)
                }

                if theme.showContinueHint, let info = player.continueInfo {
                    continueCard(info.track, position: info.position, duration: info.duration)
                }

                if library.isLoading && library.tracks.isEmpty {
                    SkeletonList(count: 6)
                } else if let err = library.errorText, library.tracks.isEmpty {
                    EmptyCard(text: err)
                } else {
                    albumsSection
                    singlesSection
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
        .refreshable { await library.load(force: true) }
        .task(id: theme.showUpdateBanner) {
            guard theme.showUpdateBanner else {
                updateInfo = nil
                return
            }
            let check = await APIClient.shared.checkClientUpdate()
            if check.hasUpdate, let info = check.info {
                updateInfo = info
                ExplirNotify.updateAvailable(info.release)
            } else {
                updateInfo = nil
            }
        }
        .onChange(of: theme.showUpdateBanner) { _ in
            Task {
                guard theme.showUpdateBanner else { return }
                let check = await APIClient.shared.checkClientUpdate()
                if check.hasUpdate, let info = check.info {
                    updateInfo = info
                    ExplirNotify.updateAvailable(info.release)
                }
            }
        }
        .sheet(isPresented: $showUpdateSheet) {
            SwiftedDataSheet(title: updateSheetTitle, text: updateText)
                .environmentObject(theme)
        }
    }

    // MARK: - Плашка обновления (опционально)

    private func updateBanner(_ info: UpdateInfo) -> some View {
        Button {
            openUpdate(info)
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    Circle().stroke(theme.c.green.opacity(0.5), lineWidth: 1.5).frame(width: 20, height: 20)
                    Circle().fill(theme.c.green).frame(width: 8, height: 8)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text("Доступно обновление \(info.release)")
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundColor(theme.c.ink)
                    Text("Нажмите, чтобы узнать подробности")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(theme.c.muted)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 16)
        }
        .buttonStyle(.plain)
    }

    private func openUpdate(_ info: UpdateInfo) {
        updateSheetTitle = "Обновление \(info.release)"
        updateText = ""
        showUpdateSheet = true
        let fallback = info.changelog.isEmpty ? "1. Содержит новые функции\n2. Обновляет Expire Time" : info.changelog
        Task {
            var text = ""
            if let url = APIClient.swiftedDataURL(release: info.release) {
                if let (d, resp) = try? await URLSession.shared.data(from: url),
                   let code = (resp as? HTTPURLResponse)?.statusCode, (200...299).contains(code),
                   let s = String(data: d, encoding: .utf8),
                   !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    text = s
                }
            }
            await MainActor.run {
                updateText = text.isEmpty ? fallback : text
            }
        }
    }

    // MARK: - Продолжить прослушивание

    private func continueCard(_ track: Track, position: Double, duration: Double) -> some View {
        let pct = duration > 0 ? max(0, min(1, position / duration)) : 0
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Продолжить")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundColor(theme.c.muted)
                Spacer()
                Text("\(formatTime(position)) / \(formatTime(duration))")
                    .font(.system(size: 12, weight: .semibold))
                    .monospacedDigit()
                    .foregroundColor(theme.c.muted)
            }
            Button {
                player.resumeLastPlayed()
            } label: {
                HStack(spacing: 10) {
                    CoverView(url: APIClient.coverURL(track.cover), size: 56, radius: 14)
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
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(theme.c.muted.opacity(0.25))
                                Capsule().fill(theme.accent).frame(width: max(0, geo.size.width * CGFloat(pct)))
                            }
                        }
                        .frame(height: 4)
                        .padding(.top, 3)
                    }
                    Image(systemName: "play.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(theme.c.green)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(ExplirButtonStyle(animated: theme.animations))
            .trackContextMenu(track)
        }
        .padding(12)
        .glassCard(radius: 18)
    }

    // MARK: - Секции

    private var albumsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "Альбомы", actionTitle: "Все") {
                path.append(.allAlbums)
            }
            if let album = library.albums.first {
                NavigationLink(value: Route.album(album.id)) {
                    AlbumCardView(album: album)
                }
                .buttonStyle(.plain)
            } else {
                EmptyCard(text: "Пока нет альбомов")
            }
        }
    }

    private var singlesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "Синглы", actionTitle: "Все") {
                path.append(.allSingles)
            }
            if let track = library.singles.first {
                Button {
                    player.play(track, in: library.singles)
                } label: {
                    singleCard(track)
                }
                .buttonStyle(ExplirButtonStyle(animated: theme.animations))
                .trackContextMenu(track)
            } else {
                EmptyCard(text: "Пока нет синглов")
            }
        }
    }

    private func singleCard(_ track: Track) -> some View {
        HStack(spacing: 12) {
            CoverView(url: APIClient.coverURL(track.cover), size: 70, radius: 14)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(track.title)
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundColor(theme.c.ink)
                        .lineLimit(1)
                    if let tag = TAQTag.normalize(track.taq) {
                        TAQBadge(tag: tag)
                    }
                }
                Text(track.artist)
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Text(formatTime(track.durationValue))
                .font(.system(size: 13, weight: .heavy))
                .monospacedDigit()
                .foregroundColor(theme.c.ink)
                .padding(.bottom, 2)
        }
        .padding(.leading, 8)
        .padding(.trailing, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 18)
    }
}

// MARK: - Лист Swifted*.data

struct SwiftedDataSheet: View {
    @EnvironmentObject private var theme: ThemeStore
    @Environment(\.dismiss) private var dismiss
    let title: String
    let text: String

    var body: some View {
        ZStack {
            AppBackground()
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(title)
                        .font(.system(size: 20, weight: .heavy))
                        .foregroundColor(theme.c.ink)
                    Spacer()
                    Button("Закрыть") { dismiss() }
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(theme.c.blue)
                }
                .padding(.top, 6)

                ScrollView(showsIndicators: false) {
                    Text(text)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(theme.c.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(16)
        }
        .preferredColorScheme(theme.colorScheme)
    }
}
