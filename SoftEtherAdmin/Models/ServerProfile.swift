import Foundation

struct ServerProfile: Identifiable, Codable, Equatable, Hashable {
    var id: String
    var name: String
    var host: String
    var port: Int
    var useTLS: Bool
    var allowInsecureTLS: Bool
    var hubName: String
    var createdAt: Date

    var isServerAdmin: Bool { hubName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var displayHost: String { "\(host):\(port)" }

    var roleLabel: String { isServerAdmin ? "服务器管理员" : "Hub 管理员 · \(hubName)" }

    static func blank() -> ServerProfile {
        ServerProfile(
            id: UUID().uuidString,
            name: "",
            host: "",
            port: 5555,
            useTLS: true,
            allowInsecureTLS: true,
            hubName: "",
            createdAt: Date()
        )
    }
}
