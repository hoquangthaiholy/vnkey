import AppKit
import Carbon.HIToolbox
import VNKeyCore

/// Theo dõi clipboard hệ thống. macOS không báo khi clipboard đổi nên phải hỏi `changeCount` định kỳ;
/// việc này chạy bằng Timer riêng, không nằm trong callback của event tap.
/// Luồng chính CHỈ so `changeCount` rồi xếp việc; đọc nội dung (chuỗi, tệp, định dạng rich, ảnh và đổi PNG)
/// nằm ở hàng đợi nền, vì đọc pasteboard có lần mất 10 ms và ảnh lớn còn lâu hơn — đó là thời gian phím phải chờ.
final class ClipboardWatcher {
    private var timer: Timer?
    private var lastChange = NSPasteboard.general.changeCount
    private let queue = DispatchQueue(label: "local.vnkey.clipboard.read", qos: .utility)
    /// Đang có một lần đọc ở nền; timer bỏ qua các nhịp trong lúc chờ, nhịp sau sẽ đọc bản mới nhất.
    private var reading = false
    /// Tăng khi bắt đầu / ngừng theo dõi để kết quả đọc cũ không được ghi vào lịch sử.
    private var generation = 0
    /// Giới hạn để một lần sao chép khổng lồ không làm phình lịch sử.
    private static let maxText = 1_000_000, maxImage = 20_000_000

    var isRunning: Bool { timer != nil }

    func start() {
        guard timer == nil else { return }
        generation += 1
        reading = false
        lastChange = NSPasteboard.general.changeCount  // không nhặt thứ đã nằm sẵn trước khi bật
        let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in self?.poll() }
        t.tolerance = 0.2
        RunLoop.main.add(t, forMode: .common)
        timer = t
        Log.write("CLIP bắt đầu theo dõi")
    }

    func stop() {
        guard timer != nil else { return }
        timer?.invalidate()
        timer = nil
        generation += 1
        reading = false
        Log.write("CLIP ngừng theo dõi")
    }

    /// VNKey vừa tự ghi lên clipboard: coi như đã đọc.
    func skipCurrent() { lastChange = NSPasteboard.general.changeCount }

    private enum ReadOutcome {
        case none
        /// Chỉ ghi log (bỏ qua vì riêng tư / quá dài), không thêm vào lịch sử.
        case log(String)
        case add(ClipItem, files: [String: Data], message: String)
    }

    private func poll() {
        let pb = NSPasteboard.general
        let change = pb.changeCount
        guard change != lastChange, !reading else { return }
        lastChange = change
        reading = true
        let gen = generation
        queue.async { [weak self] in
            let outcome = ClipboardWatcher.read()
            DispatchQueue.main.async {
                guard let self, self.generation == gen else { return }
                self.reading = false
                switch outcome {
                case .none:
                    break
                case .log(let message):
                    Log.write(message)
                case .add(let item, let files, let message):
                    // Một lần sao chép khác đã tới trong lúc đọc: bỏ kết quả cũ, nhịp sau đọc bản mới.
                    guard NSPasteboard.general.changeCount == change else { return }
                    ClipboardStore.add(item, files: files)
                    Log.write(message)
                }
            }
        }
    }

    /// Chạy trên hàng đợi nền: không đụng tới trạng thái của watcher. Trả kết quả để luồng chính quyết định thêm.
    private static func read() -> ReadOutcome {
        let pb = NSPasteboard.general
        let t0 = DispatchTime.now().uptimeNanoseconds
        func took() -> String {
            let ms = Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6
            return String(format: " đọc=%.1fms", ms)
        }
        let types = (pb.types ?? []).map(\.rawValue)
        let remote = types.contains(ClipPolicy.remoteType)
        let app = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        let excluded = Set(UserDefaults.standard.stringArray(forKey: Key.clipboardExcludedApps) ?? [])
        guard ClipPolicy.shouldCapture(types: types, app: app, excluded: excluded, secureInput: IsSecureEventInputEnabled()) else {
            return .log("CLIP bỏ qua một lần sao chép (\(remote ? "từ thiết bị khác" : "riêng tư hoặc ứng dụng loại trừ")) app=\(app ?? "?")")
        }
        let now = Date()

        if let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty {
            let item = ClipItem(kind: .file, text: urls.map(\.path).joined(separator: "\n"), date: now, app: app)
            return .add(item, files: [:], message: "CLIP +tệp số=\(urls.count)" + took())
        }
        if let s = pb.string(forType: .string), !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            guard s.utf8.count <= maxText else {
                return .log("CLIP bỏ qua văn bản quá dài (\(s.utf8.count) byte)")
            }
            var item = ClipItem(kind: ClipKind.classify(s), text: s, date: now, app: app)
            var files: [String: Data] = [:]
            if item.kind == .text {
                for t in ClipboardStore.richTypes {
                    if let data = pb.data(forType: t.type), data.count <= t.limit { files[t.ext] = data }
                }
                item.rich = !files.isEmpty
            }
            return .add(item, files: files, message: "CLIP +\(item.kind.rawValue) dài=\(s.count) định dạng=\(files.keys.sorted().joined(separator: ","))" + took())
        }
        // Ảnh: đọc và đổi sang PNG đều ở hàng đợi nền (ảnh chụp màn hình lớn mất vài chục ms).
        guard let raw = pb.data(forType: .png) ?? pb.data(forType: .tiff), raw.count <= maxImage else { return .none }
        let read = took()
        guard let rep = NSBitmapImageRep(data: raw), let png = rep.representation(using: .png, properties: [:]) else { return .none }
        var item = ClipItem(kind: .image, text: "", date: now, app: app, imageData: png)
        item.width = rep.pixelsWide
        item.height = rep.pixelsHigh
        return .add(item, files: ["png": png], message: "CLIP +ảnh \(rep.pixelsWide)x\(rep.pixelsHigh)" + read)
    }
}
