import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    header
                    statsGrid
                    trafficCard
                    protocolCard
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("概览")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await state.refreshAll() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(state.isRefreshing)
                }
            }
            .refreshable { await state.refreshAll() }
            .task {
                while !Task.isCancelled {
                    await state.refreshAll()
                    try? await Task.sleep(nanoseconds: 8_000_000_000)
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(state.serverInfo?.productName ?? "SoftEther VPN Server")
                        .font(.headline)
                    Text(state.connectedProfile?.displayHost ?? "")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                StatusPill(text: "在线", color: AppTheme.online)
            }
            if let info = state.serverInfo {
                Text("\(info.version) · \(info.type.title)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !info.osProduct.isEmpty {
                    Text(info.osProduct)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            if let status = state.serverStatus {
                Text("已运行 \(Formatters.duration(from: status.startTime))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var statsGrid: some View {
        let status = state.serverStatus
        return LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            StatCard(title: "虚拟 Hub", value: Formatters.number(status?.hubCount ?? state.hubs.count), systemImage: "square.stack.3d.up")
            StatCard(title: "会话", value: Formatters.number(status?.sessions ?? 0), systemImage: "person.2")
            StatCard(title: "用户", value: Formatters.number(status?.users ?? 0), systemImage: "person.crop.circle")
            StatCard(title: "TCP 连接", value: Formatters.number(status?.tcpConnections ?? 0), systemImage: "cable.connector")
        }
    }

    private var trafficCard: some View {
        let traffic = state.serverStatus?.traffic
        return VStack(alignment: .leading, spacing: 10) {
            Label("累计流量", systemImage: "arrow.up.arrow.down")
                .font(.headline)
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("接收")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(Formatters.bytes((traffic?.recvUnicastBytes ?? 0) + (traffic?.recvBroadcastBytes ?? 0)))
                        .font(.title3.weight(.semibold))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text("发送")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(Formatters.bytes((traffic?.sendUnicastBytes ?? 0) + (traffic?.sendBroadcastBytes ?? 0)))
                        .font(.title3.weight(.semibold))
                }
            }
            if let status = state.serverStatus, status.totalPhys > 0 {
                ProgressView(value: status.memoryRatio) {
                    Text("物理内存 \(Formatters.bytes(status.usedPhys)) / \(Formatters.bytes(status.totalPhys))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var protocolCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("接入协议")
                .font(.headline)
            HStack(spacing: 8) {
                protocolChip("L2TP/IPsec", on: state.ipsec?.l2tpIPsec ?? false)
                protocolChip("OpenVPN", on: state.openVPN?.enableOpenVPN ?? false)
                protocolChip("SSTP", on: state.openVPN?.enableSSTP ?? false)
            }
            Text("可在「设置」里开关 L2TP/IPsec 与 OpenVPN。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func protocolChip(_ title: String, on: Bool) -> some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .foregroundStyle(on ? AppTheme.online : Color.secondary)
            .background((on ? AppTheme.online : Color.secondary).opacity(0.14), in: Capsule())
    }
}
