import SwiftUI

struct ListenerListView: View {
    @EnvironmentObject private var state: AppState
    @State private var newPort = 443
    @State private var showAdd = false
    @State private var pendingDelete: ListenerItem?

    var body: some View {
        NavigationStack {
            List {
                if state.connectedProfile?.isServerAdmin != true {
                    Text("监听器只能由服务器管理员管理。")
                        .foregroundStyle(.secondary)
                }
                ForEach(state.listeners) { listener in
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("TCP \(listener.port)")
                                .font(.headline)
                            if listener.error {
                                Text("端口出错")
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.danger)
                            }
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { listener.enabled },
                            set: { value in
                                Task {
                                    await state.run({
                                        try await state.client?.enableListener(port: listener.port, enabled: value)
                                    }, success: value ? "已启用 \(listener.port)" : "已停用 \(listener.port)")
                                }
                            }
                        ))
                        .labelsHidden()
                        .disabled(!(state.connectedProfile?.isServerAdmin ?? false))
                    }
                    .swipeActions {
                        if state.connectedProfile?.isServerAdmin == true {
                            Button(role: .destructive) {
                                pendingDelete = listener
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                    }
                }
            }
            .navigationTitle("监听器")
            .toolbar {
                if state.connectedProfile?.isServerAdmin == true {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showAdd = true } label: { Image(systemName: "plus") }
                    }
                }
            }
            .refreshable { await state.refreshAll() }
            .alert("添加监听端口", isPresented: $showAdd) {
                TextField("端口", value: $newPort, format: .number)
                    .keyboardType(.numberPad)
                Button("添加") {
                    Task {
                        await state.run({
                            try await state.client?.createListener(port: newPort, enabled: true)
                        }, success: "已添加 \(newPort)")
                    }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("SoftEther 会在这个 TCP 端口上同时接受管理连接和 VPN 连接。常见端口：443、992、5555、8888。")
            }
            .confirmationDialog("删除监听器", isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            )) {
                Button("删除端口 \(pendingDelete?.port ?? 0)", role: .destructive) {
                    guard let item = pendingDelete else { return }
                    Task {
                        await state.run({
                            try await state.client?.deleteListener(port: item.port)
                        }, success: "已删除")
                    }
                }
                Button("取消", role: .cancel) { pendingDelete = nil }
            }
        }
    }
}
