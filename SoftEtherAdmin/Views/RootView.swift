import SwiftUI

struct RootView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        ZStack(alignment: .bottom) {
            if state.isConnected {
                MainTabView()
            } else {
                ServerListView()
            }

            if let toast = state.toast {
                Text(toast)
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut, value: state.toast)
        .alert("操作失败", isPresented: Binding(
            get: { state.errorMessage != nil && state.isConnected },
            set: { if !$0 { state.errorMessage = nil } }
        )) {
            Button("好", role: .cancel) { state.errorMessage = nil }
        } message: {
            Text(state.errorMessage ?? "")
        }
    }
}

struct MainTabView: View {
    var body: some View {
        TabView {
            DashboardView()
                .tabItem { Label("概览", systemImage: "speedometer") }
            HubListView()
                .tabItem { Label("虚拟 Hub", systemImage: "square.stack.3d.up") }
            ListenerListView()
                .tabItem { Label("监听器", systemImage: "antenna.radiowaves.left.and.right") }
            ServerSettingsView()
                .tabItem { Label("设置", systemImage: "gearshape") }
        }
    }
}
