extends SceneTree

# Headless self-check for the roguelite layer:
# godot --headless --path . -s tests/run_tests.gd

var _fails: int = 0


func _check(name: String, ok: bool):
	print(("PASS " if ok else "FAIL ") + name)
	if !ok:
		_fails += 1


func _initialize():
	# Autoloads read their CSV data in _ready(), wait one frame.
	await process_frame
	var rs = root.get_node("RunState")
	var r := RandomNumberGenerator.new()
	var tp = root.get_node("TowerProperties")

	var all_connected: bool = true
	var hard_ok: bool = true
	for seed_value in 200:
		r.seed = seed_value
		var map: Array = rs.generate_map(r)
		for row in map.size() - 1:
			for i in map[row].size():
				if map[row][i].links.is_empty():
					all_connected = false
			for j in map[row + 1].size():
				if !map[row].any(func(n): return n.links.has(j)):
					all_connected = false
			if row < 2:
				for n in map[row]:
					for s in n.specials:
						if rs.HARD_TRAITS.has(s):
							hard_ok = false
		if map[-1][0].type != rs.NodeType.BOSS:
			all_connected = false
	_check("map: every node reachable, ends in boss", all_connected)
	_check("map: hard traits not in rows 0-1", hard_ok)

	_check("mark threshold normal", rs.mark_threshold(rs.SPEED, -1) == rs.MARK_THRESHOLD)
	_check("mark threshold when hunting", rs.mark_threshold(rs.SPEED, rs.SPEED) == rs.HUNT_THRESHOLD)
	_check("lair -> boss traits", rs.get_boss_specials({rs.SPEED: 3, rs.ARMORED: 2}) == [rs.SPEED])

	rs.start_run(0, 7)
	var pool_ok: bool = true
	rs.removed_families = [tp.get_family(rs.get_pool_tier1()[0])]
	for i in 30:
		for id in rs.draft(3):
			if !rs.hero.elements.has(tp.get_element(id)) || rs.removed_families.has(tp.get_family(id)):
				pool_ok = false
	_check("draft only from hero pool, minus removed families", pool_ok)
	var d: Array = rs.draft(3)
	var fams: Dictionary = {}
	for id in d:
		fams[tp.get_family(id)] = true
	_check("draft gives 3 distinct families", d.size() == 3 && fams.size() == 3)

	for i in 3:
		rs.keep_tower(d[0], -1)
	_check("guard capped at slots", rs.guard.size() == rs.GUARD_SLOTS)
	rs.keep_tower(d[1], -1, 1)
	_check("guard replacement is explicit", rs.guard[1].tower_id == d[1] && rs.guard[0].tower_id == d[0])
	var entry: Dictionary = rs.guard[0]
	for s in [rs.SPEED, rs.ARMORED, rs.REGEN]:
		rs.add_mark(entry, s, false)
	_check("max 2 marks, oldest replaced", entry.marks.size() == 2 && entry.marks[0].special == rs.ARMORED)

	var kinds_ok: bool = true
	for s in rs.TRAITS:
		for k in [rs.TowerKind.SPLASH, rs.TowerKind.SINGLE, rs.TowerKind.AURA]:
			if rs.get_mark_mods(s, k, 10).size() != 2:
				kinds_ok = false
	_check("every trait has a mark variant for each tower kind", kinds_ok)
	var splash_id := -1
	var aura_id := -1
	for id in tp.get_tower_id_list():
		if !tp.get_splash_attack(id).is_empty(): splash_id = id
		if !tp.get_attack_enabled(id): aura_id = id
	_check("tower kinds classify splash and aura", splash_id != -1 && aura_id != -1 && rs.get_tower_kind(splash_id) == rs.TowerKind.SPLASH && rs.get_tower_kind(aura_id) == rs.TowerKind.AURA)

	rs.hp = 3
	rs.record_leak([rs.SPEED] as Array[int], false)
	rs.record_leak([rs.SPEED] as Array[int], true)
	_check("leaks cost HP and fill the lair", rs.hp == -3 && rs.lair[rs.SPEED] == 2)
	rs.end_run()

	print("FAILED: %d" % _fails if _fails > 0 else "ALL PASS")
	quit(1 if _fails > 0 else 0)
