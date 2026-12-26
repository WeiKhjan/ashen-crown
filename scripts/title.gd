class_name Title
extends Node3D
## The title screen.

signal chosen(what: String)

func _ready() -> void:
	var back := Backdrop.new()
	add_child(back)
	back.setup("title", "dusk")
	back.radius = 10.5
	back.height = 3.0
	var c := back.board.center()
	var cast := [["rayne", Vector2(1.3, 2.4), 0.1], ["elinor", Vector2(2.7, 3.0), -0.3], ["gareth", Vector2(0.0, 1.6), 0.4]]
	for row in cast:
		var h: Dictionary = DB.heroes[row[0]]
		var kind := str(DB.items.get(h.get("weapon", ""), {}).get("kind", ""))
		back.add_figure(Looks.build(str(h["cls"]), 0, "a", "player", h.get("look", {}), kind), Vector2(c.x, c.z) + row[1], row[2])
	Sfx.music("title")
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.theme = Hud.make_theme()
	layer.add_child(root)
	Device.fit(root)
	get_viewport().size_changed.connect(func() -> void: Device.fit(root))
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.18)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.offset_left = -200
	shade.offset_top = -200
	shade.offset_right = 200
	shade.offset_bottom = 200
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.position = Vector2(90, 0)
	col.add_theme_constant_override("separation", 12)
	root.add_child(col)
	var name := Label.new()
	name.text = str(DB.story.get("title", "灰冠纪"))
	name.add_theme_font_size_override("font_size", 92)
	name.add_theme_color_override("font_color", Color("f1dca6"))
	name.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03))
	name.add_theme_constant_override("outline_size", 14)
	col.add_child(name)
	var sub := Label.new()
	sub.text = "%s　·　战棋物语" % DB.story.get("subtitle", "")
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_color_override("font_color", Color("d8c8a0"))
	sub.add_theme_color_override("font_outline_color", Color.BLACK)
	sub.add_theme_constant_override("outline_size", 6)
	col.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 28)
	col.add_child(gap)
	if Save.has_save():
		var b := Hud.button("继续旅程", 240)
		b.pressed.connect(func() -> void: chosen.emit("continue"))
		col.add_child(b)
	var nb := Hud.button("新的旅程", 240)
	nb.pressed.connect(func() -> void: chosen.emit("new"))
	col.add_child(nb)
	var easy := Hud.button("", 240)
	var show := func() -> void: easy.text = "难度：" + ("轻松" if Save.opts.get("easy", false) else "标准")
	show.call()
	easy.pressed.connect(func() -> void:
		Save.opts["easy"] = not Save.opts.get("easy", false)
		show.call())
	col.add_child(easy)
	if not OS.has_feature("web") and not OS.has_feature("ios"):
		var q := Hud.button("离开", 240)
		q.pressed.connect(func() -> void: get_tree().quit())
		col.add_child(q)
	var note := Label.new()
	note.text = "原创作品　·　Godot 4　·　素材见 CREDITS.md"
	Hud.pin(note, Control.PRESET_BOTTOM_RIGHT, -16, -10)
	note.add_theme_font_size_override("font_size", 14)
	note.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	root.add_child(note)
