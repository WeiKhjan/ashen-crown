class_name Hud
extends CanvasLayer
## Everything drawn over the battlefield: unit card, action menu, forecast,
## banners, dialogue with live portraits, and pop-up panels.

signal action(id: String)
signal confirmed(ok: bool)
signal picked(id: String)
signal end_turn
signal back
signal _next
signal _answer(i: int)

const Insignia := preload("res://scripts/insignia.gd")
const Gauge := preload("res://scripts/gauge.gd")
const INK := Color("fff4da")
const DIM := Color("bbc6d1")
const GOLD := Color("f4cc84")
const PANEL := Color("101b2af5")
const EDGE := Color("927951")

var popups_only := false   # Camp supplies its own interface and vignette.
var quiet := false   # tests: nothing waits for a click
var no_story := false
var root: Control
var _edges: ShaderMaterial
var _top: Label
var _goal: Label
var _legend: HBoxContainer
var _turn: Label
var _card: PanelContainer
var _portrait: TextureRect
var _card_title: RichTextLabel
var _hp: Gauge
var _mp: Gauge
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
var _views: Array = []
var _modal: Control
var _toast: Label
var _toast_tween: Tween
var _duel: PanelContainer
var _duel_gauges: Array[Gauge] = []
var _duel_names: Array[Label] = []
var _skill: PanelContainer
var _skill_name: Label
var _end: Button
var _tip: Label
var _head: Control
var _fast: Button
var _cancel: Button
var _faces := {}
var _duel_pair: Array = []

static func box(bg := PANEL, edge := EDGE, pad := 12, radius := 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(1)
	s.border_width_top = 2
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 4
	s.shadow_offset = Vector2(0, 3)
	return s

static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 19
	t.set_stylebox("panel", "PanelContainer", box())
	t.set_stylebox("normal", "Button", box(Color("1a2d42f7"), Color("66758a"), 9, 4))
	t.set_stylebox("hover", "Button", box(Color("304b61"), GOLD, 9, 4))
	t.set_stylebox("pressed", "Button", box(Color("112335"), GOLD, 9, 4))
	t.set_stylebox("disabled", "Button", box(Color("101925ea"), Color("394250"), 9, 4))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color("828d9c"))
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

static func primary(b: Button) -> void:
	for state in ["normal", "hover", "pressed"]:
		var col: Color = {"normal": Color("edc27e"), "hover": Color("ffdfa4"), "pressed": Color("ca965b")}[state]
		b.add_theme_stylebox_override(state, box(col, Color("ffe4ac"), 9, 4))
		b.add_theme_color_override("font" + ("" if state == "normal" else "_" + state) + "_color", Color("181d2a"))

static func reveal(c: Control, delay := 0.0) -> void:
	c.modulate.a = 0.0
	c.create_tween().tween_property(c, "modulate:a", 1.0, 0.16).set_delay(delay)

static func rich(min_size := Vector2(260, 0)) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.custom_minimum_size = min_size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return r

static func vignette(parent: CanvasLayer) -> ShaderMaterial:
	var overlay := ColorRect.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/vignette.gdshader")
	mat.set_shader_parameter("strength", 0.28)
	overlay.material = mat
	parent.add_child(overlay)
	return mat

func _ready() -> void:
	layer = 5
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = make_theme()
	if not popups_only:
		_edges = vignette(self)
	add_child(root)
	Device.fit(root)
	get_viewport().size_changed.connect(func() -> void: Device.fit(root))
	if popups_only:
		return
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
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 9)
	heading.add_child(Insignia.new("crown", 26))
	heading.add_child(_top)
	hv.add_child(heading)
	var objective := HBoxContainer.new()
	objective.add_theme_constant_override("separation", 16)
	_turn.add_theme_color_override("font_color", Color("8ed6ff"))
	objective.add_child(_turn)
	objective.add_child(_goal)
	hv.add_child(objective)
	_legend = HBoxContainer.new()
	_legend.add_theme_constant_override("separation", 6)
	for entry in [["移动", Color("68baff")], ["普攻", Color("ff5561")], ["技能", Color("ffdd32")]]:
		var swatch := ColorRect.new()
		swatch.color = entry[1]
		swatch.custom_minimum_size = Vector2(14, 14)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_legend.add_child(swatch)
		_legend.add_child(_stat_cell(entry[0], 44, INK, 15))
	_legend.visible = false
	hv.add_child(_legend)
	head.add_child(hv)
	root.add_child(head)
	_end = button("结束回合", 130)
	primary(_end)
	pin(_end, Control.PRESET_TOP_RIGHT, -16, 14)
	_end.pressed.connect(func() -> void: end_turn.emit())
	_end.visible = false
	root.add_child(_end)
	_fast = button("", 98)
	pin(_fast, Control.PRESET_TOP_RIGHT, -154, 14)
	_fast.pressed.connect(func() -> void:
		Save.opts["speed"] = 1.0 if float(Save.opts.get("speed", 1.0)) > 1.5 else 2.0
		_set_speed())
	_fast.visible = false
	root.add_child(_fast)
	_set_speed()
	# Step back without a right mouse button.
	_cancel = button("取消", 130)
	pin(_cancel, Control.PRESET_BOTTOM_RIGHT, -16, -16)
	_cancel.pressed.connect(func() -> void: back.emit())
	_cancel.visible = false
	root.add_child(_cancel)
	# Unit card.
	_card = PanelContainer.new()
	pin(_card, Control.PRESET_BOTTOM_LEFT, 16, -16)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	var summary := HBoxContainer.new()
	summary.add_theme_constant_override("separation", 12)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(92, 92)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	summary.add_child(_portrait)
	var vitals := VBoxContainer.new()
	_card_title = rich(Vector2(246, 0))
	vitals.add_child(_card_title)
	_hp = Gauge.new("生命", Color("63dfaf"), 134)
	_mp = Gauge.new("魔力", Color("67afff"), 134)
	vitals.add_child(_hp)
	vitals.add_child(_mp)
	summary.add_child(vitals)
	layout.add_child(summary)
	_card_text = rich(Vector2(352, 0))
	_card_text.add_theme_font_size_override("normal_font_size", 16)
	layout.add_child(_card_text)
	_card.add_child(layout)
	_card.visible = false
	root.add_child(_card)
	# Action menu.
	_menu = VBoxContainer.new()
	pin(_menu, Control.PRESET_CENTER_RIGHT, -24, 0)
	_menu.add_theme_constant_override("separation", 8)
	_menu.visible = false
	root.add_child(_menu)
	_list = PanelContainer.new()
	pin(_list, Control.PRESET_CENTER_RIGHT, -24, 0)
	_list.visible = false
	root.add_child(_list)
	# Forecast.
	_fore = PanelContainer.new()
	pin(_fore, Control.PRESET_CENTER_BOTTOM, 0, -16)
	var fv := VBoxContainer.new()
	_fore_text = rich(Vector2(440, 0))
	fv.add_child(_fore_text)
	var fh := HBoxContainer.new()
	fh.alignment = BoxContainer.ALIGNMENT_CENTER
	fh.add_theme_constant_override("separation", 16)
	var ok := button("确认", 140)
	primary(ok)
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
	pin(_duel, Control.PRESET_CENTER_BOTTOM, 0, -34)
	_duel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var duel_row := HBoxContainer.new()
	duel_row.add_theme_constant_override("separation", 22)
	for i in 2:
		if i == 1:
			duel_row.add_child(Insignia.new("attack", 28))
		var side := VBoxContainer.new()
		var fighter := Label.new()
		fighter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_duel_names.append(fighter)
		side.add_child(fighter)
		var gauge := Gauge.new("生命", Color("65d7ac"), 162)
		_duel_gauges.append(gauge)
		side.add_child(gauge)
		duel_row.add_child(side)
	_duel.add_child(duel_row)
	_duel.visible = false
	root.add_child(_duel)
	_skill = PanelContainer.new()
	pin(_skill, Control.PRESET_CENTER_TOP, 0, 28)
	_skill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skill_name = Label.new()
	_skill_name.add_theme_font_size_override("font_size", 24)
	_skill_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skill_name.custom_minimum_size.x = 258
	_skill.add_child(_skill_name)
	_skill.visible = false
	root.add_child(_skill)
	# Banner.
	_banner = PanelContainer.new()
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	_banner.add_theme_stylebox_override("panel", box(PANEL, GOLD, 22, 4))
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
	pin(_toast, Control.PRESET_CENTER_TOP, 0, 96)
	_toast.add_theme_font_size_override("font_size", 22)
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.modulate.a = 0.0
	root.add_child(_toast)
	_tip = Label.new()
	pin(_tip, Control.PRESET_CENTER_BOTTOM, 0, -16)
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.add_theme_font_size_override("font_size", 16)
	_tip.add_theme_color_override("font_color", INK)
	_tip.add_theme_stylebox_override("normal", box(Color("0e1726e6"), EDGE, 8, 4))
	_tip.visible = false
	root.add_child(_tip)
	_card.visibility_changed.connect(_place_tip)
	root.resized.connect(_place_tip)
	_build_dialog()

func _input(e: InputEvent) -> void:
	if _dlg and _dlg.visible and e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		_next.emit()
		get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- simple pieces
## For screens that are not a battle: no stage panel.
func bare() -> void:
	_head.visible = false

func show_ranges(mode: String) -> void:
	_legend.visible = mode in ["move", "menu", "danger"]
	(_legend.get_child(0) as ColorRect).color = Color("cb97ff") if mode == "danger" else Color("68baff")
	for i in 2:
		_legend.get_child(i).visible = mode in ["move", "danger"]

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

func combat_view(on: bool) -> void:
	_head.visible = not on
	_end.disabled = on
	create_tween().tween_property(_edges, "shader_parameter/strength", 0.64 if on else 0.28, 0.25)
	if on:
		tip("")
		_card.visible = false

func show_end(on: bool) -> void:
	_end.visible = on
	_fast.visible = on or _fast.visible
	pin(_fast, Control.PRESET_TOP_RIGHT, -154 if on else -16, 14)

## The cancel button, while the player is choosing a tile or a target.
func show_cancel(on: bool) -> void:
	_cancel.visible = on

func _place_tip() -> void:
	# On a phone the unit card can occupy most of the left half of the screen.
	var shift := 0.0
	if _card.visible:
		shift = maxf(0.0, 32.0 + _card.get_combined_minimum_size().x + (_tip.get_combined_minimum_size().x - root.size.x) * 0.5)
	pin(_tip, Control.PRESET_CENTER_BOTTOM, shift, -16)

func tip(s: String) -> void:
	_tip.text = s
	_tip.visible = not s.is_empty()
	_place_tip()

func toast(s: String) -> void:
	if quiet:
		return
	_toast.text = s
	if _toast_tween:
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.3)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)

func show_unit(u: Unit, f: Field) -> void:
	if u == null:
		_card.visible = false
		_portrait.texture = null
		return
	var team_col: String = {"player": "6ab0ff", "ally": "7ade96", "enemy": "ff7a6e"}[u.team]
	# Share identical enemy looks, but keep promoted hero portraits distinct.
	var key := "unit_%d" % hash([u.team, u.cls, u.tier, u.path, u.look, u.gear_ids()])
	_portrait.texture = face(key, u)
	_portrait.visible = _portrait.texture != null
	_card_title.text = "[font_size=22][color=#%s]%s[/color][/font_size]　[font_size=16]%s　Lv %d[/font_size]" % [team_col, u.name, Rules.class_title(u), u.lv]
	_hp.set_amount(u.hp, u.mhp)
	_mp.set_amount(u.mp, u.mmp)
	var t := ""
	t += "[color=#bbc6d1]攻[/color] %d　[color=#bbc6d1]防[/color] %d　[color=#bbc6d1]法[/color] %d　[color=#bbc6d1]敏[/color] %d　[color=#bbc6d1]移[/color] %d\n" % [Rules.atk_of(u), Rules.def_of(u), Rules.mag_of(u), Rules.spd_of(u), Rules.mov_of(u)]
	var gear := []
	for it in u.gear_ids():
		if it != "" and DB.items.has(it):
			gear.append("[img=22x22]res://assets/items/%s.svg[/img] %s" % [it, DB.items[it].name])
	for i in range(0, gear.size(), 3):
		t += "[color=#bbc6d1]%s[/color]\n" % "　".join(gear.slice(i, i + 3))
	var notes := []
	for k in u.status:
		notes.append("[color=#d9a0ff]%s[/color]" % Rules.STATUS_NAME.get(k, k))
	for b in u.buffs:
		notes.append("[color=#%s]%s%s[/color]" % ["ffd870" if int(b["amount"]) > 0 else "ff8a7a", Rules.STAT_NAME[b["stat"]], "↑" if int(b["amount"]) > 0 else "↓"])
	if u.hero and u.lv < Rules.LEVEL_CAP:
		notes.append("[color=#9ad8ff]经验 %d/100[/color]" % u.exp)
	var tr := f.terr(u.cell())
	notes.append("[color=#bbc6d1]%s 防+%d%% 避+%d%%[/color]" % [tr["name"], int(tr["def"]), int(tr["avoid"])])
	t += "　".join(notes)
	_card_text.text = t
	if not _card.visible:
		reveal(_card)
	_card.visible = true

func show_menu(items: Array) -> void:
	hide_list()
	for c in _menu.get_children():
		_menu.remove_child(c)
		c.queue_free()
	for it in items:
		var b := button(str(it["label"]), 170)
		b.disabled = not it.get("on", true)
		var id := str(it["id"])
		b.pressed.connect(func() -> void: action.emit(id))
		var icon := Insignia.new(id, 24, DIM if b.disabled else GOLD)
		pin(icon, Control.PRESET_CENTER_LEFT, 18, 0)
		b.add_child(icon)
		_menu.add_child(b)
		reveal(b, 0.03 * (_menu.get_child_count() - 1))
	_menu.visible = true

func hide_menu() -> void:
	_menu.visible = false

static func item_icon(id: String) -> Texture2D:
	return load("res://assets/items/%s.svg" % id) as Texture2D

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
		if DB.items.has(id):
			b.icon = item_icon(id)
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width", 32)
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
	sc.custom_minimum_size = Vector2(360, minf(root.size.y - 60.0, 112.0 + rows.size() * 80.0))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.add_child(v)
	_list.add_child(sc)
	_list.visible = true
	reveal(_list)

func hide_list() -> void:
	_list.visible = false

func show_forecast(bb: String) -> void:
	_fore_text.text = bb
	_fore.visible = true
	reveal(_fore)
	tip("")

func hide_forecast() -> void:
	_fore.visible = false

func duel(a: Unit, d: Unit) -> void:
	_duel_pair = [a, d]
	for i in 2:
		var u: Unit = _duel_pair[i]
		_duel_names[i].text = "%s　Lv %d" % [u.name, u.lv]
		_duel_names[i].add_theme_color_override("font_color", Actor.TEAM_COLOR[u.team].lightened(0.3))
		_duel_gauges[i].set_amount(u.hp, u.mhp)
	_duel.visible = not quiet
	if not quiet:
		reveal(_duel)

func duel_update() -> void:
	for i in _duel_pair.size():
		var u: Unit = _duel_pair[i]
		_duel_gauges[i].set_amount(u.hp, u.mhp, true)

func skill_title(title: String, color: Color) -> void:
	_skill_name.text = "◇   %s   ◇" % title
	_skill_name.add_theme_color_override("font_color", color.lightened(0.4))
	_skill.add_theme_stylebox_override("panel", box(PANEL, color, 10, 4))
	_skill.visible = true
	reveal(_skill)

func hide_skill() -> void:
	_skill.visible = false

func duel_hide() -> void:
	_duel.visible = false
	_duel_pair = []

func banner(text: String, hold := 0.9) -> void:
	if quiet:
		return
	_banner_text.text = "◆   %s   ◆" % text
	var accent := GOLD
	if text.contains("我方"):
		accent = Color("8ad6ff")
	elif text.contains("敌方"):
		accent = Color("ff9274")
	elif text.contains("友军"):
		accent = Color("8de6ab")
	_banner_text.add_theme_color_override("font_color", accent)
	_banner.add_theme_stylebox_override("panel", box(PANEL, accent, 22, 4))
	_banner.modulate.a = 0.0
	_banner.visible = true
	var tw := create_tween()
	tw.tween_property(_banner, "modulate:a", 1.0, 0.18)
	tw.parallel().tween_property(_banner_text, "position:x", 22.0, 0.24).from(-12.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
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
	var prompt := Label.new()
	prompt.text = "继续  ▾"
	prompt.add_theme_color_override("font_color", GOLD)
	prompt.add_theme_font_size_override("font_size", 16)
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pin(prompt, Control.PRESET_BOTTOM_RIGHT, -84, -38)
	_dlg.add_child(prompt)
	var pulse := prompt.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	pulse.tween_property(prompt, "modulate:a", 0.48, 0.8)
	pulse.tween_property(prompt, "modulate:a", 1.0, 0.8)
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
func face(key: String, unit: Unit = null) -> Texture2D:
	if _faces.has(key):
		return (_faces[key] as SubViewport).get_texture()
	var look := {}
	if unit:
		look = Looks.for_unit(unit, "", false)
	elif DB.heroes.has(key):
		var rec: Dictionary = Save.party[key] if Save.party.has(key) else Rules.new_hero(key)
		look = Looks.for_unit(Rules.unit_from_hero(rec), "", false)
	elif DB.npcs.has(key):
		var n: Dictionary = DB.npcs[key]
		look = Looks.build(str(n.get("cls", "warlord")), int(n.get("tier", 0)), "a", str(n.get("team", "enemy")), n.get("look", {}), "")
	else:
		return null
	var vp := _figure(look, Vector2i(256, 256), false, unit != null)
	_faces[key] = vp
	return vp.get_texture()

## A figure in its own little world: head and shoulders, or all of it.
func _figure(look: Dictionary, size: Vector2i, whole: bool, still := false) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = size
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE if still else SubViewport.UPDATE_WHEN_VISIBLE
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
	fig.rotation.y = 0.52 if whole else 0.35
	var ap: AnimationPlayer = fig.find_child("AnimationPlayer", true, false)
	ap.play("Sword_Idle" if whole and look.get("weapon", "") in ["sword", "greatsword"] else "Idle")
	if whole:
		var rim := DirectionalLight3D.new()
		rim.rotation_degrees = Vector3(-20, 145, 0)
		rim.light_color = Color("a0dfff")
		rim.light_energy = 1.55
		vp.add_child(rim)
	if still:
		ap.advance(0.0)
		ap.pause()
	var cam := Camera3D.new()
	cam.fov = 21.0 if still else 24.0
	vp.add_child(cam)
	var head := 1.18 * fig.scale.y / Chibi.SIZE
	if whole:
		cam.look_at_from_position(Vector3(0.2, head * 0.85, 4.6), Vector3(0, head * 0.63, 0))
	else:
		cam.look_at_from_position(Vector3(0.1, head + 0.05, 2.5), Vector3(0, head, 0))
	add_child(vp)
	return vp

func _drop_faces() -> void:
	_portrait.texture = null
	_dlg_face.texture = null
	for k in _faces:
		(_faces[k] as Node).queue_free()
	_faces = {}

## Lines are [speaker, text, portrait?]. Returns when the last one is dismissed.
func dialog(lines: Array) -> void:
	if quiet or no_story or lines.is_empty():
		return
	_skip = false
	_dlg.visible = true
	reveal(_dlg)
	for ln in lines:
		if _skip:
			break
		_dlg_name.text = str(ln[0])
		_dlg_name.visible = ln[0] != "旁白"
		var tex: Texture2D = face(str(ln[2])) if ln.size() > 2 else null
		_dlg_face.texture = tex
		_dlg_face.visible = tex != null
		if tex:
			reveal(_dlg_face)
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
	var r := rich(Vector2(wide, 0))
	r.text = body
	return await _ask(title, r, wide, buttons)

## The same around any content; `wide` is its width.
func _ask(title: String, r: Control, wide: float, buttons: Array, branches := false) -> int:
	if _modal:
		_modal.queue_free()
	_modal = ColorRect.new()
	(_modal as ColorRect).color = Color("030916bd")
	_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal.theme = root.theme
	# Dim the whole viewport, but keep buttons and text inside the safe area.
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.offset_left = root.offset_left
	cc.offset_right = root.offset_right
	cc.offset_top = root.offset_top
	cc.offset_bottom = root.offset_bottom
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
	var sc := ScrollContainer.new()   # long pages scroll on a short screen
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size.x = wide
	sc.add_child(r)
	v.add_child(sc)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 14)
	for i in buttons.size():
		var b := button(str(buttons[i]), 160.0)
		if branches:
			var tint: Color = BRANCH_COLORS[i]
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.add_theme_stylebox_override("normal", box(PANEL.lerp(tint, 0.18), tint, 9))
			b.add_theme_stylebox_override("hover", box(PANEL.lerp(tint, 0.32), tint, 9))
			b.add_theme_color_override("font_color", tint)
		b.pressed.connect(func() -> void: _answer.emit(i))
		h.add_child(b)
	v.add_child(h)
	p.add_child(v)
	cc.add_child(p)
	_modal.add_child(cc)
	add_child(_modal)
	reveal(_modal)
	await get_tree().process_frame
	sc.custom_minimum_size = Vector2(wide, minf((r.get_content_height() if r is RichTextLabel else r.get_combined_minimum_size().y) + 4.0, root.size.y - 190.0))
	var i: int = await _answer
	_modal.queue_free()
	_modal = null
	return i

func _showcase(look: Dictionary, accent: Color) -> Control:
	var vp := _figure(look, Vector2i(280, 480), true)
	_views.append(vp)
	var seal := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/heraldry.gdshader")
	mat.set_shader_parameter("accent", accent)
	seal.material = mat
	seal.custom_minimum_size = Vector2(140, 240)
	seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pic := TextureRect.new()
	pic.texture = vp.get_texture()
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seal.add_child(pic)
	return seal

func _clear_showcase() -> void:
	for vp in _views:
		vp.queue_free()
	_views = []

func _stat_cell(text: String, width: int, tint: Color, font_size := 19) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size.x = width
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	return label

func level_up(u: Unit, res: Dictionary, title := "") -> void:
	if quiet:
		return
	var panel := HBoxContainer.new()
	panel.add_theme_constant_override("separation", 22)
	var hero := VBoxContainer.new()
	hero.alignment = BoxContainer.ALIGNMENT_CENTER
	hero.add_child(_showcase(Looks.for_unit(u), GOLD))
	hero.add_child(_stat_cell(u.name, 140, INK, 23))
	panel.add_child(hero)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 5)
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	var role := Rules.class_title(u)
	if res.promoted:
		role = "%s　→　%s" % [res.from_title, role]
	list.add_child(_stat_cell(role, 360, GOLD, 22))
	# Include equipment, never temporary battle buffs.
	var values := {"hp": u.mhp, "mp": u.mmp, "atk": u.atk, "def": u.def, "mag": u.mag, "spd": u.spd}
	for k in Rules.STATS:
		var total := int(values[k]) + (0 if k in ["hp", "mp"] else Rules.gear(u, k))
		var gain := int(res.gains[k])
		var tile := PanelContainer.new()
		var bg := box(Color("153337") if gain > 0 else Color("172538"), Color("30555a") if gain > 0 else Color("293950"), 4)
		bg.shadow_size = 0
		tile.add_theme_stylebox_override("panel", bg)
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_child(_stat_cell(Rules.STAT_NAME[k], 74, INK))
		line.add_child(_stat_cell(str(total - gain), 55, DIM))
		line.add_child(_stat_cell("→", 32, DIM))
		line.add_child(_stat_cell(str(total), 55, GOLD if gain else INK, 21))
		line.add_child(_stat_cell("+%d" % gain if gain else "", 68, Color("87ffc3"), 21))
		tile.add_child(line)
		list.add_child(tile)
		tile.modulate.a = 0.0
		var delay := 0.06 * Rules.STATS.find(k)
		tile.ready.connect(func() -> void:
			tile.create_tween().tween_property(tile, "modulate:a", 1.0, 0.18).set_delay(delay))
	for id in res.new_skills:
		var sk: Dictionary = DB.skills[id]
		list.add_child(_stat_cell("习得　%s　·　MP %d" % [sk.name, sk.mp], 360, GOLD))
	panel.add_child(list)
	var heading := title if title != "" else "等级提升　 Lv %d  →  %d" % [u.lv - 1, u.lv]
	await _ask(heading, panel, 542.0, ["继续"])
	_clear_showcase()

const BRANCH_COLORS := [Color("89d9ff"), Color("ffd18c")]

func _branch_card(index: int, width: float, locked := false) -> PanelContainer:
	var panel := PanelContainer.new()
	var tint: Color = DIM if locked else BRANCH_COLORS[index]
	var frame := box(Color("142337").lerp(tint, 0.025 if locked else 0.055), tint.darkened(0.4), 12, 6)
	frame.shadow_size = 0
	panel.add_theme_stylebox_override("panel", frame)
	panel.custom_minimum_size.x = width
	return panel

## Two live previews. Both buttons remain reachable even with a long skill list.
func choose_path(u: Unit) -> String:
	if quiet:
		return "a"
	var wide := minf(1060.0, root.size.x - 68.0)
	var width := floorf((wide - 30.0) * 0.5)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var names := []
	for index in 2:
		var p := u.path + ("a" if index == 0 else "b")
		names.append("晋升为　" + str(DB.paths[u.cls][p]["name"]))
		var card := _branch_card(index, width)
		var col := HBoxContainer.new()
		col.add_theme_constant_override("separation", 8)
		col.add_child(_showcase(Looks.for_unit(u, p), BRANCH_COLORS[index]))
		var t := rich(Vector2(width - 172, 0))
		t.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		t.text = path_text(u.cls, p, true)
		col.add_child(t)
		card.add_child(col)
		row.add_child(card)
	var i := await _ask("%s 的晋升　·　选择一条路" % u.name, row, wide, names, true)
	_clear_showcase()
	return "b" if i == 1 else "a"

## One promotion in words. `more` adds the promotions that open after it.
static func path_text(cls: String, p: String, more: bool) -> String:
	var n: Dictionary = DB.paths[cls][p]
	var accent: Color = BRANCH_COLORS[0 if p.begins_with("a") else 1]
	var t := "[font_size=22][color=#%s]%s[/color][/font_size]\n[font_size=16]%s[/font_size]\n" % [accent.to_html(false), n["name"], n["desc"]]
	var up := []
	for k in Rules.STATS:
		if int(n["promo"].get(k, 0)) > 0:
			up.append("%s\u2060+%d" % [Rules.STAT_NAME[k], int(n["promo"][k])])
	var gains := "  ".join(up)
	if more and Device.phone() and up.size() > 4:
		gains = "　".join(up.slice(0, 3)) + "\n" + "　".join(up.slice(3))
	t += "[font_size=15][color=#99eabc]%s[/color]" % gains
	var tr := Rules.traits(n)
	if tr != "":
		t += "\n[color=#9ad8ff]%s[/color]" % tr
	for s in n["skills"]:
		t += "\n[color=#f4cc84]%s[/color]（Lv %d）[color=#bbc6d1]%s[/color]" % [DB.skills[s[1]]["name"], int(s[0]), DB.skills[s[1]]["desc"]]
	if more and p.length() == 1:
		t += "\n[color=#bbc6d1]日后可转：[/color]%s／%s" % [DB.paths[cls][p + "a"]["name"], DB.paths[cls][p + "b"]["name"]]
	return t + "[/font_size]"

## The whole tree of one hero's class, with the way taken so far marked.
func show_tree(u: Unit) -> void:
	var wide := minf(1050.0, root.size.x - 68.0)
	var width := floorf((wide - 30.0) * 0.5)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	for suffix in ["", "a", "b"]:
		for i in 2:
			var p: String = ("a" if i == 0 else "b") + suffix
			var taken := u.path.begins_with(p)
			var locked := not taken and not p.begins_with(u.path)
			var card := _branch_card(i, width, locked)
			var t := rich(Vector2(width - 24, 0))
			var mark := "[color=#99eabc]已晋升[/color]" if taken else ("已走另一条路" if locked else "")
			var level := int(Rules.cls_of(u)["tiers"][p.length()]["lv"])
			t.text = "[font_size=14][color=#bbc6d1]%s Lv %d　%s[/color][/font_size]\n" % ["第一次转职" if suffix == "" else "第二次转职", level, mark]
			t.text += path_text(u.cls, p, false)
			if locked:
				t.modulate = Color("c1c9d4")
			card.add_child(t)
			grid.add_child(card)
	await _ask("%s 的转职路线" % u.name, grid, wide, ["关闭"])
