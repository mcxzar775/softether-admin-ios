import SwiftUI

struct HubListView: View {
    @EnvironmentObject private var state: AppState
    @State private var creating = false
    @State private var pendingDelete: HubSummary?

    var body: some View {
        NavigationStack {
            Group {
                if state.hubs.isEmpty {
                    EmptyStateView(
                        image: "square.stack.3d.up",
                        title: "没有虚拟 Hub",
                        message: state.connectedProfile?.isServerAdmin == true
                            ? "点右上角创建一个虚拟 Hub。"
                            : "当前 Hub 管理员看不到其他 Hub。"
                    )
                } else {
                    List {
                        ForEach(state.hubs) { hub in
                            NavigationLink {
                                HubDetailView(hubName: hub.name)
                            } label: {
                                HubRow(hub: hub)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                if state.connectedProfile?.isServerAdmin == true {
                                    Button(role: .destructive) {
                                        pendingDelete = hub
                                    } label: {
                                        Label("删除", systemImage: "trash")
                                    }
                                }
                                Button {
                                    Task {
                                        await state.run({
                                            try await state.client?.setHubOnline(name: hub.name, online: !hub.online)
                                        }, success: hub.online ? "已离线" : "已上线")
                                    }
                                } label: {
                                    Label(hub.online ? "离线" : "上线", systemImage: hub.online ? "pause.circle" : "play.circle")
                                }
                                .tint(hub.online ? .orange : .green)
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("虚拟 Hub")
            .toolbar {
                if state.connectedProfile?.isServerAdmin == true {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { creating = true } label: { Image(systemName: "plus") }
                    }
                }
            }
            .sheet(isPresented: $creating) {
                CreateHubView()
            }
            .refreshable { await state.refreshAll() }
            .confirmationDialog("删除虚拟 Hub", isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            ), titleVisibility: .visible) {
                Button("删除 \(pendingDelete?.name ?? "")", role: .destructive) {
                    guard let hub = pendingDelete else { return }
                    Task {
                        await state.run({
                            try await state.client?.deleteHub(name: hub.name)
                        }, success: "已删除 \(hub.name)")
                    }
                }
                Button("取消", role: .cancel) { pendingDelete = nil }
            } message: {
                Text("会断开该 Hub 上的全部会话，用户和配置也会一起删除，而且无法恢复。")
            }
        }
    }
}

struct HubRow: View {
    let hub: HubSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(hub.name)
                    .font(.headline)
                Spacer()
                StatusPill(text: hub.online ? "在线" : "离线", color: hub.online ? AppTheme.online : .secondary)
            }
            HStack(spacing: 16) {
                labeled("用户", hub.users)
                labeled("会话", hub.sessions)
                labeled("登录", hub.logins)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }

    private func labeled(_ title: String, _ value: Int) -> some View {
        Text("\(title) \(Formatters.number(value))")
    }
}
