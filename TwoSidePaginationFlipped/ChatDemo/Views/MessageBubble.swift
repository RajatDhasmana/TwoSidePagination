import SwiftUI

struct MessageBubble: View {
    let message: Message

    var body: some View {
        HStack {
            if message.isMine { Spacer(minLength: 60) }
            VStack(alignment: .trailing, spacing: 4) {
                Text(message.text)
                Text(message.sentAt, style: .time)
                    .font(.caption2)
                    .opacity(0.7)
            }
            .padding(10)
            .foregroundStyle(message.isMine ? Color.white : Color.primary)
            .background(message.isMine ? Color.blue : Color.gray.opacity(0.18),
                        in: .rect(cornerRadius: 14))
            if !message.isMine { Spacer(minLength: 60) }
        }
    }
}
