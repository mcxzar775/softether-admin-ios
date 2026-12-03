import Foundation
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    @Published var profiles: [ServerProfile] = []
    @Published var client: SoftEtherClient?
    @Published var connectedProfile: ServerProfile?
    @Published var serverInfo: ServerInfo?
    @Published var serverStatus: ServerStatus?
    @Published var hubs: [HubSummary] = []
    @Published var listeners: [ListenerItem] = []
    @Published var ipsec: IPsecSettings?
    @Published var openVPN: OpenVPNSettings?
    @Published var isConnecting = false
    @Published var isRefreshing = false
    @Published var errorMessage: String?
    @Published var toast: String?

    var isConnected: Bool { client != nil }

    init() {
        profiles = ProfileStore.load()
    }

    func persistProfiles() {
        ProfileStore.save(profiles)
    }

    func upsert(_ profile: ServerProfile, password: String) {
        if let index = profiles.firstIndex(where: { $0.id == profile.id }) {
            profiles[index] = profile
        } else {
            profiles.insert(profile, at: 0)
        }
        KeychainStore.save(id: profile.id, password: password)
        persistProfiles()
    }

    func deleteProfile(_ profile: ServerProfile) {
        profiles.removeAll { $0.id == profile.id }
        KeychainStore.delete(id: profile.id)
        persistProfiles()
        if connectedProfile?.id == profile.id {
            disconnect()
        }
    }

    func connect(_ profile: ServerProfile) async {
        isConnecting = true
        errorMessage = nil
        defer { isConnecting = false }
        do {
            let password = KeychainStore.load(id: profile.id)
            let newClient = try SoftEtherClient(profile: profile, password: password)
            let info = try await newClient.connectProbe()
            client = newClient
            connectedProfile = profile
            serverInfo = info
            await refreshAll()
        } catch {
            client = nil
            connectedProfile = nil
            errorMessage = error.localizedDescription
        }
    }

    func disconnect() {
        client = nil
        connectedProfile = nil
        serverInfo = nil
        serverStatus = nil
        hubs = []
        listeners = []
        ipsec = nil
        openVPN = nil
    }

    func refreshAll() async {
        guard let client else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            async let info = client.connectProbe()
            async let status = client.serverStatus()
            async let hubList = client.enumHubs()
            serverInfo = try await info
            serverStatus = try await status
            hubs = try await hubList
            if connectedProfile?.isServerAdmin == true {
                listeners = (try? await client.enumListeners()) ?? listeners
                ipsec = try? await client.ipsecSettings()
                openVPN = try? await client.openVPNSettings()
            }
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func showToast(_ text: String) {
        toast = text
        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            if toast == text { toast = nil }
        }
    }

    func run(_ action: () async throws -> Void, success: String? = nil) async {
        do {
            try await action()
            if let success { showToast(success) }
            await refreshAll()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
