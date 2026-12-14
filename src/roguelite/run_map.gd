extends Control

# Roguelite map screen: hero select, branching map, shop and rest nodes.

const SHOP_TOWER_PRICE: int = 60
const SHOP_MARK_PRICE: int = 70
const SHOP_REMOVE_PRICE: int = 40
const REST_HEAL: int = 8

var _root: VBoxContainer


func _ready():
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.09, 0.12)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	scroll.add_child(margin)
	_root = VBoxContainer.new()
	_root.add_theme_constant_override("separation", 10)
	margin.add_child(_root)
	_refresh()
	if RunState.smoke:
		_smoke_step.call_deferred()


func _smoke_step():
	if !RunState.active:
		RunState.start_run(0, 1)
	print("[smoke] map row=%d hp=%d gold=%d guard=%s lair=%s" % [RunState.current_row, RunState.hp, RunState.gold, RunState.guard, RunState.lair])
	var available: Array[int] = RunState.get_available_nodes()
	if available.is_empty():
		get_tree().quit()
		return
	var chosen: int = available[0]
	for candidate in available:
		if RunState.map[RunState.current_row + 1][candidate].type == RunState.NodeType.SHOP || RunState.map[RunState.current_row + 1][candidate].type == RunState.NodeType.REST:
			chosen = candidate
			break
	_on_node_pressed(chosen)
	var node: Dictionary = RunState.get_current_node()
	if node.type == RunState.NodeType.SHOP || node.type == RunState.NodeType.REST:
#		Press the first option of the shop/rest panel, then go back to the map.
		for c in _root.get_children():
			if c is Button && !c.is_queued_for_deletion():
				print("[smoke] %s: %s" % [RunState.NODE_NAMES[node.type], c.text])
				c.pressed.emit()
				break
		_refresh()
		_smoke_step.call_deferred()


func _refresh():
	for c in _root.get_children():
		c.queue_free()
	if !RunState.active:
		_show_hero_select()
	else:
		_show_map()


#########################
###   Hero select     ###
#########################

func _show_hero_select():
	_title("Chọn tướng")
	for i in RunState.HEROES.size():
		var h: Dictionary = RunState.HEROES[i]
		var elems: Array = h.elements.map(func(e): return Element.convert_to_string(e))
		_button("%s – tháp hệ %s" % [h.name, " + ".join(elems)], func(): RunState.start_run(i, randi()); _refresh())
	_button("Quay lại", _to_title)


#########################
###       Map         ###
#########################

func _show_map():
	_title("HP %d/%d · Vàng %d · Tướng %s" % [RunState.hp, RunState.MAX_HP, RunState.gold, RunState.hero.name])
	_show_guard()

	var lair_text: Array = []
	for s in RunState.lair:
		lair_text.append("%s ×%d" % [RunState.TRAIT_NAMES.get(s, "?"), RunState.lair[s]])
	_label("Hang Ổ (boss nhận thuộc tính có ≥%d con lọt): %s" % [RunState.LAIR_BOSS_THRESHOLD, ", ".join(lair_text) if !lair_text.is_empty() else "trống"])
	_label("Bình Dấu: %s" % ", ".join(RunState.jar.map(func(s): return RunState.TRAIT_NAMES.get(s, "?"))) if !RunState.jar.is_empty() else "Bình Dấu: trống")

	var available: Array[int] = RunState.get_available_nodes()
	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation", 14)
	_root.add_child(grid)
	for row in RunState.map.size():
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 10)
		grid.add_child(col)
		for i in RunState.map[row].size():
			var node: Dictionary = RunState.map[row][i]
			var b := Button.new()
			b.custom_minimum_size = Vector2(150, 64)
			var traits: Array = node.specials.map(func(s): return RunState.TRAIT_NAMES.get(s, "?"))
			b.text = RunState.NODE_NAMES[node.type] + ("\n" + ", ".join(traits) if !traits.is_empty() else "")
			var is_current: bool = row == RunState.current_row && i == RunState.current_index
			var is_next: bool = row == RunState.current_row + 1 && available.has(i)
			b.disabled = !is_next
			if is_current:
				b.modulate = Color(1, 0.85, 0.3)
			elif row <= RunState.current_row:
				b.modulate = Color(0.5, 0.5, 0.5)
			b.pressed.connect(_on_node_pressed.bind(i))
			col.add_child(b)
	_button("Bỏ run", func(): RunState.end_run(); _to_title())


func _show_guard():
	_label("Đội Cận Vệ (%d/%d):" % [RunState.guard.size(), RunState.GUARD_SLOTS])
	for entry in RunState.guard:
		var row := HBoxContainer.new()
		_root.add_child(row)
		var marks: Array = entry.marks.map(func(m): return RunState.TRAIT_NAMES.get(m.special, "?") + ("½" if m.half else ""))
		var l := Label.new()
		l.text = "  • %s  [Dấu: %s]  Săn:" % [TowerProperties.get_display_name(entry.tower_id), ", ".join(marks) if !marks.is_empty() else "–"]
		row.add_child(l)
		var hunt := OptionButton.new()
		hunt.add_item("không", 0)
		for t in RunState.TRAITS:
			hunt.add_item(RunState.TRAIT_NAMES[t], t + 1)
		hunt.select(hunt.get_item_index(entry.hunt + 1))
		hunt.item_selected.connect(func(idx): entry.hunt = hunt.get_item_id(idx) - 1)
		row.add_child(hunt)


func _on_node_pressed(index: int):
	var node: Dictionary = RunState.enter_node(index)
	match node.type:
		RunState.NodeType.SHOP: _show_shop(RunState.draft(3), [RunState.TRAITS.pick_random(), RunState.TRAITS.pick_random()])
		RunState.NodeType.REST: _show_rest()
		_: _start_battle()


func _start_battle():
	var difficulty: Difficulty.enm = Difficulty.enm.EASY if RunState.current_row < 2 else Difficulty.enm.MEDIUM
	Globals._player_mode = PlayerMode.enm.SINGLEPLAYER
	Globals._difficulty = difficulty
	Globals._wave_count = RunState.get_battle_wave_count()
	Globals._game_mode = GameMode.enm.RANDOM_WITH_UPGRADES
	Globals._team_mode = TeamMode.enm.ONE_PLAYER_PER_TEAM
	Globals._origin_seed = randi()
	Globals._connection_type = Globals.ConnectionType.ENET
	Globals._game_peer_id_list = [multiplayer.get_unique_id()]
	Globals._enet_peer_id_to_player_name = {}
	get_tree().change_scene_to_packed(Preloads.game_scene_scene)


#########################
###   Shop / Rest     ###
#########################

func _show_shop(towers: Array, marks: Array):
	for c in _root.get_children():
		c.queue_free()
	_title("Cửa Hàng · Vàng %d" % RunState.gold)
	for id in towers:
		_button("Mua tháp vào Cận Vệ: %s (%dg)" % [TowerProperties.get_display_name(id), SHOP_TOWER_PRICE], func():
			if _pay(SHOP_TOWER_PRICE):
				RunState.keep_tower(id, -1)
				towers.erase(id)
			_show_shop(towers, marks))
	for s in marks:
		_button("Mua Dấu %s vào Bình (%dg)" % [RunState.TRAIT_NAMES[s], SHOP_MARK_PRICE], func():
			if RunState.jar.size() < RunState.JAR_SLOTS && _pay(SHOP_MARK_PRICE):
				RunState.jar.append(s)
				marks.erase(s)
			_show_shop(towers, marks))
	var families: Dictionary = {}
	for id in RunState.get_pool_tier1():
		families[TowerProperties.get_family(id)] = id
	_label("Bỏ dòng tháp khỏi bộ (%dg) – bốc trúng tháp tốt dễ hơn:" % SHOP_REMOVE_PRICE)
	var flow := HFlowContainer.new()
	_root.add_child(flow)
	for fam in families:
		var b := Button.new()
		b.text = TowerProperties.get_display_name(families[fam])
		b.pressed.connect(func():
			if _pay(SHOP_REMOVE_PRICE):
				RunState.removed_families.append(fam)
			_show_shop(towers, marks))
		flow.add_child(b)
	_show_jar_attach(func(): _show_shop(towers, marks))
	_button("Rời cửa hàng", _refresh)


func _show_rest():
	for c in _root.get_children():
		c.queue_free()
	_title("Nghỉ ngơi – chọn 1")
	_button("Hồi %d HP" % REST_HEAL, func(): RunState.hp = mini(RunState.MAX_HP, RunState.hp + REST_HEAL); _refresh())
	for entry in RunState.guard:
		var up: int = TowerProperties.get_upgrade_id_for_tower(entry.tower_id)
		if up != -1:
			_button("Nâng cấp %s → %s" % [TowerProperties.get_display_name(entry.tower_id), TowerProperties.get_display_name(up)], func(): entry.tower_id = up; _refresh())
	for s in RunState.lair.keys():
		_button("Thanh tẩy Hang Ổ: xóa %s" % RunState.TRAIT_NAMES.get(s, "?"), func(): RunState.lair.erase(s); _refresh())
	_show_jar_attach(_show_rest)


# Attach a stored mark from the jar to a Guard tower.
func _show_jar_attach(back: Callable):
	if RunState.jar.is_empty() || RunState.guard.is_empty():
		return
	_label("Gắn Dấu từ Bình:")
	for s in RunState.jar.duplicate():
		for entry in RunState.guard:
			var kind = RunState.get_tower_kind(entry.tower_id)
			_button("%s → %s" % [RunState.describe_mark(s, kind), TowerProperties.get_display_name(entry.tower_id)], func():
				RunState.jar.erase(s)
				RunState.add_mark(entry, s, false)
				back.call())


func _pay(amount: int) -> bool:
	if RunState.gold < amount:
		return false
	RunState.gold -= amount
	return true


func _to_title():
	get_tree().change_scene_to_file("res://src/ui/title_screen/title_screen.tscn")


func _title(text: String):
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 26)
	_root.add_child(l)


func _label(text: String):
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	_root.add_child(l)


func _button(text: String, cb: Callable):
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(cb)
	_root.add_child(b)
