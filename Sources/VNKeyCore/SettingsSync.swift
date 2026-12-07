import Foundation

/// Luật đồng bộ thiết lập và danh sách từ đã nhớ giữa các máy (qua iCloud Drive, phần đọc/ghi tệp ở `SettingsSync`
/// của app). Mỗi máy giữ một trạng thái: mọi thứ được trải phẳng thành các mục `id -> (giá trị, mốc thời gian)`, mục đã
/// xoá giữ lại với giá trị rỗng để lần xoá lan sang máy khác. Hoà trộn từng mục: mốc mới hơn thắng.
///
/// - thiết lập đơn (`scalar`): id = tên khoá.
/// - danh sách (`set`, vd. `preferVN`): mỗi phần tử một mục, id = khoá + U+0001 + phần tử, giá trị `true`.
/// - bảng (`map`, vd. `macros`): mỗi tên một mục, id = khoá + U+0001 + tên, giá trị là nội dung.
public enum PrefSync {
    public enum Value: Codable, Hashable, Comparable {
        case bool(Bool)
        case string(String)

        public init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if let b = try? c.decode(Bool.self) { self = .bool(b) } else { self = .string(try c.decode(String.self)) }
        }

        public func encode(to encoder: Encoder) throws {
            var c = encoder.singleValueContainer()
            switch self {
            case .bool(let b): try c.encode(b)
            case .string(let s): try c.encode(s)
            }
        }

        var sortKey: String {
            switch self {
            case .bool(let b): return "b" + (b ? "1" : "0")
            case .string(let s): return "s" + s
            }
        }

        public static func < (a: Value, b: Value) -> Bool { a.sortKey < b.sortKey }
    }

    public struct Entry: Codable, Equatable {
        /// nil = đã xoá.
        public var value: Value?
        /// Giây kể từ 1970 lúc mục đổi lần cuối. 0 = trạng thái ban đầu của máy tham gia sau (thua mọi thay đổi thật).
        public var stamp: Double

        public init(value: Value?, stamp: Double) {
            self.value = value
            self.stamp = stamp
        }

        enum CodingKeys: String, CodingKey { case value = "v", stamp = "t" }

        /// Thứ tự thắng: mốc mới hơn; cùng mốc thì mục còn giá trị thắng mục đã xoá, rồi so giá trị. Mọi máy chọn như nhau.
        func beats(_ o: Entry) -> Bool {
            if stamp != o.stamp { return stamp > o.stamp }
            switch (value, o.value) {
            case (nil, _): return false
            case (_, nil): return true
            case let (a?, b?): return b < a
            }
        }
    }

    public enum Kind { case scalar, set, map }

    public struct Schema {
        public var kinds: [String: Kind]
        /// Cặp danh sách không được cùng chứa một phần tử (từ chỉ "giữ phím gốc" HOẶC "giữ tiếng Việt").
        public var exclusive: [(String, String)]

        public init(kinds: [String: Kind], exclusive: [(String, String)] = []) {
            self.kinds = kinds
            self.exclusive = exclusive
        }
    }

    public typealias State = [String: Entry]

    static let sep = "\u{1}"

    /// Trải phẳng giá trị đang có (lấy từ UserDefaults). Khoá ngoài `schema` bị bỏ qua.
    public static func flatten(_ prefs: [String: Any], _ schema: Schema) -> [String: Value] {
        var out: [String: Value] = [:]
        for (key, kind) in schema.kinds {
            guard let raw = prefs[key] else { continue }
            switch kind {
            case .scalar:
                if let s = raw as? String { out[key] = .string(s) } else if let b = raw as? Bool { out[key] = .bool(b) }
            case .set:
                for item in (raw as? [String]) ?? [] { out[key + sep + item] = .bool(true) }
            case .map:
                for (name, v) in (raw as? [String: String]) ?? [:] { out[key + sep + name] = .string(v) }
            }
        }
        return out
    }

    /// Ghi nhận thay đổi của máy này so với trạng thái đã biết: mục mới hoặc đổi giá trị lấy mốc `now`, mục biến mất
    /// thành mục đã xoá.
    public static func capture(state: State, current: [String: Value], now: Double) -> State {
        var next = state
        for (id, v) in current where state[id]?.value != v { next[id] = Entry(value: v, stamp: now) }
        for (id, e) in state where e.value != nil && current[id] == nil { next[id] = Entry(value: nil, stamp: now) }
        return next
    }

    /// Hoà trộn trạng thái của các máy. Kết quả không phụ thuộc thứ tự.
    public static func merge(_ states: [State], exclusive: [(String, String)] = []) -> State {
        var out: State = [:]
        for s in states {
            for (id, e) in s where out[id].map({ e.beats($0) }) ?? true { out[id] = e }
        }
        // Phần tử có mặt ở cả hai danh sách loại trừ nhau: giữ ở danh sách có lần thêm mới hơn, danh sách kia thành
        // mục đã xoá cùng mốc (lần thêm lại sau đó vẫn thắng).
        for (a, b) in exclusive {
            let pa = a + sep, pb = b + sep
            for (id, ea) in out where id.hasPrefix(pa) && ea.value != nil {
                let other = pb + id.dropFirst(pa.count)
                guard let eb = out[other], eb.value != nil else { continue }
                let aWins = ea.stamp != eb.stamp ? ea.stamp > eb.stamp : a > b
                if aWins { out[other] = Entry(value: nil, stamp: ea.stamp) } else { out[id] = Entry(value: nil, stamp: eb.stamp) }
            }
        }
        return out
    }

    /// Dựng lại giá trị để ghi vào UserDefaults. Danh sách và bảng luôn có mặt (rỗng nếu đã xoá hết); thiết lập đơn
    /// chỉ có khi trạng thái có nó.
    public static func unflatten(_ state: State, _ schema: Schema) -> [String: Any] {
        var sets: [String: [String]] = [:], maps: [String: [String: String]] = [:], out: [String: Any] = [:]
        for (key, kind) in schema.kinds {
            if kind == .set { sets[key] = [] }
            if kind == .map { maps[key] = [:] }
        }
        for (id, e) in state {
            guard let v = e.value else { continue }
            let parts = id.components(separatedBy: sep)
            let key = parts[0]
            switch schema.kinds[key] {
            case .scalar? where parts.count == 1:
                switch v {
                case .bool(let b): out[key] = b
                case .string(let s): out[key] = s
                }
            case .set? where parts.count == 2:
                sets[key]?.append(parts[1])
            case .map? where parts.count == 2:
                if case .string(let s) = v { maps[key]?[parts[1]] = s }
            default: break
            }
        }
        for (k, v) in sets { out[k] = v.sorted() }
        for (k, v) in maps { out[k] = v }
        return out
    }

    struct File: Codable {
        var version = 1
        var device: String
        var entries: State
    }

    /// Tệp của một máy trên iCloud. Có tên máy để người dùng mở thư mục ra còn biết tệp nào của máy nào.
    public static func encode(_ state: State, device: String) throws -> Data {
        let enc = JSONEncoder()
        enc.outputFormatting = [.sortedKeys]
        return try enc.encode(File(device: device, entries: state))
    }

    public static func decode(_ data: Data) -> State? {
        guard let f = try? JSONDecoder().decode(File.self, from: data), f.version == 1 else { return nil }
        return f.entries
    }
}
