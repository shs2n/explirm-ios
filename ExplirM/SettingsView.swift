import SwiftUI
import UIKit

enum SettingsPage: Hashable {
    case memory
    case downloads
    case client
    case update
}

private enum SettingsConfirm: Identifiable {
    case resetApp
    case deleteTracks

    var id: String {
        switch self {
        case .resetApp: return "resetApp"
        case .deleteTracks: return "deleteTracks"
        }
    }
}

private func formatBytes(_ bytes: Int64) -> String {
    let formatter = ByteCountFormatter()
    formatter.countStyle = .file
    formatter.allowedUnits = [.useKB, .useMB, .useGB, .useBytes]
    return formatter.string(fromByteCount: bytes)
}

// MARK: - Всплывающее меню настроек (как в веб-клиенте) + страницы

struct SettingsOverlay: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var library: LibraryStore
    let onClose: () -> Void

    @State private var page: SettingsPage?
    @State private var confirm: SettingsConfirm?
    @State private var showEQ = false
    @State private var updateStatus = ""
    @State private var updateVersion = ""
    @State private var updateURL = ""

    var body: some View {
        ZStack {
            Color.black.opacity(theme.c.isDark ? 0.5 : 0.2)
                .ignoresSafeArea()
                .onTapGesture {
                    if page == nil { onClose() }
                }

            VStack {
                if let page = page {
                    pageView(page)
                } else {
                    menuPanel
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.top, 72)
            .padding(.bottom, 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .alert(item: $confirm) { kind in
            switch kind {
            case .resetApp:
                return Alert(
                    title: Text("Сбросить приложение?"),
                    message: Text("Будут удалены базы STATASK_files и STATASK_music, скачанные треки, настройки, сессия и все локальные данные клиента."),
                    primaryButton: .destructive(Text("Сбросить")) { resetApp() },
                    secondaryButton: .cancel(Text("Отмена"))
                )
            case .deleteTracks:
                return Alert(
                    title: Text("Удалить все треки?"),
                    message: Text("Все скачанные треки, их обложки и тексты будут удалены из памяти устройства."),
                    primaryButton: .destructive(Text("Удалить все")) { deleteAllTracks() },
                    secondaryButton: .cancel(Text("Отмена"))
                )
            }
        }
        .sheet(isPresented: $showEQ) {
            EqualizerView()
                .environmentObject(theme)
        }
    }

    // MARK: Меню

    private var menuPanel: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "gearshape")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundColor(theme.c.green)
                Text("Настройки")
                    .font(.system(size: 20, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                Spacer()
                closeButton
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 10)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
                    settingsGroup {
                        settingsItem("Память") { open(.memory) }
                        settingsItem("Скачанные треки") { open(.downloads) }
                        settingsItem("Настройки клиента") { open(.client) }
                    }
                    settingsGroup {
                        settingsItem("Установить Alone\nверсию") { openAlone() }
                        settingsItem("Обновления для клиента") { open(.update) }
                    }
                    settingsGroup {
                        settingsItem("Сбросить данные") { confirm = .resetApp }
                        HStack {
                            Text("Версия:")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(theme.c.ink)
                            Spacer()
                            Text(AppInfo.version)
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(theme.c.muted)
                        }
                        .padding(.horizontal, 16)
                        .frame(height: 50)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 12)
            }
            .frame(maxHeight: 560)
        }
        .glassCard(radius: 26)
    }

    private var closeButton: some View {
        Button {
            onClose()
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(theme.c.muted)
                .frame(width: 34, height: 34)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: Страницы

    @ViewBuilder
    private func pageView(_ p: SettingsPage) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button {
                    page = nil
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(theme.c.ink)
                        .frame(width: 40, height: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Text(pageTitle(p))
                    .font(.system(size: 20, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                Spacer()
                closeButton
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .padding(.bottom, 8)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    switch p {
                    case .memory:
                        memoryPage
                    case .downloads:
                        downloadsPage
                    case .client:
                        clientPage
                    case .update:
                        updatePage
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 16)
            }
        }
        .glassCard(radius: 26)
    }

    private func pageTitle(_ p: SettingsPage) -> String {
        switch p {
        case .memory: return "Память"
        case .downloads: return "Скачанные треки"
        case .client: return "Настройки клиента"
        case .update: return "Обновление"
        }
    }

    // MARK: Память

    private var memoryPage: some View {
        let stats = library.memoryStats()
        let used = stats.music + stats.interface
        let capacity = used > 0 ? Double(used) * 1.35 : 1
        let pMusic = used > 0 ? Double(stats.music) / capacity : 0
        let pIface = used > 0 ? Double(stats.interface) / capacity : 0

        return VStack(alignment: .leading, spacing: 12) {
            GeometryReader { geo in
                HStack(spacing: 0) {
                    Rectangle()
                        .fill(theme.c.green)
                        .frame(width: max(0, geo.size.width * CGFloat(pMusic)))
                    Rectangle()
                        .fill(theme.c.blue)
                        .frame(width: max(0, geo.size.width * CGFloat(pIface)))
                    Rectangle()
                        .fill(theme.c.muted.opacity(0.25))
                }
            }
            .frame(height: 12)
            .clipShape(Capsule())

            HStack(spacing: 18) {
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(theme.c.green)
                        .frame(width: 12, height: 12)
                    Text("Музыка")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(theme.c.muted)
                }
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(theme.c.blue)
                        .frame(width: 12, height: 12)
                    Text("Интерфейс")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(theme.c.muted)
                }
            }

            VStack(spacing: 8) {
                memLine("Всего занято:", formatBytes(used))
                memLine("Музыка:", formatBytes(stats.music))
                memLine("Интерфейс:", formatBytes(stats.interface))
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 18)

            VStack(spacing: 10) {
                Button {
                    confirm = .resetApp
                } label: {
                    bigPill("Сбросить Приложение")
                }
                .buttonStyle(.plain)
                Button {
                    confirm = .deleteTracks
                } label: {
                    bigPill("Удалить все треки")
                }
                .buttonStyle(.plain)
            }

            Text("Файлов интерфейса: \(stats.files) · Скачанных треков: \(library.downloads.count)")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(theme.c.muted)
        }
    }

    private func memLine(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(theme.c.muted)
            Spacer()
            Text(value)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(theme.c.ink)
        }
    }

    private func bigPill(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 15, weight: .heavy))
            .foregroundColor(theme.c.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .glassPill(radius: 24, interactive: true)
    }

    // MARK: Скачанные треки

    @ViewBuilder
    private var downloadsPage: some View {
        if library.downloads.isEmpty {
            Text("Скачанных треков пока нет")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(theme.c.muted)
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(radius: 18)
        } else {
            LazyVStack(spacing: 8) {
                ForEach(library.downloads) { item in
                    HStack(spacing: 10) {
                        CoverView(url: APIClient.coverURL(item.cover), size: 46, radius: 10)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(item.title)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(theme.c.ink)
                                    .lineLimit(1)
                                if let tag = TAQTag.normalize(item.taq) {
                                    TAQBadge(tag: tag)
                                }
                            }
                            Text(item.artist)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(theme.c.muted)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        Text(formatTime(item.duration))
                            .font(.system(size: 12, weight: .bold))
                            .monospacedDigit()
                            .foregroundColor(theme.c.muted)
                        Button {
                            library.removeDownload(item.id)
                            session.showToast("Трек удалён")
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(theme.c.muted)
                                .frame(width: 30, height: 30)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .glassCard(radius: 16)
                }
            }
        }
    }

    // MARK: Настройки клиента

    private var clientPage: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Text("Тема")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundColor(theme.c.muted)
                    Text("БЕТА")
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundColor(theme.c.green)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(theme.c.green.opacity(0.14)))
                }
                ForEach(AppTheme.allCases) { item in
                    themeChoice(item)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 20)

            toggleCard("Анимации", desc: "Включает плавные переходы и анимации интерфейса.", isOn: $theme.animations)
            toggleCard("Нестандартные эффекты", desc: "Включает дополнительные визуальные эффекты интерфейса.", isOn: $theme.effects)

            Text("Звук")
                .font(.system(size: 13, weight: .heavy))
                .foregroundColor(theme.c.muted)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 10) {
                Text("Звучание трека")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(theme.c.ink)
                Text("Выбирайте между стерео и моно воспроизведением.")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(theme.c.muted)
                HStack(spacing: 6) {
                    seg("Моно", active: theme.playbackMono) { theme.playbackMono = true }
                    seg("Стерео", active: !theme.playbackMono) { theme.playbackMono = false }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 20)

            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Эквалайзер")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(theme.c.ink)
                    Text("Настройте звук по своему!")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(theme.c.muted)
                }
                Spacer(minLength: 0)
                Button {
                    showEQ = true
                } label: {
                    Text("Открыть")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(theme.c.ink)
                        .padding(.horizontal, 14)
                        .frame(height: 36)
                        .glassPill(radius: 18, interactive: true)
                }
                .buttonStyle(.plain)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 20)

            VStack(alignment: .leading, spacing: 8) {
                Text("Усиление звука")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(theme.c.ink)
                Text("Усиление громкости · \(theme.bassText)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(theme.c.muted)
                Slider(value: $theme.bass, in: -15...15, step: 1)
                    .tint(theme.c.green)
                HStack {
                    Text("-15 дБ")
                    Spacer()
                    Text("0 дБ")
                    Spacer()
                    Text("+15 дБ")
                }
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(theme.c.muted)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 20)

            VStack(alignment: .leading, spacing: 3) {
                Text("Explir Music Client \(AppInfo.version)")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                Text("Для этой версии настройки 6.3 актуальны.")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(theme.c.muted)
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, 4)
        }
    }

    private func themeChoice(_ item: AppTheme) -> some View {
        let selected = theme.appearance == item
        return Button {
            theme.appearance = item
        } label: {
            HStack {
                Text(item.title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(theme.c.ink)
                Spacer()
                if selected {
                    Text("Выбрано")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(theme.c.green)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 46)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(selected ? theme.c.green.opacity(0.14) : theme.c.inputBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(selected ? theme.c.green.opacity(0.6) : theme.c.line, lineWidth: 1.2)
            )
        }
        .buttonStyle(.plain)
    }

    private func toggleCard(_ title: String, desc: String, isOn: Binding<Bool>) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(theme.c.ink)
                Text(desc)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(theme.c.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(theme.c.green)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 18)
    }

    private func seg(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(active ? .white : theme.c.ink)
                .frame(maxWidth: .infinity)
                .frame(height: 38)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(active ? theme.c.green : theme.c.inputBackground)
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: Обновление

    private var updatePage: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                checkUpdates()
            } label: {
                updatePill("Проверить наличие обновлений для этого клиента", wide: true)
            }
            .buttonStyle(.plain)

            Button {
                checkUpdates()
            } label: {
                updatePill("Проверить наличие новых клиентов", wide: false)
            }
            .buttonStyle(.plain)

            HStack {
                Text("Версия:")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(theme.c.muted)
                Spacer()
                Text(AppInfo.version)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(theme.c.ink)
            }
            .padding(.vertical, 6)

            Button {
                updateClient()
            } label: {
                Text("Обновить клиент")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .glassPill(radius: 23, interactive: true)
            }
            .buttonStyle(.plain)

            if !updateStatus.isEmpty {
                Text(updateStatus)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(theme.c.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func updatePill(_ title: String, wide: Bool) -> some View {
        Text(title)
            .font(.system(size: 14, weight: .bold))
            .foregroundColor(theme.c.ink)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 14)
            .frame(maxWidth: wide ? CGFloat.infinity : nil)
            .frame(minHeight: 44)
            .glassPill(radius: 22, interactive: true)
    }

    // MARK: Действия

    private func open(_ p: SettingsPage) {
        page = p
    }

    private func openAlone() {
        if let url = URL(string: "https://m.explir.ru/transfer.got?goto=explirm7") {
            UIApplication.shared.open(url)
        }
    }

    private func deleteAllTracks() {
        library.removeAllDownloads()
        session.showToast("Скачанные треки удалены")
    }

    private func resetApp() {
        library.resetLibrary()
        theme.resetToDefaults()
        Task {
            await session.resetAll()
            await library.load(force: true)
        }
        onClose()
    }

    private func checkUpdates() {
        updateStatus = "Проверка обновлений…"
        let encoded = AppInfo.version.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        guard let url = URL(string: "https://m.explir.ru/api/emu.php?action=check&platform=ios&version=\(encoded)") else {
            updateStatus = "Не удалось проверить новые версии."
            return
        }
        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                if let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    let has = obj["has_update"] as? Bool ?? false
                    let upd = obj["update"] as? [String: Any]
                    let ver = upd?["version"] as? String ?? ""
                    let path = (upd?["url_update"] as? String) ?? ""
                    if has, !ver.isEmpty {
                        updateVersion = ver
                        if path.hasPrefix("http") {
                            updateURL = path
                        } else if path.hasPrefix("/") {
                            updateURL = "https://m.explir.ru" + path
                        } else {
                            updateURL = ""
                        }
                        updateStatus = "Доступна новая версия клиента: \(ver). Нажмите «Обновить клиент»."
                    } else {
                        updateURL = ""
                        updateVersion = ""
                        updateStatus = "Новых версий клиента не найдено. Актуальная версия: \(AppInfo.version)."
                    }
                } else {
                    updateStatus = "Не удалось проверить новые версии."
                }
            } catch {
                updateStatus = "Не удалось проверить новые версии."
            }
        }
    }

    private func updateClient() {
        if !updateURL.isEmpty, let url = URL(string: updateURL) {
            updateStatus = "Переход к обновлению \(updateVersion)…"
            UIApplication.shared.open(url)
        } else {
            updateStatus = "Обновлений нет: приложение актуально (\(AppInfo.version))."
        }
    }

    // MARK: Строительные блоки

    private func settingsGroup<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(theme.c.inputBackground.opacity(theme.c.isDark ? 0.75 : 0.7))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(theme.c.line.opacity(0.6), lineWidth: 1)
            )
    }

    private func settingsItem(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(theme.c.ink)
                    .multilineTextAlignment(.leading)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(theme.c.muted)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Эквалайзер

struct EqualizerView: View {
    @EnvironmentObject private var theme: ThemeStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
                    Text("Эквалайзер")
                        .font(.system(size: 22, weight: .heavy))
                        .foregroundColor(theme.c.ink)
                        .padding(.top, 8)
                    Text("Настройте звук по своему вкусу")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(theme.c.muted)

                    band("60 Гц", value: $theme.eqLow)
                    band("230 Гц", value: $theme.eqMidLow)
                    band("910 Гц", value: $theme.eqMid)
                    band("3.6 кГц", value: $theme.eqMidHigh)
                    band("14 кГц", value: $theme.eqHigh)

                    HStack(spacing: 10) {
                        Button {
                            theme.resetEqualizer()
                        } label: {
                            eqButton("Сбросить", prominent: false)
                        }
                        .buttonStyle(.plain)
                        Button {
                            dismiss()
                        } label: {
                            eqButton("Готово", prominent: true)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 8)
                }
                .padding(18)
            }
        }
        .preferredColorScheme(theme.colorScheme)
    }

    private func band(_ title: String, value: Binding<Double>) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(theme.c.ink)
                .frame(width: 62, alignment: .leading)
            Slider(value: value, in: -12...12, step: 1)
                .tint(theme.c.green)
            Text((value.wrappedValue > 0 ? "+" : "") + "\(Int(value.wrappedValue)) дБ")
                .font(.system(size: 12, weight: .bold))
                .monospacedDigit()
                .foregroundColor(theme.c.muted)
                .frame(width: 58, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .frame(height: 50)
        .glassCard(radius: 16)
    }

    private func eqButton(_ title: String, prominent: Bool) -> some View {
        Text(title)
            .font(.system(size: 15, weight: .heavy))
            .foregroundColor(prominent ? .white : theme.c.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background(
                RoundedRectangle(cornerRadius: 23, style: .continuous)
                    .fill(prominent ? theme.c.green : Color.clear)
            )
            .glassPill(radius: 23, interactive: true)
    }
}
