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
			"camp":
				n = Camp.new()
				add_child(n)
			"shop":
				n = Camp.new()
				add_child(n)
				(n as Camp)._tab = "shop"
				(n as Camp)._refresh()
			"story":
				n = Story.new()
				add_child(n)
				(n as Story).tell("title", "night", DB.story["prologue"])
		await get_tree().create_timer(2.0).timeout
		await _snap("ui_" + what)
		n.queue_free()
		await get_tree().process_frame
	get_tree().quit()
