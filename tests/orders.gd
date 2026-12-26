extends Node
## Drives a battle the way a player does (select, move, menu, target, confirm, undo,
## skill, item, end turn) and checks each step. Runs without a window:
## godot --headless --path . res://tests/orders.tscn

var b: Battle
var fails := 0

func check(what: String, ok: bool) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		fails += 1

func until(cond: Callable, limit := 20.0) -> bool:
	var t := 0.0
	while not cond.call():
		await get_tree().process_frame
		t += get_process_delta_time()
		if t > limit * Engine.time_scale:
			return false
	return true

func answer_soon(sig: Signal, value: Variant, delay := 0.4) -> void:
	await get_tree().create_timer(delay).timeout
	sig.emit(value)

func _ready() -> void:
	Engine.time_scale = 6.0
	Sfx.mute = true
	Save.new_game()
	for id in ["gareth", "elinor", "sera", "bruno", "finn"]:
		Save.add_hero(id)
	Save.give("potion", 2)
	b = Battle.new()
	b.no_story = true
	add_child(b)
	b.start(DB.stages[0])
	check("battle reaches the player's turn", await until(func() -> bool: return b.state == "idle"))
	var lord: Unit = b.f.by_id("rayne")
	var foe: Unit = b.f.team("enemy")[0]

	b._click(foe.cell())
	check("enemy movement is distinct from attack reach", b.board._hl.danger.visible and b.board._hl.attack.visible)
	b._back()
	check("enemy preview clears on cancel", not b.board._hl.danger.visible and not b.board._hl.attack.visible and not b.hud._legend.visible)
	print("move, undo, wait")
	b._click(lord.cell())
	check("selecting a hero shows where it can go", b.state == "move" and b._reach.size() > 5)
	var home := lord.cell()
	var to := home + Vector2i(1, 0)
	b._click(to)
	check("the hero walks and the menu opens", await until(func() -> bool: return b.state == "menu") and lord.cell() == to)
	b._back()
	check("cancel puts the hero back", lord.cell() == home and b.state == "move")
	b._click(to)
	await until(func() -> bool: return b.state == "menu")
	b._on_action("wait")
	check("waiting ends the hero's turn", await until(func() -> bool: return b.state == "idle") and lord.acted)

	print("attack with forecast")
	var gar: Unit = b.f.by_id("gareth")
	foe.x = gar.x + 1
	foe.y = gar.y
	if b.f.unit_at(foe.cell()) != foe:
		foe.x = gar.x
		foe.y = gar.y - 1
	(foe.actor as Actor).position = b.board.stand_pos(foe.cell())
	var hp0 := foe.hp
	b._click(gar.cell())
	b._click(gar.cell())
	await until(func() -> bool: return b.state == "menu")
	b._on_action("attack")
	check("only attack range remains", b.board._hl.attack.visible and not b.board._hl.both.visible and not b.board._hl.skill.visible)
	check("attack asks for a target", b.state == "target" and b._aims.has(foe.cell()))
	b._click(foe.cell())
	check("a forecast is shown", await until(func() -> bool: return b.state == "confirm"))
	b.hud.confirmed.emit(false)
	await get_tree().process_frame
	check("declining returns to targeting", b.state == "target")
	b._click(foe.cell())
	await until(func() -> bool: return b.state == "confirm")
	b.hud.confirmed.emit(true)
	check("the blow is played and the turn ends", await until(func() -> bool: return b.state == "idle") and gar.acted)
	check("someone was hit or the blow missed cleanly", foe.hp <= hp0 and b.stats["blows"] >= 1)

	print("skill")
	var finn: Unit = b.f.by_id("finn")
	var target: Unit = b.f.team("enemy")[-1]
	target.x = finn.x + 2
	target.y = finn.y
	if b.f.unit_at(target.cell()) != target or not b.f.in_map(target.cell()):
		target.x = finn.x
		target.y = finn.y + 2
	(target.actor as Actor).position = b.board.stand_pos(target.cell())
	var mp0 := finn.mp
	b._click(finn.cell())
	b._click(finn.cell())
	await until(func() -> bool: return b.state == "menu")
	b._on_action("skill")
	check("the skill list opens", b.state == "list")
	var sid: String = Rules.skills_of(finn)[0]
	b._on_picked(sid)
	check("only skill range remains", b.board._hl.skill.visible and not b.board._hl.attack.visible and not b.board._hl.both.visible)
	check("the skill asks for a target", b.state == "target" and b._aims.has(target.cell()))
	b._click(target.cell())
	await until(func() -> bool: return b.state == "confirm")
	b.hud.confirmed.emit(true)
	check("the spell is cast and costs mana", await until(func() -> bool: return b.state == "idle") and finn.mp < mp0)

	print("item")
	var eli: Unit = b.f.by_id("elinor")
	eli.hp = 5
	var n0 := int(Save.bag.get("potion", 0))
	b._click(eli.cell())
	b._click(eli.cell())
	await until(func() -> bool: return b.state == "menu")
	b._on_action("item")
	b._on_picked("potion")
	check("the item asks who to use it on", b.state == "target" and b._aims.has(eli.cell()))
	b._click(eli.cell())
	check("the potion heals and is used up", await until(func() -> bool: return b.state == "idle") and eli.hp > 5 and int(Save.bag.get("potion", 0)) == n0 - 1)

	print("level up and promotion")
	var sera: Unit = b.f.by_id("sera")
	var lv0 := sera.lv
	answer_soon(b.hud._answer, 0, 3.0)
	await b._gain(sera, 100)
	check("100 experience is one level", sera.lv == lv0 + 1)
	while sera.lv < 6:
		Rules.level_up(sera, b.rng)
	answer_soon(b.hud._answer, 1, 3.0)     # branch B
	answer_soon(b.hud._answer, 0, 9.0)     # close the level-up card
	await b._gain(sera, 100)
	check("level 7 promotes along the chosen branch", sera.tier == 1 and sera.path == "b")

	while sera.lv < 12:
		Rules.level_up(sera, b.rng)
	check("no second choice before its level", not Rules.pending(sera))
	answer_soon(b.hud._answer, 0, 3.0)     # then the first of branch B's two
	answer_soon(b.hud._answer, 0, 9.0)
	await b._gain(sera, 100)
	check("level 13 promotes again", sera.tier == 2 and sera.path == "ba" and Rules.class_title(sera) == DB.paths["archer"]["ba"]["name"])
	_every_path()

	print("end of turn")
	var t0 := b.turn
	b.state = "idle"
	b._end_player_turn()
	check("the enemy moves and a new turn begins", await until(func() -> bool: return b.turn == t0 + 1 and b.state == "idle" or b.result != "", 90.0))
	print("ORDERS DONE fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)

## All 32 ways through the tree: each gives its name, a new outfit, skills and the MP to use them.
func _every_path() -> void:
	var bad := []
	var names := {}
	for id in DB.heroes:
		for way in ["aa", "ab", "ba", "bb"]:
			var u := Rules.unit_from_hero(Rules.new_hero(id))
			var rng := RandomNumberGenerator.new()
			var guard := 0
			while (u.lv < 16 or Rules.pending(u)) and guard < 40:
				guard += 1
				var res := Rules.no_gains() if Rules.pending(u) else Rules.level_up(u, rng)
				while Rules.pending(u):
					Rules.choose_path(u, way[u.path.length()], res)
				for s in Rules.skills_of(u):
					if int(DB.skills[s]["mp"]) > u.mmp:
						bad.append("%s %s cannot afford %s at %d (%d MP)" % [id, u.path, s, u.lv, u.mmp])
			if u.path != way or Rules.skills_of(u).size() < 5:
				bad.append("%s %s: path %s, %d skills" % [id, way, u.path, Rules.skills_of(u).size()])
			names[Rules.class_title(u)] = true
	for x in bad.slice(0, 12):
		print("   ", x)
	check("every hero can walk all four ways, with skills they can afford", bad.is_empty() and names.size() == 32)
