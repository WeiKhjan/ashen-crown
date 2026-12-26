extends Node3D
## One figure per class through Looks.build: heroes first, then the duke's army and the bosses.
## tools/shot.sh res://tests/lineup.tscn -- --out=/path.png
##   --turn=deg       turn every figure            --set=heroes|foes|tiers|guns  which row(s)
##   --only=a,b       figures by index             --zoom=n   move the camera in
##   --anim=Clip --seek=t   freeze a clip          --cls=squire  one class, every tier and branch
##   --y=h --pitch=h  camera target / eye height    --weapon=kind  put this in every hand
##   --bench=1        time 30 figures                --battle=1   from the battle camera's distance and pitch
##   --anims=A,B,..   one clip per figure, frozen at its impact   --weapons=a,b,..  one weapon per figure

const WEAPON_OF := {"sword": "sword", "lance": "lance", "axe": "axe", "bow": "bow", "mage": "staff", "cleric": "mace", "dagger": "dagger", "ash": "sword"}

var args := {}

func _entry(cls: String, tier: int, path: String, team: String, extra := {}, weapon := "") -> Dictionary:
	var classes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/classes.json"))
	if weapon == "":
		weapon = WEAPON_OF[classes[cls]["type"]]
	weapon = args.get("weapon", weapon)
	return Looks.build(cls, tier, path, team, extra, weapon)

func _rows() -> Array:
	var heroes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/heroes.json"))
	var npcs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/npcs.json"))
	var kit := {"elinor": "staff"}
	var front := []
	for id in heroes:
		var h: Dictionary = heroes[id]
		front.append(_entry(h["cls"], int(args.get("tier", "0")), args.get("path", "a"), "player", h.get("look", {}), kit.get(id, "")))
	var foes := []
	for c in ["bandit", "soldier", "pikeman", "bowman", "ironclad", "warlock", "ashen"]:
		foes.append(_entry(c, int(args.get("tier", "0")), "a", "enemy"))
	foes.append(_entry("soldier", 0, "a", "ally"))
	foes.append(_entry("warlord", 0, "a", "enemy", npcs["roderick"]["look"]))
	foes.append(_entry("warlord", 0, "a", "enemy", npcs["morgan"]["look"]))
	if args.has("cls"):
		var c: String = args["cls"]
		var look := {}
		for id in heroes:
			if heroes[id]["cls"] == c:
				look = heroes[id]["look"]
		var out := []
		out.append(_entry(c, 0, "", args.get("team", "player"), look))
		for p in ["a", "aa", "ab", "b", "ba", "bb"]:
			out.append(_entry(c, p.length(), p, args.get("team", "player"), look))
		return [out]
	match args.get("set", "all"):
		"heroes":
			return [front]
		"foes":
			return [foes]
		"npcs":
			var folk := []
			for id in npcs:
				var cls: String = {"volk": "bandit", "hagen": "soldier", "cyrus": "warlock", "roderick": "warlord", "morgan": "warlord", "villager": "rogue", "abbess": "cleric"}.get(id, "soldier")
				folk.append(_entry(cls, 0, "a", "enemy" if id not in ["villager", "abbess"] else "ally", npcs[id]["look"]))
			return [folk]
	return [front, foes]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_stage()
	var turn := float(args.get("turn", "0"))
	var rows := _rows()
	if args.has("only"):
		var picked := []
		var all := []
		for r in rows:
			all.append_array(r)
		for i in str(args["only"]).split(","):
			picked.append(all[int(i)])
		rows = [picked]
	var t0 := Time.get_ticks_usec()
	Chibi.library()
	print("CLIPS %.0f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	if args.has("bench"):
		_bench(rows)
	for r in rows.size():
		for i in rows[r].size():
			var look: Dictionary = rows[r][i]
			if args.has("weapons"):
				var held := str(args["weapons"]).split(",")
				look["weapon"] = held[i % held.size()]
			var c := Chibi.create(look)
			add_child(c)
			var n: int = rows[r].size()
			c.position = Vector3((i - (n - 1) * 0.5) * 1.2, 0, -1.9 * r if rows.size() > 1 else 0.0)
			c.rotation.y = deg_to_rad(turn)
			var ap: AnimationPlayer = c.find_child("AnimationPlayer", true, false)
			var clip: String = args.get("anim", "Idle")
			if args.has("anims"):
				var clips := str(args["anims"]).split(",")
				clip = clips[i % clips.size()]
			ap.play(clip)
			ap.seek(float(args.get("seek", Chibi.IMPACT.get(clip, 0.4))), true)
			if not args.has("live"):
				ap.speed_scale = 0.0
	var cam := Camera3D.new()
	cam.fov = 30
	add_child(cam)
	if args.has("battle"):
		var tilt := deg_to_rad(50.0)
		cam.look_at_from_position(Vector3(0, sin(tilt), cos(tilt)) * 20.0 + Vector3(0, 0.5, -0.9), Vector3(0, 0.5, -0.9))
		await _snap()
		return
	var zoom := float(args.get("zoom", "1"))
	var aim := Vector3(0, float(args.get("y", "0.65")), -0.9 if rows.size() > 1 else 0.0)
	var high := float(args.get("pitch", "3.4" if rows.size() > 1 else "1.6"))
	cam.look_at_from_position(Vector3(0, high if not args.has("zoom") else high / zoom + aim.y * (1.0 - 1.0 / zoom), aim.z + 12.0 / zoom), aim)
	await _snap()

func _snap() -> void:
	for i in 14:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(args.get("out", "user://lineup.png"))
	print("LINEUP DONE")
	get_tree().quit()

func _bench(rows: Array) -> void:
	var t0 := Time.get_ticks_usec()
	var made := []
	var all := []
	for r in rows:
		all.append_array(r)
	for i in 30:
		var one := Time.get_ticks_usec()
		made.append(Chibi.create(all[i % all.size()]))
		print("  #%d %.1f ms" % [i, (Time.get_ticks_usec() - one) / 1000.0])
	print("BENCH 30 figures, %d looks: %.0f ms" % [all.size(), (Time.get_ticks_usec() - t0) / 1000.0])
	for c in made:
		c.free()

func _stage() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var ps := ProceduralSkyMaterial.new()
	ps.sky_top_color = Color("5f7fa8")
	ps.sky_horizon_color = Color("c6cfd6")
	ps.ground_horizon_color = Color("a8a290")
	ps.ground_bottom_color = Color("4a4a3a")
	sky.sky_material = ps
	e.sky = sky
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.9
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.ssao_enabled = true
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_energy = 1.3
	sun.light_color = Color("fff1dc")
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("5e6a48")
	gm.roughness = 1.0
	ground.material_override = gm
	add_child(ground)
