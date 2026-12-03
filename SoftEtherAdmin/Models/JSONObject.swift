import Foundation

/// SoftEther JSON-RPC uses dotted keys (`Recv.BroadcastBytes_u64`) and mixed
/// number encodings. A dictionary wrapper is more reliable than Codable here.
struct JSONObject: Equatable {
    var raw: [String: Any]

    init(_ raw: [String: Any] = [:]) {
        self.raw = raw
    }

    init?(any: Any?) {
        guard let dict = any as? [String: Any] else { return nil }
        self.raw = dict
    }

    subscript(key: String) -> Any? {
        get { raw[key] }
        set { raw[key] = newValue }
    }

    func string(_ key: String, default def: String = "") -> String {
        if let value = raw[key] as? String { return value }
        if let value = raw[key] as? NSNumber { return value.stringValue }
        return def
    }

    func int(_ key: String, default def: Int = 0) -> Int {
        if let value = raw[key] as? Int { return value }
        if let value = raw[key] as? NSNumber { return value.intValue }
        if let value = raw[key] as? String, let parsed = Int(value) { return parsed }
        if let value = raw[key] as? Double { return Int(value) }
        return def
    }

    func uint64(_ key: String, default def: UInt64 = 0) -> UInt64 {
        if let value = raw[key] as? UInt64 { return value }
        if let value = raw[key] as? NSNumber { return value.uint64Value }
        if let value = raw[key] as? String, let parsed = UInt64(value) { return parsed }
        if let value = raw[key] as? Int, value >= 0 { return UInt64(value) }
        if let value = raw[key] as? Double, value >= 0 { return UInt64(value) }
        return def
    }

    func bool(_ key: String, default def: Bool = false) -> Bool {
        if let value = raw[key] as? Bool { return value }
        if let value = raw[key] as? NSNumber { return value.boolValue }
        if let value = raw[key] as? String {
            return ["1", "true", "yes"].contains(value.lowercased())
        }
        return def
    }

    func date(_ key: String) -> Date? {
        let text = string(key)
        guard !text.isEmpty else { return nil }
        return JSONObject.parseDate(text)
    }

    func object(_ key: String) -> JSONObject {
        JSONObject(any: raw[key]) ?? JSONObject()
    }

    func array(_ key: String) -> [JSONObject] {
        guard let items = raw[key] as? [Any] else { return [] }
        return items.compactMap { JSONObject(any: $0) }
    }

    mutating func set(_ key: String, _ value: Any?) {
        if let value {
            raw[key] = value
        } else {
            raw.removeValue(forKey: key)
        }
    }

    static func parseDate(_ text: String) -> Date? {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: text) { return date }
        iso.formatOptions = [.withInternetDateTime]
        if let date = iso.date(from: text) { return date }

        let fallback = DateFormatter()
        fallback.locale = Locale(identifier: "en_US_POSIX")
        fallback.timeZone = TimeZone(secondsFromGMT: 0)
        fallback.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS"
        if let date = fallback.date(from: text) { return date }
        fallback.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return fallback.date(from: text)
    }

    static func == (lhs: JSONObject, rhs: JSONObject) -> Bool {
        NSDictionary(dictionary: lhs.raw).isEqual(to: rhs.raw)
    }
}

struct TrafficStats: Equatable {
    var recvBroadcastBytes: UInt64 = 0
    var recvUnicastBytes: UInt64 = 0
    var sendBroadcastBytes: UInt64 = 0
    var sendUnicastBytes: UInt64 = 0

    var totalBytes: UInt64 {
        recvBroadcastBytes + recvUnicastBytes + sendBroadcastBytes + sendUnicastBytes
    }

    static func from(_ json: JSONObject, prefix: String = "") -> TrafficStats {
        TrafficStats(
            recvBroadcastBytes: json.uint64("\(prefix)Recv.BroadcastBytes_u64"),
            recvUnicastBytes: json.uint64("\(prefix)Recv.UnicastBytes_u64"),
            sendBroadcastBytes: json.uint64("\(prefix)Send.BroadcastBytes_u64"),
            sendUnicastBytes: json.uint64("\(prefix)Send.UnicastBytes_u64")
        )
    }
}
