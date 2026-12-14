# Playtest notes – roguelite run (2026-12-15)

Đề xuất sửa sau lần chơi thử (bot + chụp màn hình). Ưu tiên từ trên xuống.

## Cần sửa
1. **Thanh dưới trống lúc đầu trận**: bốc tháp chỉ hiện sau khi chọn; nên bốc ngay khi vào trận (đang làm) và highlight thẻ mới.
2. **Thẻ tháp chưa có tên/cấp**: TowerButton chỉ có icon; thêm tên ngắn + màu viền theo độ hiếm, số lượng to hơn.
3. **Kéo tháp đã đặt về kho mất cấp tháp và Dấu**: hiện trả về id tháp; cần giữ cấp/Dấu khi đặt lại.
4. **Kéo item**: chọn tháp gần chuột trong 90px; nên highlight tháp đích khi rê.
5. **Bảng Wave Status bên trái quá to**: thu gọn thành 1 dòng (đợt hiện tại / boss / đặc tính), mở rộng khi hover.
6. **Nút "Next wave" nên đưa vào thanh dưới**, cạnh "Nâng tỉ lệ".
7. **Cấp hệ chưa có hiển thị tỉ lệ**: tooltip ghi % thường/khá/hiếm/độc nhất ở cấp hiện tại và cấp kế.
8. **Godot crash khi thoát (headless smoke)** sau khi hạ boss – không ảnh hưởng người chơi, cần xem `get_tree().quit()` trong run_map.

## Cân bằng
- Xây miễn phí + không giới hạn số tháp ⇒ trận đầu quá dễ (bot thắng hết). Đề xuất: giới hạn ô đặt theo số tháp trong kho, hoặc tăng máu quái hàng 0–1.
- Giá Nâng tỉ lệ 60 + 40×cấp: thử trong tay rồi chỉnh.

## Chưa test
- Chơi tay kéo thả thật (bot không kéo thả).
- Ô Nghỉ.
