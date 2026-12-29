import SwiftUI

struct MessageRow: View {
    let row: ChatRow
    let onTap: (DBMessage) -> Void
    let onLongPress: (DBMessage) -> Void

    var body: some View {
        VStack(spacing: 8) {
            let first = row.item.messages[0]
            HStack {
                if first.isOutgoing { Spacer(minLength: 60) }
                content(first)
                    .padding(10)
                    .background(first.isOutgoing ? Color.blue.opacity(0.2) : Color.gray.opacity(0.15),
                                in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.orange, lineWidth: row.isHighlighted ? 3 : 0))
                if !first.isOutgoing { Spacer(minLength: 60) }
            }
        }
    }

    @ViewBuilder private func content(_ first: DBMessage) -> some View {
        if first.messageType == "image" {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(100)),
                                     count: min(row.item.messages.count, 2))) {
                ForEach(row.item.messages, id: \.id) { message in
                    AsyncImage(url: URL(string: message.metadata.remoteUrl)) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        Color.gray.opacity(0.3)
                    }
                    // Fixed size from metadata ratio, so loading never shifts the scroll.
                    .frame(width: 100, height: 100 * message.metadata.height / message.metadata.width)
                    .clipped()
                    .contentShape(Rectangle())
                    .onTapGesture { onTap(message) }
                    .onLongPressGesture { onLongPress(message) }
                }
            }
            .fixedSize()
        } else {
            Text(first.body)
                .contentShape(Rectangle())
                .onTapGesture { onTap(first) }
                .onLongPressGesture { onLongPress(first) }
        }
    }
}

struct CollageSelection: Hashable {
    let messages: [DBMessage]
    var selectedId: String

    static func == (a: Self, b: Self) -> Bool {
        a.selectedId == b.selectedId && a.messages.map(\.id) == b.messages.map(\.id)
    }
    func hash(into hasher: inout Hasher) {
        hasher.combine(selectedId)
        hasher.combine(messages.map(\.id))
    }
}

struct CollageDetailView: View {
    @State var selection: CollageSelection

    var body: some View {
        TabView(selection: $selection.selectedId) {
            ForEach(selection.messages, id: \.id) { message in
                AsyncImage(url: URL(string: message.metadata.remoteUrl)) { image in
                    image.resizable().scaledToFit()
                } placeholder: {
                    ProgressView()
                }
                .tag(message.id)
            }
        }
        .tabViewStyle(.page)
        .background(.black)
        .navigationTitle("\(selection.messages.count) Photos")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct DateHeader: View {
    let date: Date

    var body: some View {
        Text(date, format: .dateTime.day().month().year())
            .font(.caption)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(.regularMaterial, in: Capsule())
            .frame(maxWidth: .infinity)
    }
}
