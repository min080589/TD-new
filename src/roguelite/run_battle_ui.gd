class_name RunBattleUI extends CanvasLayer

# In-battle UI for a roguelite run: status bar, 3-choose-1 draft,
# and the end-of-battle screen (keep one tower, resolve marks).

var _game_scene: Node
var _status: Label
var _dock: RunDock
var _panel: PanelContainer
var _box: VBoxContainer
var _draft_queue: int = 0
var _kept_uid: int = -1
var _kept_guard_index: int = -1
var _pending_keep: Dictionary = {}
var _battle_over: bool = false


func _init(game_scene: Node):
	_game_scene = game_scene
	layer = 50


func _ready():
	_dock = RunDock.new(_game_scene)
	add_child(_dock)
#	Messages start right of the dock.
	_game_scene._hud.get_node("MarginContainer").offset_left += 400
	_status = Label.new()
	_status.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_status.offset_top = 66
	_status.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", 20)
	_status.add_theme_color_override("font_outline_color", Color.BLACK)
	_status.add_theme_constant_override("outline_size", 6)
	add_child(_status)

	_panel = PanelContainer.new()
	_panel.theme = load("res://resources/theme/wc3_theme.tres")
	_panel.theme_type_variation = &"MainPanelContainer"
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(620, 0)
	_panel.hide()
	add_child(_panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	_panel.add_child(margin)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 8)
	margin.add_child(_box)

	RunState.begin_battle()
	if RunState.smoke:
		Engine.time_scale = 10.0
	RunState.draft_requested.connect(_on_draft_requested)
	var team: Team = PlayerManager.get_local_player().get_team()
	team.game_win.connect(_on_battle_end.bind(true))
	team.game_lose.connect(_on_battle_end.bind(false))


# The dock replaces these classic HUD parts in a run.
const _HIDDEN_HUD: Array = ["ElementsMenuButton", "TowerStashButton", "ItemStashButton", "ElementsMenu", "ItemStashMenu", "TowerStashMenu", "TomesStatus", "FoodStatus"]
var _smoke_t: float = 0.0
func _process(delta: float):
	if RunState.smoke:
		_smoke_t += delta
		if _smoke_t > 3.0:
			_smoke_t = 0.0
			var p: Player = PlayerManager.get_local_player()
			print("[smoke] tick lives=%s level=%s builder=%s stash=%s panel=%s" % [p.get_team().get_lives_string(), p.get_team().get_level(), p.get_builder() != null, p.get_tower_stash().get_towers().size() if p.get_tower_stash().has_method("get_towers") else "?", _panel.visible])
	for n in ["ButtonTooltipTop", "ButtonTooltipBottom"]:
		var tip: Control = _game_scene._hud.find_child(n, true, false)
		if tip != null:
			tip.top_level = true
			tip.global_position = Vector2(_dock.get_global_rect().end.x + 12, clampf(_dock.get_global_mouse_position().y - 60, 20, get_viewport().get_visible_rect().size.y - tip.size.y - 20))
	for n in _HIDDEN_HUD:
		var c: Node = _game_scene._hud.find_child(n, true, false)
		if c != null && c.visible:
			c.hide()
	var node: Dictionary = RunState.get_current_node()
	var traits: Array = RunState.get_battle_specials().map(func(s): return RunState.TRAIT_NAMES.get(s, "?"))
	_status.text = "%s · HP run %d/%d · Quái: %s" % [RunState.NODE_NAMES[node.type], RunState.hp, RunState.MAX_HP, ", ".join(traits) if !traits.is_empty() else "thường"]


# Called by GameScene once the hero builder is set.
func on_battle_start():
	var player: Player = PlayerManager.get_local_player()
	var guard_ids: Array[int] = []
	for entry in RunState.guard:
		guard_ids.append(entry.tower_id)
	if !guard_ids.is_empty():
		player.get_tower_stash().add_towers(guard_ids)
	RunState.apply_rate_level(player)
	_on_draft_requested()


#########################
###      Draft        ###
#########################

func _on_draft_requested():
	if _battle_over:
		return
	_draft_queue += 1
	if !_panel.visible:
		_show_draft()


func _show_draft():
	_clear()
	_add_title("Chọn 1 tháp")
	var hint := Label.new()
	hint.text = "Chọn 1 trong 3 tháp sau để đưa vào kho"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(hint)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_box.add_child(row)
	for id in RunState.draft(3):
		var b := Button.new()
		b.custom_minimum_size = Vector2(190, 90)
		b.icon = TowerProperties.get_icon(id)
		b.expand_icon = false
		b.custom_minimum_size = Vector2(240, 110)
		var rarity: Rarity.enm = TowerProperties.get_rarity(id)
		b.add_theme_color_override("font_color", Rarity.get_color(rarity))
		b.text = "%s\n%s · %s" % [TowerProperties.get_display_name(id), Rarity.convert_to_string(rarity), Element.convert_to_string(TowerProperties.get_element(id))]
		b.pressed.connect(_on_draft_picked.bind(id))
		row.add_child(b)
	_panel.show()
	if RunState.smoke:
		_smoke_press.call_deferred()


func _on_draft_picked(id: int):
	var picked: Array[int] = [id]
	PlayerManager.get_local_player().get_tower_stash().add_towers(picked)
	_draft_queue -= 1
	_panel.hide()
	if RunState.smoke:
		_game_scene.smoke_build_and_ready.call_deferred()
	if _draft_queue > 0:
		_show_draft()


#########################
###   Battle end      ###
#########################

func _on_battle_end(won: bool):
	if _battle_over:
		return
	_battle_over = true
	RunState.finish_battle(won)
	_clear()
	if RunState.result == "lose":
		_add_title("Run kết thúc – thất bại")
		_add_button("Về màn hình chính", _end_run)
	elif RunState.result == "win":
		_add_title("Chiến thắng! Đã hạ boss.")
		_add_button("Về màn hình chính", _end_run)
	else:
		_show_keep()
	_panel.show()
	print("[smoke] battle end won=%s result=%s hp=%d pending_marks=%s" % [won, RunState.result, RunState.hp, RunState.get_pending_marks()])
	if RunState.smoke:
		Engine.time_scale = 1.0
		if RunState.result != "":
			if RunState.result == "win":
				print("[smoke] BOSS BEATEN")
			get_tree().quit()
		else:
			_smoke_press.call_deferred()


func _show_keep():
	_clear()
	_add_title("Thắng trận! Giữ 1 tháp vào Đội Cận Vệ (%d/%d ô)" % [RunState.guard.size(), RunState.GUARD_SLOTS])
	var seen: Dictionary = {}
	for tower in get_tree().get_nodes_in_group("towers"):
		if !(tower is Tower) || seen.has(tower.get_uid()):
			continue
		seen[tower.get_uid()] = true
		var id: int = tower.get_id()
		var guard_i: int = RunState.guard_index_for_uid(tower.get_uid())
		var tag: String = " (đang ở Cận Vệ)" if guard_i != -1 else ""
		_add_button("Giữ: %s%s" % [TowerProperties.get_display_name(id), tag], _on_keep.bind(tower.get_uid(), id, guard_i))
	_add_button("Không giữ tháp nào", _on_keep.bind(-1, -1, -1))


func _on_keep(uid: int, tower_id: int, guard_i: int, replace_i: int = -1):
	_kept_uid = uid
	_kept_guard_index = -1
	if uid != -1:
		if guard_i == -1 && RunState.guard.size() >= RunState.GUARD_SLOTS && replace_i == -1:
			_pending_keep = {uid = uid, tower_id = tower_id}
			_clear()
			_add_title("Chá»n thÃ¡p Guard Ä‘á»ƒ thay")
			for i in RunState.guard.size():
				_add_button("Thay: %s" % TowerProperties.get_display_name(RunState.guard[i].tower_id), _on_keep.bind(uid, tower_id, -1, i))
			_add_button("Huá»·", _show_keep)
			_panel.show()
			return
		var kept = get_tree().get_nodes_in_group("towers").filter(func(t): return t is Tower && t.get_uid() == uid)
		var level: int = kept[0].get_level() if !kept.is_empty() else 0
		_kept_guard_index = RunState.keep_tower(tower_id, guard_i, replace_i, level)
	_show_marks(RunState.get_pending_marks())


func _show_marks(marks: Array):
	_clear()
	if marks.is_empty():
		_add_title("Không có Dấu mới.")
		_add_button("Tiếp tục", _back_to_map)
		return
	var mark: Dictionary = marks[0]
	var rest: Array = marks.slice(1)
	_add_title("Dấu mới: %s – từ %s" % [RunState.TRAIT_NAMES.get(mark.special, "?"), TowerProperties.get_display_name(mark.tower_id) if mark.tower_id != -1 else "?"])
	if _kept_guard_index != -1:
		var half: bool = mark.uid != _kept_uid
		var entry: Dictionary = RunState.guard[_kept_guard_index]
		var kept_kind = RunState.get_tower_kind(entry.tower_id)
		_add_button("Gắn vào tháp vừa giữ: %s%s" % [RunState.describe_mark(mark.special, kept_kind), " (½ hiệu lực)" if half else ""],
			func(): RunState.add_mark(entry, mark.special, half); _show_marks(rest))
	if RunState.jar.size() < RunState.JAR_SLOTS:
		_add_button("Cất vào Bình Dấu (%d/%d)" % [RunState.jar.size(), RunState.JAR_SLOTS],
			func(): RunState.jar.append(mark.special); _show_marks(rest))
	_add_button("Hủy, nhận 15 vàng", func(): RunState.gold += 15; _show_marks(rest))


func _back_to_map():
	_game_scene.leave_to_scene("res://src/roguelite/run_map.tscn")


func _end_run():
	RunState.end_run()
	_game_scene.leave_to_scene("res://src/ui/title_screen/title_screen.tscn")


#########################
###      Helpers      ###
#########################

# Smoke mode: press the first button of the panel until it closes or leaves the scene.
func _smoke_press():
	for c in _box.get_children():
		if c is Button && !c.is_queued_for_deletion():
			c.pressed.emit()
			if _panel.visible && is_inside_tree():
				_smoke_press.call_deferred()
			return
	for c in _box.get_children():
		if c is HBoxContainer && !c.is_queued_for_deletion():
			c.get_child(0).pressed.emit()
			return

func _clear():
	for c in _box.get_children():
		c.queue_free()


func _add_title(text: String):
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.theme_type_variation = &"LabelTitle"
	_box.add_child(l)


func _add_button(text: String, cb: Callable):
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	_box.add_child(b)
