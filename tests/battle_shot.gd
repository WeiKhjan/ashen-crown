extends Node
## Screenshots of a battle. tools/shot.sh res://tests/battle_shot.tscn -- --stage=1 --out=/dir
##   --do=idle|select|ranges|move|attack|skill|level|dialog   --spell=skill_id   --lv=n (extra hero levels)   --zoom=d

var args := {"stage": "1", "out": "/tmp", "do": "idle", "lv": "0", "zoom": "0"}

func _snap(nm: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "%s/%s.png" % [args["out"], nm]
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", path)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	Device.apply(get_window())
	for st in str(args["stage"]).split(","):
		await _one(int(st) - 1)
	get_tree().quit()

func _one(n: int) -> void:
	Save.new_game()
	Sfx.mute = true
	for i in n:
		for id in DB.stages[i].get("join", []):
			Save.add_hero(id)
	for id in Save.party:
		var u := Rules.unit_from_hero(Save.party[id])
		var rng := RandomNumberGenerator.new()
		for k in int(args["lv"]):
			Rules.level_up(u, rng)
		while Rules.pending(u):
			Rules.choose_path(u, "a" if rng.randf() < 0.5 else "b", Rules.no_gains())
		Save.party[id] = Rules.hero_record(u)
	var b := Battle.new()
	b.no_story = args["do"] != "dialog"
	add_child(b)
	b.start(DB.stages[n])
	var tag := "s%d_%s" % [n + 1, args["do"]]
	if args["do"] == "dialog":
		await get_tree().create_timer(2.5).timeout
		await _snap(tag)
		b.queue_free()
		return
	while b.state != "idle":
		if b.hud._modal:   # someone who joins here is choosing a promotion
			b.hud._answer.emit(0)
		await get_tree().process_frame
	if float(args["zoom"]) > 0.0:
		b.cam.look(b.cam.target, float(args["zoom"]))
	await get_tree().create_timer(1.0).timeout
	var heroes := b.f.team("player")
	var foes := b.f.team("enemy")
	match args["do"]:
		"idle":
			await _snap(tag)
		"select":
			b._select(heroes[0])
			b._point(heroes[0].cell() + Vector2i(2, 0))
			await get_tree().create_timer(0.5).timeout
			await _snap(tag)
		"ranges":
			# A chapter-one cleric with Smite, two enemies at different ranges.
			var u: Unit = b.f.by_id("elinor")
			u.lv = 4
			for pair in [[u, 6, 4], [foes[0], 7, 4], [foes[1], 8, 3]]:
				var fighter: Unit = pair[0]
				fighter.x = pair[1]
				fighter.y = pair[2]
				fighter.actor.position = b.board.stand_pos(fighter.cell())
			b.cam.look(u.actor.position, 18.0, true)
			b._select(u)
			await get_tree().create_timer(0.4).timeout
			await _snap(tag + "_move")
			b._click(u.cell())
			await get_tree().create_timer(0.4).timeout
			await _snap(tag + "_menu")
			b._on_action("attack")
			await get_tree().create_timer(0.4).timeout
			await _snap(tag + "_attack")
		"level":
			var u: Unit = heroes[0]
			b.state = "busy"
			b.hud.show_end(false)
			b._gain(u, 100)
			await get_tree().create_timer(0.45).timeout
			await _snap(tag + "_effect")
			while not b.hud._modal:
				await get_tree().process_frame
			await get_tree().create_timer(0.8).timeout
			await _snap(tag + "_card")
			b.hud._answer.emit(0)
		"move":
			b._select(heroes[0])
			var to: Vector2i = heroes[0].cell()
			for c in b._reach:
				if b._reach[c].stop and Field.dist(heroes[0].cell(), c) > Field.dist(heroes[0].cell(), to):
					to = c
			b._point(to)
			await get_tree().create_timer(0.42).timeout
			await _snap(tag + "_route")
			b._move_sel(to)
			var i := 0
			while b.state == "busy":
				await get_tree().create_timer(0.2).timeout
				await _snap("%s_%d" % [tag, i])
				i += 1
			await get_tree().create_timer(0.45).timeout
			await _snap(tag + "_menu")
		"menu":
			# Every stage of giving an order, as the player sees it.
			var u: Unit = heroes[-1]
			b._click(u.cell())
			await get_tree().create_timer(0.4).timeout
			await _snap(tag + "_move")
			b._click(u.cell())
			await get_tree().create_timer(0.4).timeout
			await _snap(tag + "_menu")
			b._on_action("skill")
			await get_tree().create_timer(0.4).timeout
			await _snap(tag + "_list")
			b._on_picked("")
			b._on_action("wait")
			while b.state != "idle":
				await get_tree().process_frame
			var a: Unit = heroes[0]
			foes[0].x = a.x + 1
			foes[0].y = a.y
			for o in b.f.alive():
				if o != foes[0] and o.cell() == foes[0].cell():
					o.x = -9
			(foes[0].actor as Actor).position = b.board.stand_pos(foes[0].cell())
			b._click(a.cell())
			b._click(a.cell())
			await get_tree().create_timer(0.4).timeout
			b._on_action("attack")
			b._click(foes[0].cell())
			await get_tree().create_timer(0.4).timeout
			await _snap(tag + "_forecast")
			b.hud.confirmed.emit(false)
		"attack", "skill":
			var a: Unit = heroes[0]
			var d: Unit = foes[0]
			# Stand the two side by side in the middle of the party's ground.
			d.x = a.x + 1
			d.y = a.y
			(d.actor as Actor).position = b.board.stand_pos(d.cell())
			b.state = "busy"
			b.hud.show_end(false)
			if args["do"] == "attack":
				_perform(b, a, d)
			else:
				var caster: Unit = heroes[0]
				for h in heroes:
					if Rules.type_of(h) == "mage":
						caster = h
				var sk := Rules.skills_of(caster)
				var sid := str(args.get("spell", sk[-1] if not sk.is_empty() else "powerStrike"))
				if not DB.skills.has(sid):
					push_error("Unknown skill " + sid)
					get_tree().quit(1)
					return
				for h in heroes:
					if sid in Rules.skills_of(h) or (DB.skills[sid].fx == "knife" and Rules.weapon_kind(h) == "dagger"):
						caster = h
						break
				d.x = caster.x + clampi(int(DB.skills[sid].range[1]), 1, 2)
				d.y = caster.y
				(d.actor as Actor).position = b.board.stand_pos(d.cell())
				_perform(b, caster, d, sid)
			for i in 6:
				await get_tree().create_timer(0.22).timeout
				await _snap("%s_%d" % [tag, i])
			# Finish counterattacks and falls before disposing their scene.
			while b.state == "busy":
				if b.hud._modal:
					b.hud._answer.emit(0)
				await get_tree().process_frame
	b.queue_free()
	await get_tree().process_frame

func _perform(b: Battle, a: Unit, d: Unit, sid := "") -> void:
	if sid.is_empty():
		await b._attack(a, d)
	else:
		var self_target := Field.helps(DB.skills[sid]) or int(DB.skills[sid].range[1]) == 0
		await b._cast(a, sid, a.cell() if self_target else d.cell())
	b.state = "idle"
