import WidgetKit
import SwiftUI
import UIKit
import AppIntents

// MARK: - Цвета виджетов (зависят от выбранной Аспекции цвета)

struct WidgetPalette {
    let bgTop: Color
    let bgBottom: Color
    let ink: Color
    let softInk: Color
    let ringTrack: Color

    init(raw: String) {
        switch raw {
        case "blue":
            bgTop = Color(red: 0.45, green: 0.61, blue: 0.94)
            bgBottom = Color(red: 0.35, green: 0.50, blue: 0.87)
            ink = .black
            softInk = Color.black.opacity(0.66)
            ringTrack = Color.black.opacity(0.18)
        case "green":
            bgTop = Color(red: 0.48, green: 0.78, blue: 0.61)
            bgBottom = Color(red: 0.35, green: 0.65, blue: 0.49)
            ink = .black
            softInk = Color.black.opacity(0.66)
            ringTrack = Color.black.opacity(0.18)
        case "white":
            bgTop = Color(red: 0.95, green: 0.95, blue: 0.93)
            bgBottom = Color(red: 0.87, green: 0.88, blue: 0.86)
            ink = .black
            softInk = Color.black.opacity(0.62)
            ringTrack = Color.black.opacity(0.16)
        case "black":
            bgTop = Color(red: 0.11, green: 0.12, blue: 0.13)
            bgBottom = Color(red: 0.04, green: 0.05, blue: 0.06)
            ink = .white
            softInk = Color.white.opacity(0.68)
            ringTrack = Color.white.opacity(0.22)
        default: // spectrum
            bgTop = Color(red: 0.63, green: 0.73, blue: 0.95)
            bgBottom = Color(red: 0.55, green: 0.66, blue: 0.91)
            ink = .black
            softInk = Color.black.opacity(0.66)
            ringTrack = Color.black.opacity(0.18)
        }
    }

    var background: LinearGradient {
        LinearGradient(colors: [bgTop, bgBottom], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

// MARK: - Запись таймлайна

struct ExplirMWidgetEntry: TimelineEntry {
    let date: Date
    let expiryStart: Date
    let nowPlaying: SharedNowPlayingSnapshot
    let iconAsset: String
    let aspectRaw: String
}

private func makeEntry(at date: Date = Date()) -> ExplirMWidgetEntry {
    let start = ExpiryStore.storedStartDate ?? date
    return ExplirMWidgetEntry(
        date: date,
        expiryStart: start,
        nowPlaying: SharedNowPlayingStore.load(),
        iconAsset: WidgetShared.iconAssetName(),
        aspectRaw: WidgetShared.aspectRaw()
    )
}

// MARK: - Провайдеры

struct ExpireTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> ExplirMWidgetEntry {
        ExplirMWidgetEntry(date: Date(), expiryStart: Date(), nowPlaying: .empty, iconAsset: "IconPrimary", aspectRaw: "spectrum")
    }

    func getSnapshot(in context: Context, completion: @escaping (ExplirMWidgetEntry) -> Void) {
        completion(makeEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ExplirMWidgetEntry>) -> Void) {
        let now = Date()
        let start = ExpiryStore.storedStartDate ?? now
        let icon = WidgetShared.iconAssetName()
        let aspect = WidgetShared.aspectRaw()
        let snapshot = SharedNowPlayingStore.load()
        var entries: [ExplirMWidgetEntry] = []
        let calendar = Calendar.current
        for offset in 0...8 {
            let date: Date
            if offset == 0 {
                date = now
            } else if let midnight = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) {
                date = midnight
            } else {
                continue
            }
            entries.append(ExplirMWidgetEntry(date: date, expiryStart: start, nowPlaying: snapshot, iconAsset: icon, aspectRaw: aspect))
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct NowPlayingTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> ExplirMWidgetEntry {
        ExplirMWidgetEntry(
            date: Date(),
            expiryStart: Date(),
            nowPlaying: SharedNowPlayingSnapshot(title: "Название трека", artist: "Исполнитель", isPlaying: true, hasTrack: true, coverData: nil, updatedAt: 0),
            iconAsset: "IconPrimary",
            aspectRaw: "spectrum"
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (ExplirMWidgetEntry) -> Void) {
        completion(makeEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ExplirMWidgetEntry>) -> Void) {
        let now = Date()
        let entry = makeEntry(at: now)
        let next = Calendar.current.date(byAdding: .minute, value: 20, to: now) ?? now.addingTimeInterval(1200)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

// MARK: - Компоненты

struct WidgetRing: View {
    let progress: Double
    let color: Color
    let track: Color
    let size: CGFloat
    let number: Int?

    var body: some View {
        ZStack {
            Circle().stroke(track, style: StrokeStyle(lineWidth: max(3, size * 0.095)))
            Circle()
                .trim(from: 0, to: max(0.035, min(1, progress)))
                .stroke(color, style: StrokeStyle(lineWidth: max(3, size * 0.095), lineCap: .round))
                .rotationEffect(.degrees(-90))
            if let number = number {
                Text("\(number)")
                    .font(.system(size: size * 0.31, weight: .black, design: .rounded))
                    .foregroundColor(color)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
            }
        }
        .frame(width: size, height: size)
    }
}

struct WidgetIconBadge: View {
    let asset: String
    let size: CGFloat
    let ink: Color

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .fill(Color.white)
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                        .stroke(Color.black.opacity(0.10), lineWidth: 1)
                )
            if let ui = UIImage(named: asset) {
                Image(uiImage: ui)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .padding(size * 0.06)
            } else {
                Image(systemName: "waveform")
                    .font(.system(size: size * 0.45, weight: .bold))
                    .foregroundColor(ink)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
    }
}

struct WidgetCover: View {
    let data: Data?
    let size: CGFloat
    let radius: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Color.white)
            if let data = data, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "music.note")
                    .font(.system(size: size * 0.36, weight: .bold))
                    .foregroundColor(Color.black.opacity(0.22))
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

struct WidgetBackgroundModifier<BG: View>: ViewModifier {
    let background: BG

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.containerBackground(for: .widget) { background }
        } else {
            content.background(background)
        }
    }
}

extension View {
    func explirWidgetBackground<BG: View>(_ bg: BG) -> some View {
        modifier(WidgetBackgroundModifier(background: bg))
    }
}

// MARK: - Expire in Widget

struct ExpireWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ExplirMWidgetEntry

    var body: some View {
        let pal = WidgetPalette(raw: entry.aspectRaw)
        let days = ExpiryStore.daysLeft(at: entry.date, start: entry.expiryStart)
        let progress = ExpiryStore.progress(at: entry.date, start: entry.expiryStart)

        Group {
            if family == .systemMedium {
                mediumView(pal: pal, days: days, progress: progress)
            } else {
                smallView(pal: pal, days: days, progress: progress)
            }
        }
        .widgetURL(URL(string: "explirm://package"))
        .explirWidgetBackground(pal.background)
    }

    private func smallView(pal: WidgetPalette, days: Int, progress: Double) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Spacer(minLength: 0)
                WidgetIconBadge(asset: entry.iconAsset, size: 46, ink: pal.ink)
            }
            Spacer(minLength: 6)
            HStack(alignment: .bottom, spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Expire in:")
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .foregroundColor(pal.ink)
                    Text("\(days) Day")
                        .font(.system(size: 17, weight: .heavy, design: .rounded))
                        .foregroundColor(pal.ink)
                        .minimumScaleFactor(0.7)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                WidgetRing(progress: progress, color: pal.ink, track: pal.ringTrack, size: 40, number: days)
            }
        }
        .padding(13)
    }

    private func mediumView(pal: WidgetPalette, days: Int, progress: Double) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 8) {
                HStack(spacing: 0) {
                    Text("Swif").foregroundColor(Color(red: 0.08, green: 0.32, blue: 0.72))
                    Text("ted").foregroundColor(pal.ink)
                }
                .font(.system(size: 32, weight: .black, design: .rounded))
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                Spacer(minLength: 0)
                WidgetIconBadge(asset: entry.iconAsset, size: 50, ink: pal.ink)
            }
            Spacer(minLength: 8)
            HStack(alignment: .center, spacing: 8) {
                Text("Expire in: \(days) Day")
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundColor(pal.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                WidgetRing(progress: progress, color: pal.ink, track: pal.ringTrack, size: 44, number: nil)
            }
        }
        .padding(16)
    }
}

struct ExplirMExpireWidget: Widget {
    let kind = "ExplirMExpireWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ExpireTimelineProvider()) { entry in
            ExpireWidgetView(entry: entry)
        }
        .configurationDisplayName("Expire in")
        .description("Сколько дней осталось до перезаливки приложения")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Now Playing Widget

struct NowPlayingWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ExplirMWidgetEntry

    var body: some View {
        let pal = WidgetPalette(raw: entry.aspectRaw)
        Group {
            if family == .systemMedium {
                mediumView(pal: pal)
            } else {
                smallView(pal: pal)
            }
        }
        .widgetURL(URL(string: "explirm://nowplaying"))
        .explirWidgetBackground(pal.background)
    }

    private var snapshot: SharedNowPlayingSnapshot { entry.nowPlaying }

    private func smallView(pal: WidgetPalette) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if snapshot.hasTrack {
                HStack(alignment: .top, spacing: 6) {
                    WidgetCover(data: snapshot.coverData, size: 74, radius: 14)
                    Spacer(minLength: 0)
                    Text("СЕЙЧАС ИГРАЕТ")
                        .font(.system(size: 8, weight: .heavy, design: .rounded))
                        .tracking(1.2)
                        .foregroundColor(pal.softInk)
                        .rotationEffect(.degrees(90))
                        .fixedSize()
                        .frame(width: 14, height: 76)
                }
                Spacer(minLength: 6)
                Text(snapshot.title)
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundColor(pal.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(snapshot.artist)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(pal.softInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            } else {
                Spacer(minLength: 0)
                Image(systemName: "music.note")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(pal.softInk)
                Text("Ничего не играет")
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .foregroundColor(pal.ink)
                    .padding(.top, 4)
                Text("Откройте ExplirM")
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundColor(pal.softInk)
                Spacer(minLength: 0)
            }
        }
        .padding(12)
    }

    private func mediumView(pal: WidgetPalette) -> some View {
        HStack(alignment: .center, spacing: 14) {
            WidgetCover(data: snapshot.coverData, size: 100, radius: 18)
            VStack(alignment: .leading, spacing: 3) {
                if snapshot.hasTrack {
                    Text(snapshot.title)
                        .font(.system(size: 17, weight: .heavy, design: .rounded))
                        .foregroundColor(pal.ink)
                        .lineLimit(2)
                        .minimumScaleFactor(0.72)
                    Text(snapshot.artist)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(pal.softInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                } else {
                    Text("Ничего не играет")
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .foregroundColor(pal.ink)
                    Text("Откройте ExplirM")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundColor(pal.softInk)
                }
                Spacer(minLength: 4)
                HStack(spacing: 20) {
                    Spacer(minLength: 0)
                    widgetControlButton(.previous, icon: "backward.end.fill", pal: pal)
                    widgetControlButton(.togglePlay, icon: snapshot.isPlaying ? "pause.fill" : "play.fill", pal: pal)
                    widgetControlButton(.next, icon: "forward.end.fill", pal: pal)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(15)
    }

    @ViewBuilder
    private func widgetControlButton(_ command: WidgetPlaybackCommand, icon: String, pal: WidgetPalette) -> some View {
        if #available(iOS 17.0, *) {
            switch command {
            case .previous:
                WidgetIntentButton(intent: WidgetPreviousIntent(), icon: icon, color: pal.ink)
            case .togglePlay:
                WidgetIntentButton(intent: WidgetTogglePlayIntent(), icon: icon, color: pal.ink)
            case .next:
                WidgetIntentButton(intent: WidgetNextIntent(), icon: icon, color: pal.ink)
            }
        } else {
            Link(destination: URL(string: "explirm://widget/\(command.rawValue)")!) {
                Image(systemName: icon)
                    .font(.system(size: 22, weight: .heavy))
                    .foregroundColor(pal.ink)
                    .frame(width: 34, height: 34)
                    .contentShape(Rectangle())
            }
        }
    }
}

@available(iOS 17.0, *)
struct WidgetIntentButton<I: AppIntent>: View {
    let intent: I
    let icon: String
    let color: Color

    var body: some View {
        Button(intent: intent) {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .heavy))
                .foregroundColor(color)
                .frame(width: 34, height: 34)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct ExplirMNowPlayingWidget: Widget {
    let kind = "ExplirMNowPlayingWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: NowPlayingTimelineProvider()) { entry in
            NowPlayingWidgetView(entry: entry)
        }
        .configurationDisplayName("Сейчас играет")
        .description("Текущий трек, обложка и управление плеером")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct ExplirMWidgetsBundle: WidgetBundle {
    var body: some Widget {
        ExplirMExpireWidget()
        ExplirMNowPlayingWidget()
    }
}

// MARK: - Интерактивные команды (iOS 17+)

@available(iOS 17.0, *)
struct WidgetTogglePlayIntent: AppIntent {
    static var title: LocalizedStringResource = "Играть или пауза"
    static var description = IntentDescription("Переключает воспроизведение в ExplirM")

    func perform() async throws -> some IntentResult {
        SharedWidgetCommand.send(.togglePlay)
        return .result()
    }
}

@available(iOS 17.0, *)
struct WidgetNextIntent: AppIntent {
    static var title: LocalizedStringResource = "Следующий трек"
    static var description = IntentDescription("Переключает на следующий трек в ExplirM")

    func perform() async throws -> some IntentResult {
        SharedWidgetCommand.send(.next)
        return .result()
    }
}

@available(iOS 17.0, *)
struct WidgetPreviousIntent: AppIntent {
    static var title: LocalizedStringResource = "Предыдущий трек"
    static var description = IntentDescription("Переключает на предыдущий трек в ExplirM")

    func perform() async throws -> some IntentResult {
        SharedWidgetCommand.send(.previous)
        return .result()
    }
}
