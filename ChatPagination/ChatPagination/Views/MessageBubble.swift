import SwiftUI

struct MessageBubble: View {
    let item: any MessageItem
    let message: DBMessage

    private var outgoing: Bool { message.direction == .outgoing }
    private let ink = Color(red: 0.10, green: 0.16, blue: 0.20)
    private let muted = Color(red: 0.34, green: 0.40, blue: 0.43)

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            if outgoing { Spacer(minLength: 30) }
            if !outgoing {
                Text(String(message.sender.prefix(1)).uppercased())
                    .font(.system(.caption, design: .rounded, weight: .bold))
                    .foregroundStyle(ink)
                    .frame(width: 32, height: 32)
                    .background(avatarColor, in: Circle())
                    .accessibilityHidden(true)
            }
            VStack(alignment: outgoing ? .trailing : .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(message.sender)
                        .fontWeight(.semibold)
                    Text(message.date, format: .dateTime.hour().minute())
                }
                .font(.system(.caption2, design: .rounded))
                .foregroundStyle(muted)
                if item is CollageMessage {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(message.body)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(ink)
                        HStack(spacing: 4) {
                            LandscapeTile(variant: 0)
                                .frame(width: 108, height: 112)
                            VStack(spacing: 4) {
                                LandscapeTile(variant: 1)
                                LandscapeTile(variant: 2)
                            }
                            .frame(width: 72, height: 112)
                        }
                        .accessibilityLabel("Three landscape reference images")
                    }
                    .padding(10)
                    .background(.white, in: RoundedRectangle(cornerRadius: 16))
                } else {
                    Text(message.body)
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(outgoing ? .white : ink)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 10)
                        .background(outgoing ? Color(red: 0.04, green: 0.40, blue: 0.37) : .white,
                                    in: RoundedRectangle(cornerRadius: 16))
                }
            }
            .frame(maxWidth: 300, alignment: outgoing ? .trailing : .leading)
            if !outgoing { Spacer(minLength: 30) }
        }
        .frame(maxWidth: .infinity, alignment: outgoing ? .trailing : .leading)
    }

    private var avatarColor: Color {
        switch message.sender {
        case "Maya": return Color(red: 0.86, green: 0.89, blue: 0.76)
        case "Leo": return Color(red: 0.79, green: 0.87, blue: 0.91)
        default: return Color(red: 0.94, green: 0.82, blue: 0.74)
        }
    }
}

/// Local, dependency-free artwork for the mock image collage.
private struct LandscapeTile: View {
    let variant: Int
    private var colors: [Color] {
        switch variant {
        case 0: return [Color(red: 0.89, green: 0.65, blue: 0.44), Color(red: 0.97, green: 0.83, blue: 0.61)]
        case 1: return [Color(red: 0.35, green: 0.60, blue: 0.64), Color(red: 0.72, green: 0.83, blue: 0.77)]
        default: return [Color(red: 0.47, green: 0.49, blue: 0.65), Color(red: 0.85, green: 0.70, blue: 0.67)]
        }
    }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            ZStack {
                LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
                Circle()
                    .fill(Color.white.opacity(0.65))
                    .frame(width: size.width * 0.22)
                    .position(x: size.width * 0.70, y: size.height * 0.28)
                Ridge(peak: 0.35)
                    .fill(Color(red: 0.23, green: 0.39, blue: 0.37).opacity(0.65))
                Ridge(peak: 0.68)
                    .fill(Color(red: 0.13, green: 0.28, blue: 0.28))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct Ridge: Shape {
    var peak: CGFloat
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: rect.height * 0.80))
        path.addLine(to: CGPoint(x: rect.width * peak, y: rect.height * 0.39))
        path.addLine(to: CGPoint(x: rect.width * 0.78, y: rect.height * 0.72))
        path.addLine(to: CGPoint(x: rect.width, y: rect.height * 0.55))
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.closeSubpath()
        return path
    }
}
