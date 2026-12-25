class_name Hud
extends CanvasLayer
## Everything drawn over the battlefield: unit card, action menu, forecast,
## banners, dialogue with live portraits, and pop-up panels.

signal action(id: String)
signal confirmed(ok: bool)
signal picked(id: String)
signal end_turn
signal _next
signal _answer(i: int)

const INK := Color("efe6d2")
const DIM := Color("b3a78e")
const GOLD := Color("e2bd6a")
const PANEL := Color(0.085, 0.075, 0.07, 0.93)
const EDGE := Color("8f7444")

var quiet := false   # tests: nothing waits for a click
var no_story := false
var root: Control
var _top: Label
var _goal: Label
var _turn: Label
var _card: PanelContainer
var _card_text: RichTextLabel
var _menu: VBoxContainer
var _list: PanelContainer
var _fore: PanelContainer
var _fore_text: RichTextLabel
var _banner: PanelContainer
var _banner_text: Label
var _dlg: Control
var _dlg_name: Label
var _dlg_text: RichTextLabel
var _dlg_face: TextureRect
var _modal: Control
var _toast: Label
var _duel: PanelContainer
var _duel_text: RichTextLabel
var _end: Button
var _tip: Label
var _head: Control
var _fast: Button
var _faces := {}
var _duel_pair: Array = []

static func box(bg := PANEL, edge := EDGE, pad := 12, radius := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 6
	return s

static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 19
	t.set_stylebox("panel", "PanelContainer", box())
	t.set_stylebox("normal", "Button", box(Color(0.16, 0.14, 0.12, 0.96), EDGE, 9, 6))
	t.set_stylebox("hover", "Button", box(Color(0.27, 0.22, 0.15, 0.98), GOLD, 9, 6))
	t.set_stylebox("pressed", "Button", box(Color(0.36, 0.28, 0.16, 1.0), GOLD, 9, 6))
	t.set_stylebox("disabled", "Button", box(Color(0.1, 0.1, 0.1, 0.8), Color(0.3, 0.28, 0.25), 9, 6))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.42, 0.38))
	t.set_color("font_color", "Label", INK)
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_constant("outline_size", "Label", 0)
	return t

## Fix a control to a corner or edge of its parent; it grows away from that point.
static func pin(c: Control, preset: int, x: float, y: float) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = x
	c.offset_right = x
	c.offset_top = y
	c.offset_bottom = y
	c.grow_horizontal = Control.GROW_DIRECTION_BEGIN if c.anchor_left > 0.9 else (Control.GROW_DIRECTION_BOTH if c.anchor_left > 0.4 else Control.GROW_DIRECTION_END)
	c.grow_vertical = Control.GROW_DIRECTION_BEGIN if c.anchor_top > 0.9 else (Control.GROW_DIRECTION_BOTH if c.anchor_top > 0.4 else Control.GROW_DIRECTION_END)

static func button(text: String, min_w := 150.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 46)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func() -> void: Sfx.play("ui"))
	return b

static func rich(min_size := Vector2(260, 0)) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.custom_minimum_size = min_size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return r

func _ready() -> void:
	layer = 5
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = make_theme()
	add_child(root)
	# Stage title and goal.
	var head := PanelContainer.new()
	_head = head
	head.position = Vector2(14, 12)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hv := VBoxContainer.new()
	_top = Label.new()
	_top.add_theme_color_override("font_color", GOLD)
	_top.add_theme_font_size_override("font_size", 21)
	_goal = Label.new()
	_goal.add_theme_font_size_override("font_size", 16)
	_turn = Label.new()
	_turn.add_theme_font_size_override("font_size", 16)
	_turn.add_theme_color_override("font_color", DIM)
	hv.add_child(_top)
	hv.add_child(_goal)
	hv.add_child(_turn)
	head.add_child(hv)
	root.add_child(head)
	_end = button("结束回合", 130)
	pin(_end, Control.PRESET_TOP_RIGHT, -16, 14)
	_end.pressed.connect(func() -> void: end_turn.emit())
	_end.visible = false
	root.add_child(_end)
	_fast = button("", 130)
	pin(_fast, Control.PRESET_TOP_RIGHT, -16, 68)
	_fast.pressed.connect(func() -> void:
		Save.opts["speed"] = 1.0 if float(Save.opts.get("speed", 1.0)) > 1.5 else 2.0
		_set_speed())
	_fast.visible = false
	root.add_child(_fast)
	_set_speed()
	# Unit card.
	_card = PanelContainer.new()
	_card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_card.position = Vector2(14, -14)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_text = rich(Vector2(360, 0))
	_card.add_child(_card_text)
	_card.visible = false
	root.add_child(_card)
	# Action menu.
	_menu = VBoxContainer.new()
	_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_menu.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	_menu.position = Vector2(-24, 0)
	_menu.add_theme_constant_override("separation", 8)
	_menu.visible = false
	root.add_child(_menu)
	_list = PanelContainer.new()
	_list.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_list.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_list.grow_vertical = Control.GROW_DIRECTION_BOTH
	_list.position = Vector2(-24, 0)
	_list.visible = false
	root.add_child(_list)
	# Forecast.
	_fore = PanelContainer.new()
	_fore.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_fore.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_fore.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_fore.position = Vector2(0, -16)
	var fv := VBoxContainer.new()
	_fore_text = rich(Vector2(440, 0))
	fv.add_child(_fore_text)
	var fh := HBoxContainer.new()
	fh.alignment = BoxContainer.ALIGNMENT_CENTER
	fh.add_theme_constant_override("separation", 16)
	var ok := button("确认", 140)
	ok.pressed.connect(func() -> void: confirmed.emit(true))
	var no := button("取消", 140)
	no.pressed.connect(func() -> void: confirmed.emit(false))
	fh.add_child(ok)
	fh.add_child(no)
	fv.add_child(fh)
	_fore.add_child(fv)
	_fore.visible = false
	root.add_child(_fore)
	# Combat strip.
	_duel = PanelContainer.new()
	_duel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_duel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_duel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_duel.position = Vector2(0, -40)
	_duel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_duel_text = rich(Vector2(700, 0))
	_duel.add_child(_duel_text)
	_duel.visible = false
	root.add_child(_duel)
	# Banner.
	_banner = PanelContainer.new()
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	_banner.add_theme_stylebox_override("panel", box(Color(0.05, 0.04, 0.04, 0.88), GOLD, 22, 4))
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_text = Label.new()
	_banner_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_text.add_theme_font_size_override("font_size", 34)
	_banner_text.add_theme_color_override("font_color", GOLD)
	_banner_text.custom_minimum_size = Vector2(520, 0)
	_banner.add_child(_banner_text)
	_banner.visible = false
	root.add_child(_banner)
	_toast = Label.new()
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.position = Vector2(0, 96)
	_toast.add_theme_font_size_override("font_size", 22)
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.modulate.a = 0.0
	root.add_child(_toast)
	_tip = Label.new()
	_tip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_tip.offset_top = -34
	_tip.offset_bottom = -8
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.add_theme_font_size_override("font_size", 15)
	_tip.add_theme_color_override("font_color", DIM)
	_tip.add_theme_color_override("font_outline_color", Color.BLACK)
	_tip.add_theme_constant_override("outline_size", 6)
	root.add_child(_tip)
	_build_dialog()

func _input(e: InputEvent) -> void:
	if _dlg and _dlg.visible and e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		_next.emit()
		get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- simple pieces
## For screens that are not a battle: no stage panel.
func bare() -> void:
	_head.visible = false

func set_stage(title: String, goal: String) -> void:
	_top.text = title
	_goal.text = "目标：" + goal

func set_turn(n: int, extra := "") -> void:
	_turn.text = "第 %d 回合%s" % [n, ("　" + extra) if extra != "" else ""]

func _set_speed() -> void:
	var v := float(Save.opts.get("speed", 1.0))
	if not quiet:
		Engine.time_scale = v
	_fast.text = "速度 ×%d" % int(v)

func show_end(on: bool) -> void:
	_end.visible = on
	_fast.visible = on or _fast.visible

func tip(s: String) -> void:
	_tip.text = s

func toast(s: String) -> void:
	if quiet:
		return
	_toast.text = s
	_toast.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.3)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.5)

static func bar(v: int, m: int, col: String, width := 12) -> String:
	var n := clampi(int(round(float(v) / maxf(m, 1) * width)), 0, width)
	if v > 0 and n == 0:
		n = 1
	return "[color=#%s]%s[/color][color=#3a342c]%s[/color]" % [col, "█".repeat(n), "█".repeat(width - n)]

func show_unit(u: Unit, f: Field) -> void:
	if u == null:
		_card.visible = false
		return
	var team_col: String = {"player": "6ab0ff", "ally": "7ade96", "enemy": "ff7a6e"}[u.team]
	var t := "[font_size=22][color=#%s]%s[/color][/font_size]　[color=#b3a78e]%s　Lv %d[/color]\n" % [team_col, u.name, Rules.class_title(u), u.lv]
	t += "生命 %s %d/%d\n" % [bar(u.hp, u.mhp, "5fd16a"), u.hp, u.mhp]
	if u.mmp > 0:
		t += "魔力 %s %d/%d\n" % [bar(u.mp, u.mmp, "5a9cf0"), u.mp, u.mmp]
	t += "[color=#b3a78e]攻[/color] %d　[color=#b3a78e]防[/color] %d　[color=#b3a78e]法[/color] %d　[color=#b3a78e]敏[/color] %d　[color=#b3a78e]移[/color] %d\n" % [Rules.atk_of(u), Rules.def_of(u), Rules.mag_of(u), Rules.spd_of(u), Rules.mov_of(u)]
	var gear := []
	for it in [u.weapon, u.armor, u.acc]:
		if it != "" and DB.items.has(it):
			gear.append(str(DB.items[it]["name"]))
	if not gear.is_empty():
		t += "[color=#b3a78e]%s[/color]\n" % "　".join(gear)
	var notes := []
	for k in u.status:
		notes.append("[color=#d9a0ff]%s[/color]" % Rules.STATUS_NAME.get(k, k))
	for b in u.buffs:
		notes.append("[color=#%s]%s%s[/color]" % ["ffd870" if int(b["amount"]) > 0 else "ff8a7a", Rules.STAT_NAME[b["stat"]], "↑" if int(b["amount"]) > 0 else "↓"])
	if u.hero and u.lv < Rules.LEVEL_CAP:
		notes.append("[color=#9ad8ff]经验 %d/100[/color]" % u.exp)
	var tr := f.terr(u.cell())
	notes.append("[color=#b3a78e]%s 防+%d%% 避+%d%%[/color]" % [tr["name"], int(tr["def"]), int(tr["avoid"])])
	t += "　".join(notes)
	_card_text.text = t
	_card.visible = true

func show_menu(items: Array) -> void:
	hide_list()
	for c in _menu.get_children():
		c.queue_free()
	for it in items:
		var b := button(str(it["label"]), 170)
		b.disabled = not it.get("on", true)
		var id := str(it["id"])
		b.pressed.connect(func() -> void: action.emit(id))
		_menu.add_child(b)
	_menu.visible = true

func hide_menu() -> void:
	_menu.visible = false

## A pick list (skills, items): rows are {id, label, sub, on}. Emits picked(id), or "" to go back.
func show_list(title: String, rows: Array) -> void:
	hide_menu()
	for c in _list.get_children():
		c.queue_free()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	var head := Label.new()
	head.text = title
	head.add_theme_color_override("font_color", GOLD)
	v.add_child(head)
	for r in rows:
		var b := button(str(r["label"]), 330)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = not r.get("on", true)
		b.tooltip_text = str(r.get("sub", ""))
		var id := str(r["id"])
		b.pressed.connect(func() -> void: picked.emit(id))
		v.add_child(b)
		if r.has("sub"):
			var s := Label.new()
			s.text = "　" + str(r["sub"])
			s.add_theme_font_size_override("font_size", 14)
			s.add_theme_color_override("font_color", DIM)
			s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			s.custom_minimum_size = Vector2(330, 0)
			v.add_child(s)
	var back := button("返回", 330)
	back.pressed.connect(func() -> void: picked.emit(""))
	v.add_child(back)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(360, minf(560.0, 80.0 + rows.size() * 76.0))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.add_child(v)
	_list.add_child(sc)
	_list.visible = true

func hide_list() -> void:
	_list.visible = false

func show_forecast(bb: String) -> void:
	_fore_text.text = bb
	_fore.visible = true
	_tip.text = ""

func hide_forecast() -> void:
	_fore.visible = false

func duel(a: Unit, d: Unit) -> void:
	_duel_pair = [a, d]
	duel_update()
	_duel.visible = not quiet

func duel_update() -> void:
	if _duel_pair.is_empty():
		return
	var a: Unit = _duel_pair[0]
	var d: Unit = _duel_pair[1]
	var col := func(u: Unit) -> String: return {"player": "6ab0ff", "ally": "7ade96", "enemy": "ff7a6e"}[u.team]
	_duel_text.text = "[center][color=#%s]%s[/color] %s %d　[color=#e2bd6a]⚔[/color]　%d %s [color=#%s]%s[/color][/center]" % [
		col.call(a), a.name, bar(a.hp, a.mhp, "5fd16a", 12), a.hp, d.hp, bar(d.hp, d.mhp, "5fd16a", 12), col.call(d), d.name]

func duel_hide() -> void:
	_duel.visible = false
	_duel_pair = []

func banner(text: String, hold := 0.9) -> void:
	if quiet:
		return
	_banner_text.text = text
	_banner.modulate.a = 0.0
	_banner.visible = true
	var tw := create_tween()
	tw.tween_property(_banner, "modulate:a", 1.0, 0.18)
	tw.tween_interval(hold)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.25)
	await tw.finished
	_banner.visible = false

# ---------------------------------------------------------------- dialogue
func _build_dialog() -> void:
	_dlg = Control.new()
	_dlg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dlg.mouse_filter = Control.MOUSE_FILTER_STOP
	_dlg.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_next.emit())
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = 60
	panel.offset_right = -60
	panel.offset_bottom = -24
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	_dlg_face = TextureRect.new()
	_dlg_face.custom_minimum_size = Vector2(150, 150)
	_dlg_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dlg_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	h.add_child(_dlg_face)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dlg_name = Label.new()
	_dlg_name.add_theme_color_override("font_color", GOLD)
	_dlg_name.add_theme_font_size_override("font_size", 23)
	v.add_child(_dlg_name)
	_dlg_text = rich(Vector2(700, 96))
	_dlg_text.add_theme_font_size_override("normal_font_size", 22)
	v.add_child(_dlg_text)
	h.add_child(v)
	panel.add_child(h)
	_dlg.add_child(panel)
	var skip := button("跳过 ▶▶", 110)
	pin(skip, Control.PRESET_TOP_RIGHT, -16, 14)
	skip.pressed.connect(func() -> void:
		_skip = true
		_next.emit())
	_dlg.add_child(skip)
	_dlg.visible = false
	root.add_child(_dlg)

var _skip := false

## A live bust of a hero or named character, rendered in its own little world.
func face(key: String) -> Texture2D:
	if _faces.has(key):
		return (_faces[key] as SubViewport).get_texture()
	var look := {}
	if DB.heroes.has(key):
		var h: Dictionary = DB.heroes[key]
		var rec: Dictionary = Save.party.get(key, {})
		var path := str(rec.get("path", "a"))
		look = Looks.build(str(h["cls"]), int(rec.get("tier", Rules.tier_for_level(str(h["cls"]), int(h["lv"])))), path if path != "" else "a", "player", h.get("look", {}), "")
	elif DB.npcs.has(key):
		var n: Dictionary = DB.npcs[key]
		look = Looks.build(str(n.get("cls", "warlord")), int(n.get("tier", 0)), "a", str(n.get("team", "enemy")), n.get("look", {}), "")
	else:
		return null
	var vp := SubViewport.new()
	vp.size = Vector2i(256, 256)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var w := WorldEnvironment.new()
	w.environment = Environment.new()
	w.environment.background_mode = Environment.BG_COLOR
	w.environment.background_color = Color(0.16, 0.14, 0.13)
	w.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	w.environment.ambient_light_color = Color("c8c0b8")
	w.environment.ambient_light_energy = 0.9
	vp.add_child(w)
	var l := DirectionalLight3D.new()
	l.rotation_degrees = Vector3(-30, -35, 0)
	l.light_energy = 1.3
	vp.add_child(l)
	var fig := Chibi.create(look)
	vp.add_child(fig)
	fig.rotation.y = 0.35
	var ap: AnimationPlayer = fig.find_child("AnimationPlayer", true, false)
	ap.play("Idle")
	var cam := Camera3D.new()
	cam.fov = 24.0
	vp.add_child(cam)
	var head := 1.18 * fig.scale.y / Chibi.SIZE
	cam.look_at_from_position(Vector3(0.1, head + 0.05, 2.5), Vector3(0, head, 0))
	add_child(vp)
	_faces[key] = vp
	return vp.get_texture()

func _drop_faces() -> void:
	for k in _faces:
		(_faces[k] as Node).queue_free()
	_faces = {}

## Lines are [speaker, text, portrait?]. Returns when the last one is dismissed.
func dialog(lines: Array) -> void:
	if quiet or no_story or lines.is_empty():
		return
	_skip = false
	_dlg.visible = true
	for ln in lines:
		if _skip:
			break
		_dlg_name.text = str(ln[0])
		_dlg_name.visible = ln[0] != "旁白"
		var tex: Texture2D = face(str(ln[2])) if ln.size() > 2 else null
		_dlg_face.texture = tex
		_dlg_face.visible = tex != null
		_dlg_text.text = ("[i][color=#d8cdb6]%s[/color][/i]" % ln[1]) if ln[0] == "旁白" else str(ln[1])
		_dlg_text.visible_ratio = 0.0
		var tw := create_tween()
		tw.tween_property(_dlg_text, "visible_ratio", 1.0, maxf(0.15, str(ln[1]).length() * 0.028))
		await _next
		if tw.is_running():
			tw.kill()
			_dlg_text.visible_ratio = 1.0
			if not _skip:
				await _next
		Sfx.play("ui", 1.2)
	_dlg.visible = false
	_drop_faces()

# ---------------------------------------------------------------- pop-ups
## A panel with buttons; returns the index of the one pressed.
func modal(title: String, body: String, buttons: Array, wide := 520.0) -> int:
	if quiet:
		return 0
	if _modal:
		_modal.queue_free()
	_modal = ColorRect.new()
	(_modal as ColorRect).color = Color(0, 0, 0, 0.55)
	_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(PANEL, GOLD, 22, 10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	var t := Label.new()
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 28)
	t.add_theme_color_override("font_color", GOLD)
	v.add_child(t)
	var r := rich(Vector2(wide, 0))
	r.text = body
	v.add_child(r)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 14)
	for i in buttons.size():
		var b := button(str(buttons[i]), 160)
		b.pressed.connect(func() -> void: _answer.emit(i))
		h.add_child(b)
	v.add_child(h)
	p.add_child(v)
	cc.add_child(p)
	_modal.add_child(cc)
	root.add_child(_modal)
	var i: int = await _answer
	_modal.queue_free()
	_modal = null
	return i

func level_up(u: Unit, res: Dictionary) -> void:
	var rows := ""
	for k in Rules.STATS:
		var v: int = {"hp": u.mhp, "mp": u.mmp, "atk": u.atk, "def": u.def, "mag": u.mag, "spd": u.spd}[k]
		var g: int = res["gains"][k]
		rows += "%s　[b]%d[/b]%s\n" % [Rules.STAT_NAME[k], v, ("　[color=#7dff9a]+%d[/color]" % g) if g > 0 else ""]
	if res["promoted"]:
		rows += "\n[color=#e2bd6a]✦ %s 晋升为「%s」！[/color]" % [res["from_title"], Rules.class_title(u)]
	for s in res["new_skills"]:
		rows += "\n[color=#e2bd6a]✦ 习得「%s」[/color]" % DB.skills[s]["name"]
	await modal("%s 升到 Lv %d" % [u.name, u.lv], rows, ["好"], 320.0)

## The branch at a promotion: returns "a" or "b".
func choose_path(u: Unit) -> String:
	var c := Rules.cls_of(u)
	var alt: Dictionary = c["alt"]
	var a_name := str(c["tiers"][int(alt["at"])]["name"])
	var b_name := str(alt["tiers"][0]["name"])
	var body := "%s 可以晋升了。选一条路：\n\n[color=#e2bd6a]%s[/color]　稳扎稳打的正统路线。\n[color=#e2bd6a]%s[/color]　%s" % [u.name, a_name, b_name, alt.get("desc", "")]
	var i := await modal("晋升", body, [a_name, b_name])
	return "b" if i == 1 else "a"
