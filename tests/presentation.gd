extends Node3D
## Run with --headless --fixed-fps 60. Exercise effects skipped by campaign autoplay.
var failures := 0

func check(ok: bool, description: String) -> void:
	if not ok:
		push_error(description)
		failures += 1

func _ready() -> void:
	Save.new_game()
	Sfx.mute = true
	var board := Board.new()
	add_child(board)
	board.f = Field.new()
	board.f.setup(["GGH", "GGH", "GGC"])
	var hero := Rules.unit_from_hero(Save.party["rayne"])
	var actor := Actor.new()
	add_child(actor)
	actor.setup(hero, board.cell_pos(Vector2i.ZERO))
	var cells := [Vector2i.ZERO, Vector2i.RIGHT, Vector2i(2, 0), Vector2i(2, 1), Vector2i(2, 2)]
	board.route(cells)
	check(board._hl.route.visible and board._hl.route.mesh != null, "Missing route geometry")
	board.route([])
	check(not board._hl.route.visible, "Stale movement preview")
	var path := cells.slice(1).map(board.cell_pos)
	var old := actor.position
	var high := 0.0
	var frames := 0
	actor.walk(path, board)
	while frames < 240 and actor.ap.current_animation == "Jog_Fwd":
		await get_tree().process_frame
		var p := actor.position
		check(is_equal_approx(p.y, board.height(p.x, p.z)), "Lost ground contact")
		check(p.distance_to(old) < 0.16, "Discontinuous movement %d %s -> %s" % [frames, old, p])
		high = maxf(high, p.y)
		old = p
		frames += 1
	check(frames > 10 and frames < 240 and high >= 0.69, "Failed to traverse hill")
	check(actor.position.is_equal_approx(path[-1]), "Did not arrive at exact cell center")
	check(actor.ap.current_animation == "Sword_Idle", "Gait never settled")
	for sid in Actor.GESTURES:
		var timing := actor.skill(sid, DB.skills[sid].kind == "phys")
		check(timing[0] > 0 and timing[0] < timing[1], "Invalid release frame " + sid)
		check(actor.ap.current_animation == Actor.GESTURES[sid][0], "Missing clip " + sid)
	var effects := Node3D.new()
	add_child(effects)
	var seen := {}
	for skill in DB.skills.values():
		var kind := str(skill.fx)
		if seen.has(kind):
			continue
		seen[kind] = true
		check(Fx.SPELL.has(kind), "Unknown effect " + kind)
		var target := Vector3(3, 0, 2)
		Fx.charge(effects, kind, Vector3.ZERO, 0.4, skill.kind != "phys")
		var travel := Fx.spell(effects, kind, Vector3.ZERO, [target], actor.release_point())
		check(travel >= 0 and travel < 1, "Unexpected impact time " + kind)
		var count := effects.get_child_count()
		Fx.impact(effects, kind, target, Vector3.ZERO)
		check(effects.get_child_count() > count, "Missing impact " + kind)
		await get_tree().process_frame
	await get_tree().create_timer(1.65).timeout
	check(effects.get_child_count() == 0, "Effects leaked beyond their lifetime")
	print("PRESENTATION DONE frames=%d effects=%d fails=%d" % [frames, seen.size(), failures])
	get_tree().quit(1 if failures else 0)
