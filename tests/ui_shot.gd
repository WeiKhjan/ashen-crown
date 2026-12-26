extends Node
## Screenshots of the screens around the battles.
## tools/shot.sh res://tests/ui_shot.tscn -- --out=/dir --what=title|camp|story|dialog

var args := {"out": "/tmp", "what": "title"}

func _snap(nm: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [args["out"], nm])
	print("SHOT ", nm)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	Sfx.mute = true
	Device.apply(get_window())
	Save.new_game()
	for id in ["gareth", "elinor", "sera", "bruno"]:
		Save.add_hero(id)
	Save.stage = 3
	Save.gold = 1200
	Save.shop = DB.stages[2]["shop"]
	Save.give("ironSword")
	Save.give("potion", 2)
	for what in str(args["what"]).split(","):
		var n: Node
		match what:
			"title":
				n = Title.new()
				add_child(n)
			"kit", "camp":
				if what == "kit":
					Save.party["rayne"].merge({"weapon": "dawnBlade", "armor": "plateArmor", "helmet": "royalHelm", "boots": "steelBoots", "acc": "powerBand"}, true)
				n = Camp.new()
				add_child(n)
			"knight", "mage", "ranger":
				var hero: String = {"knight": "rayne", "mage": "elinor", "ranger": "sera"}[what]
				var outfit: Array = {
					"knight": ["windSabre", "obsidianPlate", "obsidianHelm", "steelBoots"],
					"mage": ["moonStaff", "tideRobe", "starHat", "windBoots"],
					"ranger": ["falconBow", "rangerMantle", "falconCap", "trailBoots"]
				}[what]
				for i in 4:
					Save.party[hero][["weapon", "armor", "helmet", "boots"][i]] = outfit[i]
				n = Camp.new()
				add_child(n)
				(n as Camp)._who = hero
				(n as Camp)._refresh()
			"preview":
				Save.party["rayne"].merge({"weapon": "steelSword", "armor": "wolfCoat", "helmet": "windCirclet", "boots": "windBoots"}, true)
				n = Camp.new()
				add_child(n)
				(n as Camp)._tab = "shop"
				(n as Camp)._try_on("windSabre")
			"shop":
				n = Camp.new()
				add_child(n)
				(n as Camp)._tab = "shop"
				(n as Camp)._refresh()
			"icon":
				# The lord's face on a dark ground, saved as the project icon.
				var hud := Hud.new()
				add_child(hud)
				hud.bare()
				n = hud
				var tex := hud.face("rayne")
				await get_tree().create_timer(1.5).timeout
				var img := tex.get_image()
				var out := Image.create(256, 256, false, Image.FORMAT_RGBA8)
				out.fill(Color("241d18"))
				out.blend_rect(img, Rect2i(0, 0, 256, 256), Vector2i.ZERO)
				out.save_png("%s/icon.png" % args["out"])
			"path", "tree", "level":
				var h := Hud.new()
				n = h
				add_child(h)
				h.bare()
				var hero := str(args.get("hero", "rayne"))
				var u := Rules.unit_from_hero(Rules.new_hero(hero, 7))
				if what == "level":
					u = Rules.unit_from_hero(Rules.new_hero(hero, 6))
					var rng := RandomNumberGenerator.new()
					rng.seed = 5
					var res := Rules.level_up(u, rng)
					if Rules.pending(u):
						Rules.choose_path(u, "a", res)
					h.level_up(u, res)
				elif what == "tree":
					u.path = "b"
					h.show_tree(u)
				else:
					h.choose_path(u)
			"epilogue":
				n = Story.new()
				add_child(n)
				for id in DB.heroes:
					Save.add_hero(id)
				(n as Story).stage("title", "day")
				(n as Story).epilogue("", DB.story["endings"]["crown"]["epilogue"])
			"story":
				n = Story.new()
				add_child(n)
				(n as Story).tell("title", "night", DB.story["prologue"])
		await get_tree().create_timer(2.0).timeout
		await _snap("ui_" + what)
		if what in ["path", "tree", "level"]:
			(n as Hud)._answer.emit(0)
		n.queue_free()
		await get_tree().process_frame
	get_tree().quit()
