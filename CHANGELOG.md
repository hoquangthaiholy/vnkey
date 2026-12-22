# Nhật ký thay đổi (CHANGELOG)

## [2.1.5] - 2026-12-22
Sửa chữ bị đảo thứ tự khi gõ nhanh trong Outlook, sửa gõ tắt thông minh xoá nhầm ký tự, và gõ nhẹ hơn trong trình duyệt.

### Sửa lỗi
- **Outlook**: gõ nhanh có thể làm chữ đảo thứ tự ("đường" ra "uường"). Phím bạn gõ trong lúc VNKey đang sửa chữ giờ được giữ lại và gửi đi sau, đúng thứ tự. Cách gửi này cũng dùng cho trang web trong Safari.
- **Gõ tắt thông minh**: gõ dấu "\", xoá nó rồi gõ một từ trùng tên gõ tắt thì từ đó vẫn bung ra và ký tự đứng trước bị xoá mất.
- **Đồng bộ bảng tạm qua iCloud Drive**: khi có tệp chưa tải về, đọc hoặc ghi lỗi, VNKey hoãn cả lượt và thử lại sau, thay vì có thể hiểu nhầm là bạn đã xoá mục đó. Chưa được thử trên hai máy thật.
- Bấm sang ô khác trong lúc VNKey đang sửa chữ: phần chữ còn chờ không còn rơi vào ô mới.

### Hiệu năng
- Outlook và trang web trong Safari: thời gian chờ mỗi lần sửa chữ giảm từ 30 ms xuống 5 ms (Outlook) và 15 ms (Safari).
- Trình duyệt: sửa dấu ở thanh địa chỉ và ô tìm kiếm không còn phải hỏi trình duyệt về vùng đang chọn, việc có lúc mất vài chục ms.
- Đọc nội dung vừa sao chép và đổi ảnh sang PNG chuyển sang luồng nền, không còn chen vào lúc bạn gõ.

### Thay đổi
- Nhận ra thêm nhiều trình duyệt (Cốc Cốc, Chromium, Zen, Orion, Opera GX, Yandex, DuckDuckGo…) và các bản Beta, Dev, Canary để xử lý gợi ý ở thanh địa chỉ. Chưa được gõ thử trên từng trình duyệt.

## [2.1.4] - 2026-12-07
Gõ nhẹ hơn, sửa gõ "ww" trong Outlook, và đồng bộ thiết lập qua iCloud Drive.

### Sửa lỗi
- **Outlook**: gõ "ww" để trả "ư" về "w" không có tác dụng, và thỉnh thoảng dấu không lên trong ô soạn thư. Outlook giờ dùng cách gửi chữ "xoá, chờ 30 ms, rồi gõ" như trang web trong Safari. Mới được thử vài lần.
- Từ bị trả về tiếng Anh ("did"), bạn xoá rồi gõ lại bằng phím khác cho ra đúng chữ tiếng Việt ("ddi" ra "đi"): lần sau chuỗi phím cũ giữ tiếng Việt.
- Lịch sử bảng tạm không còn ghi nội dung sao chép từ iPhone hay máy Mac khác (Universal Clipboard): đọc nội dung đó buộc macOS tải về và có thể làm bộ gõ khựng lại.

### Hiệu năng
- Phím kết thúc từ (dấu cách, Enter) không còn phải chờ từ điển của macOS: VNKey hỏi trước ở luồng nền trong lúc bạn còn gõ, và nhớ câu trả lời qua các lần mở app. Số phím chậm từ 2 ms trở lên giảm từ khoảng 2,4% xuống dưới 1%.
- Việc soát lỗi, ghi lịch sử bảng tạm và lưu thói quen gõ chuyển sang luồng nền, không còn chen vào lúc bạn gõ.

### Mới
- **Đồng bộ thiết lập qua iCloud Drive** (Cài đặt › Chung, mặc định tắt): thiết lập, gõ tắt, từ điển của bạn và các từ luôn giữ một dạng dùng chung giữa các máy Mac. Thói quen gõ và bảng tạm không đồng bộ. Chưa được thử trên hai máy thật.

## [2.1.3] - 2026-11-30
VNKey nhớ được từ bạn muốn giữ tiếng Việt, và gõ lại được sau khi lỡ gõ dư phím dấu.

### Sửa lỗi
- **Từ đã học không được nhớ**: xoá một từ bị trả về tiếng Anh rồi gõ lại ("as" khi bạn muốn "á") chỉ có tác dụng đúng lần đó, lần sau lại ra tiếng Anh. Từ đã học giờ được lưu lại.
- Xoá một phần của từ vừa bị trả về tiếng Anh rồi gõ lại cho đủ (xoá "s" của "as", gõ lại "s") cũng được hiểu là bạn muốn tiếng Việt.
- **Gõ dư phím dấu**: gõ "nghijj" (dư một phím j) rồi xoá chữ thừa thì gõ tiếp không ra dấu được nữa. Giờ phần còn lại được hiểu lại như vừa gõ mới.
- **Trang web trong Safari**: cách gửi chữ "xoá, chờ 30 ms, rồi gõ" của bản 2.1.2 giờ áp cho mọi ô trong trang web, không chỉ Google Docs (X, Gemini cũng mất dấu theo cùng kiểu). Mới được thử trên Google Docs.

### Thay đổi
- Bảng "Những gì VNKey đã nhớ" có thêm cột "Số lần" vẽ bằng thanh ngang, và cột thứ hai chỉ còn chữ kết quả.

## [2.1.2] - 2026-11-30
Sửa lỗi gõ tiếng Việt trong Google Docs ở Safari.

### Sửa lỗi
- **Google Docs trong Safari**: gõ ra thiếu dấu và mất chữ ("tôi" thành "to", "tiếng" thành "tieg"). Trang này chỉ nhận một ký tự cho mỗi lần VNKey gửi chữ và xử lý phím xoá trễ một nhịp; VNKey giờ gửi riêng từng ký tự và chờ 30 ms sau khi xoá. Google Sheets và Slides dùng cùng cách gửi nhưng chưa được thử.

## [2.1.1] - 2026-11-29
Gợi ý sửa lỗi chạy được trên trang web và ứng dụng nền web; gõ ở ô chat của trang web nhẹ hơn.

### Thêm mới
- **Gợi ý trên trang web và ứng dụng nền web**: nét gạch chân và bảng đề nghị giờ chạy trong Safari và các ứng dụng như Zalo, Claude. Không chạy trong trình soạn mã (VS Code, Cursor, Zed).
- **Gợi ý trên trang web trong Chrome, Edge, Brave, Arc** (tuỳ chọn ở Cài đặt › Gợi ý, mặc định tắt): các trình duyệt này chỉ cho đọc ô nhập khi chế độ trợ năng của chúng được bật, và khi đó gõ trong trình duyệt có thể nặng hơn.
- Chọn một đề nghị ở ứng dụng không cho ghi thẳng vào ô nhập: VNKey bôi chọn từ đó rồi gõ đè lên.

### Sửa lỗi
- Gõ ở ô chat của trang web (Gemini trong Safari) hơi khựng: bộ soát lỗi không còn đọc ô nhập trong lúc bạn đang gõ dở, chỉ đọc khi bạn ngừng một nhịp.

### Thử nghiệm
- Kiểu gửi "bôi chọn rồi gõ đè" cho ô soạn thảo của trang web trong trình duyệt, để trang chỉ phải sửa nội dung một lần cho mỗi dấu. Mặc định tắt; bật bằng `defaults write com.hoquangthaiholy.vnkey overwriteInBrowsers -bool true` rồi mở lại VNKey.

## [2.1.0] - 2026-11-26
VNKey thôi tự sửa chữ của bạn: từ nghi gõ sai được gạch chân kèm đề nghị. Thêm bảng tạm, trợ lý viết ✦ chạy trên máy và gõ tắt thông minh.

### Thêm mới
- **Bảng tạm (lịch sử clipboard)**: nhấn `⌃⌥V` để mở bảng ngay cạnh chỗ đang gõ; gõ để tìm (không cần dấu), `↩` để dán, `⌘1`…`⌘9` dán nhanh, `⌘P` ghim, `⌘⌫` xoá. Lưu 200 mục gần nhất gồm văn bản, đường dẫn, ảnh và tệp, chỉ trên máy. Văn bản chép từ Word, Pages, trình duyệt, Google Docs… giữ nguyên định dạng (RTF, RTFD, HTML) khi dán lại; `⇧↩` dán chữ trơn. Mỗi mục có thẻ nhỏ cho biết định dạng đang lưu (RTF, HTML…), và `⇥` › Markdown dịch định dạng đó thành cú pháp Markdown (`**đậm**`, liên kết, danh sách, bảng, khối mã). Mặc định tắt; bật ở Cài đặt › Bảng tạm. Nội dung mà trình quản lý mật khẩu đánh dấu riêng tư không được lưu.
- **Chuyển bảng mã ngay khi dán**: văn bản TCVN3 (ABC), VNI Windows hay VIQR được nhận ra và dán thành Unicode; `⌥↩` dán nguyên gốc. Phím `⇥` mở "Dán dạng": Unicode dựng sẵn, Unicode tổ hợp, TCVN3, VNI Windows, VIQR, hoặc không dấu.
- **Đồng bộ bảng tạm qua iCloud Drive** (tuỳ chọn, mặc định tắt): văn bản và đường dẫn đã sao chép hiện trên các máy Mac khác của bạn. Ảnh và tệp không đồng bộ. Nội dung nằm ở dạng đọc được trong thư mục VNKey của iCloud Drive.
- `vnkey-tool convert`: chuyển bảng mã từ dòng lệnh.
- **Soát lỗi thay cho tự sửa**: VNKey không còn tự thay chữ bạn gõ (chỉ còn tự trả lại từ tiếng Anh khi gõ xen kẽ). Từ nghi gõ sai được gạch chân đỏ ngay trong ô đang nhập, kể cả chữ dán vào: thiếu dấu (`viêt`, `đươc`), trật phím dấu sang phím bên (`veeg`), gõ đảo phím (`tieegns`), lỗi gõ bạn đã tự sửa hai lần (`goc`), cụm không dấu bạn hay gõ có dấu. Rê chuột lên chữ bị gạch, hoặc dùng `←` `→` đưa con trỏ vào từ đó, để mở bảng đề nghị; chọn bằng chuột hoặc `↑` `↓` `↩`; "Thêm vào từ điển" để từ đó không bị gạch nữa. Đề nghị xếp theo từ đứng cạnh (`tiếng viêt` → `việt`, `bài viêt` → `viết`) nhờ bảng khoảng 106.000 cặp âm tiết đếm trên phụ đề OpenSubtitles. Hiện chạy trong ứng dụng macOS chuẩn (TextEdit, Ghi chú, Mail); chưa chạy trên trang web và ứng dụng Electron.
- **Phân biệt gõ nhầm và sai chính tả**: gõ nhầm (thiếu dấu, trật phím) gạch đỏ; sai chính tả gạch cam, đề nghị theo các lỗi thường gặp: d/gi/r/v, s/x, ch/tr, l/n, n/ng, t/c, hỏi/ngã, iêu/ươu… (`dới` → `với`, `xắp` → `sắp`, `chời` → `trời`, `muổi` → `muỗi`).
- **Từ điển từ ghép** (khoảng 48.000 từ hai âm tiết, từ danh sách Viet74K của Hồ Ngọc Đức): từ hiếm nhưng có thật không còn bị gạch nhầm (`bánh chưng`), và bắt được lỗi chính tả trùng một âm tiết có thật (`bánh trưng` → `chưng`, `dữ gìn` → `giữ`).
- **Chuyển động**: nét gạch chân trượt ra lần lượt; bảng đề nghị và bảng tạm hiện ra mềm hơn và nhanh hơn; chữ vừa được thay (Đổi từ vừa gõ, chọn đề nghị, gõ tắt) có một dải sáng lướt qua; nét gạch ẩn khi cửa sổ đang được dời. Tôn trọng "Giảm chuyển động" của macOS.
- **Trợ lý cho câu và đoạn văn (✦)**: để chuột dừng trên một câu rồi bấm nút ✦ để mở bảng riêng: sửa chính tả, cải tiến, viết lại, làm ngắn gọn, mở rộng, dịch Việt ↔ Anh, viết thành câu từ vài ý; chọn phạm vi một câu hay cả đoạn; nút ↻ để thử bản khác. Dùng mô hình ngôn ngữ chạy trên máy của macOS 26 (cần Apple Intelligence), không có gì rời khỏi máy, và chỉ thay khi bạn chọn. Máy không có Apple Intelligence thì không có trợ lý này; việc soát từng từ vẫn chạy như thường.
- **Bắt chữ gõ lặp và gõ đảo**: chữ có một chữ cái gõ lặp (`mộtt`, `đãã`, `xemm`) hoặc hai chữ cái đảo chỗ (`khôgn`, `lcú`) được gạch chân và đề nghị từ đúng.
- **Ít gạch nhầm hơn**: tên riêng viết hoa (`Huế`, `Nguyễn Du`, `Sông Hương`) và từ rất thông dụng không còn bị đoán là viết sai của từ khác.
- Trợ lý ✦ viết tự nhiên hơn: giữ cách xưng hô và giọng văn của bạn, lời nhờ vẫn là lời nhờ khi viết lại hay dịch, "mở rộng" không còn tự thêm chi tiết dài dòng.
- Trợ lý ✦: câu vô hại bị bộ lọc an toàn của mô hình từ chối giờ được hỏi lại ở mức dành cho việc biến đổi văn bản, thay vì báo lỗi.
- **Soát cả tiếng Anh** (tuỳ chọn, mặc định tắt) bằng từ điển của macOS.
- **Gõ tắt thông minh**: gõ `\tên` rồi dấu cách để bung (`\homnay` ra ngày hôm nay, `\hoten` ra họ tên); bảng tên và nội dung sửa được, tự thêm mục của bạn. Nội dung của mọi gõ tắt dùng được biến `[ngay]`, `[gio]`, `[thu]`, `[thang]`, `[nam]`, `[ngaydai]`, `[homqua]`, `[ngaymai]`, `[ngay+7]`, `[tuan]`, `[amlich]`, `[hoten]`, `[clipboard]`.
- Gõ thừa một phím làm từ bị trả về phím gốc (`ddaayy`), xoá phím thừa đi rồi nhấn dấu cách thì từ được hiểu lại (`đây`).
- `vnkey-tool check`: soát lỗi một đoạn văn bản từ dòng lệnh.

- Các nút chỉ có biểu tượng trong bảng đề nghị và bảng trợ lý ✦ có chú thích khi rê chuột vào.
- Cài đặt › Gõ tắt: nút "Xem danh sách…" mở bảng các biến dùng được, kèm ý nghĩa và giá trị ngay lúc đó.

### Sửa lỗi
- Bảng đề nghị và bảng trợ lý ✦ nuốt phím `↩` / Enter ngay cả khi chưa chọn dòng nào; giờ phím đi thẳng tới ứng dụng.
- Một câu tự sáng lên khi chuột chỉ đứng ở chỗ trống trong ô nhập, không nằm trên chữ của câu đó.
- Gõ `Dd`, lỡ gõ một phím dấu (`j`) rồi xoá đi, gõ tiếp `ajt` ra "Đajt" thay vì "Đạt".
- Sau hai từ tiếng Anh liên tiếp, `cos` bị giữ nguyên thay vì ra "có" (và gõ lại vẫn sai). Từ tiếng Việt rất thông dụng nay luôn được ưu tiên.

### Thay đổi
- Bỏ các công tắc tự sửa (gõ đảo phím, từ thiếu dấu, phím dấu gõ trượt, nháy từ vừa sửa). Thẻ "Tự sửa" trong Cài đặt thành thẻ "Chính tả".
- Thẻ "Việt & Anh" thành thẻ "Ngôn ngữ" với hai nhóm có công tắc chính: Tiếng Anh (gõ xen kẽ, ngữ cảnh, code, chính tả tiếng Anh) và Ngôn ngữ GenZ (chữ teen, bung viết tắt). Tắt công tắc chính thì các tuỳ chọn trong nhóm mất tác dụng.
- Một công tắc "Ghi lại thói quen gõ" cho mọi việc học, và một bảng duy nhất cho mọi thứ VNKey đã nhớ (từ điển của bạn, từ giữ một dạng, lỗi gõ, cặp từ); chỉ xem và xoá.
- Phím Đổi từ vừa gõ chỉ còn đổi giữa phím gốc và tiếng Việt.
- **Cài đặt gọn hơn**: thẻ Đã nhớ nhập vào thẻ Chính tả, và thẻ Chính tả đổi tên thành "Gợi ý".
- Bảng trợ lý ✦: nút "Dùng câu này" thành nút ✓ ở hàng chân, cạnh nút thử lại ↻; nút ✦ hiện nhanh hơn khi chuột dừng trên câu.
- Biểu tượng trên thanh thẻ của Cài đặt canh đều nhau.

## [2.0.0] - 2026-11-24
Bản viết lại hoàn toàn, **chỉ dành cho macOS** (12 trở lên), bằng Swift thuần. Bản 1.x đa nền tảng (Tauri, Rust,
Svelte) không còn được phát triển; mã nguồn và các bản phát hành cũ vẫn nằm trong lịch sử của kho.

### Thêm mới
- **Engine mới theo dõi thứ tự phím**: giữ nguyên chuỗi phím gốc của từng từ, nên luôn trả lại được đúng những gì đã gõ; phím dấu gõ lúc nào cũng được sau chữ nó bổ nghĩa (`dduwowcj`, `duojwcd` → `được`).
- **Gõ xen kẽ Việt – Anh**: tự trả lại từ không phải tiếng Việt (`user`, `string`, `data`), có tham khảo từ điển Việt/Anh của macOS và ngữ cảnh câu; giữ nguyên trong ngữ cảnh code (sau `@ # / . _`, chữ số).
- **Đoán từ gõ thiếu dấu**: `duojc`, `đươc` → `được`; chọn theo từ đứng trước (`tiếng viet` → `việt`, `bài viet` → `viết`). Chỉ thêm dấu, không thay từ đã đúng; nháy nhẹ từ vừa được sửa.
- **Học từ cách bạn gõ**: nhớ từ muốn giữ nguyên (phím Đổi từ vừa gõ `⌃⌥Z`, hoặc xoá rồi gõ lại), và đếm cặp từ hay gõ để sửa cả từ không dấu (`lầm loi` → `lầm lỗi`). Dữ liệu chỉ nằm trên máy, xem và xoá được trong Cài đặt.
- **Sửa gõ đảo hai phím liền nhau** (`tieegns` → `tiếng`).
- **Gõ tắt** dạng bảng có tìm kiếm; bộ viết tắt teen có sẵn (bật tuỳ ý).
- **Nhớ chế độ Việt/Anh theo ứng dụng**; danh sách ứng dụng bắt đầu ở chế độ Anh (mặc định là các terminal).
- **Tạm ngưng khi dùng bộ gõ khác của macOS** hoặc bàn phím không phải chữ Latin; biểu tượng mờ đi.
- **Nhãn chế độ cạnh con trỏ soạn thảo** (`VN - Telex`, `VN - VNI`, `EN`) khi đổi chế độ.
- Tuỳ chọn Telex: phím `w` đứng riêng thành `ư`, phím `[ ]` thành `ơ ư`; viết hoa đầu câu; xoá khoảng trắng thừa trước dấu câu.
- **Đoán cả cụm không dấu**: sau khi bạn gõ `lầm lỗi` vài lần, gõ `lam loi` cũng ra `lầm lỗi` (sửa luôn từ đứng trước).
- **Giao diện tiếng Việt và tiếng Anh**: chọn Theo hệ thống / Tiếng Việt / English ở Cài đặt › Chung.
- **Tự cập nhật**: VNKey kiểm tra bản mới trên GitHub Releases mỗi ngày; bấm "Cập nhật ngay" để nó tải, kiểm tra chữ ký (cùng nhà phát triển, do Apple cấp chứng chỉ), tự thay rồi mở lại.
- **Cửa sổ "Có gì mới"**: xem nhật ký thay đổi ngay trong app.
- Cửa sổ hướng dẫn cấp quyền Trợ năng; thẻ Giới thiệu có liên kết tới trang web và mã nguồn.
- Nhật ký gỡ lỗi mặc định tắt.
- Bản phát hành có hai gói: `universal` (Apple silicon và Intel) và `arm64` (chỉ Apple silicon, nhẹ hơn).

### Thay đổi so với 1.x
- Không còn bản Windows và Linux.
- Không còn Bảng ghi nhớ (clipboard), đồng bộ đám mây, công cụ chuyển mã và các bảng mã cũ (VNI Windows, TCVN3); chỉ xuất Unicode dựng sẵn.
- Xử lý riêng cho thanh địa chỉ trình duyệt và Spotlight để gợi ý tự điền không làm lặp chữ.

## [1.0.2] - 2026-07-05
### Thêm mới
- **Cơ chế hủy dấu Telex/VNI thông minh**: Cho phép gõ đúp phím dấu để hủy dấu tiếng Việt và giữ lại ký tự gốc (ví dụ: gõ `as` + `s` -> `ass`, `oo` -> `oo` thay vì `ô`...). Giúp cải thiện trải nghiệm gõ các từ tiếng Anh chứa ký tự lặp hoặc chữ có chứa phím trùng dấu (như `password`, `coffee`, `issue`).

### Cải tiến & Sửa lỗi
- **Tối ưu hóa độ trễ phản hồi phím**: Giảm đáng kể độ trễ gõ phím trên macOS bằng cách chỉ áp dụng độ trễ điều phối (3ms) trên các ứng dụng thực sự cần thiết (các trình duyệt Chromium, ứng dụng gốc của Apple...), tăng tốc độ phản hồi phím cho phần lớn các ứng dụng khác.
- **Khắc phục lỗi ký tự rác (stale character)**: Sửa lỗi hiển thị thừa ký tự khi khôi phục các từ tiếng Anh chứa ký tự dấu lặp lại không liền kề kết hợp với ký tự biến âm (ví dụ: gõ `forward`, `toward`, `award` bị lỗi hiển thị thừa chữ).
- **Cải thiện quản lý tiến trình (Single Instance) trên macOS**: Sử dụng kỹ thuật khóa tệp tin khuyên nghị (advisory file lock) để ngăn chặn chạy song song nhiều tiến trình ứng dụng (khi chạy từ terminal, `tauri dev` hoặc file chạy trực tiếp), tránh xung đột bộ bắt sự kiện phím (CGEventTap) và nhân đôi biểu tượng thanh trạng thái.
- **Tối ưu hóa khởi động cùng hệ thống**: Đăng ký dịch vụ khởi động cùng hệ thống trên macOS thông qua lệnh `launchctl bootstrap` ngay sau khi tạo tệp cấu hình `.plist`.
- **Cải tiến giao diện người dùng (UI)**: Cập nhật các biến màu sắc, tinh chỉnh thiết kế cửa sổ và tích hợp trình quản lý tab cùng bộ phân tích cú pháp nhật ký thay đổi (Release Notes) hiển thị trực tiếp trong ứng dụng.
- **Dọn dẹp tài nguyên**: Loại bỏ các biểu tượng cũ và tối ưu hóa tài nguyên hình ảnh dự án bằng cách chuyển đổi sang định dạng đóng gói `.icns` tiêu chuẩn.

## [1.0.1] - 2026-06-29
### Thêm mới
- Thêm tính năng nhận diện ngữ cảnh thông minh (Perceptron model) để tự động ưu tiên thứ tự xử lý ngôn ngữ dựa trên ứng dụng đang hoạt động và cấu trúc từ.
- Bổ sung xử lý thông báo khi hệ thống khởi động lại từ chế độ ngủ (system wake notification).

### Cải tiến & Sửa lỗi
- Cải thiện logic kiểm tra từ điển tiếng Anh và tối ưu hóa việc khôi phục phím.
- Đồng bộ hóa biểu tượng khay hệ thống (tray icon) chính xác hơn.
- Bỏ qua kiểm tra chính tả tiếng Việt đối với các từ khóa viết hoa hoàn toàn (ALL_CAPS) trong chế độ lập trình.
- Khắc phục lỗi trích xuất phím thứ hai từ dữ liệu gõ thô (`_rawTyping`).
- Tinh chỉnh giao diện: Loại bỏ cơ chế tự học sửa dấu (Exclusion list) để tối ưu hiệu năng và đơn giản hóa cài đặt, sắp xếp lại phần cấu hình nhận diện ngữ cảnh thông minh.

## [1.0.0] - 2026-06-26
### Thêm mới
- Phát hành phiên bản đầu tiên của ứng dụng VNKey đa nền tảng (macOS, Windows, Linux) sử dụng Tauri 2, Svelte 5 và Rust.
- Tích hợp engine gõ tiếng Việt C++ gọn nhẹ, hỗ trợ Telex và VNI.
- Hỗ trợ các bảng mã phổ biến: Unicode dựng sẵn, Unicode tổ hợp, VNI Windows, TCVN3 (ABC)...
- Tính năng gõ tắt (Macro) không giới hạn ký tự.
- Trình quản lý Clipboard (Bảng ghi nhớ) thông minh hỗ trợ lưu lịch sử sao chép văn bản và hình ảnh.
- Công cụ chuyển mã văn bản qua lại giữa các bảng mã.
- Tự động hóa: Nhớ bảng mã theo ứng dụng, chuyển chế độ gõ thông minh theo tiêu điểm cửa sổ.
- Sửa lỗi gạch chân khó chịu trên macOS bằng kỹ thuật Backspace.