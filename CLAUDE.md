# VNKey

Bộ gõ tiếng Việt cho macOS (kiểu OpenKey): app thanh menu chặn phím toàn hệ thống bằng CGEventTap,
đưa qua engine, rồi phát lại "xoá lùi + văn bản". Ưu tiên: gõ xen kẽ Việt/Anh/teen, khôi phục từ
gõ sai dựa trên thứ tự phím, và trải nghiệm gõ. VNKey KHÔNG tự sửa chữ (trừ trả lại từ tiếng Anh): từ nghi gõ sai
được gạch chân trong ô đang nhập, rê chuột lên (hoặc đưa con trỏ vào bằng ← →) thì có bảng đề nghị (kiểu Grammarly).

Giao tiếp với người dùng, chú thích trong mã và commit message bằng tiếng Việt. Chuỗi giao diện có HAI bản: viết
`L("tiếng Việt", "English")` ngay tại chỗ dùng (xem `Shared.swift`); thêm chuỗi mới thì phải có cả hai. Nhật ký
(`Log.write`) chỉ tiếng Việt.

## Lệnh

| Việc | Lệnh |
|---|---|
| Test engine | `./Scripts/test.sh` (tự thử lại khi plugin macro lỗi) |
| Build + mở lại app | `./Scripts/run.sh` (thêm `--settings` để mở cửa sổ Cài đặt) |
| Chỉ đóng gói | `./Scripts/build-app.sh` → `build/VNKey.app` |
| Gõ lại một chuỗi phím | `swift run vnkey-tool type --trace "tooi ddang"` (`<` = Backspace, `~` = đổi từ) |
| Chuyển bảng mã một đoạn văn bản | `swift run vnkey-tool convert --to vni "Tiếng Việt"` (thiếu `--from` thì tự đoán) |
| Soát lỗi một đoạn văn bản | `swift run vnkey-tool check "tôi veeg nhà"` (thêm `--english` để soát cả tiếng Anh) |
| Thử AI sửa cả câu (mô hình trên máy của macOS) | `swift run -c release vnkey-tool fix-sentence` (không có câu thì chạy 20 câu mẫu) |
| Đo bộ soát lỗi theo từ trên bộ câu `Eval/` | `swift run -c release vnkey-tool check-eval` (`--kind`, `--set`, `--english`, `--examples N`) |
| Đo các đường sửa câu trên bộ câu `Eval/` | `swift run -c release vnkey-tool eval --engine all` (`apple`, `apple-raw`, `apple-retry`, `apple-open`; `--part`, `--instructions`, `--kind`, `--limit`, `--json`) |
| Sinh lại bộ câu đo | `swift run -c release vnkey-tool eval-make <tệp câu> --seed 1 > Eval/generated.tsv` (xem `Eval/README.md`) |
| Đo hiệu năng engine | `swift run -c release vnkey-tool bench` |
| Xem nhật ký | `tail -50 ~/Library/Logs/VNKey.log` |

## Kiến trúc

- `Sources/VNEngine/` — engine thuần Swift, không đụng tới hệ thống.
  - `Syllable.swift`: luật âm tiết (âm đầu, vần, âm cuối, thanh); `isValid` và `isValidPrefix`.
  - `Composer.swift`: trạng thái của MỘT từ. Giữ chuỗi phím gốc `raw` và `owner` (phím nào tạo chữ nào).
  - `Engine.swift`: ranh giới từ, lịch sử, quyết định khôi phục, học từ, ngữ cảnh. Trả về `Output`. Không đoán,
    không tự sửa.
  - `Proofreader.swift`: soát một đoạn văn bản, trả về các chỗ nghi sai (`ProofIssue`: vị trí UTF-16, loại, đề
    nghị): thiếu dấu, trật phím dấu, gõ đảo phím, lỗi gõ đã học, cụm từ, tiếng Anh.
  - `Predictor.swift`, `CommonWords.swift`, `UsageModel.swift`: nguồn cho bộ soát lỗi (ứng viên thêm dấu, bảng tần
    suất âm tiết, bảng đếm thói quen gõ của người dùng). `CommonWordsData.swift` là tệp SINH TỰ ĐỘNG từ danh sách
    FrequencyWords (OpenSubtitles 2018, CC BY-SA 4.0): đừng sửa tay; cách sinh lại ghi ở đầu tệp
    (`vnkey-tool syllables`). Giữ dòng ghi nguồn ở đầu tệp và trong README.
  - `CommonPairs.swift`: số lần hai âm tiết đi liền nhau, để xếp đề nghị theo từ bên cạnh. `CommonPairsData.swift` cũng
    SINH TỰ ĐỘNG (kho phụ đề OpenSubtitles 2018 trên OPUS, `vnkey-tool pairs`) và đánh số âm tiết theo thứ tự của
    `CommonWordsData.swift`: sinh lại tệp kia thì phải sinh lại tệp này. Giữ dòng ghi nguồn ở đầu tệp và README.
  - `Compounds.swift`: từ điển từ ghép hai âm tiết và từ đơn hiếm (danh sách Viet74K của Hồ Ngọc Đức, GNU GPL).
    `CompoundsData.swift` SINH TỰ ĐỘNG (`vnkey-tool compounds`), đánh số âm tiết tiếp theo `CommonWordsData.swift`:
    sinh lại tệp kia thì phải sinh lại tệp này. Giữ dòng ghi nguồn ở đầu tệp và README.
  - `Charset.swift`: chuyển giữa Unicode dựng sẵn / tổ hợp, TCVN3, VNI Windows, VIQR; `detect` đoán bảng mã cũ
    bằng cách giải mã thử rồi kiểm âm tiết; `stripMarks` bỏ dấu. Bảng tra sinh từ `Letter.glyphs`.
  - `SystemLexicon.swift`: từ điển `en`/`vi` của macOS qua NSSpellChecker (tệp duy nhất dùng AppKit).
- `Sources/VNKey/` — app: `KeyTap` (event tap, gửi phím), `main` (AppDelegate, menu), `Settings`
  (cửa sổ cài đặt), `Onboarding` (hướng dẫn cấp quyền Trợ năng), `HUD` (nhãn VN/EN cạnh con trỏ),
  `Proofing` (đọc ô đang nhập qua Trợ năng, gạch chân chỗ nghi sai, bảng đề nghị, thay chữ),
  `Updater` (kiểm tra bản mới trên GitHub Releases), `Shared` (khoá UserDefaults).
  Clipboard: `ClipboardWatcher` (hỏi `changeCount` mỗi 0,5 giây), `ClipboardStore` (lưu lịch sử, ghi lên pasteboard
  để dán), `ClipboardPanel` (bảng nổi cạnh con trỏ + `ClipboardController` nối các phần), `ClipboardSync` (đọc/ghi
  thư mục iCloud Drive).
  `SettingsSync`: đồng bộ thiết lập và danh sách từ đã nhớ qua `iCloud Drive/VNKey/settings/` (luật ở `PrefSync`, VNKeyCore).
- `Sources/VNKeyCore/` — logic thuần của app, test được: `SendPlanner` (kế hoạch gửi phím theo ứng dụng,
  xử lý phím xoá lùi của người dùng), `classifyKey`, `Hotkey`, `ModifierTracker`, `AppMode`, `ListFormat`.
  `KeyTap` chỉ còn việc đọc sự kiện, hỏi Accessibility và phát phím theo kế hoạch.
  `Clipboard.swift`: `ClipItem` (id = mã băm nội dung), `ClipHistory`, `ClipPolicy` (bỏ qua nội dung riêng tư),
  `ClipSearch`, `ClipSync.reconcile` (luật hoà trộn khi đồng bộ). `Markdown.swift`: `HTMLMarkdown.convert` dịch HTML
  trên clipboard về Markdown (bộ đọc HTML tự viết, dễ dãi với HTML hỏng).
- `Sources/VNTool/` — `vnkey-tool`: tái hiện lỗi và đo hiệu năng không cần giao diện.
- `Tests/VNEngineTests/` — test engine bằng swift-testing; `run()` giả lập màn hình.
- `Tests/VNKeyCoreTests/` — test logic app, kèm `Field`: mô hình ô nhập (thường, Spotlight, trình duyệt)
  để chạy cả đường đi engine → kế hoạch gửi → màn hình.

Hợp đồng giữa engine và app là `Output { backspaces, text, passKey }`. Engine không biết gì về
ứng dụng đích; mọi mẹo theo từng ứng dụng nằm trong `SendPlanner` (VNKeyCore), `KeyTap.send` chỉ thi hành.

## Quy tắc bắt buộc

1. **Lỗi gõ nào cũng phải có test trước khi sửa.** Tái hiện bằng `vnkey-tool type --trace`, thêm ca
   vào `EngineTests.swift`, thấy nó đỏ, rồi mới sửa. Lỗi phía app (gửi phím) không test tự động
   được thì ghi rõ là chưa kiểm chứng.
2. **Không tuyên bố "đã sửa" với lỗi trong ứng dụng thật khi chưa có người dùng xác nhận.** Claude
   không gõ được vào ứng dụng khác và không chụp được màn hình trên máy này (bố cục cửa sổ Cài đặt thì
   tự xem được bằng `VNKey --snapshot`, xem skill `ui`). Nói rõ phần nào đã
   test, phần nào mới chỉ biên dịch.
3. **Chẩn đoán bằng nhật ký, không đoán.** Lỗi Spotlight "toôi" tốn bốn vòng đoán; một dòng log đã
   chỉ ra nguyên nhân. Thiếu thông tin thì thêm dòng log rồi nhờ người dùng thử lại.
4. **Nhật ký chứa nguyên văn nội dung gõ và mặc định TẮT.** Cần log để chẩn đoán thì nhờ người dùng bật ở
   Cài đặt › Chung › "Ghi nhật ký gỡ lỗi" rồi thử lại. Chỉ đọc đoạn cần thiết quanh thời điểm lỗi, không dán
   nội dung người dùng gõ vào câu trả lời, commit hay dịch vụ bên ngoài.
5. **Không dùng SwiftUI.** Máy chỉ có Command Line Tools, thiếu plugin `SwiftUIMacros`, nên
   `@State`/`@AppStorage` không biên dịch được. Giao diện viết bằng AppKit.
6. **Callback của event tap phải nhanh.** Không I/O đồng bộ nặng, không gọi AX cho mỗi phím. macOS
   tắt tap khi callback chậm.
7. **Luôn ký bằng chứng chỉ "VNKey Dev"** (script đã lo). Ký ad-hoc làm mất quyền Trợ năng sau
   mỗi lần build. Không đụng tới cài đặt tin cậy của keychain.
8. **Engine không được phụ thuộc vào app.** Không import AppKit trong VNEngine ngoài `SystemLexicon.swift`.

## Điều đã biết về môi trường

- Xcode không được cài; chỉ có Command Line Tools. Không có `xcodebuild`, không có XCTest UI.
- Build test thỉnh thoảng báo `plugin for module 'TestingMacros' not found`; chạy lại là qua.
- Spotlight trên macOS này là tiến trình `com.apple.campo`. Gợi ý của nó không nằm trong nội dung ô
  nhập, và phím xoá lùi đầu tiên chỉ gạt gợi ý. Cách đang dùng: gửi ← rồi → trước khi xoá.
- Spotlight và các bảng nổi nhận phím mà không thành "ứng dụng ở trước": dùng `KeyTap.focus()`.
- Bản sửa cho thanh địa chỉ trình duyệt (chèn U+202F) chưa được kiểm chứng trên ứng dụng thật; nó chỉ
  còn chạy khi không hỏi được vùng bôi chọn.
- Văn bản được phát bằng sự kiện phím kèm chuỗi Unicode. Mã phím của sự kiện đó KHÔNG được trùng phím
  người dùng đang giữ: Safari coi nó là phím lặp và bỏ đoạn chữ (gõ "ddia" rồi "j" khi chưa nhả "a" làm
  mất "ịa"). `HeldKeys.carrier` chọn mã phím an toàn.
- Gõ khựng nhẹ ở ô chat của trang web (người dùng báo 2026-11-28, Gemini trong Safari; callback của tap vẫn nhanh: 62
  phím, trung bình 0,4 ms). Hai thay đổi cùng ngày: (1) bộ soát lỗi KHÔNG đọc ô nhập khi đang gõ dở mà không có nét
  gạch nào (`Proofing.tick`), áp cho mọi ứng dụng; (2) kiểu gửi `overwrite` (`SendPlanner.plan`): ở `AXTextArea` trong
  trình duyệt, phát ⇧← n lần rồi gõ đè thay vì xoá lùi n lần, để trang chỉ sửa nội dung một lần; nằm sau khoá ẩn
  `overwriteInBrowsers`, mặc định TẮT (`defaults write local.vnkey overwriteInBrowsers -bool true`). Người dùng báo
  "mượt hơn" với cả hai cùng bật, nhưng nhật ký lúc đó chỉ có 4 lần gửi `overwrite` ở Safari (đều `VERIFY khớp`), còn
  lại gõ ở ứng dụng khác bằng kiểu `plain`: CHƯA tách được thay đổi nào có tác dụng, và `overwrite` chưa đủ dữ liệu để
  bật mặc định. Ứng dụng Gemini cho macOS (`com.google.GeminiMacOS`) và web app của Chrome
  (`com.google.Chrome.app.*`, `role=?`) không thuộc diện `overwrite`.
- Trang web trong Safari (người dùng báo 2026-11-30: Google Docs "toio" ra "to", rồi X và Gemini; Chrome không bị).
  Ký tự phát ngay sau phím xoá lùi chen lên TRƯỚC phím xoá (cả phím chữ thường); ở X / Gemini `VERIFY LỆCH` cho thấy
  chữ trên màn hình không đổi sau mỗi lần sửa (12/12 lần, kiểu `plain`). Riêng Google Docs còn chỉ lấy MỘT ký tự của
  mỗi sự kiện chữ. Đo trên Google Docs bằng `VNKey --ax-send` (`AXProbe.sendVariants`: tự gõ mỗi dòng một kiểu gửi,
  người dùng chép kết quả lại vì nội dung Docs không đọc được qua Trợ năng, `VERIFY` ở đó luôn LỆCH): nghỉ 15 ms sau
  phím xoá thì đúng, 5 ms thì chưa; `emptyChar`, `overwrite`, đổi mã phím chở chữ không giúp. Không rõ lỗi có từ bao
  giờ (nhật ký thường tắt; 2026-11-26/27 còn vài dòng `VERIFY khớp` kiểu `plain` ở Safari).
  Bản sửa: kiểu gửi `paced` (`SendPlanner.pacing`): xoá, nghỉ 30 ms, rồi phát chữ; áp cho ô nằm trong nội dung trang
  web của Safari (có `AXWebArea` bao ngoài; thanh địa chỉ giữ cách cũ), và mỗi ký tự một sự kiện ở `docs.google.com`
  (địa chỉ hỏi qua `AXDocument` của cửa sổ). Phần nghỉ nằm NGOÀI callback: `KeyTap.drainPaced` phát theo hàng đợi và
  giữ lại phím người dùng gõ trong lúc chờ. Người dùng xác nhận 2026-11-30 gõ đúng trong Google Docs (4 lần gửi, chưa
  lần nào phải giữ phím: `PACED giữ phím`). X, Gemini và các trang khác với kiểu `paced` CHƯA kiểm chứng; Sheets /
  Slides chưa thử. Kiểu `overwrite` không còn tác dụng ở Safari (paced đi trước).
- Outlook (`com.microsoft.Outlook`, người dùng báo 2026-12-07: "ww" không trả lại "w"). Engine đúng; ô soạn thư là nội
  dung web (`AXTextArea` trong `AXWebArea`) và với kiểu `plain` chữ trên màn hình không đổi ở 9/28 lần xoá-rồi-gõ (riêng
  "ww" lệch 5/5), cùng triệu chứng với trang web trong Safari. Bản sửa: thêm Outlook vào `SendPlanner.pacedApps`. Sau
  đó 4 lần gửi `paced`, 3 `VERIFY khớp`, 0 lệch, "ww" đúng 1/1: mẫu NHỎ, chưa coi là dứt. Chưa chứng minh nguyên nhân
  là thứ tự phím. Ứng dụng khác có ô soạn là nội dung web mà lệch kiểu này thì thử thêm vào `pacedApps` trước.
- Thứ tự phím ở kiểu `paced` (2026-12-22). Tái hiện được bằng phím phát tự động trong thư nháp Outlook: "đường" ra "uường".
  Chữ VNKey phát (`post`) đi vòng qua hệ thống nên phím gõ ngay sau vượt lên trước. Bản sửa: mỗi sự kiện của hàng đợi mang
  số thứ tự, hàng đợi giữ phím người dùng tới khi tap thấy sự kiện CUỐI quay lại (`PacedQueue.acknowledge`), thay cho các
  khoảng chờ cố định. Phím giữ lại phải dựng thành sự kiện MỚI (`KeyTap.remake`): bản sao `copy()` phát ra không qua tap lần
  nữa. Xoá n ký tự liền một mạch rồi nghỉ MỘT lần (Safari 15 ms, Outlook 5 ms); ô đích chỉ được xem lại sau lần nghỉ đó.
  Không hỏi được ô đích thì vẫn phát tiếp, không bỏ ngang. Bộ đo từng phím: `Audit/latency/` (`run.sh` = cửa sổ WKWebView với
  React 19, `outlook.sh` = thư nháp trống, `server.mjs` = trang thử để NGƯỜI DÙNG gõ trong Safari). Cửa sổ WKWebView KHÔNG tái
  hiện lỗi thứ tự của Safari (kiểu `plain` ở đó vẫn đúng), nên nó đo được độ trễ chứ không chứng minh được mức nghỉ nhỏ hơn
  15 ms là an toàn trong Safari. Nhả phím xoá sát lần lặp cuối thì macOS bỏ lần lặp đó, kể cả khi VNKey cho phím đi thẳng.
  Outlook tự sửa "tuw" thành "tow", "hoaf" thành "hoof" lúc gõ dấu cách (WebKit thì không): nghi AutoCorrect của Outlook.
- Kiểu `paced` cũng ghi `VERIFY` (từ 2026-12-07, lúc hàng đợi cạn trong `KeyTap.drainPaced`); trước đó nó không có dòng
  kiểm chứng nào, nên 105 lần gửi `paced` ở Safari sáng 2026-12-07 không cho biết chữ ra đúng hay sai.
- Soát lại đường gửi phím 2026-12-15. Nhật ký thật 14–15/12 (khoảng 29.000 phím): 2.090 `VERIFY khớp`, 4 `VERIFY LỆCH`,
  cả 4 là GIẢ: ô đã nhớ là tiêu đề / nút (`role=AXHeading`, `AXGroup`, `AXPopUpButton`) vì ứng dụng chat dời tiêu điểm vào
  ô nhập sau phím đầu tiên, nên phép đối chiếu đọc nhầm phần tử. Bản sửa: `FocusPolicy.needsSecondLook` +
  `KeyTap.secondLookIfNeeded` tra lại ở luồng nền sau 0,15 giây (tối đa 2 lần mỗi lần tiêu điểm đổi; ra đúng phần tử cũ
  thì tin). CHƯA kiểm chứng trên app thật: tìm `tra lại sau` trong nhật ký. Cùng ngày: `SendPlanner.isBrowser` nhận cả
  bản Beta / Dev / Canary và trình duyệt cùng nhân (Cốc Cốc, Chromium, Zen, Orion, Safari Technology Preview…) cho kiểu
  `emptyChar`; chưa gõ thử trên cái nào trong số đó. Ca `randomTypingMatchesEngineEverywhere` gõ 1.000 chuỗi ngẫu nhiên
  vào 9 loại ô giả: khớp hết (mô hình là giả thuyết, không thay việc gõ thật). Phím ≥2 ms: 20 trên 29.000 (0,07%), 16
  do hỏi vùng chọn ở ô một dòng (Safari tới 86 ms, cả phím xoá của người dùng). ĐÃ CÂN NHẮC, KHÔNG LÀM: hỏi trước vùng
  chọn ở luồng nền; gợi ý hiện ra sau lần hỏi trước thì phím xoá đầu chỉ gạt gợi ý ("toôi"), đổi lỗi chữ lấy vài chục ms
  hiếm gặp là không đáng.
- Khi bật nhật ký, sau mỗi lần sửa chữ VNKey đọc lại ô nhập và ghi `VERIFY khớp` / `VERIFY LỆCH`. Tìm
  `VERIFY LỆCH` trước tiên khi người dùng báo chữ ra sai: nó chỉ đúng phím gây lệch.

- Bảng clipboard là `NSPanel` kiểu `.nonactivatingPanel` nhận phím mà không kéo VNKey ra trước; dán bằng cách ghi
  pasteboard, đóng bảng rồi phát ⌘V (`KeyTap.postPaste`, mã phím 9 = "V" trên QWERTY). Vị trí con trỏ phải hỏi
  (`HUD.typingAnchor`) TRƯỚC khi bảng nhận tiêu điểm. Những việc này chưa được kiểm chứng tự động.
- Lịch sử clipboard (`~/Library/Application Support/VNKey/clipboard/`) và thư mục đồng bộ
  (`iCloud Drive/VNKey/items/`) chứa nguyên văn thứ người dùng đã sao chép: riêng tư như nhật ký, không đọc ra,
  không dán vào câu trả lời. `Log.write` cho clipboard chỉ ghi loại và độ dài. Thử đồng bộ thì trỏ khoá ẩn
  `clipboardSyncFolder` sang thư mục tạm. Đồng bộ qua iCloud thật chưa được kiểm chứng.
- Nội dung sao chép ở THIẾT BỊ KHÁC (Universal Clipboard, pasteboard có kiểu `com.apple.is-remote-clipboard`) KHÔNG
  được ghi vào lịch sử (`ClipPolicy.remoteType`; người dùng chốt 2026-12-07). macOS chỉ tải nội dung đó khi có ứng dụng
  đọc, và `ClipboardWatcher.poll` đọc trên luồng chính: lần tap bị tắt 2026-12-04 nằm sát một lần đọc như vậy (bảng
  `UASharedPasteboardProgressUI` ra trước cùng lúc); nghi là nguyên nhân, CHƯA chứng minh, và chưa thử với một lần sao
  chép thật từ thiết bị khác. Để lần sau biết chắc: dòng `CLIP +…` có `đọc=…ms`, dòng `MAIN nhịp canh trễ … giây` khi
  luồng chính không chạy quá 1,5 giây, dòng `TAP bị hệ thống tắt` kèm độ trễ đó.
- Soát lỗi (`Proofing.swift`) đọc chữ của ô đang nhập qua Trợ năng mỗi 0,15–0,6 giây ở hàng đợi nền (không nằm
  trong callback của tap), không bao giờ đọc ô mật khẩu, không lưu và không ghi chữ vào nhật ký (dòng `PROOF` chỉ có
  số lượng, loại, thời gian). Ứng dụng AppKit trả lời `AXBoundsForRange` theo số ký tự và cho ghi `AXSelectedText`
  (người dùng đã xác nhận nét gạch, bảng đề nghị, bảng AI chạy ở ứng dụng chuẩn). Trang web và Electron (làm
  2026-11-27): `Proofing.bounds` hỏi khung theo ba cách, cách trước không được mới tới cách sau, và cách 2, 3 chỉ được
  tin khi chữ đọc ra đúng là từ cần gạch. (1) `AXBoundsForRange` trên ô: AppKit, ô nhập của Safari. (2) Chromium /
  Electron trả khung RỖNG cho câu đó, nhưng phần tử chữ con (`AXStaticText`) của ô trả khung thật: dò chữ của từng
  phần tử con trong chữ của ô (`leaves`) rồi hỏi phần tử con. Người dùng xác nhận 2026-11-27 ở Claude desktop: có nét gạch
  (một dòng chữ trơn); ô nhiều đoạn / có định dạng chưa thử. (3) Text marker đánh số theo cả
  trang (cho WebKit; chưa có ứng dụng nào dùng tới). Ở Chromium, `AXTextMarkerForIndex` và `AXStartTextMarker` hỏi trên
  ô đều tính từ đầu TRANG và không có `AXStartTextMarkerForTextMarkerRange`, nên cách 3 đọc ra chữ của chỗ khác: đừng
  thử lại ở Chromium. Thay chữ: ghi `AXSelectedText` rồi ĐỌC LẠI (Chromium báo thành công mà không đổi
  chữ); chữ không đổi hoặc ứng dụng báo lỗi thì bôi chọn, chờ vùng chọn đúng rồi gõ đè (`KeyTap.typeOutside`). Người
  dùng xác nhận 2026-11-27 thay đúng ở Claude desktop và Zalo (cả dải sáng sau khi thay, đặt theo vị trí chữ mới chứ
  không theo con trỏ: `pulse(at:)`); Chrome, thay chữ ở Safari và các ứng dụng Electron khác chưa thử. Ứng dụng Electron được yêu cầu dựng cây trợ năng
  (`AXManualAccessibility`), TRỪ các trình soạn mã (`Proofing.noTreeRequest`: VS Code, Cursor, Zed…). Trình duyệt nhân Chromium (Chrome, Edge, Brave, Arc…) không nhận
  cờ đó: phải đặt `AXEnhancedUserInterface` thì chúng mới báo ô nhập của trang web (`Proofing.enhancedBrowsers`; người
  dùng xác nhận 2026-11-27 Chrome có nét gạch sau khi bật). Cái giá: gõ trong trình duyệt NẶNG hẳn, nhất là ở ô chat với AI
  (người dùng báo ngay sau đó), nên việc này nằm sau công tắc `proofreadBrowsers` ở thẻ Gợi ý, mặc định TẮT; đừng bật
  mặc định. Khi công tắc bật, cờ được bật một lần cho mỗi tiến trình và để yên. ĐÃ THỬ, BỎ: chỉ bật lúc ngừng
  gõ rồi tắt khi gõ tiếp. Đo 2026-11-27 bằng trang thử 3.600 phần tử trong Chrome thật (trang tự chèn 150 ký tự và giả
  AI trả lời, cờ bật / tắt bằng `VNKey --ax-enhance` / `--ax-unenhance`): khi cờ đã bật sẵn, trong trang KHÔNG đo được
  khác biệt (chèn 0,65 so với 0,70 ms, khung hình như nhau, không có tác vụ dài), nhưng lần đọc Trợ năng đầu tiên sau
  khi bật mất 408 ms; bật tắt theo nhịp gõ sẽ trả cái giá đó nhiều lần. Đo thêm bằng PHÍM THẬT (`VNKey --ax-type` phát phím qua
  event tap, trang ghi lúc nhận): phím → trang nhận trung vị 5,5 / 4,9 / 5,1 ms ở ba pha tắt / bật / tắt, phím → khung
  hình kế 1,1 ms cả ba. Tức trên trang thử, cờ bật không làm gõ chậm đi; KHÔNG tái hiện được độ nặng người dùng cảm
  thấy ở trang chat AI thật (trang thật lớn và động hơn nhiều). Chưa đo trên trang thật.
  Gõ TELEX bằng phím thật ("tooi ddang gox tieesng vieejt " × 4, `--ax-type --keys`) vào ô React có kiểm soát (400 thành
  phần vẽ lại mỗi phím) và vào ô contenteditable: chữ ra ĐÚNG ở mọi pha, `VERIFY LỆCH` 0. Cờ tắt: VNKey không biết
  vai trò ô (`role=?`) nên gửi kiểu `emptyChar` (204 sự kiện phím cho 120 phím; phím → trang p95 30 ms ở trang React,
  15 ms ở contenteditable). Cờ bật: biết `AXTextArea` nên gửi kiểu `plain` (148 sự kiện; p95 12 ms và 8 ms). Tức cờ bật
  còn làm việc gửi phím gọn hơn. Đây cũng là lần đầu kiểu `emptyChar` được kiểm chứng ở ô nhập trang web trong Chrome.
  Đo trên một trang chat AI THẬT do người dùng mở (120 phím "thu " rồi xoá lại, `--erase`, `--wait-front`): CPU Chrome
  trong lúc gõ 5,9 giây khi cờ bật so với 6,3 giây khi tắt; tiến trình chính của Chrome trả lời một câu hỏi Trợ năng
  vặt sau 0,3 ms (trung vị) ở cả ba pha. Vẫn KHÔNG tái hiện được độ nặng. Chưa đo lúc AI đang trả lời, và chưa đo phím →
  khung hình trên trang thật.
  Lưu ý khi tự phát phím thử: sự kiện tạo từ mã phím phải gắn ký tự (`keyboardSetUnicodeString`), nếu không tap coi là
  "không phải ký tự in được" và cho đi thẳng.
  `VNKey --ax-unenhance <tệp>` tắt cờ ở các trình duyệt đang chạy. Thanh địa chỉ của Chrome không trả khung chữ: để nguyên.
  Chẩn đoán: dòng `PROOF không soát: <lý do>` và `PROOF khung web: …` (chỉ số lượng).
- `VNKey --ax-probe <tệp> [--wait giây]` (`AXProbe.swift`): ghi ra ô đang nhận phím của ứng dụng ở trước trả lời những
  câu hỏi Trợ năng nào (tên thuộc tính, độ dài, khung, các phép so đúng / sai; KHÔNG có chữ của ô). Phải mở bằng
  `open -n -g build/VNKey.app --args --ax-probe …` để mang quyền Trợ năng của VNKey; chạy song song với bản đang dùng
  được. Claude tự chạy được trên chính ô chat của Claude desktop: dùng nó trước khi nhờ người dùng thử từng vòng.
- Đo bộ soát theo từ 2026-11-26 bằng `vnkey-tool check-eval` (1.461 câu `Eval/`), sau khi thêm luật lặp / đảo chữ và
  chắn tên riêng: chữ không có thật (không Việt, không Anh) gạch được 93,8% và đề nghị đầu đúng 93,0% (trước 80,6% /
  78,3%); 98,7% nét gạch là từ sai thật (trước 94,8%); gạch nhầm 5 lần, 0,7 trên 1.000 từ đúng (trước 21 lần); lỗi
  trùng từ có thật 45,9% (trước 49,8%); viết không dấu cố ý không gạch. 0,12 ms mỗi câu. Luật được chỉnh trên chính
  bộ câu này nên con số lạc quan; câu do người làm bộ đo viết, không phải câu gõ thật.
- Trên 3.300 câu báo đúng sẵn của UD Vietnamese VTB (`Eval/vtb.tsv`, nguồn độc lập, đo 2026-11-26): 97,7% số câu không
  bị gạch gì, gạch nhầm 79 chỗ (1,3 trên 1.000 từ), sau khi chắn tên riêng là âm tiết đúng cấu tạo và thêm danh sách
  họ / địa danh (`Proofreader.nameSyllables`); trước đó 106 chỗ, 97,0%. Còn lại: `wrongCompound` (khoảng 34 chỗ:
  "buồng ngủ" → buồn, "hết cát" → cách, vì từ điển và bảng cặp thiếu cặp đúng) và từ hiếm có thật ("sụt", "trồi",
  "kiêm"). Tắt hẳn `wrongCompound` thì còn 72 chỗ trên VTB nhưng lỗi trùng từ có thật trên `Eval/` tụt từ 45,9% xuống
  29,3%; hạ ngưỡng `tooCommonToDoubt` (3000 … 200) đổi gần như tuyến tính, không có điểm ngọt. Đang giữ 5000. Phần
  chắn tên được chỉnh trên chính VTB.
- Đoán từ tiếp theo, đo 2026-11-26 (bảng đếm từ 4,9 triệu câu phụ đề, thử trên Tatoeba / câu viết tay; kịch bản đo
  không nằm trong dự án): đúng ngay 16% / 12% với cặp từ, 24% / 20% với bộ ba từ, 25% / 21% khi thêm các từ trong câu;
  biết chữ cái đầu thì 55% / 47%. Chưa làm gì trong ứng dụng.
- Chuyển động (`Motion.swift`: thời lượng, đường cong, tôn trọng "Giảm chuyển động") không kiểm được bằng test hay
  `--snapshot`: nét gạch trượt ra, dải sáng khi chữ được thay (`Proofing.pulse`), bảng nổi phóng nhẹ lúc hiện. Nét gạch
  ẩn khi cửa sổ chứa ô nhập dời / đổi cỡ (`AXObserver` + so khung mỗi nhịp). Tất cả CHƯA được kiểm chứng trên app thật.
- Bảng AI cho câu và đoạn văn (`AIPanel` trong `Proofing.swift`, `SentenceFix.swift`, công tắc `proofreadSentence`),
  RIÊNG với bảng đề nghị cho từ. Mở bằng cách BẤM nút ✦ (`AIChip`; rê chuột vào không mở, và nút vẫn hiện khi bảng đề nghị của một từ trong câu mở ra: người dùng yêu cầu 2026-11-26, chưa kiểm chứng) hiện ra khi chuột dừng 0,2 giây trên một câu (hỏi ứng dụng
  `AXRangeForPosition`), hoặc biểu tượng ✦ trong bảng từ. Bảng được ghim; có thẻ theo `SentenceTask` (fix, improve,
  rewrite, shorten, expand, translate Việt ↔ Anh, compose = viết thành câu từ vài ý), hai nút phạm vi (câu / đoạn),
  hàng chân có nút thử lại (`fresh`: bỏ bộ đệm, cho mô hình chọn từ ngẫu nhiên hơn) và nút "Dùng" (biểu tượng ✓). Nút biểu tượng có
  chú thích riêng (`PanelTip`, vì `toolTip` của AppKit không hiện khi app không ở trước; chưa kiểm chứng). Không tự thay.
  - Có Apple Intelligence (framework Foundation Models: macOS 26+, chip Apple; liên kết yếu nên app vẫn chạy trên
    macOS 12): mọi việc do mô hình TRÊN MÁY làm. Chỉ `fix` qua `SentenceFilter.merge` (giữ dấu câu, hoa thường, từ tiếng
    Anh của người gõ; mô hình tự thêm dấu chấm, viết hoa và DỊCH tiếng Anh). Các việc khác lấy nguyên câu mô hình viết,
    chất lượng thất thường ("mở rộng" hay thêm ý). Chỉ dẫn và lời nhắn theo ngôn ngữ của câu (`SentenceTask.prompt`).
  - Không có mô hình thì KHÔNG có nút ✦ và bảng AI (người dùng chốt 2026-11-26: bỏ sửa cả câu bằng thuật toán, tính
    năng AI chỉ dành cho máy có Apple Intelligence; ưu tiên nhẹ, không giật, tương thích). Thẻ Cài đặt khi đó chỉ ghi
    lý do. Thuật toán thêm dấu cả câu (`Proofreader.restore`, đường đo `local`) đã gỡ khỏi mã 2026-11-26; các con số
    `local` bên dưới là số đo cũ. `Proofing` xét `SentenceFix.available` lúc áp cài đặt: bật Apple Intelligence sau đó thì phải mở lại app.
  - Câu bị bộ lọc an toàn của mô hình từ chối (`guardrailViolation`, `refusal`) được hỏi lại một lần ở mức
    `SystemLanguageModel(guardrails: .permissiveContentTransformations)`, mức Apple dành cho việc biến đổi văn bản. Đo
    2026-11-26 trên 1.001 câu viết tay (`eval --engine apple,apple-retry`): 30 câu bị từ chối đều được trả lời khi hỏi
    lại, câu đúng 78,7% lên 79,8%, sửa bậy giữ 1,0 trên 1.000 âm tiết. Trong ứng dụng thật chưa kiểm chứng.
  - Lời nhắc chỉnh 2026-11-26 (`SentenceFilter.instructions`, `SentenceTask.instructions`). `fix`: thêm bốn ví dụ mẫu;
    trên 500 câu viết tay (`--part b`) 81,6% so với 80,6% của bản cũ, tin nhắn không dấu 58,6% so với 52,5%, sửa bậy
    2,1 so với 1,5 trên 1.000 âm tiết: chênh trong mức sai số, đừng coi là cải thiện chắc chắn. Hai bản khác (luật chặt
    hơn, viết bằng tiếng Anh) kém hơn bản cũ. Các việc viết lại / mở rộng / dịch: thêm đoạn "giữ cách xưng hô, giọng
    văn, lời nhờ vẫn là lời nhờ" và giới hạn độ dài cho `expand`; chỉ xem bằng mắt trên bốn câu mẫu (`fix-sentence
    --task`), không có số đo. Trước đó "anh gửi em báo giá nhé" bị viết lại và dịch thành "anh sẽ gửi / I will send".
    `expand` vẫn kém tin nhất (còn thêm ý nhỏ).
  - ĐÃ THỬ, KHÔNG DÙNG (2026-11-26): để từ điển đưa ứng viên cho từng từ rồi mô hình chỉ chọn. Đưa danh sách vào lời
    nhắn: 60,8% câu đúng trên 143 câu (cách hiện tại 79,0% trên cùng câu), dù danh sách chứa đáp án cho 86,7% số câu;
    mô hình nhỏ hay giữ nguyên từ gốc khi phải đọc danh sách. Sinh có ràng buộc (`DynamicGenerationSchema`, `anyOf`): bộ
    lọc an toàn từ chối 95/143 câu và mức `permissiveContentTransformations` không áp dụng cho kiểu sinh này; chậm gấp
    đôi (0,8 giây). Mã thử nghiệm đã gỡ. Đừng thử lại nếu Apple chưa đổi mô hình hoặc bộ lọc.
  - Đo 2026-11-26 trên M4 bằng `vnkey-tool eval` (420 câu trong `Eval/`: 400 câu Tatoeba cấy lỗi + 20 câu viết tay):
    câu đúng hoàn toàn: `local` (`Proofreader.restore`) 64,3%, mô hình + lọc 63,8%, mô hình chưa lọc 60,0%. `local`
    hơn ở câu không dấu (57,5% so với 38,3%) và thiếu dấu (87% / 69%), thua ở lẫn âm (36% / 54%) và sai thanh
    (20% / 78%), và sửa bậy nhiều hơn (5,6 so với 0,8 âm tiết trên 1.000). Thời gian trung vị 0,6 ms so với 0,41 giây.
    Mô hình TỪ CHỐI 33/420 câu vì bộ lọc an toàn của nó (câu vô hại), khi đó câu giữ nguyên. Lỗi lẫn âm / sai thanh
    được cấy bằng chính bảng của `Proofreader` (thiên vị cho `local`); 20 câu viết tay (`da-chinh`) đã dùng để chỉnh
    nên lạc quan (18/20 và 19/20). `fix-sentence --task <việc>` thử các việc khác. Nhật ký `SENTENCE` chỉ có độ dài
    và thời gian. Trong ứng dụng thật TẤT CẢ chưa được kiểm chứng.
- ĐÃ BỎ (2026-11-26, người dùng chốt): mô hình sửa câu tự train. Ba lượt train Transformer nhỏ (2–3 triệu tham số) trên
  phụ đề OpenSubtitles: trên 1.001 câu viết tay, đứng riêng 70–72% câu đúng, ghép từ điển 78,2% (mô hình macOS + lọc
  78,7%, `local` 64,5%), nhưng sửa bậy 12–20 âm tiết trên 1.000 (macOS 1,0), nhất là tên riêng và từ hiếm. Mô hình
  nhỏ đoán từ tiếp theo cũng thua bảng đếm bộ ba từ (20% so với 24% đúng ngay). Mã train đã xoá khỏi dự án (còn ở
  commit 40d7e2d). Hướng đi: tối ưu từ điển (bộ soát theo từ) và Apple Intelligence; đừng đề xuất train lại.
- ĐÃ BỎ (2026-11-26, người dùng chốt): gợi ý kết quả phép tính khi gõ dấu "=" (kiểu Math Notes, ở mọi ứng dụng). Đã làm
  xong rồi gỡ ngay: lạc khỏi trọng tâm bộ gõ, thêm việc vào đường xử lý phím (nhớ chữ vừa gõ, giữ phím ⇥), Spotlight đã
  tính được. Đừng đề xuất lại.
- Đồng bộ thiết lập (`SettingsSync`, công tắc `settingsSync` ở thẻ Chung, mặc định TẮT; làm 2026-12-04). Phạm vi người
  dùng chốt: thiết lập, gõ tắt, từ điển của bạn (`proofreadIgnored`), từ giữ một dạng (`preferRaw` / `preferVN`); thói
  quen gõ (`usage.json`), clipboard và trạng thái riêng của máy (nhật ký, bật/tắt tiếng Việt, `appStates`) KHÔNG đồng
  bộ. Mỗi máy chỉ ghi tệp `<settingsSyncDevice>.json` của mình, đọc tệp mọi máy rồi hoà trộn từng mục theo mốc thời
  gian (mục đã xoá giữ lại để lần xoá lan đi; máy tham gia sau lấy mốc 0 nên thiết lập trên iCloud thắng). Thêm khoá
  cần đồng bộ vào `SettingsSync.schema`. Thử bằng khoá ẩn `settingsSyncFolder` (thư mục tạm) và một tệp "máy khác" tự
  viết: đã thử 2026-12-04 cả hai chiều (đổi ở tệp có sẵn thì tới chậm nhất một phút, vì ghi đè tại chỗ không báo thư
  mục). App KHÔNG thấy `defaults write` từ ngoài: bật / tắt bằng tay thì phải mở lại app. Thử xong phải xoá
  `~/Library/Application Support/VNKey/settings-sync.json` và `settingsSyncDevice`, nếu không lần bật thật đầu tiên sẽ
  không lấy mốc 0. Tệp trạng thái và thư mục đồng bộ chứa danh sách từ người dùng đã học: riêng tư như `usage.json`.
  Đồng bộ qua iCloud thật (hai máy) CHƯA kiểm chứng.
- Thói quen gõ (bảng đếm từ và cặp từ, không có câu) lưu ở `~/Library/Application Support/VNKey/usage.json`.
  Coi nó riêng tư như nhật ký: không đọc ra, không dán vào câu trả lời.
- Bộ nhớ của từ điển (`SystemLexicon`: từ nào có trong từ điển Anh / Việt của macOS) lưu ở
  `~/Library/Application Support/VNKey/lexicon-cache.json` (`LexiconCacheStore`, mỗi 5 phút và lúc thoát; đổi bản macOS
  thì bỏ). Nó là danh sách từ người dùng từng gõ: riêng tư như `usage.json`, không đọc ra, không dán. Thói quen gõ được
  ghi NGOÀI callback của event tap (`Engine.deferHabits`, `settleHabits` gọi bằng `DispatchQueue.main.async` trong
  `KeyTap`). Cả hai làm 2026-12-04 vì phím kết thúc từ chậm 2–7 ms do hỏi NSSpellChecker. Đo lại 2026-12-07 trên nhật ký
  thật: 9.704 phím, 56 phím ≥2 ms (0,58%, trước 2,4%), trong đó 31 còn hỏi từ điển trong callback. Sau khi
  `Engine.lexiconPreview` báo mọi từ từ 2 chữ và `KeyTap.prewarmLexicon` hỏi cả hai câu (Anh, Việt), bỏ lần hỏi đã cũ:
  0 phím chậm do từ điển trên 1.692 phím (mẫu nhỏ). Dòng `SLOW` có `hỏi=en|vi|rank|guess`. Phím chậm còn lại gần hết ở
  Safari: câu hỏi vùng chọn ở ô một dòng (tới 63 ms, cả khi người dùng tự bấm xoá lùi). Chi tiết: skill `perf`.
- Luồng chính là nơi event tap chạy: việc nặng ở đó làm phím chờ dù nằm ngoài callback. Từ 2026-12-04 bộ soát lỗi
  (`reader.check`) chạy ở hàng đợi `vnkey.proofing` và `reader` CHỈ được đụng tới trên hàng đợi đó; `SystemLexicon` và
  `UsageModel` có khoá để engine (luồng chính) và bộ soát (luồng nền) dùng chung. `KeyTap.prewarmLexicon` hỏi trước từ
  điển ở luồng nền cho từ đang gõ. Ghi tệp clipboard và mã hoá JSON các kho cũng ở luồng nền. Số đo và phần chưa kiểm
  chứng trên app thật: skill `perf`.

## Commit

Tiêu đề tiếng Việt, ngắn, nói thay đổi gì. Chỉ commit khi người dùng yêu cầu. Chạy `./Scripts/test.sh`
trước khi commit thay đổi trong `Sources/VNEngine/`.
