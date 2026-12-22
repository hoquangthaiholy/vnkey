# Thử tốc độ VNKey trên macOS

## Cách đo

VNKey phát từng CGEvent, kiểm tra tiêu điểm trước mỗi phím và đối chiếu giá trị Accessibility (AX) sau mỗi chuỗi. Độ trễ là thời gian từ lần nhấn cuối đến lần đầu đọc được chuỗi đúng, kiểm tra lại sau 120 ms. Bao gồm chi phí đọc AX, không đo thời gian vẽ từng khung hình. Cột gap trong [nhật ký](speed-results.txt) là khoảng thời gian trung bình giữa hai lần nhấn. Lượt giữ xóa có thêm 250 ms trước lần lặp đầu. Dòng fail là hết thời gian chờ hoặc sai kết quả, không dùng làm số đo độ trễ.

Hai nhịp gõ, mỗi nhịp có ba chuỗi và ba lần xóa. Mẫu là “xin chào”, “tiếng việt đường”, “email xin chào hello việt nam”. Lượt đầu nhấn từng phím xóa, lượt sau mô phỏng giữ Backspace. Chỉ so sánh kết quả cuối của mỗi chuỗi. Word tự viết hoa đầu câu, đã chuẩn hóa ký tự đầu khi đối chiếu. Gemini chỉ thử ở bản nháp, Zalo chỉ dùng ô tìm kiếm.

| Ô nhập | Gõ và xóa đúng | Độ trễ hoàn tất chuỗi gõ đúng |
|---|---:|---:|
| Safari HTML sau sửa | 12/12 | 21–86 ms |
| Safari React sau sửa | 12/12 | 11–74 ms |
| Chrome HTML | 12/12 | 15–30 ms |
| Chrome React | 12/12 | 11–21 ms |
| Word | 12/12 | 16–49 ms |
| Gemini trên Chrome | 12/12 | 18–48 ms |
| Zalo tìm kiếm | 12/12 | 17–34 ms |

Ở lượt thử riêng, Zalo chạy với khoảng lặp đặt 12 ms, bị sót một ký tự khi giữ xóa 16 chữ, nên dừng trước hai ca cuối. Các lượt đủ 12 ca dùng 34 ms cho lần lặp. Google Docs và Sheets nhận đúng toàn bộ câu xen tiếng Anh khi phát 32 phím cách nhau trung bình 27 ms. Đã kiểm tra bằng giao diện và dọn chữ. Docs tự viết hoa Email. Thời gian 27 ms là nhịp phát, chưa đo được độ trễ hoàn tất hai trang này.

## Safari

Trước sửa, mẫu xin chaof mất 81 ms, mẫu dài mất 110 ms ở nhịp khoảng 33 ms/phím. Sau sửa, trên HTML hai mẫu lần lượt mất 40 và 86 ms ở nhịp 35–37 ms/phím. Số mẫu nhỏ, không phải bảo đảm hiệu năng. Trước khi chờ thêm sau nhóm phím cuối, có lần thấy “tiếng vi ệtđường” và “việtm na”. Bản sửa giữ kiểm tra ô đích giữa từng lần xóa, giảm nghỉ sau xóa từ 30 xuống 15 ms cho Safari, thêm 8 ms sau cụm thay chữ và sau khi phát lại các phím chờ. Outlook vẫn dùng 30 ms và không thêm bước afterText. Các lượt sau sửa trên Safari đạt nhịp 16–18 ms/phím ở mức nhanh. Một số lượt trước sửa nhanh hơn, khoảng 13–14 ms/phím.

## Chạy lại ở trang thử cục bộ

Build với VNKEY_UI_TEST=1 ./Scripts/build-app.sh và mở bản thử thay cho tiến trình VNKey cũ. Mở VNKey-Speed-73.html, giữ ô trống có tiêu điểm. Với react.html cần đặt bản UMD React và ReactDOM cạnh trang theo tên trong thẻ script. Đã dùng React 16.8.6 cục bộ. Chrome cần cây trợ năng cho nội dung web. Chạy ở nền để giữ tiêu điểm.

~~~sh
open -n -g build/VNKey.app --args --typing-smoke /tmp/vnkey-speed.txt --speed
~~~

Thêm --stress-repeat để rút khoảng lặp mục tiêu xuống 12 ms hoặc --repeat-only để dùng 32 ký tự ASCII so với khi không chạy bộ gõ. Khi kết hợp cả hai, khoảng lặp mục tiêu là 10 ms. Trang HTML đếm số lần keydown Backspace trong dãy cuối. Chế độ đo này chỉ biên dịch ở bản thử. Các đoạn điều khiển Word, Zalo và Google dùng riêng cho phiên kiểm thử, không kèm theo bản phát hành.

## Đối chứng giữ xóa

- Khi chạy VNKey ở nhịp cực nhanh, Safari còn “x” sau 8 lần phát xóa. Bộ đếm trên trang nhận 7 lần, gồm 6 lần lặp. Chrome nhận đủ ở lượt tương ứng.
- Với mẫu ASCII 32 ký tự, Safari nhận đủ khi có và khi không có bộ gõ. Khi VNKey đã thoát hẳn, Chrome nhận 29/32 lần xóa, gồm 28 lần lặp, còn 3 ký tự. Chưa thể quy các lần thiếu phím cho riêng VNKey hoặc kết luận bàn phím vật lý cũng gặp lỗi.
- Không phát bù Backspace khi chưa xác định được nguyên nhân, vì có nguy cơ xóa sang văn bản trước con trỏ.

Kiểm tra đổi ô trên Safari sau lần sửa cuối, ô đích vẫn dài 3 ký tự. Không có tin nhắn Zalo hoặc yêu cầu Gemini nào được gửi. Bản nháp trên Google Docs và Sheets đã được dọn.
