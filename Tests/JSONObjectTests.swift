import XCTest
@testable import SoftEtherAdmin

final class JSONObjectTests: XCTestCase {
    func testDottedTrafficKeys() throws {
        let json: [String: Any] = [
            "Recv.BroadcastBytes_u64": 10,
            "Recv.UnicastBytes_u64": 20,
            "Send.BroadcastBytes_u64": 30,
            "Send.UnicastBytes_u64": 40
        ]
        let traffic = TrafficStats.from(JSONObject(json))
        XCTAssertEqual(traffic.totalBytes, 100)
    }

    func testPrefixedHubTraffic() {
        let json: [String: Any] = [
            "Ex.Recv.UnicastBytes_u64": NSNumber(value: 2048),
            "Ex.Send.UnicastBytes_u64": "1024"
        ]
        let traffic = TrafficStats.from(JSONObject(json), prefix: "Ex.")
        XCTAssertEqual(traffic.recvUnicastBytes, 2048)
        XCTAssertEqual(traffic.sendUnicastBytes, 1024)
    }

    func testHubSummary() {
        let json = JSONObject([
            "HubName_str": "VPN",
            "Online_bool": true,
            "HubType_u32": 0,
            "NumUsers_u32": 3,
            "NumSessions_u32": 2,
            "NumLogin_u32": 9
        ])
        let hub = HubSummary(json)
        XCTAssertEqual(hub.name, "VPN")
        XCTAssertTrue(hub.online)
        XCTAssertEqual(hub.users, 3)
        XCTAssertEqual(hub.sessions, 2)
    }

    func testUserAuthMapping() {
        XCTAssertEqual(UserAuthType(rawValue: 1)?.title, "密码")
        XCTAssertEqual(UserAuthType(rawValue: 4)?.title, "RADIUS")
    }

    func testDateParsing() {
        let json = JSONObject(["CreatedTime_dt": "2024-08-01T12:24:36.123"])
        XCTAssertNotNil(json.date("CreatedTime_dt"))
    }
}

final class EndpointBuilderTests: XCTestCase {
    func testDefaultHTTPS() throws {
        var profile = ServerProfile.blank()
        profile.host = "vpn.example.com"
        profile.port = 443
        profile.useTLS = true
        let url = try EndpointBuilder.url(from: profile)
        XCTAssertEqual(url.absoluteString, "https://vpn.example.com:443/api/")
    }

    func testFullURLHost() throws {
        var profile = ServerProfile.blank()
        profile.host = "https://10.0.0.8:5555"
        profile.port = 443
        let url = try EndpointBuilder.url(from: profile)
        XCTAssertEqual(url.host, "10.0.0.8")
        XCTAssertEqual(url.port, 5555)
        XCTAssertEqual(url.path, "/api/")
    }

    func testRejectsEmptyHost() {
        var profile = ServerProfile.blank()
        profile.host = "  "
        XCTAssertThrowsError(try EndpointBuilder.url(from: profile))
    }

    func testHostWithPort() throws {
        var profile = ServerProfile.blank()
        profile.host = "vpn.example.com:5555"
        profile.port = 443
        let url = try EndpointBuilder.url(from: profile)
        XCTAssertEqual(url.host, "vpn.example.com")
        XCTAssertEqual(url.port, 5555)
    }
}
