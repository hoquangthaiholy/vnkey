# Kiểm tra VNKey tại 2e02e89

> Đây là báo cáo trước sửa. Xem [kết quả sau sửa](verification.md), gồm cả số lượng test Swift đã đính chính.

Ngày 22/12/2026, macOS Apple Silicon, bản Debug. Không sửa mã ứng dụng. Ưu tiên dựa trên nguy cơ mất dữ liệu và tần suất gặp khi nhập.

## 1. Cao — lịch sử clipboard có thể bị xóa sau lỗi đồng bộ

Trong Sources/VNKey/ClipboardSync.swift dòng 73–102, lỗi liệt kê thư mục cho ra danh sách rỗng, tệp chưa tải hoặc đọc lỗi bị bỏ qua. Lỗi ghi mục cũng bị bỏ qua nhưng ứng dụng vẫn lưu plan.known. Sources/VNKeyCore/Clipboard.swift dòng 243–270 coi mục đã biết vắng trên đám mây là yêu cầu xóa tại máy.

Mô phỏng bằng clipboard.swift với một mục giả, lần đầu có 1 mục cần tải lên, 1 ID được đánh dấu đã biết. Nếu ghi mục thất bại nhưng lưu danh sách ID thành công, lần sau có 1 lệnh xóa tại máy. Đây là kết quả của hàm lập kế hoạch. Chưa chạy đồng bộ iCloud thật.

Đề xuất hủy đối chiếu khi đọc không đầy đủ, chỉ xác nhận các lần ghi thành công và dùng dấu xóa tường minh. Kiểm thử mất mạng, tệp chờ tải và ghi thất bại trước khi thử với dữ liệu thật.

## 2. Cao — xóa tiền tố vẫn bung gõ tắt và xóa ký tự liền trước

Bật gõ tắt thông minh, đặt tên ngay. Gõ dấu mở ngoặc rồi dấu gạch chéo ngược, nhấn Backspace, gõ ngay rồi cách. Mong đợi "(ngay ". Kết quả chỉ còn ngày tháng và khoảng trắng. Với "abc " ở trước, khoảng trắng bị mất. Xóa cả tên dở lẫn tiền tố cũng gặp lỗi. Xem typing.txt. Đã xác nhận lại ca abc với từ điển macOS bật.

Sources/VNEngine/Engine.swift dòng 367–375 cập nhật sepRun nhưng giữ prefixTyped khi xóa tiền tố. Dòng 230 dùng lại cờ này, dòng 345–349 yêu cầu xóa 5 ký tự khi tên chỉ dài 4. Nên xóa cờ khi Backspace ăn vào tiền tố, giữ hành vi gõ lại tên nếu chỉ xóa tên. Thêm kiểm thử khi giữ phím xóa và ngay đầu ô có sẵn văn bản.

## 3. Trung bình — phím chờ có thể đến sai ô khi đổi tiêu điểm

Phát hiện qua đọc mã, chưa tái hiện trên giao diện. Sources/VNKey/KeyTap.swift dòng 134–153 đặt lại engine khi bấm chuột. Dòng 590–605 và 638–667 vẫn phát hàng đợi qua phiên macOS sau khoảng nghỉ 30 ms mà không kiểm tra ô đích. KeyUp cũng có thể đi trước KeyDown bị giữ ở dòng 155–176.

Cần thử hai ô Safari nhận kiểu paced, đổi ô giữa lúc thay dấu, ghi nhận thứ tự sự kiện bằng dữ liệu giả. Nên gắn đích với từng lần thay chữ, kiểm tra lại trước khi tiếp tục và xử lý riêng phím thật còn chờ.

## Kết quả đo

- swift build thành công. swift test qua 171 kiểm thử trong 29 nhóm.
- 263/266 ca bổ sung đúng. 240 ca kiểm tra nguyên âm, thanh, hoa/thường Telex và VNI ngay khi gõ, chưa ngắt từ. 26 ca còn lại gồm từ và câu, xóa, email, số, viết hoa, dấu câu, gõ tắt. Dấu < trong dữ liệu là Backspace. Không dùng từ điển trong ma trận này.
- 72.000 phím giả lập, trung bình 5,61 µs/phím, lớn nhất 53,2 µs khi tắt từ điển. Chưa bao gồm event tap, Accessibility và ứng dụng đích.
- Soát từng từ trên 1.461 câu phát hiện 53% của 149 từ gõ lỗi thủ công và 56,4% của 305 từ sai chính tả thủ công. Nhóm thiếu dấu đạt 7,6%. Trên 3.300 câu báo được gán nhãn đúng, có 79 lượt gạch, tương đương 1,3/1.000 từ. Ví dụ sụt → sút và trồi → trời. Nhãn có thể chứa lỗi. Xem check.txt và vtb.txt. Phép đo này không đánh giá sửa cả câu bằng AI.

## Chạy lại từ thư mục dự án

~~~sh
swift build
swift test
python3 Audit/typing.py
.build/debug/vnkey-tool type 'abc \<ngay ' --smart --trace
.build/debug/vnkey-tool bench --no-lexicon
.build/debug/vnkey-tool check-eval --examples 2
.build/debug/vnkey-tool check-eval --set Eval/vtb.tsv --examples 2
swiftc -I .build/debug Audit/clipboard.swift .build/debug/VNKeyCore.o -o /tmp/vnk-cliptest
/tmp/vnk-cliptest
~~~

Lệnh swiftc dùng bố cục build trên máy kiểm thử. Script Python in các khác biệt, không làm hỏng bộ kiểm thử chính.

## Phạm vi

Đã rà luồng nhập, xóa, phát phím, soát lỗi, một số đường lưu dữ liệu, clipboard, đồng bộ, nhật ký và kiểm tra chữ ký cập nhật. Các phần giao diện cài đặt, cấp quyền, chuyển ứng dụng, Markdown, bộ gõ hệ thống, mô hình AI, cài cập nhật và iCloud nhiều máy chưa được xác minh đầu cuối. Chưa kiểm thử trực tiếp trong trình soạn thảo. Không bật ghi phím hoặc thay đổi thiết lập người dùng.
