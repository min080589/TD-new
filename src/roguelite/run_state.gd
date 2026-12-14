extends Node

# Roguelite run: map, run HP, Guard towers, marks, Lair.
# Autoload "RunState". When `active` is false the base game behaves as before.

# Emitted after each wave of a run battle; RunBattleUI shows the 3-choose-1 draft.
signal draft_requested()

const MAX_HP: int = 30
const GUARD_SLOTS: int = 3
const JAR_SLOTS: int = 3
const MARK_THRESHOLD: int = 8
const HUNT_THRESHOLD: int = 5
const MAX_MARKS_PER_TOWER: int = 2
const LAIR_BOSS_THRESHOLD: int = 3
const ROW_COUNT: int = 5
const LEVEL_OFFSET_PER_ROW: int = 6

# The 8 enemy traits used by the run (wave special ids).
const SPEED: int = 0
const ARMORED: int = 9
const EVASION: int = 12
const SPELL_RES: int = 15
const MANA_DRAIN: int = 20
const REGEN: int = 23
const SECOND_CHANCE: int = 25
const EVOLVING: int = 29
const TRAITS: Array[int] = [SPEED, ARMORED, EVASION, SPELL_RES, MANA_DRAIN, REGEN, SECOND_CHANCE, EVOLVING]
# Hard traits never appear in rows 0-1.
const HARD_TRAITS: Array[int] = [MANA_DRAIN, SECOND_CHANCE, EVOLVING]

const TRAIT_NAMES: Dictionary = {
	SPEED: "Nhanh", ARMORED: "Giáp Dày", EVASION: "Né Tránh", SPELL_RES: "Kháng Phép",
	MANA_DRAIN: "Hút Mana", REGEN: "Hồi Máu", SECOND_CHANCE: "Hồi Sinh", EVOLVING: "Tiến Hóa",
}

# Heroes = existing builder + 2 elements that make up its tower pool.
const HEROES: Array[Dictionary] = [
	{name = "Ash Smith", builder = 1, elements = [Element.enm.FIRE, Element.enm.IRON]},
	{name = "Sky Rider", builder = 2, elements = [Element.enm.ICE, Element.enm.STORM]},
	{name = "Far Watcher", builder = 5, elements = [Element.enm.NATURE, Element.enm.DARKNESS]},
]

enum NodeType { BATTLE, ELITE, SHOP, REST, BOSS }
const NODE_NAMES: Dictionary = {
	NodeType.BATTLE: "Trận", NodeType.ELITE: "Tinh Anh", NodeType.SHOP: "Cửa Hàng",
	NodeType.REST: "Nghỉ", NodeType.BOSS: "BOSS",
}

enum TowerKind { SPLASH, SINGLE, AURA }

# Dev: `godot --path . -- --run-smoke` plays a run by itself (first choices, fast time) and prints the result.
var smoke: bool = "--run-smoke" in OS.get_cmdline_user_args()
var active: bool = false
var hp: int = MAX_HP
var gold: int = 0
var hero: Dictionary = {}
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
# rows: Array of Array of node dicts {type, specials, links}
var map: Array = []
var current_row: int = -1
var current_index: int = -1
# guard entries: {tower_id, level, marks: Array[Dictionary{special, half}], hunt: int (-1 none)}
var guard: Array = []
var jar: Array = []
var lair: Dictionary = {}
var removed_families: Array = []
# "Cấp hệ": raises both hero elements (tower upgrade requirements) and draft rarity.
var rate_level: int = 0
const RATE_MAX: int = 15
var waves_cleared: int = 0
var result: String = ""

# per-battle state
var _kills: Dictionary = {}       # tower uid -> {special: count}
var _uid_to_tower_id: Dictionary = {}
var _uid_to_guard: Dictionary = {}
var _guard_placed: Dictionary = {}  # guard index -> true


#########################
###       Run         ###
#########################

func start_run(hero_index: int, seed_value: int):
	active = true
	hp = MAX_HP
	gold = 50
	rate_level = 0
	hero = HEROES[hero_index]
	rng.seed = seed_value
	map = generate_map(rng)
	current_row = -1
	current_index = -1
	guard = []
	jar = []
	lair = {}
	removed_families = []
	waves_cleared = 0
	result = ""


func end_run():
	active = false


func get_available_nodes() -> Array[int]:
	if current_row == -1:
		var all: Array[int] = []
		for i in map[0].size():
			all.append(i)
		return all
	if current_row >= map.size() - 1:
		return []
	var links: Array[int] = []
	links.assign(map[current_row][current_index].links)
	return links


func enter_node(index: int) -> Dictionary:
	current_row += 1
	current_index = index
	return get_current_node()


func get_current_node() -> Dictionary:
	return map[current_row][current_index]


func is_boss_row() -> bool:
	return current_row == map.size() - 1


#########################
###     Map gen       ###
#########################

static func generate_map(r: RandomNumberGenerator) -> Array:
	var rows: Array = []
	for row in ROW_COUNT:
		var count: int = 1 if row == 0 else r.randi_range(2, 3)
		if row == 0:
			count = 2
		var nodes: Array = []
		for i in count:
			var type: NodeType = NodeType.BATTLE
			if row >= 1:
				var roll: float = r.randf()
				if roll < 0.2:
					type = NodeType.ELITE
				elif roll < 0.35:
					type = NodeType.SHOP
				elif roll < 0.5:
					type = NodeType.REST
			nodes.append({type = type, specials = roll_node_specials(r, row, type), links = []})
		rows.append(nodes)
	rows.append([{type = NodeType.BOSS, specials = [], links = []}])

#	Link: every node links to 1-2 nodes of the next row and
#	every next-row node has at least one incoming link.
	for row in rows.size() - 1:
		var cur: Array = rows[row]
		var nxt: Array = rows[row + 1]
		for i in cur.size():
			var target: int = mini(roundi(float(i) * (nxt.size() - 1) / maxf(1.0, cur.size() - 1)), nxt.size() - 1)
			cur[i].links = [target]
			if nxt.size() > 1 && r.randf() < 0.5:
				var other: int = clampi(target + (1 if r.randf() < 0.5 else -1), 0, nxt.size() - 1)
				if other != target:
					cur[i].links.append(other)
		for j in nxt.size():
			var has_incoming: bool = cur.any(func(n): return n.links.has(j))
			if !has_incoming:
				cur[mini(j, cur.size() - 1)].links.append(j)
	return rows


static func roll_node_specials(r: RandomNumberGenerator, row: int, type: NodeType) -> Array:
	if type != NodeType.BATTLE && type != NodeType.ELITE:
		return []
	var pool: Array = TRAITS.filter(func(t): return row >= 2 || !HARD_TRAITS.has(t))
	var count: int = 2 if type == NodeType.ELITE else 1
	var out: Array = []
	while out.size() < count:
		var t: int = pool[r.randi_range(0, pool.size() - 1)]
		if !out.has(t):
			out.append(t)
	return out


#########################
###   Battle hooks    ###
#########################

func get_battle_wave_count() -> int:
	match get_current_node().type:
		NodeType.ELITE: return 6
		NodeType.BOSS: return 6
		_: return 5


func get_level_offset() -> int:
	if !active:
		return 0
	return maxi(0, current_row) * LEVEL_OFFSET_PER_ROW


# Specials forced on every wave of the current battle.
func get_battle_specials() -> Array[int]:
	var out: Array[int] = []
	if is_boss_row():
		out.assign(get_boss_specials(lair))
	else:
		out.assign(get_current_node().specials)
	return out


static func get_boss_specials(lair_arg: Dictionary) -> Array:
	return lair_arg.keys().filter(func(s): return lair_arg[s] >= LAIR_BOSS_THRESHOLD)


func get_boss_hp_multiplier() -> float:
	var leaked: int = 0
	for s in lair:
		leaked += lair[s]
	return 1.0 + 0.05 * leaked


func begin_battle():
	_kills = {}
	_uid_to_tower_id = {}
	_uid_to_guard = {}
	_guard_placed = {}


func record_kill(tower: Unit, specials: Array[int]):
	if !active:
		return
	var uid: int = tower.get_uid()
	if !_kills.has(uid):
		_kills[uid] = {}
	for s in specials:
		if TRAITS.has(s):
			_kills[uid][s] = _kills[uid].get(s, 0) + 1


func record_leak(specials: Array[int], is_boss: bool):
	if !active:
		return
	hp -= 5 if is_boss else 1
	for s in specials:
		if TRAITS.has(s):
			lair[s] = lair.get(s, 0) + 1


func on_tower_built(tower: Tower):
	if !active:
		return
	var tower_id: int = tower.get_id()
	_uid_to_tower_id[tower.get_uid()] = tower_id
	for i in guard.size():
		if guard[i].tower_id == tower_id && !_guard_placed.has(i):
			_guard_placed[i] = true
			_uid_to_guard[tower.get_uid()] = i
			apply_marks(tower, guard[i].marks)
			tower.set_level(guard[i].get("level", 0))
			return


# Marks produced by this battle: [{uid, tower_id, special}]
func get_pending_marks() -> Array:
	var out: Array = []
	for uid in _kills:
		var hunt: int = -1
		if _uid_to_guard.has(uid):
			hunt = guard[_uid_to_guard[uid]].get("hunt", -1)
		for s in _kills[uid]:
			if _kills[uid][s] >= mark_threshold(s, hunt):
				out.append({uid = uid, tower_id = _uid_to_tower_id.get(uid, -1), special = s})
	return out


static func mark_threshold(special: int, hunt: int) -> int:
	return HUNT_THRESHOLD if special == hunt else MARK_THRESHOLD


func guard_index_for_uid(uid: int) -> int:
	return _uid_to_guard.get(uid, -1)


# Keeps a tower in the Guard. Returns its guard index.
func keep_tower(tower_id: int, from_guard_index: int, replace_index: int = -1, level: int = 0) -> int:
	if from_guard_index != -1:
		guard[from_guard_index].tower_id = tower_id
		guard[from_guard_index].level = level
		return from_guard_index
	var entry: Dictionary = {tower_id = tower_id, level = level, marks = [], hunt = -1}
	if guard.size() >= GUARD_SLOTS:
		if replace_index < 0 || replace_index >= guard.size():
			return -1
		guard[replace_index] = entry
		return replace_index
	guard.append(entry)
	return guard.size() - 1


static func add_mark(entry: Dictionary, special: int, half: bool):
	if entry.marks.size() >= MAX_MARKS_PER_TOWER:
		entry.marks.pop_front()
	entry.marks.append({special = special, half = half})


func finish_battle(won: bool):
	waves_cleared += get_battle_wave_count() if won else 0
	if !won || hp <= 0:
		result = "lose"
		return
	if is_boss_row():
		result = "win"
		return
	gold += 80 if get_current_node().type == NodeType.ELITE else 50


#########################
###      Marks        ###
#########################

static func get_tower_kind(tower_id: int) -> TowerKind:
	if !TowerProperties.get_attack_enabled(tower_id):
		return TowerKind.AURA
	if !TowerProperties.get_splash_attack(tower_id).is_empty() || !TowerProperties.get_bounce_attack(tower_id).is_empty():
		return TowerKind.SPLASH
	return TowerKind.SINGLE


# Each mark strengthens the tower's own style; the variant depends on tower kind.
# shortcut: marks are stat modifiers only; upgrade to scripted effects (burning patch, delayed blast) later.
static func get_mark_mods(special: int, kind: TowerKind, waves: int) -> Array:
	var M = ModificationType.enm
	var table: Dictionary = {
		SPEED: [[M.MOD_ATTACKSPEED, 0.20], [M.MOD_ATTACKSPEED, 0.35], [M.MOD_BUFF_DURATION, 0.30]],
		ARMORED: [[M.MOD_DAMAGE_BASE_PERC, 0.25], [M.MOD_ATK_CRIT_DAMAGE, 0.50], [M.MOD_TRIGGER_CHANCES, 0.20]],
		EVASION: [[M.MOD_ATK_CRIT_CHANCE, 0.08], [M.MOD_ATK_CRIT_CHANCE, 0.15], [M.MOD_TRIGGER_CHANCES, 0.15]],
		SPELL_RES: [[M.MOD_SPELL_DAMAGE_DEALT, 0.25], [M.MOD_SPELL_DAMAGE_DEALT, 0.35], [M.MOD_SPELL_DAMAGE_DEALT, 0.40]],
		MANA_DRAIN: [[M.MOD_MANA_REGEN_PERC, 0.50], [M.MOD_DMG_TO_BOSS, 0.30], [M.MOD_MANA_REGEN_PERC, 1.00]],
		REGEN: [[M.MOD_DMG_TO_MASS, 0.30], [M.MOD_DMG_TO_CHAMPION, 0.30], [M.MOD_DEBUFF_DURATION, 0.30]],
		SECOND_CHANCE: [[M.MOD_MULTICRIT_COUNT, 1.0], [M.MOD_MULTICRIT_COUNT, 1.0], [M.MOD_BUFF_DURATION, 0.40]],
		EVOLVING: [[M.MOD_DAMAGE_ADD_PERC, 0.02 * waves], [M.MOD_DAMAGE_ADD_PERC, 0.02 * waves], [M.MOD_SPELL_DAMAGE_DEALT, 0.02 * waves]],
	}
	return table[special][kind]


func apply_marks(tower: Tower, marks: Array):
	var kind: TowerKind = get_tower_kind(tower.get_id())
	var mod: Modifier = Modifier.new()
	for m in marks:
		var pair: Array = get_mark_mods(m.special, kind, waves_cleared)
		var value: float = pair[1] * (0.5 if m.half else 1.0)
		mod.add_modification(pair[0], value, 0.0)
	if !marks.is_empty():
		tower.add_modifier(mod)


static func describe_mark(special: int, kind: TowerKind) -> String:
	var kind_name: String = ["bắn lan", "bắn đơn", "hỗ trợ"][kind]
	return "Dấu %s (%s)" % [TRAIT_NAMES.get(special, "?"), kind_name]


#########################
###      Hero pool    ###
#########################

func element_allowed(element: Element.enm) -> bool:
	return !active || hero.elements.has(element)


func tower_allowed(tower_id: int) -> bool:
	if !active:
		return true
	return hero.elements.has(TowerProperties.get_element(tower_id)) && !removed_families.has(TowerProperties.get_family(tower_id))


# 3-choose-1 draft: distinct families from the hero pool, rarer towers more likely on later rows.
func get_rate_cost() -> int:
	return 60 + 40 * rate_level


# Applies rate_level to both hero elements of the player.
func apply_rate_level(player: Player):
	for element in hero.elements:
		player._element_level_map[element] = rate_level
	player.element_level_changed.emit()


func draft(count: int) -> Array[int]:
	var lv: int = rate_level
	var rarity_weight: Dictionary = {
		Rarity.enm.COMMON: 1.0, Rarity.enm.UNCOMMON: 0.4 + 0.12 * lv,
		Rarity.enm.RARE: 0.05 + 0.08 * lv, Rarity.enm.UNIQUE: maxf(0.0, 0.03 * (lv - 3)),
	}
	var pool: Array = get_pool_tier1()
	var out: Array[int] = []
	var families: Array = []
	var guard_count: int = 0
	while out.size() < count && guard_count < 200:
		guard_count += 1
		var total: float = 0.0
		for id in pool:
			total += rarity_weight[TowerProperties.get_rarity(id)]
		var pick: float = rng.randf() * total
		for id in pool:
			pick -= rarity_weight[TowerProperties.get_rarity(id)]
			if pick <= 0:
				var fam: int = TowerProperties.get_family(id)
				if !families.has(fam):
					families.append(fam)
					out.append(id)
				break
	return out


# Tier-1 towers of the hero pool, for shop/draft fallbacks.
func get_pool_tier1() -> Array:
	return TowerProperties.get_tower_id_list().filter(func(id): return TowerProperties.get_tier(id) == 1 && tower_allowed(id))
