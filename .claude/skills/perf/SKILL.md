---
name: perf
description: Đo và cải thiện hiệu năng của VNKey — độ trễ mỗi phím, thời gian trong callback của event tap, chi phí gọi Accessibility, từ điển và ghi log. Dùng khi người dùng thấy gõ bị trễ, tap bị macOS tắt, hoặc muốn tối ưu.
---

# Hiệu năng VNKey

Nguyên tắc: **đo trước, sửa sau**. Engine đã rất nhanh; đừng tối ưu nó khi chưa có số liệu chỉ ra.

## Ngân sách

Mỗi phím đi qua callback của event tap trên main thread. Người gõ nhanh tạo khoảng 10–15 phím/giây,
nên vài trăm µs mỗi phím là không cảm nhận được. Nguy hiểm thật sự là các lần **đứng hình** hàng
chục ms trở lên: macOS sẽ tắt tap (`TAP … timeout` trong log) và người dùng thấy mất phím.

## Số đo nền (22/11/2026, Apple silicon, bản release)

```bash
swift run -c release vnkey-tool bench
swift run -c release vnkey-tool bench --no-lexicon
```

- Có từ điển: ~2,1 µs/phím trung bình, chậm nhất ~60–120 µs (mẫu đo từ 2026-11-23 có cả xoá lùi và từ dài).
- Không từ điển: ~1,7 µs/phím.
- Đo lại 2026-12-04 (bản 2.1.3): ~1,4 µs/phím cả có lẫn không từ điển, chậm nhất 15–85 µs. Một lần đo trong lúc máy
  đang build ra chậm nhất 4,6 ms: nhiễu, đo lại là hết.

`bench` thoát với mã lỗi nếu trung bình vượt 50 µs/phím. Chạy lại sau mọi thay đổi trong
`Sources/VNEngine/` và ghi số mới vào đây nếu nó đổi đáng kể.

Các phần ngoài engine đo được không cần giao diện:

```bash
swift run -c release vnkey-tool bench-parts
```

- Từ điển: lần gọi đầu ~1 ms, từ chưa gặp ~0,13 ms, từ đã nhớ ~0,1 µs. Chỉ gọi ở ranh giới từ.
- Ghi log: ~0,2 µs/dòng phía người gọi (chỉ xếp hàng; ghi đĩa ở luồng nền), chậm nhất dưới 0,1 ms.

**Đã loại khỏi diện nghi ngờ** (đừng tối ưu khi chưa có số liệu mới): engine, ghi log đồng bộ, khởi động từ điển.

## Đo trong app thật

`KeyTap` đo thời gian từng phím trong callback và thời gian hỏi Accessibility (`PerfStats`):

```bash
grep -E "PERF|SLOW|TAP" ~/Library/Logs/VNKey.log | tail -40
```

- `PERF phím=… tb=…µs max=…ms ≥1ms=… ≥10ms=… | ax=… tb=…µs max=…ms`: tổng kết mỗi 200 phím hoặc 30 giây.
- `SLOW dt=…ms ax=…ms engine=…ms lex=…ms×n send=…ms app=…`: từng phím mất từ 2 ms trở lên. `engine` gồm cả `lex`
  (thời gian và số lần thật sự hỏi NSSpellChecker, không tính lần trúng bộ nhớ của `SystemLexicon`); `send` là lúc
  phát phím; phần còn lại của `dt` là log, tra cứu ô nhập, hàng đợi `paced`.
- `TAP … timeout`: macOS đã tắt tap vì callback quá chậm — đây là sự cố, không phải số liệu.

Nhìn `max` và số phím `≥10ms` chứ không phải trung bình. Claude không tự tạo phím được, nên số liệu
này chỉ có khi người dùng gõ; nhờ họ gõ vài phút ở nhiều loại ứng dụng rồi mới đọc.

### Số đo thật trước khi nhớ tiêu điểm (22/11/2026)

- Claude desktop: 55 phím, trung bình 1143 µs, chậm nhất 25,6 ms; 11 lần hỏi AX, trung bình 3,5 ms.
- Safari: 115 phím, trung bình 779 µs; 40 lần hỏi AX, trung bình 1,3 ms; có phím đơn lẻ 45 ms.
- Ở mọi dòng `SLOW`, phần `ax` chiếm gần hết `dt`: phím chậm = phím có hỏi Accessibility.

Sau đó `KeyTap` nhớ ô đang nhận phím (`FocusCache`) cho tới khi có chuột, phím tắt, Tab, Enter, đổi
ứng dụng hoặc quá 5 giây; bỏ truy vấn `AXValue`; thôi hỏi vùng chọn ở app đã trả lỗi và ở Spotlight.

### Số đo thật sau khi nhớ tiêu điểm (22/11/2026)

- Claude desktop: 295 phím, trung bình ~610 µs; 85 lần hỏi AX, trung bình ~310 µs (trước: 3,5 ms). Chỉ
  lần hỏi đầu tiên sau khi đổi tiêu điểm còn chậm (18,6 ms); 1 phím ≥10 ms trên 295 (trước: 2 trên 55).
- Safari: 322 phím, trung bình ~575 µs; 88 lần hỏi AX, trung bình ~0,9 ms (trước: 1,3–5,9 ms); chậm
  nhất 19,7 ms (trước: 45 ms); 3 phím ≥10 ms trên 322 (trước: 4 trên 161).

Kết luận: cải thiện rõ ở app không trả lời được câu hỏi vùng chọn (Electron); ở Safari chỉ cải thiện
vừa phải vì chính truy vấn vùng chọn còn lại vẫn có lúc mất 10–20 ms.

Bước tiếp theo đã làm: chỉ hỏi vùng chọn ở ô một dòng (`SendPlanner.shouldAskSelection`: vai trò
`AXTextField`, `AXComboBox`, `AXSearchField`), và trong trình duyệt chỉ chèn ký tự rỗng ở các ô đó. Gõ
trong nội dung trang web không còn hỏi AX mỗi lần sửa chữ. Số đo sau bước này (Safari, vùng `AXTextArea`): khi ô đã
được nhớ, 28 lần hỏi trung bình 0,2 ms, chậm nhất 2,5 ms. Nhưng lần TRA CỨU ô nhập (tìm phần tử đang
nhận phím + vai trò) vẫn chạy trong callback và mất 22 ms, có lần 85 ms.

Bước kế: tra cứu chạy ở luồng nền (`prefetchFocus`), kích hoạt bởi phím thường đầu tiên sau khi tiêu
điểm đổi hoặc khi thông tin cũ quá 5 giây; dòng log `FOCUS nền …ms`. Chỉ khi phím sửa chữ tới trước lúc
tra cứu xong mới phải tra đồng bộ (`SEND … lookup`). KHÔNG tra cứu ngay trên phím làm đổi tiêu điểm
(⌘Space, Tab, Enter): ô mới chưa nhận tiêu điểm, sẽ nhớ nhầm ô cũ và làm hỏng bản sửa Spotlight.
Số đo sau bước này: tra cứu nền chạy đúng (`FOCUS nền` tới 20 ms mà không chặn phím nào); phím chậm còn
lại là truy vấn vùng chọn ở ô một dòng của Safari, thỉnh thoảng 36–45 ms (khoảng một lần trên trăm
phím). Truy vấn này phải đồng bộ vì kết quả quyết định cách xoá; muốn bỏ nó phải tìm cách sửa chữ ở
thanh địa chỉ mà không cần biết có gợi ý hay không. Khi đọc log,
xem `role=` ở dòng `SEND` để biết người dùng gõ ở loại ô nào.

Điều mới lộ ra: có những phím mất 2–4 ms mà `ax=0.00ms`, và khoảng 10–15% số phím mất ≥1 ms dù không
hỏi AX. Chưa biết phần nào gây ra (phát sự kiện, sửa đảo phím ở ranh giới từ, dựng chuỗi log). Muốn
biết phải tách `dt` thành engine / gửi phím / log trước khi sửa gì.

## Chỗ còn nghi ngờ

1. **Gọi Accessibility trong `KeyTap.focus()`**: IPC đồng bộ sang ứng dụng khác, tối đa bằng timeout
   (0,1 giây) nếu ứng dụng đó treo. Sau khi nhớ tiêu điểm, mỗi lần gửi phím xoá còn tối đa MỘT truy vấn
   (vùng bôi chọn), và lần đầu sau khi tiêu điểm đổi thêm hai truy vấn. Nếu vẫn chậm: chỉ hỏi vùng chọn
   ở ô kiểu `AXTextField`/`AXComboBox`, nơi gợi ý tự điền thật sự xuất hiện.
2. **`Composer.attempt`** sao chép cả struct cho mỗi phím biến đổi, và `Letter.glyph` chuẩn hoá NFC
   mỗi lần hiển thị. Nhỏ; chỉ đụng tới nếu `bench` chỉ ra.
3. **HUD**: gọi AX để lấy vị trí con trỏ; đã chạy ngoài callback của tap.

## Quy trình

1. Đo, ghi số trước.
2. Đổi **một** thứ.
3. Đo lại, `./Scripts/test.sh` phải qua.
4. Báo số trước/sau; nếu không cải thiện đo được thì hoàn tác.

### Phím kết thúc từ (2026-12-04)

Trên ~19.000 phím trong nhật ký, khoảng 90% số phím `SLOW` (2–15 ms, `ax=0`) là dấu cách / Enter, ở mọi ứng dụng: tỉ
lệ 1,4–3,4% số phím. Ngay sau khi mở lại app, tỉ lệ ở Claude desktop lên 7,2% (so với 1,5% trước đó). Nghi bộ nhớ
từ điển còn trống nên phải hỏi NSSpellChecker (có thể cả `rank`, mỗi lần 5–15 ms), CHƯA chứng minh: các trường
`engine` / `lex` / `send` thêm vào dòng `SLOW` để trả lời câu này. Đọc chúng sau khi người dùng gõ vài phút.

Kết quả (2026-12-04, Claude desktop, 247 phím ngay sau khi mở lại app, 5 dòng `SLOW` 2,1–6,9 ms): ở CẢ 5 dòng, `lex`
chiếm 93–98% `dt`, mỗi lần đúng 2 câu hỏi NSSpellChecker (khoảng 1–3,3 ms mỗi câu trong app, so với 0,12 ms trong
`bench-parts`). `ax=0`, `send=0`. Tức phím kết thúc từ chậm = từ điển chưa nhớ từ đó. Mẫu nhỏ, nhưng không có ngoại lệ.

Đã làm sau đó (2026-12-04): (1) câu hỏi "có phải tiếng Việt" chỉ để ghi thói quen gõ ra khỏi callback
(`Engine.deferHabits` + `settleHabits`); kỳ vọng phím chậm còn `lex=…×1`. (2) Bộ nhớ từ điển lưu xuống đĩa
(`LexiconCacheStore`), kỳ vọng mở lại app không còn đợt phím chậm lúc đầu. `bench` sau thay đổi: 1,40–1,45 µs/phím,
chậm nhất ~43 µs. CHƯA đo lại trên app thật: đọc dòng `SLOW` sau khi người dùng gõ vài phút, và sau một lần mở lại app.


### Rà toàn bộ app (2026-12-04, chiều)

Số nền trước khi sửa (nhật ký cùng ngày, 1.939 phím): callback trung bình 100–250 µs, 46 dòng `SLOW` (2,4%), TẤT CẢ là
`lex` ở phím kết thúc từ (2–20 ms), 2 phím ≥10 ms, không lần nào tap bị tắt. App nghỉ: 0,1–0,3% CPU.

Điểm nghẽn tìm ra: luồng chính (nơi event tap chạy) còn làm việc nặng NGOÀI callback, phím tới đúng lúc đó phải chờ.
- `Proofing.took` gọi `reader.check` trên luồng chính: 218 lần soát, trung bình 1,6 ms, ba lần 15 / 23 / 100 ms. Nguồn
  là `englishGuesses` của NSSpellChecker: `bench-parts` đo 7–9 ms mỗi từ lạ, chậm nhất 42 ms; `rank` 3–7 ms.
- `ClipboardStore.add` ghi tệp đi kèm (tới hàng chục MB) và `saveIfNeeded` của ba kho mã hoá JSON trên luồng chính.

Đã làm:
1. Việc soát chạy ở hàng đợi `vnkey.proofing` (`Proofing.checked` nhận kết quả); `reader` chỉ được đụng tới trên hàng
   đợi đó. Dòng log giờ là `PROOF soát … (nền)`.
2. `SystemLexicon` và `UsageModel` có khoá (engine ở luồng chính, bộ soát ở luồng nền). Câu hỏi NSSpellChecker nằm ngoài
   khoá. Thử riêng: 3 luồng nền + luồng chính hỏi đồng thời 1.600 câu, kết quả y như hỏi tuần tự; nhưng trình kiểm tra
   chính tả trả lời lần lượt, nên một câu trên luồng chính có thể phải chờ câu của luồng nền (tới ~30 ms khi bị dồn).
3. Hỏi trước từ điển ở luồng nền cho từ đang gõ (`Engine.lexiconPreview`, `KeyTap.prewarmLexicon`); bộ nhớ từ điển
   nâng lên 12.000 mục vì có thêm các đoạn đầu của từ.
4. Ghi tệp clipboard và mã hoá JSON (thói quen gõ, bộ nhớ từ điển, lịch sử clipboard) chuyển sang luồng nền.

`bench` sau thay đổi: 1,36 µs/phím, chậm nhất 67 µs. CHƯA đo trên app thật: sau khi người dùng gõ vài phút, đếm dòng
`SLOW` có `lex=…×1` (kỳ vọng gần hết) và xem `PERF … ≥10ms`. Nếu `SLOW` vẫn còn nhiều với `lex>0`, tức dấu cách tới
trước khi luồng nền hỏi xong, hoặc bị dồn sau một câu của bộ soát.
Còn lại, chưa đụng: `ClipboardWatcher.poll` đọc pasteboard trên luồng chính (ảnh lớn do ứng dụng nguồn cấp chậm sẽ
chặn); `rank` vẫn hỏi trong callback (hiếm).

### Hỏi trước từ điển còn sót (2026-12-07)

Nhật ký 4–7/12 (9.704 phím thật, sau các thay đổi 2026-12-04): 56 dòng `SLOW` (0,58%, trước 2,4%), 9 phím ≥10 ms. Chia
theo nguyên nhân: `lex×1` 31 (tới 14 ms), `send` 12 (Claude desktop, ~2 ms), `ax` 10 (chỉ Safari, 19–71 ms, câu hỏi vùng
chọn ở ô một dòng), khác 3. Tap bị tắt một lần (2026-12-04 18:22:55) nằm giữa hai dòng `CLIP +text … html`: nghi
`ClipboardWatcher.poll` đọc pasteboard trên luồng chính, CHƯA chứng minh.

Hai đường `prewarmLexicon` không phủ (test `wordEndAsksNothingNew` đỏ trước khi sửa): từ hiện đúng bằng phím gốc
(`lexiconPreview` trả nil nhưng `trackLanguage` / `settleHabits` vẫn hỏi), và câu "có phải tiếng Việt" của `settleHabits`
khi từ không phải tiếng Anh (chạy trên luồng chính ngay sau callback, không hiện trong `SLOW`). Đã làm: `lexiconPreview`
báo mọi từ từ 2 chữ (kể cả VNI có chữ số, khi đó chỉ câu tiếng Việt); luồng nền hỏi CẢ HAI câu; lần hỏi trước đã cũ thì
bỏ (`warmSeq`) để không dồn hàng trước trình kiểm tra chính tả. Dòng `SLOW` có thêm `hỏi=en|vi|rank|guess` (loại câu
hỏi lọt vào callback, không có từ). `bench`: 1,49 µs/phím. CHƯA đo trên app thật: sau khi người dùng gõ vài phút, đếm
`SLOW` có `lex>0` (kỳ vọng gần hết; còn lại là dấu cách tới trước luồng nền, từ một chữ, hoặc `hỏi=rank`).

### Tap bị tắt 2026-12-04 và clipboard (xem lại 2026-12-07)

Nhật ký quanh sự cố: 32 giây không có dòng nào, rồi trong cùng 12 ms: `CLIP +text … html`, ứng dụng
`com.apple.coreservices.UASharedPasteboardProgressUI` ra trước (bảng tiến trình của Universal Clipboard), `TAP bị hệ thống
tắt`. Tức nội dung được sao chép ở THIẾT BỊ KHÁC: macOS chỉ tải nó về khi có người đọc, và `ClipboardWatcher.poll` đọc
trên luồng chính. Nghi luồng chính đứng suốt lúc tải; nhật ký lúc đó không có số đo nên CHƯA chứng minh.

Đã thêm để lần sau biết chắc: dòng `CLIP +…` có `đọc=…ms` và `từ-thiết-bị-khác` (pasteboard có kiểu
`com.apple.is-remote-clipboard`); dòng `MAIN nhịp canh trễ … giây` khi nhịp canh 2 giây tới trễ hơn 1,5 giây (đồng hồ
uptime, không tính lúc máy ngủ; App Nap cũng có thể làm trễ nên đọc kèm các dòng quanh nó); dòng `TAP bị hệ thống tắt`
kèm độ trễ đó. Đo ngay trên app thật: một chuỗi 15 ký tự sao chép tại máy mất `đọc=7.4ms` trên luồng chính.
CHƯA sửa nguyên nhân. Hai hướng: bỏ qua nội dung từ thiết bị khác (`ClipPolicy`, test được, nhưng lịch sử thiếu các lần
đó), hoặc đọc pasteboard ở luồng nền (giữ tính năng, nhưng vẫn ép macOS tải mọi lần sao chép từ xa và chưa kiểm chứng).

Người dùng chốt 2026-12-07: BỎ QUA nội dung từ thiết bị khác (`ClipPolicy.remoteType`, có test). Dòng log khi đó là
`CLIP bỏ qua một lần sao chép (từ thiết bị khác)`; nhãn `từ-thiết-bị-khác` trên dòng `CLIP +…` không còn. Kiểu của
pasteboard đọc được mà không làm macOS tải nội dung. CHƯA kiểm chứng với một lần sao chép thật từ iPhone / máy Mac khác.
