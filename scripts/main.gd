extends Node
## The whole game in order: title, prologue, then battle and camp by turns, and the ending.

var _screen: Node
var auto := false     # --auto: the whole game plays itself without waiting (a test of the flow)
var _tries := 0

func _ready() -> void:
	auto = "--auto" in OS.get_cmdline_user_args()
	Device.apply(get_window())
	if auto:
		Sfx.mute = true
		_title_chosen("new")
	else:
		title()

func _swap(n: Node) -> void:
	if _screen:
		_screen.queue_free()
	_screen = n
	add_child(n)

## A dark screen while a battlefield is built: phones take a few seconds over it.
func _loading() -> void:
	if auto:
		return
	if _screen:
		_screen.queue_free()
	var layer := CanvasLayer.new()
	var stage: Dictionary = DB.stages[Save.stage]
	var bg := ColorRect.new()
	bg.color = Color(Hud.PANEL, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	Hud.vignette(layer)
	var col := VBoxContainer.new()
	Hud.pin(col, Control.PRESET_CENTER, 0, 0)
	col.add_theme_constant_override("separation", 14)
	layer.add_child(col)
	col.add_child(Hud.Insignia.new("crown", 62))
	for row in [[stage.get("chapter", ""), 21, Hud.GOLD], [stage.get("title", ""), 42, Hud.INK], ["行军中……", 17, Hud.DIM]]:
		var label := Label.new()
		label.text = row[0]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", row[1])
		label.add_theme_color_override("font_color", row[2])
		col.add_child(label)
	var route := HBoxContainer.new()
	route.alignment = BoxContainer.ALIGNMENT_CENTER
	route.add_theme_constant_override("separation", 8)
	col.add_child(route)
	for i in DB.stages.size():
		var step := ColorRect.new()
		step.custom_minimum_size = Vector2(32, 3)
		step.color = Hud.GOLD if i <= Save.stage else Color("344157")
		route.add_child(step)
	_screen = layer
	add_child(layer)
	for i in 3:
		await get_tree().process_frame

func title() -> void:
	if auto:
		for id in Save.party: print("  %s lv%d path=%s" % [id, Save.party[id]["lv"], Save.party[id].get("path", "")])
		print("FLOW DONE ending=%s party=%d gold=%d" % [Save.flags.get("ending", ""), Save.party.size(), Save.gold])
		get_tree().quit()
		return
	var t := Title.new()
	_swap(t)
	t.chosen.connect(_title_chosen)

func _title_chosen(what: String) -> void:
	if what == "new":
		Save.new_game()
		Save.store()
		prologue()
	elif Save.restore():
		if Save.stage >= DB.stages.size():
			ending()
		elif Save.stage > 0:
			camp()
		else:
			battle()
	else:
		title()

func prologue() -> void:
	var s := Story.new()
	s.hud.quiet = auto
	_swap(s)
	await s.tell("title", "night", DB.story.get("prologue", []))
	battle()

func battle() -> void:
	if Save.stage >= DB.stages.size():
		ending()
		return
	Save.store()
	await _loading()
	var b := Battle.new()
	_swap(b)
	b.finished.connect(_battle_done.bind(b))
	b.salt = _tries
	b.start(DB.stages[Save.stage], auto)

func _battle_done(how: String, b: Battle) -> void:
	var st: Dictionary = b.stage
	if auto:
		print("FLOW stage %d %s turn %d" % [Save.stage + 1, how, b.turn])
		_tries += 1
		if how != "win" and _tries >= 8:
			how = "win"   # do not let one hard stage stop the test of what follows
	if how == "win":
		_tries = 0
		var rw: Dictionary = st.get("reward", {})
		var got := "[center]获得 [color=#e2bd6a]%d[/color] 银币" % int(rw.get("gold", 0))
		Save.gold += int(rw.get("gold", 0))
		var names := []
		for it in rw.get("items", []):
			Save.give(it)
			names.append(str(DB.items[it]["name"]))
		if not names.is_empty():
			got += "\n获得 " + "、".join(names)
		got += "\n\n[color=#b3a78e]全员的伤势在营地里养好了。[/color][/center]"
		if not (st.get("shop", []) as Array).is_empty():
			Save.shop = st["shop"]
		Save.stage += 1
		Save.store()
		Sfx.play("coin")
		await b.hud.modal("%s　完" % st.get("chapter", ""), got, ["继续"])
		if Save.stage >= DB.stages.size():
			ending()
		else:
			camp()
	else:
		Save.restore()
		var i := await b.hud.modal("败　北", "[center]%s倒下了。\n\n[color=#b3a78e]重整旗鼓，再来一次。[/color][/center]" % DB.heroes[Save.order[0]]["name"], ["重试", "回营地" if Save.stage > 0 else "回标题"])
		if i == 0:
			battle()
		elif Save.stage > 0:
			camp()
		else:
			title()

func camp() -> void:
	var c := Camp.new()
	_swap(c)
	c.leave.connect(_camp_left)
	c.settle_paths(auto)
	if auto:
		c.auto_shop()
		c.leave.emit.call_deferred("battle")

func _camp_left(where: String) -> void:
	Save.store()
	if where == "battle":
		battle()
	else:
		title()

func ending() -> void:
	var s := Story.new()
	s.hud.quiet = auto
	_swap(s)
	var story: Dictionary = DB.story
	var which := str(Save.flags.get("ending", ""))
	if which == "":
		var ch: Dictionary = story["choice"]
		var labels := []
		for o in ch["options"]:
			labels.append(str(o["label"]))
		s.stage("hall", "hall")
		var i := await s.hud.modal("灰冠", "[center]%s[/center]" % ch["prompt"], labels, 560.0)
		which = str(ch["options"][i]["id"])
		Save.flags["ending"] = which
		Save.store()
	var e: Dictionary = story["endings"][which]
	await s.tell("title", "day" if which == "break" else "dusk", e["lines"])
	await s.epilogue(str(e["title"]), e.get("epilogue", []))
	title()
