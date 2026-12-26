extends Node3D
## Run with --headless --fixed-fps 60. Exercise effects skipped by campaign autoplay.
var failures := 0

func check(ok: bool, description: String) -> void:
	if not ok:
		push_error(description)
		failures += 1

func _press_branch(hud: Hud, index: int) -> void:
	for frame in 4:
		await get_tree().process_frame
	var buttons := hud._modal.find_children("*", "Button", true, false)
	check(buttons.size() == 2, "Missing promotion choice")
	for b in buttons:
		check(hud.root.get_global_rect().encloses(b.get_global_rect()), "Choice outside safe area")
	if index < buttons.size():
		buttons[index].pressed.emit()
	else:
		hud._answer.emit(0)

func _gear() -> void:
	var legacy := Rules.new_hero("rayne")
	legacy.erase("helmet")
	legacy.erase("boots")
	var base := Rules.unit_from_hero(legacy)
	check(base.boots.is_empty() and base.helmet.is_empty(), "Old record acquired phantom equipment")
	legacy.merge({"helmet": "royalHelm", "boots": "steelBoots", "armor": "plateArmor", "weapon": "dawnBlade"}, true)
	var dressed := Rules.unit_from_hero(legacy)
	var loaded := Rules.unit_from_hero(Rules.hero_record(dressed))
	check(loaded.gear_ids() == dressed.gear_ids(), "Lost gear across save/load")
	check(loaded.mhp == base.mhp + 2 and Rules.def_of(loaded) == base.def + 12, "Missing or doubled equipment bonuses")
	var preview := Looks.for_unit(loaded, "b")
	check(preview.helm == "barbute" and preview.feet[1] == "plate" and preview.weapon_rank == 5, "Preview discarded equipment")
	var caster := Rules.unit_from_hero(Rules.new_hero("finn"))
	check(not Rules.can_equip(caster, "royalHelm") and Rules.can_equip(caster, "emberHood"), "Helmet class limits")
	var appearances := {}
	for id in DB.items:
		var item: Dictionary = DB.items[id]
		check(Hud.item_icon(id) != null, "Missing inventory picture " + id)
		if item.type not in ["armor", "helmet", "boots", "weapon"]:
			continue
		var wearer: Unit
		for hero_id in DB.heroes:
			wearer = Rules.unit_from_hero(Rules.new_hero(hero_id))
			if Rules.can_equip(wearer, id):
				break
		check(Rules.can_equip(wearer, id), "No hero can wear " + id)
		wearer.set(item.type, id)
		var look := Looks.for_unit(wearer)
		var key := str(item.type) + str(look)
		check(not appearances.has(key), "Duplicate appearance for " + id)
		appearances[key] = true
		var model := Chibi.create(look)
		check(model.find_child("Weapon", true, false) != null, "Missing weapon for " + id)
		model.free()

func _camp_button(camp: Camp, caption: String, index := 0) -> void:
	for button in camp.root.find_children("*", "Button", true, false):
		if button.text == caption:
			if index == 0:
				button.pressed.emit()
				await get_tree().process_frame
				await get_tree().process_frame
				return
			index -= 1
	check(false, "Missing camp action " + caption)

func _outfit() -> void:
	Save.give("watchHelm")
	Save.give("trailBoots")
	var camp := Camp.new()
	add_child(camp)
	await get_tree().process_frame
	var first := camp._mannequin.get_instance_id()
	var hp := camp._unit("rayne").mhp
	await _camp_button(camp, "更换", Camp.SLOT.keys().find("helmet"))
	await _camp_button(camp, "装备")
	check(camp._unit("rayne").helmet == "watchHelm" and not Save.bag.has("watchHelm"), "Helmet did not leave the bag")
	check(camp._mannequin.get_instance_id() != first, "Stale hero model after equipping")
	await _camp_button(camp, "更换", Camp.SLOT.keys().find("boots"))
	await _camp_button(camp, "装备")
	check(camp._unit("rayne").mhp == hp + 3, "Boot bonus missing")
	await get_tree().create_timer(0.45).timeout
	var drag := InputEventMouseMotion.new()
	drag.relative = Vector2(75, 0)
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	var yaw := camp._mannequin.rotation.y
	camp._turntable.gui_input.emit(drag)
	check(absf(yaw - camp._mannequin.rotation.y) > 0.5, "Camp rotation is stuck")
	await _camp_button(camp, "更换", Camp.SLOT.keys().find("boots"))
	await _camp_button(camp, "卸下")
	check(camp._unit("rayne").mhp == hp and Save.bag.get("trailBoots") == 1, "Boots lost or bonus persisted after unequip")
	camp.queue_free()
	await get_tree().process_frame
	Save.new_game()

func _gear_rules() -> void:
	var record := Rules.new_hero("finn")
	var base := Rules.unit_from_hero(record)
	record.merge({"weapon": "moonStaff", "armor": "tideRobe", "helmet": "starHat"}, true)
	var mage := Rules.unit_from_hero(record)
	check(mage.mmp == base.mmp + 19 and mage.mp == mage.mmp, "MP equipment not applied")
	check(Rules.unit_from_hero(Rules.hero_record(mage)).mmp == mage.mmp, "MP doubled after battle")
	var attacker := Rules.unit_from_hero(Rules.new_hero("sera"))
	var defender := Rules.unit_from_hero(Rules.new_hero("rayne"))
	check(not Rules.can_equip(attacker, "starHat") and Rules.can_equip(mage, "starHat"), "Caster gear restrictions")
	var field := Field.new()
	field.setup(["GG"])
	defender.x = 1
	attacker.spd = defender.spd
	attacker.weapon = "falconBow"
	defender.armor = "rangerMantle"
	var forecast := field.phys_calc(attacker, defender, attacker.cell())
	check(forecast.hit == 95 and forecast.crit == 13, "Bow or mantle forecast incorrect")
	defender.helmet = "windCirclet"
	check(field.phys_calc(attacker, defender, attacker.cell()).hit == 89, "Speed and avoidance must stack")
	check(field.phys_calc(attacker, defender, attacker.cell(), {"sure": true}).hit == 100, "Guaranteed strike missed")
	var moves := Rules.mov_of(attacker)
	attacker.armor = "nightCoat"
	check(Rules.mov_of(attacker) == moves + 1, "Scout movement bonus missing")
	attacker.status.slow = 1
	check(Rules.mov_of(attacker) == moves - 1, "Slow should stack with scout gear")
	var stock := {}
	for stage in DB.stages:
		for id in stage.shop:
			stock[id] = true
		for id in stage.reward.items:
			stock[id] = true
	for hero in DB.heroes:
		var u := Rules.unit_from_hero(Rules.new_hero(hero))
		stock[u.weapon] = true
	for hero in DB.heroes:
		var u := Rules.unit_from_hero(Rules.new_hero(hero))
		for lv in range(1, 21):
			var weapon := Rules.stock_weapon(u.cls, lv)
			check(not DB.items[weapon].get("variant", false), "Variant in enemy progression")
		var choices := {"helmet": 0, "armor": 0, "weapon": 0}
		for id in stock:
			var slot: String = DB.items[id].type
			if slot in choices and Rules.can_equip(u, id):
				choices[slot] += 1
		check(choices.helmet >= 5 and choices.armor >= 5 and choices.weapon >= 4, "Too few outfits for " + hero)

func _fitting_room() -> void:
	Save.new_game()
	Save.add_hero("sera")
	Save.shop = ["windSabre", "falconBow", "herb"]
	Save.party.rayne.weapon = "steelSword"
	var camp := Camp.new()
	add_child(camp)
	await get_tree().process_frame
	await _camp_button(camp, "商人")
	await _camp_button(camp, "可用")
	check(camp._right.get_child_count() == 1, "Merchant filter includes unusable gear")
	await _camp_button(camp, "试穿")
	check(camp._candidate().weapon == "windSabre" and Save.party.rayne.weapon == "steelSword", "Preview mutated hero")
	var candidate_key := camp._shown
	var buttons := camp._right.find_children("*", "Button", true, false)
	for button in buttons:
		if button.text == "按住看原装":
			button.button_down.emit()
			check(camp._shown != candidate_key, "Original outfit missing while held")
			button.button_up.emit()
			check(camp._shown == candidate_key, "Did not restore preview on release")
		if button.text in ["只购买", "购买并装备"]:
			check(button.disabled, "Unaffordable preview allowed checkout")
	camp._equip("windSabre")
	check(Save.gold == 200 and Save.party.rayne.weapon == "steelSword", "Insufficient silver bypassed")
	await _camp_button(camp, "返回")
	check(camp._candidate().weapon == "steelSword" and not Save.bag.has("windSabre"), "Cancel lost equipped item")
	Save.gold = 900
	await _camp_button(camp, "试穿")
	for button in camp._right.find_children("*", "Button", true, false):
		check(camp.root.get_global_rect().encloses(button.get_global_rect()), "Checkout outside safe area")
	await _camp_button(camp, "购买并装备")
	check(Save.party.rayne.weapon == "windSabre" and Save.gold == 220, "Preview checkout failed")
	check(Save.bag.get("steelSword") == 1 and not Save.bag.has("windSabre"), "Checkout lost or duplicated a weapon")
	await _camp_button(camp, "行囊")
	await _camp_button(camp, "试穿")
	await _camp_button(camp, "装备")
	check(Save.party.rayne.weapon == "steelSword" and Save.gold == 220 and Save.bag.get("windSabre") == 1, "Bag swap failed")
	await _camp_button(camp, "试穿")
	camp._left.get_child(1).pressed.emit()
	await get_tree().process_frame
	check(camp._who == "sera" and camp._preview == "" and camp._candidate().weapon == "shortBow", "Preview leaked to another hero")
	Save.shop = DB.stages[6].shop
	Save.gold = 2000
	await _camp_button(camp, "商人")
	await _camp_button(camp, "全部")
	camp._scroll.scroll_vertical = 350
	var y := camp._scroll.scroll_vertical
	await _camp_button(camp, "试穿")
	await _camp_button(camp, "返回")
	check(y > 0 and camp._scroll.scroll_vertical == y, "Lost merchant scroll position")
	await _camp_button(camp, "头盔")
	check(camp._right.get_child_count() == 8, "Helmet filter lost stock")
	await _camp_button(camp, "试穿")
	await _camp_button(camp, "只购买")
	check(camp._unit("sera").helmet == "" and Save.bag.get("watchHelm") == 1, "Buy only equipped item")
	camp.queue_free()
	await get_tree().process_frame
	Save.new_game()

func _ranges() -> void:
	var field := Field.new()
	field.setup(["GGGGGGGGG", "GGGGGGGGG", "GGGGGGGGG", "GGGGGGGGG", "GGGGGGGGG"])
	var unit := Rules.unit_from_hero(Rules.new_hero("elinor"))
	unit.x = 4
	unit.y = 2
	var foe := Unit.new()
	foe.x = 5
	foe.y = 2
	var ally := Rules.unit_from_hero(Rules.new_hero("rayne"))
	ally.x = 3
	ally.y = 2
	field.units = [unit, foe, ally]
	var here := [unit.cell()]
	var layers := field.offense(unit, here)
	check(foe.cell() in layers.attack and layers.both.is_empty() and layers.skill.is_empty(), "Healing counted as hostile")
	unit.lv = 4
	layers = field.offense(unit, here)
	check(foe.cell() in layers.both and Vector2i(7, 2) in layers.skill, "Normal and skill ranges conflated")
	check(ally.cell() not in layers.both and unit.cell() not in layers.skill, "Friendly offensive marker")
	unit.mp = 0
	layers = field.offense(unit, here)
	check(foe.cell() in layers.attack and layers.both.is_empty() and layers.skill.is_empty(), "Out-of-mana skill preview")
	var archer := Rules.unit_from_hero(Rules.new_hero("sera"))
	layers = field.offense(archer, here)
	check(foe.cell() not in layers.both and foe.cell() not in layers.skill and foe.cell() not in layers.attack, "Ignored minimum range")
	archer.lv = 6
	layers = field.offense(archer, here)
	check(Vector2i(8, 2) in layers.skill and foe.cell() in layers.skill, "Missing volley splash")
	var knight := Rules.unit_from_hero(Rules.new_hero("rayne", 13))
	knight.path = "aa"
	layers = field.offense(knight, here)
	check(Vector2i(6, 2) in layers.skill and Vector2i(5, 3) not in layers.skill, "Line skill predicted off-axis hits")

func _ready() -> void:
	Device.apply(get_window())
	Save.new_game()
	Sfx.mute = true
	_gear()
	_gear_rules()
	await _outfit()
	await _fitting_room()
	_ranges()
	var board := Board.new()
	add_child(board)
	board.f = Field.new()
	board.f.setup(["GGH", "GGH", "GGC"])
	var hero := Rules.unit_from_hero(Save.party["rayne"])
	var actor := Actor.new()
	add_child(actor)
	actor.setup(hero, board.cell_pos(Vector2i.ZERO))
	var cells := [Vector2i.ZERO, Vector2i.RIGHT, Vector2i(2, 0), Vector2i(2, 1), Vector2i(2, 2)]
	board.route(cells)
	check(board._hl.route.visible and board._hl.route.mesh != null, "Missing route geometry")
	board.route([])
	check(not board._hl.route.visible, "Stale movement preview")
	var path := cells.slice(1).map(board.cell_pos)
	var old := actor.position
	var high := 0.0
	var frames := 0
	actor.walk(path, board)
	while frames < 240 and actor.ap.current_animation == "Jog_Fwd":
		await get_tree().process_frame
		var p := actor.position
		check(is_equal_approx(p.y, board.height(p.x, p.z)), "Lost ground contact")
		check(p.distance_to(old) < 0.16, "Discontinuous movement %d %s -> %s" % [frames, old, p])
		high = maxf(high, p.y)
		old = p
		frames += 1
	check(frames > 10 and frames < 240 and high >= 0.69, "Failed to traverse hill")
	check(actor.position.is_equal_approx(path[-1]), "Did not arrive at exact cell center")
	check(actor.ap.current_animation == "Sword_Idle", "Gait never settled")
	for sid in Actor.GESTURES:
		var timing := actor.skill(sid, DB.skills[sid].kind == "phys")
		check(timing[0] > 0 and timing[0] < timing[1], "Invalid release frame " + sid)
		check(actor.ap.current_animation == Actor.GESTURES[sid][0], "Missing clip " + sid)
	var cam := TacCam.new()
	add_child(cam)
	cam.turn(1)
	cam.frame_action(Vector3.ZERO, Vector3.RIGHT * 2)
	await get_tree().create_timer(0.75).timeout
	check(absf(cam.yaw - PI * 0.5) > 0.4, "Aligned duel still viewed end-on")
	cam.end_action()
	await get_tree().create_timer(0.75).timeout
	check(absf(cam.yaw - PI * 0.5) < 0.01, "Duel changed map rotation")
	var effects := Node3D.new()
	add_child(effects)
	var rogue := Actor.new()
	add_child(rogue)
	rogue.setup(Rules.unit_from_hero(Rules.new_hero("vera", 8)), Vector3.ZERO)
	var throw_time := rogue.hurl()
	check(rogue.ap.current_animation == "OverhandThrow", "Missing knife throw")
	await get_tree().create_timer(throw_time[0]).timeout
	var from := rogue.loose_knife()
	var grip := rogue._skeleton.get_node("WepR") as Node3D
	check(not grip.visible and from.distance_to(rogue.release_point()) > 0.1, "Knife must leave the right hand")
	Fx.knife(effects, from, Vector3(3, 1, 2))
	await get_tree().create_timer(Fx.KNIFE_TIME + 0.06).timeout
	check(grip.visible, "Weapon missing after throw")
	Fx.level_up(effects, Vector3.ZERO, true)
	actor.hold_contact(true)
	var seen := {}
	for skill in DB.skills.values():
		var kind := str(skill.fx)
		if seen.has(kind):
			continue
		seen[kind] = true
		check(Fx.SPELL.has(kind), "Unknown effect " + kind)
		var target := Vector3(3, 0, 2)
		Fx.charge(effects, kind, Vector3.ZERO, 0.4, skill.kind != "phys")
		var travel := Fx.spell(effects, kind, Vector3.ZERO, [target], actor.release_point())
		check(travel >= 0 and travel < 1, "Unexpected impact time " + kind)
		var count := effects.get_child_count()
		Fx.impact(effects, kind, target, Vector3.ZERO)
		check(effects.get_child_count() > count, "Missing impact " + kind)
		await get_tree().process_frame
	await get_tree().create_timer(1.65).timeout
	check(is_equal_approx(actor.ap.speed_scale, 1.0), "Hit stop persisted")
	check(effects.get_child_count() == 0, "Effects leaked beyond their lifetime")
	var hud := Hud.new()
	add_child(hud)
	hud.bare()
	hud.show_unit(hero, board.f)
	hud.show_cancel(true)
	hud.tip("道路　移动 2 / 5　防御 +0%　闪避 +0%")
	await get_tree().process_frame
	await get_tree().process_frame
	check(not hud._tip.get_global_rect().intersects(hud._card.get_global_rect()), "Movement tip overlaps unit stats")
	check(not hud._tip.get_global_rect().intersects(hud._cancel.get_global_rect()), "Cancel covers the movement tip")
	check(hud.root.get_global_rect().encloses(hud._card.get_global_rect()), "Stats outside safe area")
	var popup := Hud.new()
	popup.popups_only = true
	add_child(popup)
	_press_branch(popup, 1)
	check(await popup.choose_path(hero) == "b", "Wrong promotion branch")
	await get_tree().process_frame
	check(popup._views.is_empty() and popup._modal == null, "Leaked promotion previews")
	var result := Rules.level_up(hero, RandomNumberGenerator.new())
	popup.level_up(hero, result)
	for frame in 6:
		await get_tree().process_frame
	var buttons := popup._modal.find_children("*", "Button", true, false)
	check(buttons.size() == 1 and popup.root.get_global_rect().encloses(buttons[0].get_global_rect()), "Level card cannot be dismissed")
	popup._answer.emit(0)
	await get_tree().process_frame
	check(popup._views.is_empty() and popup._modal == null, "Leaked level preview")
	print("PRESENTATION DONE frames=%d effects=%d fails=%d" % [frames, seen.size(), failures])
	get_tree().quit(1 if failures else 0)
