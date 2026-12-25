extends Node
## Plays every stage with the AI on both sides, with no waiting.
## godot --headless --path . res://tests/autoplay.tscn -- [--stage=n] [--runs=n]

func _ready() -> void:
	var only := -1
	var runs := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--stage="):
			only = int(a.split("=")[1]) - 1
		if a.begins_with("--runs="):
			runs = int(a.split("=")[1])
	var bad := 0
	for r in runs:
		Save.new_game()
		Sfx.mute = true
		for i in DB.stages.size():
			if only >= 0 and i != only:
				# Still let the heroes of skipped stages join, at a fair level.
				for id in DB.stages[i].get("join", []):
					Save.add_hero(id)
				continue
			var st: Dictionary = DB.stages[i]
			var b: Battle
			var t0 := Time.get_ticks_msec()
			var tries := 0
			var kept := JSON.stringify([Save.party, Save.order, Save.bag])
			while true:
				b = Battle.new()
				b.salt = tries * 13 + r * 101
				add_child(b)
				b.start(st, true)
				var guard := 0
				while b.result == "" and guard < 2000:
					await get_tree().process_frame
					guard += 1
				tries += 1
				if b.result == "win" or tries >= 5:
					break
				var back: Array = JSON.parse_string(kept)
				Save.party = back[0]
				Save.order = back[1]
				Save.bag = back[2]
				b.queue_free()
				await get_tree().process_frame
			var down := []
			for u in b.f.units:
				if u.hero and u.hp <= 0:
					down.append(u.id.left(3))
			var left := b.f.team("enemy").size()
			var lv := []
			for id in Save.order:
				lv.append("%s%d" % [id.left(3), int(Save.party[id]["lv"])])
			print("STAGE %02d %-8s try %d turn %2d  %s  %d ms  party %s  down %s foes left %d" % [i + 1, b.result if b.result != "" else "HUNG", tries, b.turn, str(b.stats), Time.get_ticks_msec() - t0, " ".join(lv), ",".join(down), left])
			if b.result != "win":
				bad += 1
			var rw: Dictionary = st.get("reward", {})
			Save.gold += int(rw.get("gold", 0))
			for it in rw.get("items", []):
				Save.give(it)
			b.queue_free()
			await get_tree().process_frame
	print("AUTOPLAY DONE bad=%d" % bad)
	get_tree().quit(1 if bad > 0 else 0)
