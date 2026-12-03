import SwiftUI

struct EditUserView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss

    let hubName: String
    let existing: UserSummary?
    var onSaved: () async -> Void

    @State private var name = ""
    @State private var realName = ""
    @State private var note = ""
    @State private var group = ""
    @State private var password = ""
    @State private var auth: UserAuthType = .password
    @State private var busy = false
    @State private var error: String?

    private var isNew: Bool { existing == nil }

    var body: some View {
        NavigationStack {
            Form {
                Section("账号") {
                    TextField("用户名", text: $name)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .disabled(!isNew)
                    TextField("显示名", text: $realName)
                    TextField("备注", text: $note)
                    TextField("用户组（可选）", text: $group)
                        .textInputAutocapitalization(.never)
                }
                Section("认证") {
                    Picker("方式", selection: $auth) {
                        ForEach(UserAuthType.allCases) { item in
                            Text(item.title).tag(item)
                        }
                    }
                    if auth == .password {
                        SecureField(isNew ? "密码" : "新密码（留空则不修改）", text: $password)
                    } else {
                        Text("当前版本的编辑器主要支持密码用户。其他认证方式可以创建占位账号，证书和 RADIUS 细节请用电脑上的 Server Manager 补全。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle(isNew ? "新建用户" : "编辑用户")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { Task { await save() } }
                        .disabled(!canSave || busy)
                }
            }
            .onAppear {
                if let existing {
                    name = existing.name
                    realName = existing.realName
                    note = existing.note
                    group = existing.group
                    auth = existing.auth
                }
            }
            .overlay { if busy { ProgressView() } }
            .alert("无法保存", isPresented: Binding(
                get: { error != nil },
                set: { if !$0 { error = nil } }
            )) {
                Button("好", role: .cancel) { error = nil }
            } message: {
                Text(error ?? "")
            }
        }
    }

    private var canSave: Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return false }
        if isNew && auth == .password && password.isEmpty { return false }
        return true
    }

    private func save() async {
        guard let client = state.client else { return }
        busy = true
        defer { busy = false }
        do {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            if isNew {
                if auth == .password {
                    try await client.createPasswordUser(
                        hub: hubName,
                        name: trimmed,
                        realName: realName,
                        note: note,
                        password: password,
                        group: group
                    )
                } else {
                    _ = try await client.call("CreateUser", [
                        "HubName_str": hubName,
                        "Name_str": trimmed,
                        "Realname_utf": realName,
                        "Note_utf": note,
                        "GroupName_str": group,
                        "AuthType_u32": auth.rawValue
                    ])
                }
            } else {
                var user = try await client.getUser(hub: hubName, name: trimmed)
                user.set("Realname_utf", realName)
                user.set("Note_utf", note)
                user.set("GroupName_str", group)
                user.set("AuthType_u32", auth.rawValue)
                if auth == .password && !password.isEmpty {
                    user.set("Auth_Password_str", password)
                }
                try await client.setUser(user)
            }
            await onSaved()
            state.showToast("已保存 \(trimmed)")
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
