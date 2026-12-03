import SwiftUI

struct CreateHubView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var password = ""
    @State private var online = true
    @State private var maxSession = 0
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("虚拟 Hub") {
                    TextField("名称", text: $name)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("Hub 管理员密码（可选）", text: $password)
                    Toggle("创建后立即上线", isOn: $online)
                    TextField("最大会话数（0 表示不限制）", value: $maxSession, format: .number)
                        .keyboardType(.numberPad)
                }
            }
            .navigationTitle("新建 Hub")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("创建") {
                        Task { await create() }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || busy)
                }
            }
            .overlay { if busy { ProgressView() } }
            .alert("无法创建", isPresented: Binding(
                get: { error != nil },
                set: { if !$0 { error = nil } }
            )) {
                Button("好", role: .cancel) { error = nil }
            } message: {
                Text(error ?? "")
            }
        }
    }

    private func create() async {
        busy = true
        defer { busy = false }
        do {
            try await state.client?.createHub(
                name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                password: password,
                online: online,
                maxSession: maxSession
            )
            await state.refreshAll()
            state.showToast("已创建 \(name)")
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
