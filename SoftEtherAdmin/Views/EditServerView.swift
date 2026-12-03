import SwiftUI

struct EditServerView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss

    @State var profile: ServerProfile
    let isNew: Bool
    @State private var password = ""
    @State private var showPassword = false

    var body: some View {
        NavigationStack {
            Form {
                Section("显示") {
                    TextField("名称（可选）", text: $profile.name)
                }
                Section("连接") {
                    TextField("主机 / IP", text: $profile.host)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    TextField("端口", value: $profile.port, format: .number)
                        .keyboardType(.numberPad)
                    Toggle("使用 HTTPS", isOn: $profile.useTLS)
                    Toggle("允许自签名证书", isOn: $profile.allowInsecureTLS)
                }
                Section("身份") {
                    TextField("Hub 名称（留空 = 服务器管理员）", text: $profile.hubName)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    HStack {
                        Group {
                            if showPassword {
                                TextField(isNew ? "管理员密码" : "密码（留空则不修改）", text: $password)
                            } else {
                                SecureField(isNew ? "管理员密码" : "密码（留空则不修改）", text: $password)
                            }
                        }
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        Button {
                            showPassword.toggle()
                        } label: {
                            Image(systemName: showPassword ? "eye.slash" : "eye")
                        }
                    }
                }
                Section {
                    Text("入口是 `https://主机:端口/api/`。云服务器请优先填 5555，不要用 443：很多安全组没放行 443，App 会显示连接超时。需要 SoftEther 2019 年 6 月之后的版本，并打开「允许自签名证书」。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle(isNew ? "添加服务器" : "编辑服务器")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(!canSave)
                }
            }
            .onAppear {
                if !isNew {
                    password = KeychainStore.load(id: profile.id)
                }
            }
        }
    }

    private var canSave: Bool {
        !profile.host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && (1...65535).contains(profile.port)
            && (isNew ? !password.isEmpty : true)
    }

    private func save() {
        profile.host = profile.host.trimmingCharacters(in: .whitespacesAndNewlines)
        profile.hubName = profile.hubName.trimmingCharacters(in: .whitespacesAndNewlines)
        if profile.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            profile.name = profile.host
        }
        let existing = isNew ? "" : KeychainStore.load(id: profile.id)
        let stored = password.isEmpty ? existing : password
        state.upsert(profile, password: stored)
        dismiss()
    }
}
