import Foundation

// Logic thuần của app (không chạm tới event tap, cửa sổ hay Accessibility) để kiểm thử tự động được.

/// Mặt nạ phím bổ trợ, trùng giá trị với NSEvent.ModifierFlags và CGEventFlags.
public enum Mods {
    public static let shift: UInt = 1 << 17
    public static let control: UInt = 1 << 18
    public static let option: UInt = 1 << 19
    public static let command: UInt = 1 << 20
    public static let all: UInt = shift | control | option | command
}

/// Phím tắt: tổ hợp phím bổ trợ + một phím, hoặc chỉ phím bổ trợ (code = -1, nhấn rồi thả).
public struct Hotkey: Equatable {
    public static let modMask = Mods.all

    public var code: Int
    public var mods: UInt
    public var keyLabel: String

    public static let defaultToggle = Hotkey(code: -1, mods: Mods.control | Mods.shift, keyLabel: "")
    public static let defaultRestore = Hotkey(code: 6, mods: Mods.control | Mods.option, keyLabel: "Z")
    public static let defaultClipboard = Hotkey(code: 9, mods: Mods.control | Mods.option, keyLabel: "V")

    public var string: String { "\(code):\(mods):\(keyLabel)" }
    public var isModifierOnly: Bool { code < 0 }

    public init(code: Int, mods: UInt, keyLabel: String) {
        self.code = code; self.mods = mods & Mods.all; self.keyLabel = keyLabel
    }

    public init?(string: String) {
        let p = string.split(separator: ":", maxSplits: 2, omittingEmptySubsequences: false)
        guard p.count == 3, let c = Int(p[0]), let m = UInt(p[1]), m & Mods.all != 0 else { return nil }
        self.init(code: c, mods: m, keyLabel: String(p[2]))
    }

    public var label: String {
        var s = ""
        if mods & Mods.control != 0 { s += "⌃" }
        if mods & Mods.option != 0 { s += "⌥" }
        if mods & Mods.shift != 0 { s += "⇧" }
        if mods & Mods.command != 0 { s += "⌘" }
        return s + keyLabel
    }

    public enum Problem: Equatable {
        /// Chỉ ⇧ + một phím: sẽ nuốt mất chữ hoa (⇧A) hoặc ký hiệu (⇧1) khi gõ bình thường.
        case shiftOnly
        /// Trùng với phím tắt còn lại của VNKey.
        case duplicate
    }

    /// Vì sao không nên nhận tổ hợp này làm phím tắt; nil nếu dùng được.
    public func problem(other: Hotkey?) -> Problem? {
        if !isModifierOnly, mods == Mods.shift { return .shiftOnly }
        if let other, other.code == code, other.mods == mods { return .duplicate }
        return nil
    }

    /// Khớp với một lần nhấn phím thường.
    public func matches(code: Int, mods: UInt) -> Bool {
        !isModifierOnly && self.code == code && self.mods == mods & Mods.all
    }
}

/// Theo dõi phím bổ trợ để nhận ra "nhấn rồi thả mà không kèm phím nào khác".
public struct ModifierTracker {
    private var peak: UInt = 0
    private var dirty = false
    public init() {}

    /// Có phím thường hoặc chuột chen vào: lần thả này không tính là phím tắt.
    public mutating func interrupted() { dirty = true }

    /// Trả về tập phím bổ trợ lớn nhất đã giữ khi vừa thả hết một cách "sạch", ngược lại nil.
    public mutating func flagsChanged(_ mods: UInt) -> UInt? {
        let m = mods & Mods.all
        if m != 0 {
            if m & peak == peak { peak = m }
            return nil
        }
        let result = dirty || peak == 0 ? nil : peak
        peak = 0; dirty = false
        return result
    }
}

public enum KeyKind: Equatable {
    case backspace, newline, tab
    /// Phím di chuyển con trỏ / thoát: engine phải quên trạng thái.
    case navigation
    case character(Character)
    case unprintable
}

/// Phân loại một lần nhấn phím (không có ⌘/⌃/⌥) theo mã phím và ký tự macOS sinh ra.
public func classifyKey(code: Int, chars: String) -> KeyKind {
    switch code {
    case 51: return .backspace
    case 36, 76: return .newline
    case 48: return .tab
    case 53, 117, 115, 116, 119, 121, 123...126: return .navigation
    default:
        guard chars.count == 1, let ch = chars.first, let u = ch.unicodeScalars.first,
            u.value >= 0x20, u.value != 0x7F, !(0xF700...0xF8FF).contains(u.value)
        else { return .unprintable }
        return .character(ch)
    }
}

public enum SendStep: Equatable {
    case arrowLeft, arrowRight
    case backspace(Int)
    /// Bôi chọn lùi chừng này ký tự (⇧←), để đoạn chữ phát ngay sau đó gõ ĐÈ lên thay vì xoá từng ký tự.
    case selectLeft(Int)
    case text(String)
    /// Phát lại phím gốc của người dùng.
    case original
    /// Nghỉ `SendPlanner.pacedPause` rồi mới phát các bước sau (kiểu `paced`). Không nghỉ trong callback của tap:
    /// `KeyTap` xếp các bước còn lại vào hàng đợi và giữ luôn những phím người dùng gõ trong lúc chờ.
    case pause
}

public struct SendPlan: Equatable {
    public var mode: String
    public var steps: [SendStep]
}

/// Quyết định chuỗi phím phát ra cho ứng dụng đích từ kết quả của engine.
public enum SendPlanner {
    /// Spotlight (tiến trình "campo" trên macOS mới): gợi ý không nằm trong nội dung ô nhập, ký tự rỗng
    /// không gạt được nó, và phím xoá lùi đầu tiên chỉ gạt gợi ý chứ không xoá chữ.
    public static let nudgeApps: Set<String> = ["com.apple.campo", "com.apple.Spotlight"]

    /// Trình duyệt: thanh địa chỉ có gợi ý tự điền nối đuôi dưới dạng vùng bôi chọn. Gồm cả các trình duyệt cùng nhân
    /// (Cốc Cốc, Chromium, Zen, Orion…): thêm 2026-12-15 theo danh sách các bộ gõ kiểu xoá lùi khác phải xử lý riêng, CHƯA
    /// gõ thử trên từng cái. Bản Beta / Dev / Canary / Nightly (mã của bản chính + một đuôi) do `isBrowser` nhận.
    public static let browserApps: Set<String> = [
        "com.apple.Safari", "com.apple.SafariTechnologyPreview",
        "com.google.Chrome", "org.chromium.Chromium", "com.microsoft.edgemac", "com.brave.Browser",
        "company.thebrowser.Browser", "company.thebrowser.dia", "com.vivaldi.Vivaldi",
        "com.operasoftware.Opera", "com.operasoftware.OperaGX", "com.operasoftware.OperaNext", "com.operasoftware.OperaDeveloper",
        "com.coccoc.Coccoc", "ru.yandex.desktop.yandex-browser", "com.naver.Whale",
        "org.mozilla.firefox", "org.mozilla.firefoxdeveloperedition", "org.mozilla.nightly", "app.zen-browser.zen",
        "com.kagi.kagimacOS", "com.duckduckgo.macos.browser",
    ]

    /// Là trình duyệt: có trong `browserApps`, hoặc là một bản khác kênh của nó (`com.google.Chrome.beta`,
    /// `com.microsoft.edgemac.Dev`…). Web app cài từ trình duyệt (`com.google.Chrome.app.<mã>`) KHÔNG tính: đó là trang
    /// web không có thanh địa chỉ. Chỉ hai lần tra bảng băm, gọi được ở mỗi lần sửa chữ.
    public static func isBrowser(_ app: String) -> Bool {
        if browserApps.contains(app) { return true }
        guard let dot = app.lastIndex(of: ".") else { return false }
        return browserApps.contains(String(app[..<dot]))
    }

    /// App có gợi ý tự điền ngay trong ô nhập dưới dạng vùng bôi chọn: trình duyệt và Excel.
    public static let emptyCharApps: Set<String> = browserApps.union(["com.microsoft.Excel"])
    public static func usesEmptyChar(_ app: String) -> Bool { app == "com.microsoft.Excel" || isBrowser(app) }

    public static let emptyChar = "\u{202F}"

    /// Trình duyệt: nơi kiểu "bôi chọn rồi gõ đè" được dùng cho vùng soạn thảo của trang web (khi người dùng bật).
    public static let overwriteApps: Set<String> = browserApps

    /// Trang web trong Safari (người dùng báo 2026-11-30: Google Docs, rồi X và Gemini): ký tự phát ngay sau phím xoá
    /// lùi chen lên TRƯỚC phím xoá ("toi" + xoá 2 + "ôi" ra "toi" ở X / Gemini theo `VERIFY LỆCH`), kể cả phím chữ
    /// thường. Đo bằng `VNKey --ax-send` trên Google Docs: nghỉ 15 ms giữa xoá và chữ thì đúng thứ tự, 5 ms thì chưa;
    /// các ký tự nối nhau không cần nghỉ. Riêng Google Docs / Sheets / Slides còn chỉ lấy MỘT ký tự của mỗi sự kiện chữ
    /// ("ôi" ra "ô"). Chrome không bị.
    public enum Pacing: Equatable {
        case none
        /// Xoá, nghỉ, rồi phát chữ.
        case whole
        /// Xoá, nghỉ, rồi mỗi ký tự một sự kiện.
        case perCharacter
    }
    /// Outlook (thêm 2026-12-07): ô soạn thư là nội dung web; chữ không đổi sau lần sửa ở 9/28 lần gửi kiểu `plain`
    /// ("ww" vẫn là "ư"), cùng triệu chứng với trang web trong Safari. CHƯA kiểm chứng kiểu `paced` chữa được ở Outlook.
    public static let pacedApps: Set<String> = safariApps.union(["com.microsoft.Outlook"])
    #if VNKEY_UI_TEST
    /// Bản thử: cửa sổ WebKit của `Audit/latency/bench.swift` được đối xử như Safari.
    public static let safariApps: Set<String> = ["com.apple.Safari", "com.apple.SafariTechnologyPreview", "local.vnkey.bench"]
    #else
    public static let safariApps: Set<String> = ["com.apple.Safari", "com.apple.SafariTechnologyPreview"]
    #endif
    public static let perCharacterHosts: Set<String> = ["docs.google.com"]
    /// Khoảng nghỉ (giây) giữa phím xoá và chữ ở kiểu `paced`. Outlook: đo 2026-12-22 trong thư nháp, 0 / 5 / 10 / 30 ms
    /// đều ra đúng khi hàng đợi chờ sự kiện cuối quay lại (`PacedQueue.acknowledge`); lấy 5. Safari: 15 ms là mức nhỏ nhất
    /// từng thấy đúng trên Google Docs (5 ms thì sai, 2026-11-30); trang khác chưa đo riêng nên giữ chung.
    public static func pacedPause(app: String) -> TimeInterval {
        safariApps.contains(app) ? 0.015 : 0.005
    }

    /// - Parameters:
    ///   - url: địa chỉ trang đang mở trong cửa sổ có ô nhận phím, nil nếu không hỏi được.
    ///   - inWebContent: ô nhận phím nằm trong nội dung trang web (không phải thanh địa chỉ hay ô của chính trình duyệt).
    public static func pacing(app: String, url: String?, inWebContent: Bool) -> Pacing {
        guard pacedApps.contains(app) else { return .none }
        if let url, let host = URL(string: url)?.host?.lowercased(), perCharacterHosts.contains(host) { return .perCharacter }
        return inWebContent ? .whole : .none
    }

    /// Ô nhập một dòng (thanh địa chỉ, ô tìm kiếm): nơi gợi ý tự điền nối đuôi thật sự xuất hiện.
    /// Vùng soạn thảo nhiều dòng và nội dung trang web thì không, nên khỏi tốn công hỏi/sửa ở đó.
    public static func isSuggestionField(role: String) -> Bool {
        ["AXTextField", "AXComboBox", "AXSearchField"].contains(role)
    }

    /// Có đáng hỏi Accessibility về vùng bôi chọn không (mỗi lần hỏi có thể mất 10–20 ms ở Safari).
    /// Chỉ app có gợi ý tự điền nối đuôi thật sự (trình duyệt, Excel): ứng dụng chat báo `AXComboBox` nhưng không có
    /// gợi ý thì hỏi chỉ tốn 10–40 ms đồng bộ trong callback mà câu trả lời không dùng vào việc gì.
    public static func shouldAskSelection(app: String, role: String) -> Bool {
        usesEmptyChar(app) && isSuggestionField(role: role)
    }

    /// Có hỏi vùng bôi chọn ngay trước khi gửi phím sửa chữ không? Trình duyệt không cần: kế hoạch `emptyChar`
    /// đúng cả khi có gợi ý, nên bỏ hẳn lời gọi Accessibility đồng bộ khỏi callback. Excel giữ như cũ chờ kiểm chứng.
    public static func asksSelectionOnSend(app: String) -> Bool {
        app == "com.microsoft.Excel"
    }

    /// - Parameters:
    ///   - app: bundle ID của tiến trình đang thật sự nhận phím.
    ///   - selection: độ dài vùng bôi chọn trong ô nhập, nil nếu không biết.
    ///   - role: vai trò Accessibility của ô đang nhận phím, "?" nếu không biết.
    public static func plan(
        backspaces: Int, text: String, passKey: Bool, app: String, selection: Int?, fixAutocomplete: Bool,
        role: String = "?", overwrite: Bool = false, pacing: Pacing = .none
    ) -> SendPlan {
        var steps: [SendStep] = []
        if pacing != .none {
            // Xoá, nghỉ một nhịp (cả khi không có chữ theo sau: phím người dùng gõ kế tiếp cũng không được chen lên
            // trước phím xoá), rồi mới phát chữ. Có vùng bôi chọn (gợi ý tự điền): phím xoá đầu tiên chỉ xoá gợi ý.
            var n = backspaces
            if n > 0, fixAutocomplete, let sel = selection, sel > 0 { n += 1 }
            // Xoá liền một mạch rồi nghỉ MỘT lần: nghỉ sau từng phím xoá thì chữ phải sửa 3 ký tự chờ gấp ba (đo
            // 2026-12-22). `KeyTap` xem lại ô đích sau lần nghỉ, trước khi phát chữ.
            if n > 0 { steps += [.backspace(n), .pause] }
            if pacing == .perCharacter {
                steps += text.map { .text(String($0)) }
            } else if !text.isEmpty {
                steps.append(.text(text))
            }
            if passKey { steps.append(.original) }
            return SendPlan(mode: "paced", steps: steps)
        }
        var mode = "plain"
        var n = backspaces
        if n > 0, fixAutocomplete {
            if let sel = selection, sel > 0 {
                // Đang gõ dở mà có vùng bôi chọn = gợi ý tự điền: phím xoá đầu tiên chỉ xoá gợi ý.
                n += 1
                mode = "selection"
            } else if nudgeApps.contains(app) {
                // Nhích con trỏ trái rồi phải: gạt gợi ý mà không đổi nội dung; dù phím trái có bị
                // "nuốt" để gạt gợi ý hay không thì con trỏ vẫn về lại cuối.
                steps += [.arrowLeft, .arrowRight]
                mode = "nudge"
            } else if selection == nil, role == "?" || isSuggestionField(role: role), usesEmptyChar(app) {
                // Không biết có gợi ý hay không: chèn một ký tự rỗng để "chốt" nó, rồi xoá luôn ký tự đó.
                // Khi Accessibility đã báo sel = 0 thì không có gợi ý nào, cứ xoá như thường.
                steps.append(.text(emptyChar))
                n += 1
                mode = "emptyChar"
            }
        }
        // Vùng soạn thảo của trang web (ô chat dựng bằng React / Angular…): mỗi phím xoá là một lần trang sửa nội dung
        // và vẽ lại, nên "xoá 3 rồi chèn" là bốn lần sửa cho một dấu. Bôi chọn lùi rồi gõ đè: trang chỉ sửa MỘT lần.
        // Chỉ khi có chữ để gõ đè; chỉ xoá thì vẫn xoá như thường.
        if n > 0, overwrite, mode == "plain", !text.isEmpty, role == "AXTextArea", isBrowser(app) {
            steps.append(.selectLeft(n))
            n = 0
            mode = "overwrite"
        }
        if n > 0 { steps.append(.backspace(n)) }
        if !text.isEmpty { steps.append(.text(text)) }
        if passKey { steps.append(.original) }
        return SendPlan(mode: mode, steps: steps)
    }

    public enum BackspaceRoute: Equatable {
        /// Để phím đi thẳng và cập nhật engine như thường.
        case normal
        /// Ứng dụng sẽ chỉ gạt phần gợi ý, không xoá chữ: cho phím đi thẳng, KHÔNG đụng tới engine.
        case suggestionOnly
        /// Không biết gợi ý có đang hiện không: tự gạt gợi ý rồi xoá, để engine và màn hình khớp nhau.
        case planned
    }

    /// Người dùng tự nhấn xoá lùi khi engine đang theo dõi chữ trước con trỏ.
    public static func userBackspace(app: String, selection: Int?, fixAutocomplete: Bool) -> BackspaceRoute {
        guard fixAutocomplete else { return .normal }
        if let sel = selection, sel > 0 { return .suggestionOnly }
        return nudgeApps.contains(app) ? .planned : .normal
    }

    /// Cắt văn bản thành các đoạn UTF-16 ngắn (một số app cắt chuỗi dài), không xẻ đôi cặp surrogate.
    public static func chunks(_ text: String, size: Int = 16) -> [[UInt16]] {
        let units = Array(text.utf16)
        var out: [[UInt16]] = []
        var i = 0
        while i < units.count {
            var end = min(i + size, units.count)
            if end < units.count, (0xD800...0xDBFF).contains(units[end - 1]) { end -= 1 }
            out.append(Array(units[i..<end]))
            i = end
        }
        return out
    }
}

public enum AppMode {
    /// Chế độ VN/EN khi chuyển sang một ứng dụng.
    public static func initial(
        bundle: String, excluded: Set<String>, perApp: Bool, states: [String: Bool], global: Bool
    ) -> Bool {
        if excluded.contains(bundle) { return false }
        if perApp, let on = states[bundle] { return on }
        return global
    }
}

/// Định dạng văn bản của các danh sách trong cửa sổ Cài đặt.
public enum ListFormat {
    /// Mỗi dòng một mục: bỏ khoảng trắng thừa, dòng trống và mục trùng; giữ thứ tự.
    public static func lines(_ text: String) -> [String] {
        var seen = Set<String>()
        return text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    /// "vn = Việt Nam" mỗi dòng -> [vn: Việt Nam]. Khoá viết thường; dòng sai định dạng bị bỏ qua.
    public static func macros(from text: String) -> [String: String] {
        var d: [String: String] = [:]
        for l in lines(text) {
            let p = l.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: .whitespaces) }
            if p.count == 2, !p[0].isEmpty, !p[1].isEmpty { d[p[0].lowercased()] = p[1] }
        }
        return d
    }

    /// Các dòng của bảng gõ tắt -> từ điển gõ tắt. Dòng chưa dùng được bị bỏ qua và được đếm: thiếu từ tắt
    /// hoặc nội dung, hay từ tắt có ký tự không phải chữ (engine tra theo TỪ vừa gõ xong, mà dấu cách, dấu
    /// câu, chữ số đều ngắt từ). Từ tắt trùng nhau: dòng sau thắng.
    public static func macros(fromRows rows: [[String]]) -> (macros: [String: String], skipped: Int) {
        var d: [String: String] = [:], skipped = 0
        for r in rows {
            let key = (r.first ?? "").trimmingCharacters(in: .whitespaces).lowercased()
            let value = (r.count > 1 ? r[1] : "").trimmingCharacters(in: .whitespaces)
            if key.isEmpty && value.isEmpty { continue }  // dòng mới thêm, chưa điền gì
            if key.isEmpty || value.isEmpty || !key.allSatisfy(\.isLetter) { skipped += 1; continue }
            d[key] = value
        }
        return (d, skipped)
    }

    public static func rows(from macros: [String: String]) -> [[String]] {
        macros.sorted { $0.key < $1.key }.map { [$0.key, $0.value] }
    }

    /// Bảng "từ đã nhớ": mỗi dòng là [chuỗi phím, "0" = giữ phím gốc | "1" = tiếng Việt].
    public static func learned(fromRows rows: [[String]]) -> (raw: [String], vn: [String]) {
        var choice: [String: Bool] = [:], order: [String] = []
        for r in rows {
            let key = (r.first ?? "").trimmingCharacters(in: .whitespaces).lowercased()
            guard !key.isEmpty else { continue }
            if choice[key] == nil { order.append(key) }
            choice[key] = r.count > 1 && r[1] == "1"
        }
        return (order.filter { choice[$0] == false }, order.filter { choice[$0] == true })
    }

    public static func text(from macros: [String: String]) -> String {
        macros.sorted { $0.key < $1.key }.map { "\($0.key) = \($0.value)" }.joined(separator: "\n")
    }
}

/// Hiện ký tự điều khiển cho dễ đọc trong nhật ký.
public func showControl(_ s: String) -> String {
    var out = "\""
    for u in s.unicodeScalars {
        switch u {
        case "\n", "\r": out += "⏎"
        case "\t": out += "⇥"
        case " ": out += "␣"
        default: out += u.value < 0x20 || u.value == 0x202F ? "\\u{\(String(u.value, radix: 16))}" : String(u)
        }
    }
    return out + "\""
}

/// Đối chiếu nội dung thật của ô nhập với điều engine mong đợi sau một lần sửa chữ.
public enum ScreenCheck {
    public enum Result: Equatable {
        case match
        /// `actual` là đoạn cuối trước con trỏ trên màn hình, dài bằng `expected` cộng vài ký tự.
        case mismatch(expected: String, actual: String)
    }

    /// - Parameters:
    ///   - value: nội dung ô nhập, hoặc chỉ đoạn ngay trước con trỏ (khi đó `caret` là độ dài đoạn ấy).
    ///   - caret: vị trí con trỏ tính theo đơn vị UTF-16 (như Accessibility trả về).
    ///   - expected: từ đang gõ theo engine.
    public static func compare(value: String, caret: Int, expected: String) -> Result {
        let units = Array(value.utf16)
        let before = String(decoding: units.prefix(max(0, min(caret, units.count))), as: UTF16.self)
        // Bỏ ký tự rỗng dùng để chốt gợi ý nếu còn sót, và so theo dạng chuẩn hoá.
        let a = before.precomposedStringWithCanonicalMapping
        let e = expected.precomposedStringWithCanonicalMapping
        if a.hasSuffix(e) { return .match }
        return .mismatch(expected: expected, actual: String(a.suffix(expected.count + 4)))
    }
}

/// VNKey làm việc khi bàn phím hệ thống đang chọn là một bố cục gõ ra chữ cái Latin (ABC, U.S., British, Pháp,
/// Đức, Dvorak…). Nó tạm ngưng với bộ gõ của macOS (Telex/VNI của Apple, Pinyin, Zhuyin, Kana…: đã có bộ gõ
/// khác xử lý phím) và với bố cục không phải Latin (Nga, Hy Lạp…: phím không ra chữ cái như VNKey tưởng).
public enum InputSourcePolicy {
    /// - Parameters:
    ///   - isKeyboardLayout: là bố cục bàn phím thường, không phải bộ gõ (input method / input mode).
    ///   - isASCIICapable: macOS đánh dấu nguồn nhập này gõ được chữ cái ASCII.
    public static func allowsTyping(isKeyboardLayout: Bool, isASCIICapable: Bool) -> Bool {
        isKeyboardLayout && isASCIICapable
    }
}

/// Trạng thái tạm ngưng theo bàn phím hệ thống. Thông báo đổi bàn phím của macOS đôi khi tới trước khi giá trị
/// "bàn phím hiện tại" kịp đổi, nên app đọc lại vài lần; cấu trúc này cho biết lần đọc nào thật sự làm đổi.
public struct InputSourceState: Equatable {
    /// Tên bàn phím hệ thống khiến VNKey tạm ngưng; nil = đang làm việc.
    public private(set) var foreign: String?
    public init() {}
    public var suspended: Bool { foreign != nil }

    /// Ghi nhận một lần đọc; true nếu trạng thái (hoặc tên bàn phím) đổi và giao diện cần cập nhật.
    public mutating func update(foreign new: String?) -> Bool {
        guard new != foreign else { return false }
        foreign = new
        return true
    }
}

/// Khi nào thông tin đã nhớ về ô đang nhận phím (ứng dụng, vai trò, phần tử AX) còn dùng được.
/// Tra lại là lời gọi đồng bộ sang ứng dụng khác (đo được tới 85 ms), nên chỉ bỏ khi thật cần.
public enum FocusPolicy {
    /// Việc vừa xảy ra có thể đã làm tiêu điểm đổi.
    public enum Event: Equatable {
        /// Bấm chuột, phím mũi tên / Esc / Home / End: thường vẫn ở trong cùng một ô.
        case pointer, navigation
        /// Phím tắt có ⌘/⌃/⌥, Tab, Enter, đổi ứng dụng, đổi chế độ, tap bật lại: ô rất có thể đã khác.
        case shortcut, fieldExit, appSwitch, system
    }

    public enum Action: Equatable {
        /// Giữ thông tin cũ để dùng tạm, làm mới ở luồng nền.
        case refreshInBackground
        /// Bỏ hẳn: lần cần tới sẽ tra lại.
        case drop
    }

    public static func action(after event: Event) -> Action {
        switch event {
        case .pointer, .navigation: return .refreshInBackground
        case .shortcut, .fieldExit, .appSwitch, .system: return .drop
        }
    }

    /// Số lần tra lại tối đa cho một lần tiêu điểm đổi (chặn vòng lặp nếu ứng dụng mỗi lần trả một phần tử khác).
    public static let maxSecondLooks = 2

    /// Lần tra vừa rồi thấy một thứ KHÔNG phải ô nhập (tiêu đề, nút, nhóm) trong khi người dùng đang gõ: nhiều ứng dụng
    /// chat dời tiêu điểm vào ô nhập sau phím đầu tiên, nên lần tra ở phím đó nhớ nhầm phần tử cũ (nhật ký 2026-12-14:
    /// `role=AXHeading` / `AXGroup` / `AXPopUpButton`, kèm `VERIFY LỆCH` giả vì đọc nhầm phần tử). Tra lại một nhịp sau, ở
    /// luồng nền. Tra lại mà vẫn đúng phần tử đó (`confirmed`) thì tin: ứng dụng thật sự nhận chữ ở đó.
    /// `?` (ứng dụng không trả lời) và `AXWebArea` (trang tự xử lý phím) không tra thêm: hỏi nữa cũng vậy.
    public static func needsSecondLook(role: String, confirmed: Bool, looksSoFar: Int) -> Bool {
        if confirmed || looksSoFar >= maxSecondLooks { return false }
        if role == "?" || role == "AXWebArea" || role == "AXTextArea" { return false }
        return !SendPlanner.isSuggestionField(role: role)
    }

    /// Phím xoá lùi đang lặp (giữ phím) dùng lại câu trả lời của lần nhấn đầu thay vì hỏi vùng chọn mỗi lần.
    public static func asksSelectionOnBackspace(repeated: Bool, hasPrevious: Bool) -> Bool {
        !(repeated && hasPrevious)
    }

    /// Kết quả tra cứu nền về tới nơi: có thay thông tin đang nhớ không.
    /// - `sameEpoch`: tiêu điểm chưa bị báo đổi từ lúc bắt đầu tra.
    /// - `haveFresh`: trong lúc chờ đã có một lần tra đồng bộ mới hơn.
    public static func acceptsBackgroundResult(sameEpoch: Bool, haveFresh: Bool) -> Bool {
        sameEpoch && !haveFresh
    }
}

/// Các phím vật lý đang được giữ, để chọn mã phím "chở" chữ khi VNKey phát văn bản.
///
/// Văn bản được gửi bằng một sự kiện phím có kèm chuỗi Unicode. Nếu mã phím của sự kiện đó trùng với
/// một phím người dùng chưa nhả, ứng dụng (đã thấy ở Safari) coi nó là phím lặp và bỏ luôn đoạn chữ.
public struct HeldKeys {
    /// Mã phím chữ cái (A S D F G H J K L): dùng mã phím chữ để ứng dụng xử lý như một lần gõ thường.
    public static let candidates = [0, 1, 2, 3, 5, 4, 38, 40, 37]
    private static let staleNs: UInt64 = 2_000_000_000

    private var downAt: [Int: UInt64] = [:]
    public init() {}

    public mutating func down(_ code: Int, at now: UInt64 = DispatchTime.now().uptimeNanoseconds) {
        downAt[code] = now
    }

    public mutating func up(_ code: Int) { downAt[code] = nil }
    public mutating func clear() { downAt.removeAll() }

    public func isDown(_ code: Int, at now: UInt64 = DispatchTime.now().uptimeNanoseconds) -> Bool {
        guard let t = downAt[code] else { return false }
        return now &- t < HeldKeys.staleNs
    }

    public func carrier(at now: UInt64 = DispatchTime.now().uptimeNanoseconds) -> Int {
        HeldKeys.candidates.first { !isDown($0, at: now) } ?? HeldKeys.candidates[0]
    }

    public var carrier: Int { carrier() }
}

/// Hàng đợi theo ô nhập. Mỗi lần hủy vô hiệu hóa cả callback đã hẹn của đợt cũ.
///
/// Sự kiện VNKey phát từ hàng đợi đi vòng qua hệ thống rồi mới tới ứng dụng, còn phím của người dùng đi thẳng qua tap:
/// phím gõ ngay sau có thể VƯỢT chữ vừa phát ("đ" + "ư" ra "ưđ", đo ở Outlook 2026-12-22). Vì vậy mỗi sự kiện mang một
/// số thứ tự (`stamp`); hàng đợi chỉ coi là xong khi tap đã thấy sự kiện cuối cùng quay lại (`acknowledge`).
public struct PacedQueue<Item> {
    public init() {}
    private var items: [Item] = []
    private var pendingKeys = Set<Int>()
    private var posted: Int64 = 0
    private var seen: Int64 = 0
    public private(set) var generation = 0
    public var isEmpty: Bool { items.isEmpty }
    public var lastPosted: Int64 { posted }
    /// Còn sự kiện đã phát mà tap chưa thấy quay lại.
    public var inFlight: Bool { seen < posted }

    public mutating func append(_ item: Item, down: Int? = nil) {
        items.append(item)
        if let down { pendingKeys.insert(down) }
    }

    public mutating func holdRelease(_ item: Item, code: Int) -> Bool {
        guard pendingKeys.remove(code) != nil else { return false }
        items.append(item)
        return true
    }

    public mutating func removeFirst() -> Item { items.removeFirst() }

    /// Số thứ tự cho sự kiện sắp phát.
    public mutating func stamp() -> Int64 { posted += 1; return posted }

    /// Tap vừa thấy sự kiện mang số này. Trả về true nếu đó là sự kiện cuối cùng đang chờ.
    public mutating func acknowledge(_ number: Int64) -> Bool {
        guard inFlight, number <= posted else { return false }
        seen = max(seen, number)
        return !inFlight
    }

    /// Đợi quá lâu mà không thấy (tap vừa bị tắt…): thôi chờ, không giữ phím của người dùng mãi.
    public mutating func giveUp() { seen = posted }

    public mutating func cancel() {
        generation += 1
        items.removeAll()
        pendingKeys.removeAll()
        giveUp()
    }

    public mutating func resume(token: Int, sameTarget: Bool) -> Bool {
        guard token == generation else { return false }
        if !sameTarget { cancel() }
        return sameTarget
    }
}
