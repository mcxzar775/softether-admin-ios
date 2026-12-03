import SwiftUI

struct ServerSettingsView: View {
    @EnvironmentObject private var state: AppState
    @State private var confirmFlush = false
    @State private var confirmReboot = false
    @State private var ipsecSecret = ""
    @State private var defaultHub = ""
    @State private var openVPNPorts = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("当前连接") {
                    LabeledContent("服务器", value: state.connectedProfile?.displayHost ?? "—")
                    LabeledContent("身份", value: state.connectedProfile?.roleLabel ?? "—")
                    if let info = state.serverInfo {
                        LabeledContent("版本", value: info.version)
                        LabeledContent("主机名", value: info.hostName)
                    }
                    Button("断开连接", role: .destructive) {
                        state.disconnect()
                    }
                }

                if state.connectedProfile?.isServerAdmin == true {
                    Section("L2TP / IPsec") {
                        Toggle("L2TP over IPsec", isOn: ipsecBinding(\.l2tpIPsec))
                        Toggle("L2TP（无加密）", isOn: ipsecBinding(\.l2tpRaw))
                        Toggle("EtherIP / L2TPv3 over IPsec", isOn: ipsecBinding(\.etherIP))
                        SecureField("预共享密钥", text: $ipsecSecret)
                        TextField("L2TP 默认 Hub", text: $defaultHub)
                            .textInputAutocapitalization(.never)
                        Button("保存 IPsec 设置") {
                            Task { await saveIPsec() }
                        }
                    }

                    Section("OpenVPN / SSTP") {
                        Toggle("OpenVPN", isOn: openVPNBinding(\.enableOpenVPN))
                        Toggle("SSTP", isOn: openVPNBinding(\.enableSSTP))
                        TextField("OpenVPN 端口列表", text: $openVPNPorts)
                            .textInputAutocapitalization(.never)
                        Button("保存 OpenVPN 设置") {
                            Task { await saveOpenVPN() }
                        }
                    }

                    Section("维护") {
                        Button("把内存配置写入磁盘") { confirmFlush = true }
                        Button("重启 VPN Server 服务", role: .destructive) { confirmReboot = true }
                    }
                }

                Section("关于 JSON-RPC") {
                    Text("本应用通过 SoftEther 官方 JSON-RPC（`/api/`）管理服务器，不需要在手机上安装 VPN 客户端。密码保存在 iOS 钥匙串，服务器列表存在本机。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("设置")
            .onAppear {
                ipsecSecret = state.ipsec?.secret ?? ""
                defaultHub = state.ipsec?.defaultHub ?? ""
                openVPNPorts = state.openVPN?.ports ?? ""
            }
            .confirmationDialog("写入配置", isPresented: $confirmFlush) {
                Button("写入") {
                    Task {
                        await state.run({ try await state.client?.flush() }, success: "已写入")
                    }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("相当于 vpncmd 的 Flush：把当前内存里的配置保存到 vpn_server.config。")
            }
            .confirmationDialog("重启服务", isPresented: $confirmReboot, titleVisibility: .visible) {
                Button("重启", role: .destructive) {
                    Task {
                        await state.run({ try await state.client?.reboot() }, success: "已发送重启命令")
                        state.disconnect()
                    }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("会中断所有 VPN 会话和管理连接。服务重新起来之后再连。")
            }
        }
    }

    private func ipsecBinding(_ keyPath: WritableKeyPath<IPsecSettings, Bool>) -> Binding<Bool> {
        Binding(
            get: { state.ipsec?[keyPath: keyPath] ?? false },
            set: { value in
                guard var current = state.ipsec else { return }
                current[keyPath: keyPath] = value
                state.ipsec = current
            }
        )
    }

    private func openVPNBinding(_ keyPath: WritableKeyPath<OpenVPNSettings, Bool>) -> Binding<Bool> {
        Binding(
            get: { state.openVPN?[keyPath: keyPath] ?? false },
            set: { value in
                guard var current = state.openVPN else { return }
                current[keyPath: keyPath] = value
                state.openVPN = current
            }
        )
    }

    private func saveIPsec() async {
        guard var settings = state.ipsec else { return }
        settings.secret = ipsecSecret
        settings.defaultHub = defaultHub
        await state.run({
            try await state.client?.setIPsecSettings(settings)
        }, success: "IPsec 已保存")
    }

    private func saveOpenVPN() async {
        guard var settings = state.openVPN else { return }
        settings.ports = openVPNPorts
        await state.run({
            try await state.client?.setOpenVPNSettings(settings)
        }, success: "OpenVPN 已保存")
    }
}
