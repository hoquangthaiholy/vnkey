#if canImport(AppKit)
import AppKit

/// Phân xử từ mơ hồ bằng từ điển chính tả của macOS (có sẵn "en" và "vi").
/// Phần duy nhất của VNEngine phụ thuộc AppKit; engine vẫn chạy được khi không có nó.
/// Gọi được từ nhiều luồng: engine hỏi ở luồng chính (trong callback của event tap), bộ soát lỗi hỏi ở luồng nền. Các
/// bảng nhớ nằm sau một khoá; câu hỏi gửi trình kiểm tra chính tả thì nằm NGOÀI khoá (mỗi câu mất 0,1–40 ms), nên luồng
/// chính không bao giờ phải chờ một câu hỏi của luồng nền để đọc bảng nhớ. Thử 2026-12-04: 3 luồng nền + luồng chính
/// hỏi đồng thời 1.600 câu, kết quả giống hệt khi hỏi tuần tự.
public final class SystemLexicon: Lexicon {
    private let checker = NSSpellChecker.shared
    private let hasVietnamese = NSSpellChecker.shared.availableLanguages.contains("vi")
    private var cache: [String: Bool] = [:]
    private let lock = NSLock()
    private func locked<T>(_ body: () -> T) -> T {
        lock.lock(); defer { lock.unlock() }
        return body()
    }

    /// Thời gian (ns) và số lần thật sự hỏi trình kiểm tra chính tả (không tính lần trúng bộ nhớ), cộng dồn. App đọc
    /// hiệu hai lần đọc để biết một phím mất bao lâu cho từ điển (dòng `SLOW`). Chỉ đếm câu hỏi ở luồng chính (câu hỏi
    /// của bộ soát lỗi ở luồng nền không làm phím nào chờ).
    public private(set) static var spentNs: UInt64 = 0
    public private(set) static var asked = 0
    /// Loại của các câu hỏi đó ("en", "vi", "rank", "guess"), nối bằng dấu phẩy; KHÔNG có từ được hỏi. App xoá trước mỗi
    /// phím (`resetKinds`) rồi ghi vào dòng `SLOW` để biết câu nào còn lọt vào callback. Chỉ dùng ở luồng chính.
    public private(set) static var kinds = ""
    public static func resetKinds() { if !kinds.isEmpty { kinds = "" } }

    private static func timed<T>(_ kind: String, _ body: () -> T) -> T {
        guard Thread.isMainThread else { return body() }
        let t0 = DispatchTime.now().uptimeNanoseconds
        let r = body()
        spentNs &+= DispatchTime.now().uptimeNanoseconds &- t0
        asked += 1
        kinds += kinds.isEmpty ? kind : "," + kind
        return r
    }

    public init() {}

    /// Bộ nhớ "từ này có trong từ điển không" để lưu xuống đĩa: mở lại app không phải hỏi lại từ đầu (mỗi câu hỏi mất
    /// 1–3 ms trong callback của event tap). Gắn phiên bản macOS: đổi hệ điều hành thì từ điển có thể đã đổi, bỏ bộ nhớ cũ.
    public var cacheDirty: Bool { locked { dirty } }
    private var dirty = false

    /// Chụp bảng nhớ trong lúc giữ khoá, mã hoá JSON ngoài khoá: gọi từ luồng nền được.
    public func cacheData() -> Data? {
        let known: [String: Bool] = locked {
            dirty = false
            return cache
        }
        return try? JSONSerialization.data(withJSONObject: ["os": SystemLexicon.osTag, "known": known])
    }

    /// Nạp bộ nhớ đã lưu; trả về số mục nạp được (0 nếu tệp hỏng hoặc của bản macOS khác).
    @discardableResult
    public func loadCache(_ data: Data) -> Int {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            obj["os"] as? String == SystemLexicon.osTag, let known = obj["known"] as? [String: Bool]
        else { return 0 }
        locked { for (k, v) in known.prefix(SystemLexicon.capacity) where cache[k] == nil { cache[k] = v } }
        return known.count
    }

    /// Số mục nhớ tối đa. App hỏi trước cả các đoạn đầu của từ đang gõ (`Engine.lexiconPreview`) nên cần chỗ rộng hơn
    /// số từ người dùng thật sự gõ.
    private static let capacity = 12000
    private static let osTag = ProcessInfo.processInfo.operatingSystemVersionString

    private func known(_ word: String, _ lang: String) -> Bool {
        let key = lang + ":" + word
        if let hit = locked({ cache[key] }) { return hit }
        let r = SystemLexicon.timed(lang) {
            checker.checkSpelling(
                of: word, startingAt: 0, language: lang, wrap: false, inSpellDocumentWithTag: 0, wordCount: nil)
        }
        let ok = r.location == NSNotFound
        // Đầy thì bỏ một nửa (bất kỳ) thay vì xoá sạch, để không phải hỏi lại mọi từ quen cùng lúc.
        locked {
            if cache.count > SystemLexicon.capacity { for k in Array(cache.keys.prefix(SystemLexicon.capacity / 2)) { cache[k] = nil } }
            cache[key] = ok
            dirty = true
        }
        return ok
    }

    private var ranks: [String: [String]] = [:]

    /// Gợi ý của trình kiểm tra chính tả cho `typed` đặt trong câu (nó có dùng các từ đứng trước). Mỗi lần hỏi
    /// mất khoảng 5–15 ms nên kết quả được nhớ lại; engine chỉ hỏi khi các cách chọn khác không quyết được.
    public func rank(_ candidates: [String], after context: [String], typed: String) -> String? {
        guard hasVietnamese else { return nil }
        let sentence = (context + [typed]).joined(separator: " ")
        let guesses: [String]
        if let hit = locked({ ranks[sentence] }) {
            guesses = hit
        } else {
            let ns = sentence as NSString
            let range = NSRange(location: ns.length - (typed as NSString).length, length: (typed as NSString).length)
            guesses = (SystemLexicon.timed("rank") { checker.guesses(forWordRange: range, in: sentence, language: "vi", inSpellDocumentWithTag: 0) } ?? [])
                .map { SystemLexicon.modernized($0.lowercased()) }
            locked {
                if ranks.count > 500 { ranks.removeAll() }
                ranks[sentence] = guesses
            }
        }
        return guesses.first { candidates.contains($0) }
    }

    /// Trình kiểm tra chính tả đôi khi gợi ý cách viết thiếu móc "uợ", "uớ"… ("đuợc"): đưa về "ượ", "ướ" để
    /// khớp với ứng viên của engine. "qu" + ơ ("quở", "quớ") thì giữ nguyên.
    static func modernized(_ w: String) -> String {
        var chars = Array(w.precomposedStringWithCanonicalMapping)  // gợi ý có thể ở dạng tách dấu
        for i in chars.indices.dropLast() where chars[i] == "u" && "ơớờởỡợ".contains(chars[i + 1]) {
            if i > 0, chars[i - 1] == "q" { continue }
            chars[i] = "ư"
        }
        return String(chars)
    }

    public func isEnglish(_ word: String) -> Bool { known(word, "en") }

    private var guessCache: [String: [String]] = [:]

    /// Gợi ý sửa chính tả tiếng Anh của macOS cho `word` (đã nhớ lại: mỗi lần hỏi mất vài ms).
    public func englishGuesses(_ word: String) -> [String] {
        if let hit = locked({ guessCache[word] }) { return hit }
        let range = NSRange(location: 0, length: (word as NSString).length)
        let found = SystemLexicon.timed("guess") { checker.guesses(forWordRange: range, in: word, language: "en", inSpellDocumentWithTag: 0) } ?? []
        locked {
            if guessCache.count > 2000 { guessCache.removeAll() }
            guessCache[word] = found
        }
        return found
    }
    /// Không có từ điển Việt thì coi như hợp lệ (không tự khôi phục từ mơ hồ).
    public func isVietnamese(_ word: String) -> Bool { hasVietnamese ? known(word, "vi") : true }
}
#endif
