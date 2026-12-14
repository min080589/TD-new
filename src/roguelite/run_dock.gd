class_name RunDock extends PanelContainer

# Bottom dock for a run battle: stash towers, stash items, hero rate upgrade.
# Drag a card onto the map/tower to use it; drag a placed tower onto the dock to put it back.

var _gs: Node
var _towers: HBoxContainer
var _items: HBoxContainer
var _hero_label: Label
var _rate_button: Button
var _gold_label: Label
var _pressed_tower: Tower = null


func _init(game_scene: Node):
	_gs = game_scene


func _ready():
	theme = load("res://resources/theme/wc3_theme.tres")
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.07, 0.06, 0.92)
	bg.border_color = Color(0.75, 0.6, 0.35)
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(8)
	bg.set_content_margin_all(12)
	add_theme_stylebox_override("panel", bg)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	custom_minimum_size = Vector2(1500, 150)
	offset_left = -750
	offset_right = 750
	offset_top = -160
	offset_bottom = -10
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	_towers = _section(row, "Tháp", 680)
	row.add_child(VSeparator.new())
	_items = _section(row, "Vật phẩm", 480)
	row.add_child(VSeparator.new())
	var hero := VBoxContainer.new()
	hero.custom_minimum_size = Vector2(260, 0)
	row.add_child(hero)
	_hero_label = Label.new()
	hero.add_child(_hero_label)
	_gold_label = Label.new()
	hero.add_child(_gold_label)
	_rate_button = Button.new()
	_rate_button.tooltip_text = "Tăng cấp cả 2 hệ của tướng: mở nâng cấp tháp và tăng tỉ lệ ra tháp hiếm"
	_rate_button.pressed.connect(_on_rate_pressed)
	hero.add_child(_rate_button)

	var player: Player = PlayerManager.get_local_player()
	player.get_tower_stash().changed.connect(_rebuild_towers)
	player.get_item_stash().items_changed.connect(_rebuild_items)
	_rebuild_towers()
	_rebuild_items()


func _section(parent: Container, title: String, width: int) -> HBoxContainer:
	var box := VBoxContainer.new()
	parent.add_child(box)
	var label := Label.new()
	label.text = title
	box.add_child(label)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(width, 100)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var cards := HBoxContainer.new()
	scroll.add_child(cards)
	return cards


func _process(_delta: float):
	var player: Player = PlayerManager.get_local_player()
	var gold: int = floori(player.get_gold())
	_hero_label.text = "%s · Cấp hệ %d" % [RunState.hero.name, RunState.rate_level]
	_gold_label.text = "Vàng: %d" % gold
	if RunState.rate_level >= RunState.RATE_MAX:
		_rate_button.text = "Cấp hệ tối đa"
		_rate_button.disabled = true
	else:
		_rate_button.text = "Nâng tỉ lệ (%d vàng)" % RunState.get_rate_cost()
		_rate_button.disabled = gold < RunState.get_rate_cost()


func _on_rate_pressed():
	var player: Player = PlayerManager.get_local_player()
	var cost: int = RunState.get_rate_cost()
	if player.get_gold() < cost || RunState.rate_level >= RunState.RATE_MAX:
		return
	player.spend_gold(cost)
	RunState.rate_level += 1
	RunState.apply_rate_level(player)


func _rebuild_towers():
	for c in _towers.get_children():
		c.queue_free()
	var stash: Dictionary = PlayerManager.get_local_player().get_tower_stash().get_towers()
	for id in stash.keys():
		if stash[id] <= 0:
			continue
		var b: TowerButton = TowerButton.make()
		_towers.add_child(b)
		b.set_tower_id(id)
		b.set_count(stash[id])
		b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		b.pressed.connect(func(): EventBus.player_requested_to_build_tower.emit(id))
		b.gui_input.connect(_on_card_input.bind(false))


func _rebuild_items():
	for c in _items.get_children():
		c.queue_free()
	var stash: ItemContainer = PlayerManager.get_local_player().get_item_stash()
	for item in stash.get_item_list():
		var b: ItemButton = ItemButton.make()
		_items.add_child(b)
		b.set_item(item)
		b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		b.pressed.connect(func(): EventBus.player_clicked_in_item_container.emit(stash, stash.get_item_index(item)))
		b.gui_input.connect(_on_card_input.bind(true))


# Release of a drag that started on a card: finish it where the mouse is.
func _on_card_input(event: InputEvent, is_item: bool):
	if !(event is InputEventMouseButton) || event.button_index != MOUSE_BUTTON_LEFT || event.pressed:
		return
	if get_global_rect().has_point(get_global_mouse_position()):
		return
	if is_item:
		var tower: Tower = _tower_under_mouse()
		if tower != null && _gs._mouse_state.get_state() == MouseState.enm.MOVE_ITEM:
			_gs._move_item.process_click_on_tower(tower)
	elif _gs._mouse_state.get_state() == MouseState.enm.BUILD_TOWER:
		_gs._build_tower.try_to_finish(PlayerManager.get_local_player())


# Drag a placed tower onto the dock: it goes back to the stash.
func _input(event: InputEvent):
	if !(event is InputEventMouseButton) || event.button_index != MOUSE_BUTTON_LEFT:
		return
	var over_dock: bool = get_global_rect().has_point(get_global_mouse_position())
	if event.pressed:
		_pressed_tower = null if over_dock else _tower_under_mouse()
	elif _pressed_tower != null && is_instance_valid(_pressed_tower) && over_dock:
		var action: Action = ActionSellTower.make(_pressed_tower.get_uid())
		_gs._game_client.add_action(action)
		_pressed_tower = null
		get_viewport().set_input_as_handled()
	else:
		_pressed_tower = null


func _tower_under_mouse() -> Tower:
	var vp: Viewport = get_viewport()
	var world_pos: Vector2 = vp.get_canvas_transform().affine_inverse() * vp.get_mouse_position()
	var best: Tower = null
	var best_d: float = 90.0
	for t in get_tree().get_nodes_in_group("towers"):
		if t is Tower && t.get_player() == PlayerManager.get_local_player():
			var d: float = t.global_position.distance_to(world_pos)
			if d < best_d:
				best_d = d
				best = t
	return best
