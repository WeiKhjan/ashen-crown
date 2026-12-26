class_name Title
extends Node3D
## The title screen.

signal chosen(what: String)

func _ready() -> void:
	var back := Backdrop.new()
	add_child(back)
	back.setup("title", "dusk")
	back.radius = 7.65
	back.height = 0.91
	back.sway = 0.045
	var c := back.board.center()
	back.focus = c + Vector3(0, 0.88, 1.2)
	var cast := [["rayne", Vector2(1.04, 3.38), 0.34], ["elinor", Vector2(2.28, 2.75), -0.58], ["gareth", Vector2(0.03, 2.44), -0.08]]
	back.fill_light(c + Vector3(1, 2.6, 5.6), 2.25)
	for row in cast:
		var h: Dictionary = DB.heroes[row[0]]
		var kind := str(DB.items.get(h.get("weapon", ""), {}).get("kind", ""))
		back.add_figure(Looks.build(str(h["cls"]), 0, "a", "player", h.get("look", {}), kind), Vector2(c.x, c.z) + row[1], row[2])
	Sfx.music("title")
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.theme = Hud.make_theme()
	var shade := ColorRect.new()
	var wash := ShaderMaterial.new()
	wash.shader = preload("res://shaders/frontispiece.gdshader")
	shade.material = wash
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(shade)
	layer.add_child(root)
	Device.fit(root)
	get_viewport().size_changed.connect(func() -> void: Device.fit(root))
	var col := VBoxContainer.new()
	Hud.pin(col, Control.PRESET_CENTER_LEFT, 30 if Device.phone() else 82, -4)
	col.custom_minimum_size.x = 282 if Device.phone() else 320
	col.add_theme_constant_override("separation", 10)
	root.add_child(col)
	col.add_child(Hud.Insignia.new("crown", 70))
	var name := Label.new()
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.text = str(DB.story.get("title", "灰冠纪"))
	name.add_theme_font_size_override("font_size", 78 if Device.phone() else 92)
	name.add_theme_color_override("font_color", Color("ffe1a4"))
	name.add_theme_color_override("font_outline_color", Color("10182a"))
	name.add_theme_constant_override("outline_size", 4)
	col.add_child(name)
	var sub := Label.new()
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.text = "  ".join(str(DB.story.get("subtitle", "")).split(""))
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", Color("d8c8a0"))
	sub.add_theme_color_override("font_outline_color", Color.BLACK)
	sub.add_theme_constant_override("outline_size", 2)
	col.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 12 if Device.phone() else 28)
	col.add_child(gap)
	var resume := Save.has_save()
	if resume:
		var b := Hud.button("继续旅程", 240)
		b.pressed.connect(func() -> void: chosen.emit("continue"))
		Hud.primary(b)
		col.add_child(b)
	var nb := Hud.button("新的旅程", 240)
	nb.pressed.connect(func() -> void: chosen.emit("new"))
	if not resume:
		Hud.primary(nb)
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
	for i in col.get_child_count():
		Hud.reveal(col.get_child(i), 0.055 * i)
	var note := Label.new()
	note.text = "原创作品　·　Godot 4　·　素材见 CREDITS.md"
	Hud.pin(note, Control.PRESET_BOTTOM_RIGHT, -16, -10)
	note.add_theme_font_size_override("font_size", 14)
	note.add_theme_color_override("font_color", Color("ddd8c9"))
	note.add_theme_color_override("font_outline_color", Hud.PANEL)
	note.add_theme_constant_override("outline_size", 3)
	root.add_child(note)
