import Foundation
import VNKeyCore

/// Đồng bộ thiết lập và danh sách từ đã nhớ qua thư mục `iCloud Drive/VNKey/settings/`: mỗi máy ghi MỘT tệp của riêng
/// nó (`<mã máy>.json`, không bao giờ ghi tệp của máy khác) và đọc tệp của mọi máy rồi hoà trộn theo `PrefSync`
/// (VNKeyCore, có test). Thói quen gõ (`usage.json`), clipboard và trạng thái riêng của máy (nhật ký, bật/tắt tiếng
/// Việt, ngôn ngữ theo ứng dụng) KHÔNG đồng bộ. Người dùng chốt phạm vi 2026-12-04.
/// CHƯA kiểm chứng trên iCloud thật (cần hai máy cùng tài khoản); đã thử qua thư mục thường (khoá ẩn `settingsSyncFolder`).
final class SettingsSync {
    static let schema = PrefSync.Schema(
        kinds: [
            Key.method: .scalar, Key.modernTone: .scalar, Key.standaloneW: .scalar, Key.bracketKeys: .scalar,
            Key.teen: .scalar, Key.autoRestore: .scalar, Key.expandTeen: .scalar, Key.perApp: .scalar,
            Key.fixBrowser: .scalar, Key.codeAware: .scalar, Key.contextAware: .scalar, Key.autoCapitalize: .scalar,
            Key.tidyPunctuation: .scalar, Key.showHUD: .scalar, Key.toggleHotkey: .scalar, Key.restoreHotkey: .scalar,
            Key.genZ: .scalar, Key.smartMacros: .scalar, Key.followInputSource: .scalar, Key.autoUpdateCheck: .scalar,
            Key.language: .scalar, Key.learnUsage: .scalar, Key.proofread: .scalar, Key.proofreadEnglish: .scalar,
            Key.proofreadSentence: .scalar, Key.proofreadBrowsers: .scalar,
            Key.excludedApps: .set, Key.preferRaw: .set, Key.preferVN: .set, Key.proofreadIgnored: .set,
            Key.macros: .map, Key.smartMacroTable: .map,
        ],
        exclusive: [(Key.preferRaw, Key.preferVN)])

    private let queue = DispatchQueue(label: "local.vnkey.settings.sync", qos: .utility)
    private let defaults = UserDefaults.standard
    private var watch: DispatchSourceFileSystemObject?
    private var pending = false
    private var running = false
    private var again = false
    private(set) var isOn = false

    private static let cloudDocs = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs", isDirectory: true)
    /// Trạng thái đồng bộ của máy này (mốc thời gian từng mục, kể cả mục đã xoá). Chứa danh sách từ: riêng tư.
    private static let stateURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("VNKey/settings-sync.json")

    /// Thư mục đồng bộ; khoá ẩn `settingsSyncFolder` trỏ nó sang chỗ khác khi thử nghiệm.
    static var folder: URL? {
        if let custom = UserDefaults.standard.string(forKey: Key.settingsSyncFolder), !custom.isEmpty {
            return URL(fileURLWithPath: (custom as NSString).expandingTildeInPath, isDirectory: true)
        }
        guard FileManager.default.fileExists(atPath: cloudDocs.path) else { return nil }
        return cloudDocs.appendingPathComponent("VNKey/settings", isDirectory: true)
    }

    static var isAvailable: Bool { folder != nil }

    /// Mã của máy này (tên tệp trên iCloud). Không đồng bộ.
    private var deviceID: String {
        if let id = defaults.string(forKey: Key.settingsSyncDevice) { return id }
        let id = UUID().uuidString
        defaults.set(id, forKey: Key.settingsSyncDevice)
        return id
    }

    func start() {
        guard !isOn, let folder = SettingsSync.folder else { return }
        isOn = true
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let fd = open(folder.path, O_EVTONLY)
        if fd >= 0 {
            let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: .write, queue: .main)
            source.setEventHandler { [weak self] in self?.schedule() }
            source.setCancelHandler { close(fd) }
            source.resume()
            watch = source
        }
        Log.write("SYNC thiết lập bật")
        run()
    }

    func stop() {
        guard isOn else { return }
        isOn = false
        watch?.cancel()
        watch = nil
        Log.write("SYNC thiết lập tắt")
    }

    /// Thiết lập ở máy này vừa đổi, hoặc thư mục trên iCloud vừa đổi: gộp nhiều thay đổi liền nhau thành một lần.
    func schedule() {
        guard isOn, !pending else { return }
        pending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.pending = false
            self?.run()
        }
    }

    /// Một lần đối chiếu. Gọi từ luồng chính.
    func run() {
        guard isOn, let folder = SettingsSync.folder else { return }
        if running { again = true; return }
        running = true
        var prefs: [String: Any] = [:]
        for key in SettingsSync.schema.kinds.keys { prefs[key] = defaults.object(forKey: key) }
        let current = PrefSync.flatten(prefs, SettingsSync.schema)
        let me = deviceID, name = Host.current().localizedName ?? "Mac"
        queue.async {
            let fm = FileManager.default
            try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
            let mine = folder.appendingPathComponent(me + ".json")
            var others: [PrefSync.State] = []
            for url in (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] {
                let file = url.lastPathComponent
                if file.hasPrefix("."), file.hasSuffix(".icloud") {  // tệp iCloud chưa tải về máy
                    try? fm.startDownloadingUbiquitousItem(at: url)
                    continue
                }
                // Bản sao xung đột của iCloud ("<mã> 2.json") cũng là tệp của máy này: chỉ bỏ đúng tệp đang ghi.
                guard url.pathExtension == "json", url != mine, let data = try? Data(contentsOf: url),
                    let state = PrefSync.decode(data)
                else { continue }
                others.append(state)
            }
            let saved = (try? Data(contentsOf: SettingsSync.stateURL)).flatMap(PrefSync.decode)
            // Lần đầu bật ở máy này: nếu iCloud đã có máy khác thì trạng thái ban đầu lấy mốc 0 để thiết lập trên iCloud
            // thắng (từ đã học riêng ở máy này vẫn được gộp thêm); máy đầu tiên thì lấy mốc hiện tại.
            let now = saved == nil && !others.isEmpty ? 0 : Date().timeIntervalSince1970
            let local = PrefSync.capture(state: saved ?? [:], current: current, now: now)
            let merged = PrefSync.merge([local] + others, exclusive: SettingsSync.schema.exclusive)
            if merged != saved, let data = try? PrefSync.encode(merged, device: name) {
                try? fm.createDirectory(at: SettingsSync.stateURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? data.write(to: SettingsSync.stateURL, options: .atomic)
            }
            let onDisk = (try? Data(contentsOf: mine)).flatMap(PrefSync.decode)
            let uploaded = merged != onDisk
            if uploaded, let data = try? PrefSync.encode(merged, device: name) { try? data.write(to: mine, options: .atomic) }
            let values = PrefSync.unflatten(merged, SettingsSync.schema)
            DispatchQueue.main.async {
                self.running = false
                defer { if self.again { self.again = false; self.run() } }
                guard self.isOn else { return }
                // Chỉ ghi khoá thật sự khác: mỗi lần ghi gọi lại `applySettings`.
                var changed = 0
                for (key, value) in values {
                    var old: [String: Any] = [:]
                    if let o = self.defaults.object(forKey: key) { old[key] = o }
                    if PrefSync.flatten(old, SettingsSync.schema) != PrefSync.flatten([key: value], SettingsSync.schema) {
                        self.defaults.set(value, forKey: key)
                        changed += 1
                    }
                }
                if uploaded || changed > 0 {
                    Log.write("SYNC thiết lập: \(others.count) máy khác, nhận \(changed) khoá, \(uploaded ? "đã ghi tệp của máy này" : "không ghi")")
                }
            }
        }
    }
}
