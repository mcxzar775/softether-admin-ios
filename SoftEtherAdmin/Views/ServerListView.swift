import SwiftUI

struct ServerListView: View {
    @EnvironmentObject private var state: AppState
    @State private var editing: ServerProfile?
    @State private var isCreating = false

    var body: some View {
        NavigationStack {
            Group {
                if state.profiles.isEmpty {
                    EmptyStateView(
                        image: "server.rack",
                        title: "还没有 VPN 服务器",
                        message: "添加一台 SoftEther VPN Server，用管理员密码通过 JSON-RPC 管理它。"
                    )
                } else {
                    List {
                        ForEach(state.profiles) { profile in
                            Button {
                                Task { await state.connect(profile) }
                            } label: {
                                ServerRow(profile: profile, busy: state.isConnecting)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    state.deleteProfile(profile)
                                } label: {
                                    Label("删除", systemImage: "trash")
                                }
                                Button {
                                    editing = profile
                                } label: {
                                    Label("编辑", systemImage: "pencil")
                                }
                                .tint(.indigo)
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("SE 管理")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isCreating = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $isCreating) {
                EditServerView(profile: .blank(), isNew: true)
            }
            .sheet(item: $editing) { profile in
                EditServerView(profile: profile, isNew: false)
            }
            .overlay {
                if state.isConnecting {
                    ProgressView("正在连接…")
                        .padding(20)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }
            .alert("无法连接", isPresented: Binding(
                get: { state.errorMessage != nil && !state.isConnected },
                set: { if !$0 { state.errorMessage = nil } }
            )) {
                Button("好", role: .cancel) { state.errorMessage = nil }
            } message: {
                Text(state.errorMessage ?? "")
            }
        }
    }
}

struct ServerRow: View {
    let profile: ServerProfile
    let busy: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "shield.lefthalf.filled")
                .font(.title2)
                .foregroundStyle(AppTheme.accent)
                .frame(width: 36)
            VStack(alignment: .leading, spacing: 4) {
                Text(profile.name.isEmpty ? profile.host : profile.name)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(profile.displayHost)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(profile.roleLabel)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            Spacer()
            if busy {
                ProgressView()
            } else {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 4)
    }
}
