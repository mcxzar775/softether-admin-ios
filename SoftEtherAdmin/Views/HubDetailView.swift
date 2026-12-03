import SwiftUI

struct HubDetailView: View {
    @EnvironmentObject private var state: AppState
    let hubName: String

    @State private var tab = HubTab.status
    @State private var status: HubStatus?
    @State private var config: HubConfig?
    @State private var users: [UserSummary] = []
    @State private var sessions: [SessionSummary] = []
    @State private var natEnabled = false
    @State private var natStatus: SecureNATStatus?
    @State private var dhcp: [DhcpLease] = []
    @State private var busy = false

    enum HubTab: String, CaseIterable, Identifiable {
        case status = "状态"
        case users = "用户"
        case sessions = "会话"
        case nat = "SecureNAT"
        var id: String { rawValue }
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("分区", selection: $tab) {
                ForEach(HubTab.allCases) { item in
                    Text(item.rawValue).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .padding()

            Group {
                switch tab {
                case .status:
                    statusPage
                case .users:
                    UserListView(hubName: hubName, users: $users, onReload: reload)
                case .sessions:
                    SessionListView(hubName: hubName, sessions: $sessions, onReload: reload)
                case .nat:
                    SecureNATView(
                        hubName: hubName,
                        enabled: $natEnabled,
                        status: natStatus,
                        leases: dhcp,
                        onReload: reload
                    )
                }
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(hubName)
        .navigationBarTitleDisplayMode(.inline)
        .task { await reload() }
        .refreshable { await reload() }
    }

    private var statusPage: some View {
        List {
            Section("运行状态") {
                HStack {
                    Text("状态")
                    Spacer()
                    StatusPill(text: status?.online == true ? "在线" : "离线", color: status?.online == true ? AppTheme.online : .secondary)
                }
                row("类型", status?.type.title ?? "—")
                row("用户", Formatters.number(status?.users ?? 0))
                row("会话", Formatters.number(status?.sessions ?? 0))
                row("客户端会话", Formatters.number(status?.clientSessions ?? 0))
                row("累计登录", Formatters.number(status?.logins ?? 0))
                row("最后登录", Formatters.relative(status?.lastLogin))
                row("最后通信", Formatters.relative(status?.lastComm))
            }
            Section("流量") {
                row("接收", Formatters.bytes((status?.traffic.recvUnicastBytes ?? 0) + (status?.traffic.recvBroadcastBytes ?? 0)))
                row("发送", Formatters.bytes((status?.traffic.sendUnicastBytes ?? 0) + (status?.traffic.sendBroadcastBytes ?? 0)))
            }
            Section {
                Toggle("Hub 在线", isOn: Binding(
                    get: { status?.online ?? false },
                    set: { value in
                        Task {
                            await state.run({
                                try await state.client?.setHubOnline(name: hubName, online: value)
                            }, success: value ? "Hub 已上线" : "Hub 已离线")
                            await reload()
                        }
                    }
                ))
                if config != nil {
                    Stepper(
                        "最大会话：\((config?.maxSession ?? 0) == 0 ? "不限制" : "\(config?.maxSession ?? 0)")",
                        value: Binding(
                            get: { config?.maxSession ?? 0 },
                            set: { newValue in
                                var current = config
                                current?.maxSession = newValue
                                config = current
                            }
                        ),
                        in: 0...10000,
                        step: 10
                    )
                    Button("保存 Hub 配置") {
                        Task {
                            guard let config else { return }
                            await state.run({
                                try await state.client?.setHub(config)
                            }, success: "已保存")
                            await reload()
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

    func reload() async {
        guard let client = state.client else { return }
        busy = true
        defer { busy = false }
        do {
            status = try await client.hubStatus(name: hubName)
            config = try? await client.getHub(name: hubName)
            users = try await client.enumUsers(hub: hubName)
            sessions = try await client.enumSessions(hub: hubName)
            natEnabled = status?.secureNAT ?? false
            if natEnabled {
                natStatus = try? await client.secureNATStatus(hub: hubName)
                dhcp = (try? await client.enumDHCP(hub: hubName)) ?? []
            } else {
                natStatus = nil
                dhcp = []
            }
        } catch {
            state.errorMessage = error.localizedDescription
        }
    }
}
