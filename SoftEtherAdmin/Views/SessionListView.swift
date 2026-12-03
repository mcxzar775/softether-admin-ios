import SwiftUI

struct SessionListView: View {
    @EnvironmentObject private var state: AppState
    let hubName: String
    @Binding var sessions: [SessionSummary]
    var onReload: () async -> Void

    @State private var pending: SessionSummary?

    var body: some View {
        List {
            if sessions.isEmpty {
                EmptyStateView(image: "wifi.slash", title: "当前没有会话", message: "有客户端连上这个 Hub 之后会出现在这里。")
                    .listRowBackground(Color.clear)
            }
            ForEach(sessions) { session in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(session.username.isEmpty ? session.name : session.username)
                            .font(.headline)
                        Spacer()
                        StatusPill(text: session.kindLabel, color: .indigo)
                    }
                    Text(session.name)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack {
                        if !session.clientIP.isEmpty {
                            Text(session.clientIP)
                        }
                        if !session.hostname.isEmpty {
                            Text(session.hostname)
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    HStack {
                        Text("流量 \(Formatters.bytes(session.packetSize))")
                        Text("TCP \(session.currentTCP)")
                    }
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                }
                .padding(.vertical, 4)
                .swipeActions {
                    Button(role: .destructive) {
                        pending = session
                    } label: {
                        Label("断开", systemImage: "xmark.circle")
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .confirmationDialog("断开会话", isPresented: Binding(
            get: { pending != nil },
            set: { if !$0 { pending = nil } }
        )) {
            Button("断开 \(pending?.username ?? "")", role: .destructive) {
                guard let session = pending else { return }
                Task {
                    await state.run({
                        try await state.client?.deleteSession(hub: hubName, name: session.name)
                    }, success: "已断开")
                    await onReload()
                }
            }
            Button("取消", role: .cancel) { pending = nil }
        }
    }
}
