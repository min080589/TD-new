# Danh sách cần thay (để thay một loạt sau)

Trạng thái: ✅ đã làm · ⬜ chưa làm. Script đổi tên: `tools/rename_content.py` (chạy lại được, cùng seed → cùng tên).

## 1. Assets (đang dùng tạm assets gốc, CC BY-NC – ghi công ở `assets/CREDITS.md`)
Assets đã commit vào git để test chung. **Chỉ dùng phi thương mại** cho tới khi thay hết.
Thay bằng art/âm thanh của mình **giữ nguyên đường dẫn + tên file** thì code không phải sửa. Thay xong thì xoá `assets/CREDITS.md` + `assets/LICENSE.md` (phần assets).
| Thư mục | Nội dung | |
|---|---|---|
| `assets/misc/icob_ultra_wide.png` | Ảnh nền + logo title screen (đang ghi chữ cũ) | ⬜ ưu tiên |
| `assets/towers/`, `assets/icons/` | Sprite + icon tháp | ⬜ |
| `assets/creeps/` | Sprite quái (theo hướng N/NE/E...) | ⬜ |
| `assets/effects/`, `assets/hud/`, `assets/misc/` | Hiệu ứng, khung UI, con trỏ | ⬜ |
| `assets/sfx/` | Âm thanh | ⬜ |
| `assets/fonts/` | Font thương mại cũ đã bỏ → Alegreya (OFL) + Noto Sans SC (OFL, chữ Trung) | ✅ |
| `assets/tutorial_pictures/` | Ảnh hướng dẫn | ⬜ |
| `resources/icons/**.tres` | Atlas icon trỏ vào ảnh trong assets | ⬜ kiểm tra |

## 2. Tên & chữ
| Mục | Ở đâu | |
|---|---|---|
| Tên 690 tháp (235 family, hậu tố I–VII) | `data/tower_properties.csv` + `assets/texts/texts.csv` | ✅ tự sinh |
| Mô tả flavor tháp | như trên | ✅ để trống – ⬜ viết mới |
| Tên 315 item, mô tả flavor | `data/item_properties.csv` + texts | ✅ tự sinh / để trống – ⬜ viết mới |
| Tên 22 builder, bỏ câu chuyện, giữ phần chỉ số | `data/builder_properties.csv` + texts | ✅ |
| Cột `author` (tác giả gốc) | tower/item CSV | ✅ xoá |
| Tên + mô tả kỹ năng (721 ability, 172 autocast, 108 aura) | `data/ability/autocast/aura_properties.csv` + texts | ⬜ có thể còn nhắc tên cũ |
| 41 wave special, 24 wisdom upgrade, 41 mission, 8 recipe | các CSV tương ứng + texts | ⬜ đổi tên |
| ~15 dòng trong texts.csv còn nhắc tên game cũ / WC3 (Credits, hint, intro) | `assets/texts/texts.csv` (grep `youtd|gex|warcraft|wc3`) | ⬜ |
| `data/hints/` | Gợi ý trong game | ⬜ |
| Tên project, export | `project.godot`, `export_presets.cfg` | ✅ "TD-new" |

## 3. Code
| Mục | Ở đâu | |
|---|---|---|
| Tên file script theo tên tháp/item cũ (214 tháp, 141 item, ví dụ `fiery_dog.gd`) | `src/towers/tower_behaviors/`, `src/items/item_behaviors/`, cột `script path` trong CSV | ⬜ đổi tên file + cập nhật CSV bằng script |
| Tên scene sprite tháp kiểu `TinyShrub1.tscn` | `src/singletons/tower_sprites.gd`, `resources/sprites/` | ⬜ |
| Comment / chuỗi còn nhắc tên game cũ (~30 file .gd) | grep `youtd` trong `src/` | ⬜ |
| Builder script tên cũ (`builder_blademaster.gd`...) | `src/builders/instances/` | ⬜ |
| Chỉ số tháp/item (giữ nguyên bản gốc) | CSV + `get_tier_stats()` trong behavior | ⬜ cân bằng lại khi làm roguelite |
| Thuật toán roll "chép đúng bản gốc" | `src/singletons/tower_distribution.gd` | ⬜ viết lại cho roguelite |

## 4. Roguelite (đã có MVP)
| Mục | Ở đâu | |
|---|---|---|
| Dấu chỉ là cộng chỉ số, chưa có hiệu ứng riêng (vệt cháy, nổ trễ...) | `src/roguelite/run_state.gd` `get_mark_mods` | ⬜ |
| Cận Vệ chỉ giữ id tháp + Dấu, chưa giữ cấp/item | `run_state.gd` `keep_tower` | ⬜ |
| Cận Vệ đầy thì tháp cũ nhất bị thay (chưa cho chọn) | `keep_tower` | ⬜ |
| Chiêu chủ động của tướng | – | ⬜ |
| Tiến trình giữa các run, lưu run dở | – | ⬜ |
| Text roguelite viết cứng tiếng Việt, chưa đưa vào `texts.csv` | `src/roguelite/*.gd` | ⬜ |

## 5. Multiplayer (tạm tắt)
| Mục | | |
|---|---|---|
| Nút Multiplayer ở title | `src/ui/title_screen/title_screen.tscn` (`visible = false`) | ✅ ẩn |
| Online/LAN menu, Nakama, WebRTC | `src/ui/title_screen/online`, `lan_match`, `addons/com.heroiclabs.nakama`, `addons/nakama-webrtc`, `webrtc/`, autoload trong `project.godot` | ⬜ xoá hẳn khi chắc chắn không cần |
| Lockstep host/client | `src/game_scene/game_host.gd`, `game_client.gd` | giữ (game đơn vẫn chạy qua đây) |

## 6. Giấy phép
- `THIRD_PARTY_LICENSES.txt`: giấy phép MIT của code gốc – **bắt buộc giữ**, kèm cạnh file .exe khi phát hành (cùng license của Godot).
