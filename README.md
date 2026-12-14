# TD-new

Roguelite tower defense (Godot 4.3, chơi đơn).

## Chạy
1. Cài Godot 4.3-stable.
2. `godot --path .` hoặc mở bằng Godot editor (lần đầu chờ import assets).
3. Màn hình chính → **Roguelite Run** → chọn tướng → đi trên bản đồ.

Assets hiện là bản tạm (CC BY-NC, chỉ phi thương mại) – xem `assets/CREDITS.md`.

## Cách chơi Run
- Mỗi ô trận: xây tháp, bấm Start; sau mỗi đợt bốc 3 chọn 1 tháp của tướng.
- Thắng trận: giữ 1 tháp vào Đội Cận Vệ (3 ô), nhận Dấu từ thuộc tính quái tháp đã giết.
- Quái lọt: mất HP run và nuôi Hang Ổ – boss nhận thuộc tính lọt ≥ 3 lần.
- Cửa hàng / Nghỉ: mua tháp, mua Dấu, bỏ dòng tháp, hồi máu, nâng cấp, thanh tẩy Hang Ổ.

## Dev
- Test logic: `godot --headless --path . -s tests/run_tests.gd`
- Tự chơi thử cả run: `godot --path . -- --run-smoke`

## Tài liệu
- `REPLACE_LIST.md` – những gì còn phải thay (assets, tên, code).
- `tools/rename_content.py` – script sinh tên mới cho tháp/item/builder.
- `THIRD_PARTY_LICENSES.txt` – giấy phép bên thứ ba, phải kèm khi phát hành.
