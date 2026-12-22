# Kiểm thử sau sửa ngày 22/12/2026

- Chạy swift test, VNEngineTests 172 bài, VNKeyCoreTests 111 bài. Tổng 283. Báo cáo đầu tiên chỉ đếm dòng kết quả cuối của Swift. Trước khi sửa có 171 + 106 = 277 bài.
- Chạy python3 Audit/typing.py được 266/266. Tệp typing.txt lưu kết quả trước sửa.
- Kiểm tra lỗi ghi clipboard với thư mục tạm chỉ đọc, lỗi lưu danh sách ID, JSON hỏng, placeholder iCloud, thư mục mất và thử lại. Chưa thử iCloud thật trên hai máy. Một tệp hỏng sẽ làm hoãn cả lượt. Một lần liệt kê thành công nhưng thiếu tệp mà không có placeholder vẫn có thể bị hiểu là xóa.
- Kiểu gửi paced kiểm tra ô sau mỗi phím xóa. Thời gian chờ 30 ms mỗi lần xóa, cộng thời gian hỏi Accessibility. Nếu ô đổi hoặc không xác minh được, các sự kiện còn chờ bị hủy. Ký tự đã xóa ở ô cũ không được khôi phục.

## Cách chạy lại kiểm thử giao diện

Đóng bản VNKey cũ, chạy `VNKEY_UI_TEST=1 ./Scripts/build-app.sh` rồi mở build/VNKey.app. Cần quyền Trợ năng của VNKey. Chế độ thử không được biên dịch trong bản thông thường.

Mở tệp văn bản trống có tên chứa VNKey-Smoke-72 trong TextEdit hoặc CotEditor, hoặc mở VNKey-Smoke-72.html trên Safari hay Chrome. Đặt con trỏ trong ô trống. Với Chrome cần có cây Accessibility. Từ tiến trình nền chạy lệnh sau để không chuyển cửa sổ.

~~~sh
open -n -g build/VNKey.app --args --typing-smoke /tmp/vnkey-smoke.result
~~~

Công cụ kiểm tra ứng dụng, tên cửa sổ, vai trò và ô trống ban đầu. Nó phát từng phím cách nhau khoảng 85 ms và dừng nếu ô đổi. Báo cáo chỉ ghi trạng thái. Chuỗi kỳ vọng khi bật Telex là `xin chào tiếng việt đường abc ngay tối `. Cấu hình máy thử tắt standaloneW nên dùng dduwowngf. Trường hợp xóa tiền tố với bảng gõ tắt định nghĩa sẵn được xác minh riêng trong SmartMacroTests.

Mở focus.html trên Safari và chạy lại lệnh. Trang chuyển sang ô chứa 123 ngay khi nhận lần xóa đầu tiên. Công cụ phải dừng và ô thứ hai vẫn dài 3 ký tự. Trước khi tách từng phím xóa, độ dài còn 2. Sau khi tách, độ dài đo qua AX là 3.

Kết thúc bằng cách build lại với ./Scripts/build-app.sh và mở lại bản thông thường.

## Kết quả trực tiếp trên bản sửa cuối

| Ứng dụng | xin chaof | tieengs vieetj | dduwowngf | abc rồi xóa dấu gạch chéo ngược và gõ ngay | tooi rồi xóa cách và thêm s |
|---|---|---|---|---|---|
| TextEdit | đạt | đạt | đạt | đạt | đạt |
| CotEditor | đạt | đạt | đạt | đạt | đạt |
| Safari | đạt | đạt | đạt | đạt | đạt |
| Google Chrome | đạt | đạt | đạt | đạt | đạt |

Chrome được bật AXEnhancedUserInterface tạm thời. Đã đọc lại trạng thái false sau khi thử.
