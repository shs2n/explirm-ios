import SwiftUI

extension TAQTag {
    var borderColor: Color {
        switch self {
        case .ac, .r: return Color(red: 0.12, green: 0.22, blue: 0.53)
        case .warn: return Color(red: 0.54, green: 0.35, blue: 0.04)
        case .clear: return Color(red: 0.14, green: 0.35, blue: 0.30)
        case .e: return Color(red: 0.56, green: 0.14, blue: 0.19)
        }
    }

    var textColor: Color {
        switch self {
        case .ac, .r: return Color(red: 0.09, green: 0.16, blue: 0.42)
        case .warn: return Color(red: 0.48, green: 0.30, blue: 0.0)
        case .clear: return Color(red: 0.09, green: 0.28, blue: 0.24)
        case .e: return Color(red: 0.48, green: 0.11, blue: 0.15)
        }
    }

    var bgColor: Color {
        switch self {
        case .ac, .r: return Color.white
        case .warn: return Color(red: 1.0, green: 0.97, blue: 0.90)
        case .clear: return Color(red: 0.95, green: 0.99, blue: 0.97)
        case .e: return Color(red: 1.0, green: 0.95, blue: 0.96)
        }
    }
}

struct TAQBadge: View {
    let tag: TAQTag

    var body: some View {
        Text(tag.label)
            .font(.system(size: 10, weight: .heavy))
            .foregroundColor(tag.textColor)
            .padding(.horizontal, 4)
            .frame(minWidth: 20, minHeight: 16)
            .background(tag.bgColor)
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(tag.borderColor, lineWidth: 1.2)
            )
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
    }
}

struct CoverView: View {
    let url: URL?
    var size: CGFloat = 52
    var radius: CGFloat = 12

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(
                    LinearGradient(
                        gradient: Gradient(colors: [Theme.coverBlue, Theme.coverBlueDark]),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Text("EM")
                .font(.system(size: max(10, size * 0.28), weight: .heavy))
                .italic()
                .foregroundColor(Color.white.opacity(0.92))
            if let url = url {
                AsyncImage(url: url) { phase in
                    if case .success(let image) = phase {
                        image
                            .resizable()
                            .scaledToFill()
                    }
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .stroke(Color(red: 0.15, green: 0.29, blue: 0.56).opacity(0.75), lineWidth: 1.2)
        )
    }
}

struct StarButton: View {
    let isLiked: Bool
    var size: CGFloat = 20
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isLiked ? "star.fill" : "star")
                .font(.system(size: size, weight: .semibold))
                .foregroundColor(isLiked ? Theme.ink : Color(white: 0.55))
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct TrackRowView: View {
    let track: Track
    let isCurrent: Bool
    let isPlaying: Bool
    let isLiked: Bool
    let onTap: () -> Void
    let onLike: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onTap) {
                HStack(spacing: 10) {
                    CoverView(url: APIClient.coverURL(track.cover), size: 50, radius: 12)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text(track.title)
                                .font(.system(size: 14.5, weight: .bold))
                                .foregroundColor(Theme.ink)
                                .lineLimit(1)
                            if let tag = TAQTag.normalize(track.taq) {
                                TAQBadge(tag: tag)
                            }
                        }
                        Text(track.artist)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.muted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Text(formatTime(track.durationValue))
                        .font(.system(size: 12, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(Theme.muted)
                }
            }
            .buttonStyle(.plain)

            StarButton(isLiked: isLiked, size: 18, action: onLike)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .glassCard(radius: 18)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(isCurrent ? Theme.green.opacity(0.65) : Color.clear, lineWidth: 1.5)
        )
    }
}

struct PlayerProgressBar: View {
    let current: Double
    let duration: Double
    let onSeek: (Double) -> Void

    @State private var draggingFraction: Double?

    private var fraction: CGFloat {
        if let dragging = draggingFraction {
            return CGFloat(max(0, min(1, dragging)))
        }
        guard duration > 0 else { return 0 }
        return CGFloat(max(0, min(1, current / duration)))
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let barHeight: CGFloat = 10
            let filled = max(0, min(width, width * fraction))
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [Color(white: 0.70), Color(white: 0.79)]),
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(height: barHeight)
                Capsule()
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [Theme.greenLight, Theme.green]),
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: filled, height: barHeight)
                Circle()
                    .fill(Color.white)
                    .overlay(Circle().stroke(Theme.green, lineWidth: 2))
                    .frame(width: 18, height: 18)
                    .shadow(color: Color.black.opacity(0.2), radius: 2, x: 0, y: 1)
                    .offset(x: filled - 9)
            }
            .frame(width: width, height: 24)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let position = Double(max(0, min(1, value.location.x / max(width, 1))))
                        draggingFraction = position
                    }
                    .onEnded { value in
                        let position = Double(max(0, min(1, value.location.x / max(width, 1))))
                        draggingFraction = nil
                        if duration > 0 {
                            onSeek(position * duration)
                        }
                    }
            )
        }
        .frame(height: 24)
    }
}
