import SwiftUI

struct UserListView: View {
    @EnvironmentObject private var state: AppState
    let hubName: String
    @Binding var users: [UserSummary]
    var onReload: () async -> Void

    @State private var creating = false
    @State private var editing: UserSummary?
    @State private var pendingDelete: UserSummary?
    @State private var query = ""

    private var filtered: [UserSummary] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return users }
        return users.filter {
            $0.name.lowercased().contains(q)
                || $0.realName.lowercased().contains(q)
                || $0.note.lowercased().contains(q)
        }
    }

    var body: some View {
        List {
            if users.isEmpty {
                EmptyStateView(image: "person.crop.circle.badge.plus", title: "还没有用户", message: "创建一个密码认证用户，即可用 SoftEther / L2TP / OpenVPN 接入。")
                    .listRowBackground(Color.clear)
            }
            ForEach(filtered) { user in
                Button {
                    editing = user
                } label: {
                    UserRow(user: user)
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    Button(role: .destructive) {
                        pendingDelete = user
                    } label: {
                        Label("删除", systemImage: "trash")
                    }
                    Button {
                        Task {
                            await state.run({
                                try await state.client?.setUserDenied(hub: hubName, name: user.name, denied: !user.denyAccess)
                            }, success: user.denyAccess ? "已允许接入" : "已禁止接入")
                            await onReload()
                        }
                    } label: {
                        Label(user.denyAccess ? "允许" : "禁止", systemImage: user.denyAccess ? "checkmark.circle" : "nosign")
                    }
                    .tint(user.denyAccess ? .green : .orange)
                }
            }
        }
        .listStyle(.insetGrouped)
        .searchable(text: $query, prompt: "搜索用户")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { creating = true } label: { Image(systemName: "person.badge.plus") }
            }
        }
        .sheet(isPresented: $creating) {
            EditUserView(hubName: hubName, existing: nil) {
                await onReload()
            }
        }
        .sheet(item: $editing) { user in
            EditUserView(hubName: hubName, existing: user) {
                await onReload()
            }
        }
        .confirmationDialog("删除用户", isPresented: Binding(
            get: { pendingDelete != nil },
            set: { if !$0 { pendingDelete = nil } }
        )) {
            Button("删除 \(pendingDelete?.name ?? "")", role: .destructive) {
                guard let user = pendingDelete else { return }
                Task {
                    await state.run({
                        try await state.client?.deleteUser(hub: hubName, name: user.name)
                    }, success: "已删除 \(user.name)")
                    await onReload()
                }
            }
            Button("取消", role: .cancel) { pendingDelete = nil }
        }
    }
}

struct UserRow: View {
    let user: UserSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(user.name)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Spacer()
                if user.denyAccess {
                    StatusPill(text: "禁止", color: AppTheme.danger)
                } else {
                    StatusPill(text: user.auth.title, color: .blue)
                }
            }
            if !user.realName.isEmpty {
                Text(user.realName).font(.subheadline).foregroundStyle(.secondary)
            }
            HStack {
                Text("登录 \(Formatters.number(user.logins))")
                Text("流量 \(Formatters.bytes(user.traffic.totalBytes))")
            }
            .font(.caption)
            .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
    }
}
