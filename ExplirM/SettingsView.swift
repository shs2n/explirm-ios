import SwiftUI
import UIKit

enum SettingsPage: Hashable {
    case memory
    case downloads
    case client
    case detailed
    case update
    case equalizer
    case logs
}

func formatBytes(_ bytes: Int64) -> String {
    let formatter = ByteCountFormatter()
    formatter.countStyle = .file
    formatter.allowedUnits = [.useKB, .useMB, .useGB, .useBytes]
    return formatter.string(fromByteCount: bytes)
}

// MARK: - Страница настроек (роут)

struct SettingsPageView: View {
    let page: SettingsPage
    @Binding var path: [Route]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                switch page {
                case .memory:
                    MemoryPageView()
                case .downloads:
                    DownloadsPageView()
                case .client:
                    ClientSettingsPageView(path: $path)
                case .detailed:
                    DetailedSettingsPageView(path: $path)
                case .update:
                    UpdatePageView(path: $path)
                case .equalizer:
                    EqualizerPageView()
                case .logs:
                    LogsPageView()
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
    }
}

// MARK: - Память

struct MemoryPageView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var library: LibraryStore
    @State private var confirmReset = false
    @State private var confirmDelete = false

    private let yellow = Color(red: 0.95, green: 0.77, blue: 0.20)
    private let cyan = Color(red: 0.45, green: 0.80, blue: 0.95)

    var body: some View {
        let stats = library.memoryStats()
        let total = max(stats.total, 1)
        let phoneW = max(0, CGFloat(stats.phone) / CGFloat(total))
        let musicW = max(0, CGFloat(stats.music) / CGFloat(total))
        let ifaceW = max(0, CGFloat(stats.interface) / CGFloat(total))

        VStack(alignment: .leading, spacing: 12) {
            Text("Память")
                .font(.system(size: 28, weight: .black))
                .foregroundColor(theme.c.ink)
                .padding(.top, 4)

            GeometryReader { geo in
                HStack(spacing: 0) {
                    Rectangle().fill(yellow).frame(width: geo.size.width * phoneW)
                    Rectangle().fill(theme.c.green).frame(width: geo.size.width * musicW)
                    Rectangle().fill(cyan).frame(width: geo.size.width * ifaceW)
                    Rectangle().fill(theme.c.muted.opacity(0.18))
                }
            }
            .frame(height: 14)
            .clipShape(Capsule())

            HStack(spacing: 12) {
                legendDot(yellow, "Телефон")
                legendDot(theme.c.green, "Скачанная музыка")
                legendDot(cyan, "Интерфейс")
            }

            VStack(spacing: 8) {
                memLine("Память телефона:", formatBytes(stats.phone))
                memLine("Скачанная музыка:", formatBytes(stats.music))
                memLine("Интерфейс:", formatBytes(stats.interface))
                Divider()
                memLine("Всего занято:", formatBytes(stats.phone + stats.music + stats.interface))
                memLine("Свободно:", formatBytes(stats.free))
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 18)

            Button { confirmReset = true } label: { bigPill("Сбросить Приложение") }.buttonStyle(.plain)
            Button { confirmDelete = true } label: { bigPill("Удалить все треки") }.buttonStyle(.plain)

            Text("Файлов интерфейса: \(stats.files) · Скачанных треков: \(library.downloads.count)")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(theme.c.muted)
        }
        .alert("Сбросить приложение?", isPresented: $confirmReset) {
            Button("Сбросить", role: .destructive) { resetApp() }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Будут удалены скачанные треки, настройки, сессия и все локальные данные клиента.")
        }
        .alert("Удалить все треки?", isPresented: $confirmDelete) {
            Button("Удалить все", role: .destructive) {
                library.removeAllDownloads()
                session.showToast("Скачанные треки удалены")
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Все скачанные треки, их обложки и тексты будут удалены из памяти устройства.")
        }
    }

    private func resetApp() {
        library.resetLibrary()
        theme.resetToDefaults()
        Task {
            await session.resetAll()
            await library.load(force: true)
        }
    }

    private func legendDot(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 12, height: 12)
            Text(title)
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
            .contentShape(Rectangle())
            .glassPill(radius: 24, interactive: true)
    }
}

// MARK: - Скачанные треки

struct DownloadsPageView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var library: LibraryStore

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Скачанные треки")
                .font(.system(size: 28, weight: .black))
                .foregroundColor(theme.c.ink)
                .padding(.top, 4)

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
                                    if let tag = TAQTag.normalize(item.taq) { TAQBadge(tag: tag) }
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
    }
}

// MARK: - Настройки клиента

struct ClientSettingsPageView: View {
    @EnvironmentObject private var theme: ThemeStore
    @Binding var path: [Route]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Настройки клиента")
                .font(.system(size: 28, weight: .black))
                .foregroundColor(theme.c.ink)
                .padding(.top, 4)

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
                ForEach(AppTheme.allCases) { item in themeChoice(item) }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 20)

            VStack(alignment: .leading, spacing: 10) {
                Text("Аспекция цвета")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundColor(theme.c.muted)
                ForEach(AspectColor.allCases.filter { $0.isAvailable(for: theme.appearance) }) { item in
                    aspectChoice(item)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 20)

            StToggleCard(title: "Загружать быстрее", desc: "Заранее подгружает следующий трек, чтобы он начинался быстрее.", isOn: $theme.fastLoad)
            StToggleCard(title: "Анимации", desc: "Включает плавные переходы и анимации интерфейса.", isOn: $theme.animations)
            StToggleCard(title: "Плавный переход", desc: "Crossfade: текущий трек плавно затихает, следующий одновременно набирает громкость. Длительность — 2, 3 или 5 секунд.", isOn: $theme.crossfade)

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Длительность перехода")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(theme.c.ink)
                        Text("Сколько секунд занимает плавный переход между треками")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(theme.c.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                HStack(spacing: 8) {
                    ForEach([2.0, 3.0, 5.0] as [Double], id: \.self) { seconds in
                        let active = abs(theme.crossfadeDuration - seconds) < 0.01
                        Button {
                            theme.crossfadeDuration = seconds
                            ActionLog.log("Длительность плавного перехода", category: "settings", details: ["seconds": "\(Int(seconds))"])
                        } label: {
                            Text("\(Int(seconds)) сек")
                                .font(.system(size: 14, weight: .heavy))
                                .foregroundColor(active ? .white : theme.c.ink)
                                .frame(maxWidth: .infinity)
                                .frame(height: 38)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(active ? theme.green : theme.c.inputBackground)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(active ? theme.green : theme.c.line, lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                        .opacity(theme.crossfade ? 1 : 0.72)
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 20)

            StToggleCard(title: "MEDIAWORD", desc: "Вместо исполнителя в Now Playing показывает текст песни (с пословной подсветкой). Если текста нет — выводит «исполнитель - ♫N/A».", isOn: $theme.mediaword)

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
                    path.append(.settings(.equalizer))
                } label: {
                    Text("Открыть")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(theme.c.ink)
                        .padding(.horizontal, 14)
                        .frame(height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .glassPill(radius: 18, interactive: true)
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

            Button {
                path.append(.settings(.detailed))
            } label: {
                HStack {
                    Text("Более подробная настройка")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(theme.c.ink)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(theme.c.muted)
                }
                .padding(.horizontal, 16)
                .frame(height: 52)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .glassCard(radius: 18)
            }
            .buttonStyle(.plain)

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
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(selected ? theme.c.green.opacity(0.14) : theme.c.inputBackground))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(selected ? theme.c.green.opacity(0.6) : theme.c.line, lineWidth: 1.2))
        }
        .buttonStyle(.plain)
    }

    private func swatchStyle(_ item: AspectColor) -> AnyShapeStyle {
        switch item {
        case .spectrum:
            return AnyShapeStyle(LinearGradient(colors: [theme.c.blue, .white, theme.c.green], startPoint: .leading, endPoint: .trailing))
        case .blue:
            return AnyShapeStyle(theme.c.blue)
        case .green:
            return AnyShapeStyle(theme.c.green)
        case .white:
            return AnyShapeStyle(Color.white)
        case .black:
            return AnyShapeStyle(Color.black)
        }
    }

    private func aspectChoice(_ item: AspectColor) -> some View {
        let selected = theme.aspectColor == item
        return Button {
            theme.aspectColor = item
        } label: {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(swatchStyle(item))
                    .frame(width: 22, height: 22)
                    .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(theme.c.line, lineWidth: 1))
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
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(selected ? theme.c.green.opacity(0.14) : theme.c.inputBackground))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(selected ? theme.c.green.opacity(0.6) : theme.c.line, lineWidth: 1.2))
        }
        .buttonStyle(.plain)
    }

    private func seg(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(active ? .white : theme.c.ink)
                .frame(maxWidth: .infinity)
                .frame(height: 38)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(active ? theme.c.green : theme.c.inputBackground))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Общий тумблер

struct StToggleCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let title: String
    var desc: String = ""
    @Binding var isOn: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(theme.c.ink)
                if !desc.isEmpty {
                    Text(desc)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(theme.c.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .tint(theme.accent)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 18)
        .onChange(of: isOn) { v in
            ActionLog.log("Настройка «\(title)»: \(v ? "вкл" : "выкл")")
        }
    }
}

// MARK: - Более подробная настройка

struct DetailedSettingsPageView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    @Binding var path: [Route]

    private let iconCols = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Более подробная настройка")
                .font(.system(size: 26, weight: .black))
                .foregroundColor(theme.c.ink)
                .padding(.top, 4)

            sectionTitle("Уведомление")
            StToggleCard(title: "Уведомление в приложении", isOn: $theme.notifyInApp)
            StToggleCard(title: "Уведомления за приложением", isOn: $theme.notifyBackground)
            StToggleCard(title: "Уведомления о новых треках", isOn: $theme.notifyNewTracks)
            StToggleCard(title: "Уведомление о новых обновлениях", isOn: $theme.notifyNewUpdates)
            StToggleCard(title: "Уведомление о новых альбомах", isOn: $theme.notifyNewAlbums)

            sectionTitle("Элемент")
            StToggleCard(title: "Показывать информационную плашку обновления", desc: "Показывает плашку обновления на главной и открывает Swifted*.data.", isOn: $theme.showUpdateBanner)
            StToggleCard(title: "Показывать Подсказку продолжить на главной", desc: "Плашка «Продолжить» на главной для недослушанного трека.", isOn: $theme.showContinueHint)

            sectionTitle("Элемент: Вид MiniPlayer")
            VStack(spacing: 8) {
                ForEach(MiniPlayerStyle.allCases) { item in
                    Button {
                        theme.miniPlayerStyle = item
                    } label: {
                        HStack(spacing: 12) {
                            miniPreview(item)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title)
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(theme.c.ink)
                                Text(miniDesc(item))
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(theme.c.muted)
                            }
                            Spacer(minLength: 0)
                            if theme.miniPlayerStyle == item {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(theme.c.green)
                            }
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 56)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.miniPlayerStyle == item ? theme.c.green.opacity(0.14) : theme.c.inputBackground))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(theme.miniPlayerStyle == item ? theme.c.green.opacity(0.6) : theme.c.line, lineWidth: 1.2))
                    }
                    .buttonStyle(.plain)
                }
            }

            sectionTitle("Элемент: Иконка")
            LazyVGrid(columns: iconCols, spacing: 12) {
                ForEach(AppIconChoice.all) { choice in
                    Button {
                        let previous = theme.appIcon
                        theme.appIcon = choice.id
                        UIApplication.shared.setAlternateIconName(choice.alternateName) { err in
                            DispatchQueue.main.async {
                                if let err = err {
                                    theme.appIcon = previous
                                    ActionLog.log("Иконка: ошибка \(err.localizedDescription)")
                                    session.showToast("Не удалось сменить иконку")
                                } else {
                                    ActionLog.log("Иконка: \(choice.title)")
                                    session.showToast("Иконка изменена: \(choice.title)")
                                }
                            }
                        }
                    } label: {
                        VStack(spacing: 6) {
                            Image(choice.preview)
                                .resizable()
                                .frame(width: 64, height: 64)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(theme.appIcon == choice.id ? theme.c.green : theme.c.line, lineWidth: theme.appIcon == choice.id ? 2.5 : 1)
                                )
                            Text(choice.title)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(theme.c.ink)
                                .lineLimit(1)
                        }
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .glassCard(radius: 20)

            sectionTitle("Элемент: Элементы при выделении")
            lockedRow("Добавить/удалить из избранных")
            lockedRow("Не нравится")
            lockedRow("Добавить в плейлист")
            StToggleCard(title: "Добавить в очередь", isOn: $theme.menuAddQueue)
            StToggleCard(title: "Проиграть после текущего", isOn: $theme.menuPlayAfter)
            lockedRow("Скачать")
            StToggleCard(title: "Поделиться", desc: "Deeplink пока не настроен", isOn: $theme.menuShare)

            sectionTitle("Developer")
            StToggleCard(title: "Отображать у песен ID", isOn: $theme.devShowID)
            StToggleCard(title: "Показывать состояние", desc: "Показывает состояние трека. Если не запустился — подробную ошибку.", isOn: $theme.devShowState)
            StToggleCard(title: "Логировать все действия", desc: "Логирует все действия пользователя.", isOn: $theme.devLogActions)

            Button {
                path.append(.settings(.logs))
            } label: {
                HStack {
                    Text("Просмотреть все логи")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(theme.c.ink)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(theme.c.muted)
                }
                .padding(.horizontal, 16)
                .frame(height: 52)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .glassCard(radius: 18)
            }
            .buttonStyle(.plain)
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 14, weight: .heavy))
            .foregroundColor(theme.c.muted)
            .padding(.top, 4)
    }

    private func lockedRow(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(theme.c.ink)
            Spacer()
            Toggle("", isOn: .constant(true))
                .labelsHidden()
                .tint(theme.c.green)
                .disabled(true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 18)
    }

    private func miniDesc(_ style: MiniPlayerStyle) -> String {
        switch style {
        case .fill: return "Заполняет плашку по состоянию проигрывания."
        case .strip: return "Показывает полоску по состоянию проигрывания."
        case .none: return "Не заполняет по состоянию проигрывания."
        }
    }

    @ViewBuilder
    private func miniPreview(_ style: MiniPlayerStyle) -> some View {
        ZStack(alignment: .leading) {
            Capsule().fill(theme.c.muted.opacity(0.20)).frame(width: 64, height: 26)
            if style == .fill {
                GeometryReader { g in
                    LinearGradient(colors: [theme.accent.opacity(0.62), theme.accent.opacity(0.22)], startPoint: .leading, endPoint: .trailing)
                        .frame(width: g.size.width * 0.55)
                }
                .frame(width: 64, height: 26)
                .clipShape(Capsule())
            }
            if style == .strip {
                Capsule().fill(theme.accent).frame(width: 32, height: 2.5).offset(x: 8, y: 9)
            }
            HStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 4, style: .continuous).fill(theme.c.cardTop).frame(width: 14, height: 14)
                VStack(alignment: .leading, spacing: 2) {
                    Capsule().fill(theme.c.ink.opacity(0.40)).frame(width: 20, height: 4)
                    Capsule().fill(theme.c.muted.opacity(0.55)).frame(width: 14, height: 3)
                }
                Spacer(minLength: 0)
            }
            .padding(.leading, 6)
        }
        .frame(width: 64, height: 26)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(theme.c.line, lineWidth: 1))
    }
}

// MARK: - Обновление (экран)

struct FlowingSwiftedText: View {
    @EnvironmentObject private var theme: ThemeStore
    let fontSize: CGFloat

    private var blue: Color { Color(red: 0.10, green: 0.42, blue: 0.95) }
    private var red: Color { Color(red: 0.95, green: 0.15, blue: 0.14) }

    private func gradient(phase: Double) -> LinearGradient {
        let shift = CGFloat(phase) * 2.3 - 0.65
        return LinearGradient(
            stops: [
                .init(color: blue, location: 0.00),
                .init(color: Color(red: 0.16, green: 0.52, blue: 1.0), location: 0.24),
                .init(color: Color(red: 0.86, green: 0.22, blue: 0.32), location: 0.48),
                .init(color: red, location: 0.68),
                .init(color: Color(red: 1.0, green: 0.38, blue: 0.20), location: 0.84),
                .init(color: blue, location: 1.00)
            ],
            startPoint: UnitPoint(x: shift - 0.25, y: 0.5),
            endPoint: UnitPoint(x: shift + 0.85, y: 0.5)
        )
    }

    private func text(_ gradient: LinearGradient) -> some View {
        Text("Swifted")
            .font(.system(size: fontSize, weight: .black))
            .foregroundStyle(gradient)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
    }

    var body: some View {
        Group {
            if theme.animations {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                    let phase = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2.4) / 2.4
                    text(gradient(phase: phase))
                }
            } else {
                text(gradient(phase: 0.34))
            }
        }
        .accessibilityLabel("Swifted")
    }
}

struct UpdateLogoCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let version: String
    var compact: Bool = false

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white)
                RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.black.opacity(0.25), lineWidth: 1)
                Text("EM")
                    .font(.system(size: compact ? 16 : 26, weight: .black))
                    .italic()
                    .foregroundColor(.black)
            }
            .frame(width: compact ? 46 : 78, height: compact ? 46 : 78)

            VStack(alignment: .leading, spacing: 1) {
                Text("Explir Music")
                    .font(.system(size: compact ? 16 : 22, weight: .black))
                    .foregroundColor(theme.c.ink)
                FlowingSwiftedText(fontSize: compact ? 16 : 22)
                Text("version: \(version)")
                    .font(.system(size: compact ? 13 : 17, weight: .black))
                    .foregroundColor(theme.c.ink)
            }
            Spacer(minLength: 0)
        }
    }
}

struct UpdatePageView: View {
    @EnvironmentObject private var theme: ThemeStore
    @Binding var path: [Route]

    @State private var loading = true
    @State private var check: UpdateCheck?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Обновление")
                .font(.system(size: 30, weight: .black))
                .foregroundColor(theme.c.ink)
                .padding(.top, 4)

            UpdateLogoCard(version: AppInfo.version)

            Text("Уведомление об обновлении клиента будут поставляться через это приложение. Обновлять придется через Sideloadly или Sidestore.")
                .font(.system(size: 12, weight: .heavy))
                .foregroundColor(theme.c.ink)
                .fixedSize(horizontal: false, vertical: true)

            if loading {
                SkeletonView(radius: 12).frame(height: 50)
            } else if let info = check?.info, check?.hasUpdate == true {
                updateAvailable(info)
            } else {
                Button {
                    Task { await load() }
                } label: {
                    Text("Нет обновлений")
                        .font(.system(size: 17, weight: .heavy))
                        .foregroundColor(theme.c.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(RoundedRectangle(cornerRadius: 25, style: .continuous).fill(theme.c.muted.opacity(0.22)))
                }
                .buttonStyle(.plain)
            }
        }
        .task { await load() }
    }

    @MainActor
    private func load() async {
        loading = true
        let c = await APIClient.shared.checkClientUpdate()
        check = c
        loading = false
    }

    @ViewBuilder
    private func updateAvailable(_ info: UpdateInfo) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                HStack(spacing: 10) {
                    Text(info.release)
                        .font(.system(size: 18, weight: .heavy))
                        .foregroundColor(theme.c.ink)
                    Image(systemName: "star.fill")
                        .foregroundColor(.red)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .glassPill(radius: 23)

                Button {
                    path.append(.updateDetails(info))
                } label: {
                    Text("Сведения")
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundColor(theme.c.ink)
                        .frame(width: 120, height: 46)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .glassPill(radius: 23, interactive: true)
            }

            Text("Внимание про обновление:")
                .font(.system(size: 15, weight: .heavy))
                .foregroundColor(theme.c.ink)

            Text(info.changelog.isEmpty ? "1. Содержит новые функции\n2. Обновляет Expire Time" : info.changelog)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(theme.c.ink)
                .fixedSize(horizontal: false, vertical: true)

            Text("Если у вас случилась ошибка, напишите нам: agent@explir.ru")
                .font(.system(size: 14, weight: .heavy))
                .foregroundColor(theme.c.ink)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                Button {
                    path.append(.settings(.logs))
                } label: {
                    Text("Журнал ошибок")
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundColor(theme.c.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .glassPill(radius: 23, interactive: true)

                Button {
                    openUpdate(info)
                } label: {
                    Text("Открыть")
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundColor(theme.c.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .glassPill(radius: 23, interactive: true)
            }
        }
    }

    private func openUpdate(_ info: UpdateInfo) {
        let link = info.testflight.isEmpty ? info.ipaURL : info.testflight
        let s = link.isEmpty ? "https://m.explir.ru/app/" : (link.hasPrefix("http") ? link : "https://m.explir.ru" + link)
        if let url = URL(string: s) { UIApplication.shared.open(url) }
    }
}

// MARK: - Сведения об обновлении

struct UpdateDetailsView: View {
    @EnvironmentObject private var theme: ThemeStore
    let info: UpdateInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Обновление / \(info.release)")
                .font(.system(size: 30, weight: .black))
                .foregroundColor(theme.c.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .padding(.top, 4)

            UpdateLogoCard(version: info.release, compact: true)

            VStack(spacing: 10) {
                infoRow("Версия:", info.version)
                infoRow("Пакет:", info.package)
                infoRow("Трансфер:", info.transfer.isEmpty ? "\(info.version) WC" : info.transfer)
                infoRow("Сервер:", "m.explir.ru")
                infoRow("Пакет:", Bundle.main.bundleIdentifier ?? "com.explir.music")
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 18)

            Text("ChangeLog")
                .font(.system(size: 30, weight: .black))
                .foregroundColor(theme.c.ink)

            VStack(alignment: .leading, spacing: 8) {
                Text("Обновлять придется через Sideloadly или Sidestore.")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                Text("Изменения:")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                Text(info.changelog.isEmpty ? "+1 +2 +3" : info.changelog)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(theme.c.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 20)

            Button {
                openSite()
            } label: {
                Text("Перейти на сайт для скачивания образа")
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .glassPill(radius: 27, interactive: true)
        }
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).font(.system(size: 15, weight: .heavy)).foregroundColor(theme.c.ink)
            Spacer()
            Text(value).font(.system(size: 15, weight: .heavy)).foregroundColor(theme.c.ink).lineLimit(1)
        }
    }

    private func openSite() {
        let link = info.ipaURL.isEmpty ? info.testflight : info.ipaURL
        let s = link.isEmpty ? "https://m.explir.ru/app/" : (link.hasPrefix("http") ? link : "https://m.explir.ru" + link)
        if let url = URL(string: s) { UIApplication.shared.open(url) }
    }
}

// MARK: - Сведения о пакете (нажатие на Версию)

struct PackageInfoView: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var expiry = ExpiryManager.shared

    private let expiryRed = Color(red: 0.92, green: 0.18, blue: 0.16)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Обновление / \(AppInfo.version)")
                .font(.system(size: 30, weight: .black))
                .foregroundColor(theme.c.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .padding(.top, 4)

            UpdateLogoCard(version: AppInfo.version, compact: true)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("EXPIRES IN (7):")
                        .font(.system(size: 18, weight: .black))
                        .foregroundColor(theme.c.ink)
                    Text(expiry.isExpired ? "Срок работы истёк — перезалейте приложение" : "Осталось: \(expiry.detailedRemaining)")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(expiry.isExpired ? expiryRed : theme.c.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
                ZStack {
                    Circle()
                        .stroke(theme.c.muted.opacity(0.3), lineWidth: 4)
                        .frame(width: 42, height: 42)
                    Circle()
                        .trim(from: 0, to: max(0.025, min(1, expiry.progress)))
                        .stroke(expiry.isExpired ? expiryRed : theme.c.ink, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: 42, height: 42)
                    Text("\(expiry.daysLeft)")
                        .font(.system(size: 16, weight: .black))
                        .foregroundColor(expiry.isExpired ? expiryRed : theme.c.ink)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .frame(minHeight: 68)
            .frame(maxWidth: .infinity)
            .glassPill(radius: 29)

            VStack(spacing: 10) {
                infoRow("Версия:", AppInfo.shortVersion)
                infoRow("Пакет:", "R\(AppInfo.build)")
                infoRow("Трансфер:", "\(AppInfo.shortVersion) WC")
                infoRow("Сервер:", "m.explir.ru")
                infoRow("Пакет:", Bundle.main.bundleIdentifier ?? "com.explir.music")
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 18)
        }
        .onAppear {
            expiry.refresh(force: true)
        }
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).font(.system(size: 15, weight: .heavy)).foregroundColor(theme.c.ink)
            Spacer()
            Text(value).font(.system(size: 15, weight: .heavy)).foregroundColor(theme.c.ink).lineLimit(1)
        }
    }
}

// MARK: - Эквалайзер (страница)

struct EqualizerPageView: View {
    @EnvironmentObject private var theme: ThemeStore

    var body: some View {
        VStack(spacing: 12) {
            Text("Эквалайзер")
                .font(.system(size: 28, weight: .black))
                .foregroundColor(theme.c.ink)
                .padding(.top, 4)
            Text("Настройте звук по своему вкусу")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(theme.c.muted)

            band("60 Гц", value: $theme.eqLow)
            band("230 Гц", value: $theme.eqMidLow)
            band("910 Гц", value: $theme.eqMid)
            band("3.6 кГц", value: $theme.eqMidHigh)
            band("14 кГц", value: $theme.eqHigh)

            Button {
                theme.resetEqualizer()
            } label: {
                Text("Сбросить")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .glassPill(radius: 23, interactive: true)
            .padding(.top, 8)
        }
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
}

// MARK: - Логи

struct LogsPageView: View {
    @EnvironmentObject private var theme: ThemeStore
    @ObservedObject private var logs = ActionLogStore.shared
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Логи")
                        .font(.system(size: 28, weight: .black))
                        .foregroundColor(theme.c.ink)
                    Text("Записей: \(logs.entries.count) · точный отчёт по категориям")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(theme.c.muted)
                }
                Spacer(minLength: 0)
                if !logs.entries.isEmpty {
                    Button {
                        UIPasteboard.general.string = logs.exportText()
                        copied = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { copied = false }
                    } label: {
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(theme.c.blue)
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Скопировать логи")

                    ShareLink(item: logs.exportText()) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(theme.c.blue)
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Поделиться логами")
                }
                Button("Очистить") { logs.clear() }
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(Color(red: 0.90, green: 0.20, blue: 0.18))
                    .buttonStyle(.plain)
            }
            .padding(.top, 4)

            if logs.entries.isEmpty {
                Text("Логов пока нет. Включите «Логировать все действия» в подробной настройке.")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(theme.c.muted)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassCard(radius: 18)
            } else {
                LazyVStack(alignment: .leading, spacing: 7) {
                    ForEach(logs.entries) { entry in
                        logCard(entry)
                    }
                }
            }
        }
    }

    private func logCard(_ entry: AppLogEntry) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Text(entry.category.uppercased())
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(theme.c.blue)
                Text(entry.level.uppercased())
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(levelColor(entry.level))
                Spacer(minLength: 0)
                Text(Self.timeFormatter.string(from: entry.timestamp))
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(theme.c.muted)
            }
            Text(entry.message)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(theme.c.ink)
                .fixedSize(horizontal: false, vertical: true)
            if !entry.details.isEmpty {
                Text(detailsText(entry.details))
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(theme.c.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 12)
    }

    private func detailsText(_ details: [String: String]) -> String {
        details.keys.sorted().map { "\($0)=\(details[$0] ?? "")" }.joined(separator: " · ")
    }

    private func levelColor(_ level: String) -> Color {
        switch level.lowercased() {
        case "error": return Color(red: 0.92, green: 0.16, blue: 0.16)
        case "warn": return Color(red: 0.90, green: 0.56, blue: 0.08)
        case "debug": return theme.c.muted
        default: return theme.c.green
        }
    }

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH:mm:ss.SSS"
        return f
    }()
}
