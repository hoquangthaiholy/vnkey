import Foundation
import Testing

@testable import VNKeyCore

private let schema = PrefSync.Schema(
    kinds: ["method": .scalar, "showHUD": .scalar, "preferRaw": .set, "preferVN": .set, "macros": .map],
    exclusive: [("preferRaw", "preferVN")])

/// Một máy: trạng thái đồng bộ + những gì đang có trong UserDefaults.
private struct Mac {
    var state: [String: PrefSync.Entry] = [:]
    var prefs: [String: Any]

    /// Ghi nhận thay đổi ở máy này (người dùng sửa thiết lập / VNKey học từ).
    mutating func capture(_ now: Double) {
        state = PrefSync.capture(state: state, current: PrefSync.flatten(prefs, schema), now: now)
    }

    /// Đọc tệp của các máy khác, hoà trộn, rồi áp kết quả vào UserDefaults.
    mutating func pull(_ others: Mac...) {
        state = PrefSync.merge([state] + others.map(\.state), exclusive: schema.exclusive)
        for (k, v) in PrefSync.unflatten(state, schema) { prefs[k] = v }
        // Áp xong thì UserDefaults khớp trạng thái: lần ghi nhận kế tiếp không sinh thay đổi nào (không dội ngược lên iCloud).
        #expect(PrefSync.capture(state: state, current: PrefSync.flatten(prefs, schema), now: 999) == state)
    }

    func list(_ key: String) -> [String] { (prefs[key] as? [String]) ?? [] }
}

@Suite struct SettingsSync {
    @Test func flattenRoundTrips() {
        let prefs: [String: Any] = ["method": "vni", "showHUD": false, "preferRaw": ["neenf"], "macros": ["vn": "Việt Nam"]]
        let flat = PrefSync.flatten(prefs, schema)
        #expect(flat["method"] == .string("vni"))
        #expect(flat["showHUD"] == .bool(false))
        #expect(flat["preferRaw\u{1}neenf"] == .bool(true))
        #expect(flat["macros\u{1}vn"] == .string("Việt Nam"))
        let state = PrefSync.capture(state: [:], current: flat, now: 1)
        let back = PrefSync.unflatten(state, schema)
        #expect(back["method"] as? String == "vni")
        #expect(back["showHUD"] as? Bool == false)
        #expect(back["preferRaw"] as? [String] == ["neenf"])
        #expect(back["preferVN"] as? [String] == [])
        #expect(back["macros"] as? [String: String] == ["vn": "Việt Nam"])
    }

    /// Khoá ngoài danh sách (trạng thái riêng của máy: nhật ký gỡ lỗi, lần kiểm tra bản mới…) không bao giờ lên iCloud.
    @Test func onlySchemaKeysAreSynced() {
        let flat = PrefSync.flatten(["debugLog": true, "method": "telex"], schema)
        #expect(flat.keys.sorted() == ["method"])
    }

    @Test func newerChangeWinsPerItem() {
        var a = Mac(prefs: ["method": "telex", "preferVN": ["as"], "macros": ["vn": "Việt Nam"]])
        a.capture(10)
        var b = Mac(prefs: ["method": "telex", "preferVN": ["as"], "macros": ["vn": "Việt Nam"]])
        b.capture(10)
        // A đổi kiểu gõ; B học thêm từ và sửa gõ tắt, sau đó.
        a.prefs["method"] = "vni"; a.capture(20)
        b.prefs["preferVN"] = ["as", "did"]; b.prefs["macros"] = ["vn": "Việt Nam", "hn": "Hà Nội"]; b.capture(30)
        a.pull(b); b.pull(a)
        for m in [a, b] {
            #expect(m.prefs["method"] as? String == "vni")
            #expect(m.list("preferVN") == ["as", "did"])
            #expect(m.prefs["macros"] as? [String: String] == ["hn": "Hà Nội", "vn": "Việt Nam"])
        }
    }

    /// Xoá một từ ở máy này thì máy kia cũng quên, kể cả khi máy kia chưa từng đọc lần xoá đó trước khi gõ tiếp.
    @Test func deletionsPropagate() {
        var a = Mac(prefs: ["preferVN": ["as", "did"], "macros": ["vn": "Việt Nam"]])
        a.capture(10)
        var b = Mac(prefs: [:])
        b.pull(a)
        #expect(b.list("preferVN") == ["as", "did"])
        a.prefs["preferVN"] = ["did"]; a.prefs["macros"] = [String: String](); a.capture(20)
        b.pull(a)
        #expect(b.list("preferVN") == ["did"])
        #expect((b.prefs["macros"] as? [String: String])?.isEmpty == true)
        // Học lại ở máy B sau đó thì từ trở lại ở cả hai.
        b.prefs["preferVN"] = ["as", "did"]; b.capture(30)
        a.pull(b)
        #expect(a.list("preferVN") == ["as", "did"])
    }

    /// Một từ chỉ ở MỘT trong hai bảng "giữ phím gốc" / "giữ tiếng Việt": lần học mới hơn thắng.
    @Test func keptFormsAreExclusive() {
        var a = Mac(prefs: ["preferRaw": ["did"], "preferVN": [String]()])
        a.capture(10)
        var b = Mac(prefs: ["preferRaw": [String](), "preferVN": ["did"]])
        b.capture(20)
        a.pull(b); b.pull(a)
        for m in [a, b] {
            #expect(m.list("preferVN") == ["did"])
            #expect(m.list("preferRaw") == [])
        }
        // Lần đọc sau không đổi gì nữa (đã hội tụ).
        let before = a.state
        a.pull(b)
        #expect(a.state == before)
    }

    /// Máy tham gia sau ghi trạng thái ban đầu với mốc 0: thiết lập đang có trên iCloud thắng, còn từ đã học riêng ở
    /// máy đó thì được gộp thêm.
    @Test func joiningMacAdoptsCloudButKeepsItsWords() {
        var a = Mac(prefs: ["method": "vni", "showHUD": false, "preferVN": ["as"]])
        a.capture(100)
        var b = Mac(prefs: ["method": "telex", "showHUD": true, "preferVN": ["did"]])
        b.capture(0)
        b.pull(a); a.pull(b)
        for m in [a, b] {
            #expect(m.prefs["method"] as? String == "vni")
            #expect(m.prefs["showHUD"] as? Bool == false)
            #expect(m.list("preferVN") == ["as", "did"])
        }
    }

    /// Hai máy cùng mốc thời gian: mọi máy chọn cùng một giá trị (không lật qua lật lại).
    @Test func tiesAreDeterministic() {
        let x = PrefSync.Entry(value: .string("telex"), stamp: 5)
        let y = PrefSync.Entry(value: .string("vni"), stamp: 5)
        let m1 = PrefSync.merge([["method": x], ["method": y]])
        let m2 = PrefSync.merge([["method": y], ["method": x]])
        #expect(m1 == m2)
        let gone = PrefSync.Entry(value: nil, stamp: 5)
        #expect(PrefSync.merge([["k": gone], ["k": x]]) == PrefSync.merge([["k": x], ["k": gone]]))
    }

    @Test func fileRoundTrips() throws {
        let state = ["method": PrefSync.Entry(value: .string("vni"), stamp: 3), "preferVN\u{1}as": .init(value: nil, stamp: 4)]
        let data = try PrefSync.encode(state, device: "Mac A")
        #expect(PrefSync.decode(data) == state)
        #expect(PrefSync.decode(Data("rác".utf8)) == nil)
    }
}
