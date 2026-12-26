class_name Camp
extends Node3D
## Between battles: look over the party, change equipment, visit the merchant, march on.

signal leave(where: String)   # "battle" | "title"

const SLOT := {"weapon": "武器", "helmet": "头盔", "armor": "衣甲", "boots": "战靴", "acc": "饰品"}

var back: Armory
var root: Control
var _who := ""
var _tab := "hero"
var _slot := ""
var _left: VBoxContainer
var _page := ""
var _right: VBoxContainer
var _nav: VBoxContainer
var _scroll: ScrollContainer
var _filter := "all"
var _preview := ""
var _return_y := 0
const FILTERS := {"all": "全部", "usable": "可用", "weapon": "武器", "armor": "衣甲", "helmet": "头盔", "other": "其他"}
const PERCENT := ["hit", "crit", "avoid"]
var _gold: Label
var _shown := ""
var _mannequin: Node3D
var _turntable: Control
var _spin: Tween
var _yaw := 0.46
var _roster_width := 266.0
var _panel_width := 450.0
var _hud: Hud           # for its pop-ups only

func _ready() -> void:
	if Device.phone():
		_roster_width = 222.0
		_panel_width = 426.0
	back = Armory.new()
	add_child(back)
	back.build()
	Sfx.music("camp")
	var layer := CanvasLayer.new()
	add_child(layer)
	root = Control.new()
	root.theme = Hud.make_theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Hud.vignette(layer)
	layer.add_child(root)
	_hud = Hud.new()
	_hud.popups_only = true
	add_child(_hud)
	_turntable = Control.new()
	_turntable.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_turntable.gui_input.connect(_rotate_hero)
	var hint := Label.new()
	hint.text = "‹　拖动旋转　›"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_constant_override("outline_size", 5)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_turntable.add_child(hint)
	root.add_child(_turntable)
	_frame()
	get_viewport().size_changed.connect(_frame)
	var next: Dictionary = DB.stages[mini(Save.stage, DB.stages.size() - 1)]
	var head := PanelContainer.new()
	head.position = Vector2(14, 12)
	var hv := VBoxContainer.new()
	var t := Label.new()
	t.text = "营地"
	t.add_theme_font_size_override("font_size", 24)
	t.add_theme_color_override("font_color", Hud.GOLD)
	var heading := HBoxContainer.new()
	heading.add_child(Hud.Insignia.new("crown", 30))
	heading.add_child(t)
	hv.add_child(heading)
	var nx := Label.new()
	nx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nx.custom_minimum_size.x = _roster_width
	nx.text = ("下战 " if Device.phone() else "下一战　") + "%s\n%s" % [next.get("chapter", ""), next.get("title", "")]
	nx.add_theme_font_size_override("font_size", 15 if Device.phone() else 16)
	nx.add_theme_color_override("font_color", Hud.DIM)
	hv.add_child(nx)
	_gold = Label.new()
	_gold.add_theme_font_size_override("font_size", 16)
	_gold.add_theme_color_override("font_color", Color("f0d890"))
	_gold.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	heading.add_child(_gold)
	head.add_child(hv)
	root.add_child(head)
	# The party, down the left.
	var lp := PanelContainer.new()
	lp.position = Vector2(14, 142)
	_left = VBoxContainer.new()
	_left.add_theme_constant_override("separation", 6)
	var ls := ScrollContainer.new()
	ls.custom_minimum_size = Vector2(_roster_width, minf(440.0, root.size.y - 242.0))
	ls.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ls.add_child(_left)
	lp.add_child(ls)
	root.add_child(lp)
	# Details, down the right.
	var rp := PanelContainer.new()
	Hud.pin(rp, Control.PRESET_TOP_RIGHT, -14, 12)
	var panel := VBoxContainer.new()
	panel.custom_minimum_size = Vector2(_panel_width, minf(590.0, root.size.y - 120.0))
	_nav = VBoxContainer.new()
	panel.add_child(_nav)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_right = VBoxContainer.new()
	_right.add_theme_constant_override("separation", 5 if Device.phone() else 8)
	_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_right)
	panel.add_child(_scroll)
	rp.add_child(panel)
	root.add_child(rp)
	var go := Hud.button("出　征", 220)
	Hud.primary(go)
	go.add_theme_font_size_override("font_size", 24)
	Hud.pin(go, Control.PRESET_BOTTOM_RIGHT, -14, -14)
	go.pressed.connect(func() -> void: leave.emit("battle"))
	root.add_child(go)
	var quit := Hud.button("存档并回标题", 180)
	Hud.pin(quit, Control.PRESET_BOTTOM_LEFT, 14, -14)
	quit.pressed.connect(func() -> void: leave.emit("title"))
	root.add_child(quit)
	_who = str(Save.order[0])
	_refresh()

# Keep the hero centred between the two panels, including on notched phones.
func _frame() -> void:
	Device.fit(root)
	var gap := maxf(root.size.x - _roster_width - _panel_width - 76.0, 135.0)
	_turntable.position = Vector2(_roster_width + 38.0, 32)
	_turntable.size = Vector2(gap, root.size.y - 90)
	back.radius = clampf(4.65 * 435.0 / gap, 5.3, 8.2)
	var distance := Vector2(back.radius, back.height).length()
	var per_pixel := 2.0 * distance * tan(deg_to_rad(back.cam.fov * 0.5)) / get_viewport().get_visible_rect().size.y
	back.cam.h_offset = ((_panel_width - _roster_width - root.offset_left - root.offset_right) * 0.5) * per_pixel

## Touch emulates the left mouse button. Keep rotation while trying on gear.
func _rotate_hero(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and _mannequin:
		if _spin and _spin.is_valid():
			_spin.kill()
		_yaw = wrapf(_mannequin.rotation.y + event.relative.x * 0.014, -PI, PI)
		_mannequin.rotation.y = _yaw

func _unit(id: String) -> Unit:
	return Rules.unit_from_hero(Save.party[id])

static func item_text(id: String) -> String:
	var it: Dictionary = DB.items.get(id, {})
	var parts := []
	for k in Rules.STAT_NAME:
		if it.has(k):
			var title: String = Rules.STAT_NAME[k]
			if k in ["atk", "def", "mag", "spd"]:
				title = title.left(1)
			parts.append("%s%+d%s" % [title, int(it[k]), "%" if k in PERCENT else ""])
	if it.get("holy", false):
		parts.append("克制灰烬")
	if it.get("immune", false):
		parts.append("免疫异常")
	if it.get("heavy", false):
		parts.append("重甲")
	if it.has("desc"):
		parts.append(str(it["desc"]))
	return "  ".join(parts)

func _label(text: String, size := 17, col := Hud.INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(_panel_width - 20, 0)
	return l

func _icon(id: String, width: int) -> PanelContainer:
	var frame := PanelContainer.new()
	var style := Hud.box(Color("1b3048"), Hud.EDGE if id != "" else Color("394250"), 2, 5)
	style.shadow_size = 0
	frame.add_theme_stylebox_override("panel", style)
	frame.custom_minimum_size = Vector2(width, width)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if id != "":
		var icon := TextureRect.new()
		icon.texture = Hud.item_icon(id)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		frame.add_child(icon)
	return frame

func _row(id: String, text: String, sub: String, button: String, on: bool, fn: Callable, try_on := false) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 7)
	h.add_child(_icon(id, 46))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	var a := _label(text, 18)
	a.custom_minimum_size = Vector2(150, 0)
	v.add_child(a)
	if sub != "":
		var b := _label(sub, 14, Hud.DIM)
		b.custom_minimum_size = Vector2(150, 0)
		v.add_child(b)
	h.add_child(v)
	if try_on:
		var preview := Hud.button("试穿", 68)
		preview.pressed.connect(_try_on.bind(id))
		h.add_child(preview)
	var btn := Hud.button(button, 85 if try_on else 96)
	btn.disabled = not on
	btn.pressed.connect(fn)
	h.add_child(btn)
	_right.add_child(h)

func _refresh() -> void:
	_gold.text = "银币 %d" % Save.gold
	var next: Dictionary = DB.stages[mini(Save.stage, DB.stages.size() - 1)]
	var cap := int(next.get("max", 6))
	for c in _left.get_children():
		c.queue_free()
	for i in Save.order.size():
		var id := str(Save.order[i])
		var u := _unit(id)
		var b := Hud.button("%s　%s Lv%d" % [u.name, Rules.class_title(u), u.lv], _roster_width - 16)
		b.add_theme_font_size_override("font_size", 17)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if id == _who:
			Hud.primary(b)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if i >= cap:
			if id != _who:
				b.add_theme_color_override("font_color", Hud.DIM)
			b.text += "（留守）"
		b.pressed.connect(func() -> void:
			_who = id
			_slot = ""
			_preview = ""
			_refresh())
		_left.add_child(b)
	if Save.order.size() > cap:
		var note := _label("前 %d 人出战" % cap, 14, Hud.DIM)
		note.custom_minimum_size.x = _roster_width - 16
		_left.add_child(note)
	var page := _who + "/" + _tab + "/" + _slot + "/" + _filter + "/" + _preview
	if page != _page:
		_scroll.scroll_vertical = 0
		_page = page
	for container in [_nav, _right]:
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	for t in [["hero", "角色"], ["shop", "商人"], ["bag", "行囊"]]:
		var b := Hud.button(t[1], 128)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if _tab == t[0]:
			Hud.primary(b)
		var key: String = t[0]
		b.pressed.connect(func() -> void:
			_tab = key
			_preview = ""
			_slot = ""
			_refresh())
		tabs.add_child(b)
	_nav.add_child(tabs)
	if _preview != "":
		_compare()
	else:
		match _tab:
			"hero":
				_hero_tab()
			"shop":
				_shop_tab()
			"bag":
				_bag_tab()
	_figure()

func _candidate() -> Unit:
	if _preview == "":
		return _unit(_who)
	var copy: Dictionary = Save.party[_who].duplicate()
	copy[DB.items[_preview].type] = _preview
	return Rules.unit_from_hero(copy)

func _figure(original := false, animate := true) -> void:
	var u := _unit(_who) if original else _candidate()
	var key := str([_who, u.tier, u.path, u.gear_ids()])
	if key == _shown:
		return
	_shown = key
	back.clear_figures()
	var armed := Rules.weapon_kind(u) in ["sword", "axe", "dagger", "mace"]
	var offset := 0.20 if armed else 0.0
	_mannequin = back.add_figure(Looks.for_unit(u), Vector2(back.focus.x + offset, back.focus.z), _yaw)
	# Turn the relaxed wrist outward in camp so the bow is seen broadside.
	var bow := _mannequin.find_child("Bow", true, false) as MeshInstance3D
	if bow and not bow.get_meta("bolt"):
		var grip := bow.get_parent() as Node3D
		grip.rotate_object_local(Vector3.UP, -1.86)
		grip.rotate_object_local(Vector3.RIGHT, 0.82)
	if not animate:
		return
	_spin = _mannequin.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_spin.tween_property(_mannequin, "rotation:y", _yaw, 0.36).from(_yaw - 0.25)
	Hud.reveal(_right)

## Promotions still open: someone joined late, or the save is from before the tree.
func settle_paths(auto := false) -> void:
	for id in Save.order:
		var u := _unit(id)
		if not Rules.pending(u):
			continue
		var res := Rules.no_gains()
		while Rules.pending(u):
			Rules.choose_path(u, ["a", "b"][randi() % 2] if auto else await _hud.choose_path(u), res)
		Save.party[id] = Rules.hero_record(u)
		if not auto:
			await _hud.level_up(u, res, "%s 晋升" % u.name)
	Save.store()
	_refresh()

func _hero_tab() -> void:
	var rec: Dictionary = Save.party[_who]
	var u := _unit(_who)
	var h: Dictionary = DB.heroes[_who]
	var heading := HBoxContainer.new()
	var nameplate := _label("%s　%s　Lv %d" % [u.name, Rules.class_title(u), u.lv], 21, Hud.GOLD)
	nameplate.custom_minimum_size.x = _panel_width - 164
	nameplate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(nameplate)
	var tree := Hud.button("转职路线", 124)
	tree.pressed.connect(func() -> void: _hud.show_tree(u))
	heading.add_child(tree)
	_right.add_child(heading)
	var stats := HBoxContainer.new()
	for pair in [["生命", u.mhp], ["魔力", u.mmp], ["攻击", Rules.atk_of(u)], ["防御", Rules.def_of(u)], ["法力", Rules.mag_of(u)], ["敏捷", Rules.spd_of(u)], ["移动", Rules.mov_of(u)]]:
		var stat := PanelContainer.new()
		var bg := Hud.box(Color("182a3e"), Color("304259"), 4, 3)
		bg.shadow_size = 0
		stat.add_theme_stylebox_override("panel", bg)
		stat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var label := Hud.rich(Vector2(38, 0))
		label.text = "[center][font_size=14][color=#bbc6d1]%s[/color][/font_size]\n[color=#ffda96]%d[/color][/center]" % pair
		stat.add_child(label)
		stats.add_child(stat)
	_right.add_child(stats)
	var xp := Hud.Gauge.new("经验", Hud.GOLD, 310)
	xp.set_amount(u.exp, 100)
	_right.add_child(xp)
	if _slot == "":
		for s in SLOT:
			var cur := str(rec.get(s, ""))
			var slot: String = s
			_row(cur, "%s　%s" % [SLOT[s], DB.items[cur]["name"] if cur != "" else "——"], item_text(cur), "更换", true, func() -> void:
				_slot = slot
				_refresh())
		var sk := []
		for s in Rules.skills_of(u):
			sk.append("%s（MP %d）" % [DB.skills[s]["name"], int(DB.skills[s]["mp"])])
		_right.add_child(_label("技能　" + ("　".join(sk) if not sk.is_empty() else "尚未习得"), 16))
		_right.add_child(_label(str(h.get("bio", "")), 15, Hud.DIM))
		var i := Save.order.find(_who)
		if i > 1:
			var up := Hud.button("排到前面（出战顺序）", 240)
			up.pressed.connect(func() -> void:
				Save.order.remove_at(i)
				Save.order.insert(i - 1, _who)
				_refresh())
			_right.add_child(up)
	else:
		_right.add_child(_label("更换%s" % SLOT[_slot], 18, Hud.GOLD))
		var cur := str(rec.get(_slot, ""))
		var any := false
		for id in Save.bag:
			var it: Dictionary = DB.items.get(id, {})
			if it.get("type", "") != _slot or not Rules.can_equip(u, id):
				continue
			any = true
			var item: String = id
			_row(item, "%s　×%d" % [it["name"], int(Save.bag[id])], item_text(id), "装备", true, _equip.bind(item), true)
		if not any:
			_right.add_child(_label("行囊里没有能用的。去商人那里看看。", 16, Hud.DIM))
		if cur != "" and _slot != "weapon":
			_row(cur, "卸下 %s" % DB.items[cur]["name"], "", "卸下", true, func() -> void:
				Save.give(cur)
				rec[_slot] = ""
				_slot = ""
				_refresh())
		var back_b := Hud.button("返回", 120)
		back_b.pressed.connect(func() -> void:
			_slot = ""
			_refresh())
		_right.add_child(back_b)

func _shop_tab() -> void:
	var filters := HBoxContainer.new()
	for key in FILTERS:
		var b := Hud.button(FILTERS[key], 60)
		b.add_theme_font_size_override("font_size", 16)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if key == _filter:
			Hud.primary(b)
		b.pressed.connect(func() -> void:
			_filter = key
			_refresh())
		filters.add_child(b)
	_nav.add_child(filters)
	var u := _unit(_who)
	for id in Save.shop:
		if not DB.items.has(id):
			continue
		var it: Dictionary = DB.items[id]
		var usable := Rules.can_equip(u, id)
		if _filter == "usable" and not usable:
			continue
		if _filter == "other" and it.type in ["weapon", "armor", "helmet"]:
			continue
		if _filter in SLOT and it.type != _filter:
			continue
		var price := int(it.get("price", 0))
		var sub := item_text(id)
		if not usable and it.type != "use":
			sub += "  ·  %s不可用" % u.name
		_row(id, "%s　%d 银币" % [it.name, price], sub, "购买", Save.gold >= price, _buy.bind(id), usable)
	if _right.get_child_count() == 0:
		_right.add_child(_label("暂无符合条件的商品。", 16, Hud.DIM))

func _bag_tab() -> void:
	var u := _unit(_who)
	_right.add_child(_label("行囊", 20, Hud.GOLD))
	if Save.bag.is_empty():
		_right.add_child(_label("空空如也。", 16, Hud.DIM))
	for id in Save.bag.keys():
		if not DB.items.has(id):
			continue
		var it: Dictionary = DB.items[id]
		var price := int(it.get("price", 0)) / 2
		var item: String = id
		_row(item, "%s　×%d" % [it["name"], int(Save.bag[id])], item_text(id), "卖 %d" % price, price > 0, func() -> void:
			Save.take(item)
			Save.gold += price
			Sfx.play("coin", 0.9)
			_refresh(), Rules.can_equip(u, id))

func _try_on(id: String) -> void:
	if not Rules.can_equip(_unit(_who), id):
		return
	_return_y = _scroll.scroll_vertical
	_preview = id
	_refresh()

func _back_to_list() -> void:
	_preview = ""
	_refresh()
	# Wait for the new list to have a scroll range before restoring its offset.
	var page := _page
	await get_tree().process_frame
	if _page == page:
		_scroll.scroll_vertical = _return_y

func _buy(id: String) -> void:
	var price := int(DB.items[id].price)
	if id not in Save.shop or Save.gold < price:
		return
	Save.gold -= price
	Save.give(id)
	Sfx.play("coin")
	if _preview != "":
		_back_to_list()
	else:
		_refresh()

func _equip(id: String) -> void:
	if not Rules.can_equip(_unit(_who), id):
		return
	var it: Dictionary = DB.items[id]
	var rec: Dictionary = Save.party[_who]
	var old := str(rec.get(it.type, ""))
	if _tab == "shop":
		if id not in Save.shop or Save.gold < int(it.price):
			return
		Save.gold -= int(it.price)
	elif not Save.take(id):
		return
	if old != "":
		Save.give(old)
	rec[it.type] = id
	_slot = ""
	Sfx.play("coin", 1.2)
	if _preview != "" and _tab != "hero":
		_back_to_list()
	else:
		_preview = ""
		_refresh()

# Percent rows show gear bonuses only. Combat also uses speed, terrain and the foe.
func _values(u: Unit) -> Dictionary:
	var values := {"hp": u.mhp, "mp": u.mmp, "atk": Rules.atk_of(u), "def": Rules.def_of(u),
		"mag": Rules.mag_of(u), "spd": Rules.spd_of(u), "mov": Rules.mov_of(u)}
	for k in PERCENT:
		values[k] = Rules.gear(u, k)
	return values

func _compare() -> void:
	var it: Dictionary = DB.items[_preview]
	var before := _unit(_who)
	var after := _candidate()
	var old: Dictionary = DB.items.get(before.get(it.type), {})
	var shopping := _tab == "shop"
	var affordable := not shopping or Save.gold >= int(it.price)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	header.add_child(_icon(_preview, 78))
	var details := VBoxContainer.new()
	details.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := _label(it.name + ("　%d 银币" % int(it.price) if shopping else ""), 21, Hud.GOLD)
	title.custom_minimum_size.x = 295
	details.add_child(title)
	var description := _label(item_text(_preview), 16)
	description.custom_minimum_size.x = 295
	details.add_child(description)
	header.add_child(details)
	_right.add_child(header)
	var compare := HBoxContainer.new()
	var caption := _label("%s  ·  现用%s  %s" % [before.name, SLOT[it.type], old.get("name", "无")], 16, Hud.DIM)
	caption.custom_minimum_size.x = 241
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	compare.add_child(caption)
	var hold := Hud.button("按住看原装", 130)
	hold.add_theme_font_size_override("font_size", 16)
	hold.button_down.connect(_figure.bind(true, false))
	hold.button_up.connect(_figure.bind(false, false))
	compare.add_child(hold)
	_right.add_child(compare)
	var current := _values(before)
	var candidate := _values(after)
	var changes := 0
	for k in current:
		var diff: int = candidate[k] - current[k]
		if diff == 0:
			continue
		changes += 1
		var bg := PanelContainer.new()
		var style := Hud.box(Color("182a3e"), Color("314966"), 4, 4)
		style.shadow_size = 0
		bg.add_theme_stylebox_override("panel", style)
		var row := HBoxContainer.new()
		var suffix := "%" if k in PERCENT else ""
		var accent := Color("8de4bc") if diff > 0 else Color("ff9486")
		var cells := [Rules.STAT_NAME[k] + ("加成" if k in PERCENT else ""), str(current[k]) + suffix,
			"→", str(candidate[k]) + suffix, "%+d%s" % [diff, suffix]]
		for i in cells.size():
			var cell := _label(cells[i], 17, [Hud.INK, Hud.DIM, Hud.EDGE, Hud.INK, accent][i])
			cell.custom_minimum_size.x = [98, 60, 32, 60, 76][i]
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(cell)
		bg.add_child(row)
		_right.add_child(bg)
	for effect in ["holy", "immune"]:
		if old.get(effect, false) != it.get(effect, false):
			var name_cn := "克制灰烬" if effect == "holy" else "免疫异常"
			_right.add_child(_label(("获得  " if it.has(effect) else "失去  ") + name_cn, 16, Hud.GOLD))
			changes += 1
	if changes == 0:
		_right.add_child(_label("属性不变", 17, Hud.DIM))
	if it.has("tip"):
		_right.add_child(_label(it.tip, 16, Hud.DIM))
	if not affordable:
		_right.add_child(_label("还差 %d 银币" % (int(it.price) - Save.gold), 16, Color("ff9486")))
	var actions := HBoxContainer.new()
	var cancel := Hud.button("返回", 94)
	cancel.pressed.connect(_back_to_list)
	actions.add_child(cancel)
	if shopping:
		var buy := Hud.button("只购买", 108)
		buy.disabled = not affordable
		buy.pressed.connect(_buy.bind(_preview))
		actions.add_child(buy)
	var equip := Hud.button("购买并装备" if shopping else "装备", 154)
	equip.disabled = not affordable
	equip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if affordable:
		Hud.primary(equip)
	equip.pressed.connect(_equip.bind(_preview))
	actions.add_child(equip)
	_right.add_child(actions)

## For the self-playing test: everyone buys and wears the best they can afford.
func auto_shop() -> void:
	for id in Save.order:
		var rec: Dictionary = Save.party[id]
		var u := _unit(id)
		for slot in ["weapon", "armor"]:
			var best := ""
			var key := "atk" if slot == "weapon" else "def"
			var have := int(DB.items.get(rec.get(slot, ""), {}).get(key, 0)) + int(DB.items.get(rec.get(slot, ""), {}).get("mag", 0))
			for it in Save.shop:
				var d: Dictionary = DB.items.get(it, {})
				if d.get("type", "") == slot and Rules.can_equip(u, it) and int(d.get("price", 0)) <= Save.gold and int(d.get(key, 0)) + int(d.get("mag", 0)) > have:
					best = it
					have = int(d.get(key, 0)) + int(d.get("mag", 0))
			if best != "":
				Save.gold -= int(DB.items[best]["price"])
				rec[slot] = best
	while Save.gold >= 120 and int(Save.bag.get("potion", 0)) < 4 and Save.shop.has("potion"):
		Save.gold -= 120
		Save.give("potion")
	_refresh()
