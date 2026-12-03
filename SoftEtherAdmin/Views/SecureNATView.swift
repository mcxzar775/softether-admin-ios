import SwiftUI

struct SecureNATView: View {
    @EnvironmentObject private var state: AppState
    let hubName: String
    @Binding var enabled: Bool
    let status: SecureNATStatus?
    let leases: [DhcpLease]
    var onReload: () async -> Void

    var body: some View {
        List {
            Section {
                Toggle("启用 SecureNAT", isOn: Binding(
                    get: { enabled },
                    set: { value in
                        Task {
                            await state.run({
                                if value {
                                    try await state.client?.enableSecureNAT(hub: hubName)
                                } else {
                                    try await state.client?.disableSecureNAT(hub: hubName)
                                }
                            }, success: value ? "SecureNAT 已启用" : "SecureNAT 已关闭")
                            await onReload()
                        }
                    }
                ))
                Text("SecureNAT 会在 Hub 内提供虚拟 NAT 和 DHCP。只建议在你清楚网络拓扑时打开。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if enabled, let status {
                Section("NAT 会话") {
                    row("TCP", "\(status.tcp)")
                    row("UDP", "\(status.udp)")
                    row("ICMP", "\(status.icmp)")
                    row("DNS", "\(status.dns)")
                    row("DHCP 客户端", "\(status.dhcpClients)")
                    row("内核模式", status.kernelMode ? "是" : "否")
                }
            }
            Section("DHCP 租约") {
                if leases.isEmpty {
                    Text("暂无租约").foregroundStyle(.secondary)
                } else {
                    ForEach(leases) { lease in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(lease.ip).font(.headline)
                            if !lease.hostname.isEmpty {
                                Text(lease.hostname).font(.subheadline).foregroundStyle(.secondary)
                            }
                            Text("到期 \(Formatters.date(lease.expires))")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
            }
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).foregroundStyle(.secondary)
        }
    }
}
