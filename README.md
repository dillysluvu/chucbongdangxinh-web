# Web Quà Tặng Giáng Sinh — Cây Thông ASCII & 3 Hộp Quà

## Cấu trúc thư mục
```text
christmas_gift/
├── index.html             # Trang quà tặng chính gửi cho người yêu
├── settings.html          # Trang riêng để chỉnh thư & ảnh cho 3 hộp quà
├── start_web.py           # Chạy nhanh server nội bộ để đồng bộ trình duyệt
├── data/
│   └── gifts_config.js    # File dữ liệu chứa toàn bộ nội dung 3 hộp quà
└── assets/
    └── images/            # Nơi đặt ảnh kỉ niệm (ví dụ: gift1.jpg, gift2.jpg, gift3.jpg)
```

## Cách chỉnh sửa nội dung 3 hộp quà
1. Chạy `python start_web.py` (trình duyệt sẽ tự mở `settings.html`).
2. Chọn từng hộp (**Hộp 1 - Vàng / Trái**, **Hộp 2 - Đỏ / Giữa**, **Hộp 3 - Xanh / Phải**) để viết thư và chèn ảnh:
   - Có thể **Chọn ảnh từ máy** (ảnh tự nén gọn ~880px), hoặc
   - Chép ảnh vào `assets/images/` rồi nhập đường dẫn dạng `assets/images/gift1.jpg`.
3. Nhấn **Lưu thay đổi** rồi mở `index.html` để xem thử ngay.
4. Khi đã ưng ý, nhấn **Xuất gifts_config.js** và chép đè vào `data/gifts_config.js`.

## Cách gửi tặng người yêu
- Chỉ cần tải toàn bộ thư mục `christmas_gift/` lên **Netlify Drop**, **Vercel**, hoặc **GitHub Pages** là có link gửi ngay.
- Lúc gửi, có thể bỏ 2 file `settings.html` và `start_web.py` ra nếu bạn chỉ muốn người nhận xem trang thiệp chính.
