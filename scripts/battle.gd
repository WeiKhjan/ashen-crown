class_name Battle
extends Node3D
## One battle, start to finish: turns, the player's orders, the enemy's moves, and
## every blow played out right on the map.

signal finished(result: String)   # "win" | "lose" | "timeout"

const STATUS_TURNS := {"stun": 1, "sleep": 2, "slow": 3, "poison": 3, "blind": 3}
const TURN_CAP := 80
const IDLE_TIP := "点选己方单位下令　·　拖动平移　·　滚轮缩放　·　右键取消"
const IDLE_TIP_PHONE := "点选己方单位下令　·　单指拖动平移　·　双指缩放"

var stage: Dictionary
var f := Field.new()
var board: Board
var cam: TacCam
var hud: Hud
var auto := false       # the AI plays the heroes too, and nothing waits (tests)
var salt := 0
var no_story := false
var turn := 1
var state := "busy":    # idle | move | menu | list | target | confirm | busy
	set(v):
		state = v
		if hud:
			hud.show_cancel(v == "move" or v == "target")
			hud.show_ranges(v)
var result := ""
var rng := RandomNumberGenerator.new()
var stats := {"blows": 0, "skills": 0, "falls": 0, "levels": 0}

var _sel: Unit
var _origin := Vector2i.ZERO
var _origin_dir := Vector2i.ZERO
var _reach := {}
var _all_ranges := {}
var _pending := {}
var _aims: Array = []
var _hover := Vector2i(-1, -1)
var _fired := {}
var _press := Vector2.ZERO
var _held := false
var _drag := false
var _touch := {}
var _pinch := 0.0
var _home_dist := 24.0

# ---------------------------------------------------------------- start
func start(stage_def: Dictionary, auto_play := false) -> void:
	stage = stage_def
	auto = auto_play
	rng.seed = hash(str(stage.get("id", ""))) + (Time.get_ticks_usec() if not auto else 7 + salt)
	f.rng = rng
	f.setup(stage["map"])
	board = Board.new()
	add_child(board)
	board.build(f, str(stage.get("mood", "day")))
	cam = TacCam.new()
	cam.bounds = Rect2(0, 0, f.w * Board.TILE, f.h * Board.TILE)
	add_child(cam)
	_home_dist = clampf(f.h * 1.7, 19.0, 26.0)
	cam.look(board.center(), _home_dist, true)
	hud = Hud.new()
	hud.quiet = auto
	hud.no_story = no_story
	add_child(hud)
	hud.set_stage("%s　%s" % [stage.get("chapter", ""), stage.get("title", "")], str(stage.get("objective", "")))
	hud.set_turn(1)
	hud.action.connect(_on_action)
	hud.picked.connect(_on_picked)
	hud.back.connect(_back)
	hud.end_turn.connect(func() -> void:
		if state == "idle":
			_end_player_turn())
	Sfx.music(str(stage.get("music", "battle")))
	var hard := 0.85 if Save.opts.get("easy", false) else 1.0
	for spec in stage.get("enemies", []):
		_add(Rules.make_foe(spec, "enemy", hard))
	for spec in stage.get("allies", []):
		_add(Rules.make_foe(spec, "ally"))
	if stage["win"]["type"] == "reach":
		board.show_tiles("goal", [_goal()])
	await hud.dialog(stage.get("intro", []))
	for id in stage.get("join", []):
		if not Save.party.has(id):
			Save.add_hero(id)
			hud.toast("%s 加入了队伍" % DB.heroes[id]["name"])
	var spots: Array = stage["deploy"]
	var n := 0
	for id in Save.order:
		if n >= int(stage.get("max", 6)) or n >= spots.size():
			break
		var u := Rules.unit_from_hero(Save.party[id])
		u.x = int(spots[n][0])
		u.y = int(spots[n][1])
		_add(u)
		n += 1
	_face_foes()
	await _settle_paths()
	await hud.banner(str(stage.get("title", "")), 1.1)
	await _player_phase()

func _goal() -> Vector2i:
	var at: Array = stage["win"]["at"]
	return Vector2i(int(at[0]), int(at[1]))

func _add(u: Unit) -> void:
	var c := u.cell()
	if f.unit_at(c) != null or f.cost(u, c) >= 99:
		c = _free_near(u, c)
		u.x = c.x
		u.y = c.y
	f.units.append(u)
	var a := Actor.new()
	add_child(a)
	a.setup(u, board.stand_pos(u.cell()), auto)

func _free_near(u: Unit, c: Vector2i) -> Vector2i:
	for r in range(1, 8):
		for n in f.cells_in_range(c, r, r):
			if f.unit_at(n) == null and f.cost(u, n) < 99:
				return n
	return c

## Everyone starts out facing the nearest foe.
func _face_foes() -> void:
	for u in f.alive():
		var near: Unit = null
		for o in f.alive():
			if Field.hostile(u, o) and (near == null or Field.dist(u.cell(), o.cell()) < Field.dist(u.cell(), near.cell())):
				near = o
		if near:
			Field.face(u, near.cell())
			(u.actor as Actor).face(u.dir, true)

func _wait(sec: float) -> void:
	if auto:
		return
	await get_tree().create_timer(sec).timeout

func _actor(u: Unit) -> Actor:
	return u.actor as Actor

func _pos(u: Unit) -> Vector3:
	return _actor(u).position

# ---------------------------------------------------------------- phases
func _begin_phase(team: String) -> void:
	for u in f.team(team):
		var tr := f.terr(u.cell())
		var heal := int(tr.get("heal", 0)) + int(Rules.node(u).get("regen", 0))
		if heal > 0 and u.hp < u.mhp:
			var amt := mini(u.mhp - u.hp, int(ceil(u.mhp * heal / 100.0)))
			u.hp += amt
			Fx.text(self, _actor(u).feedback(), "+%d" % amt, Color("7dff9a"), 56)
		if u.status.has("poison"):
			var hurt := mini(u.hp - 1, maxi(1, int(u.mhp * 0.1)))
			if hurt > 0:
				u.hp -= hurt
				Fx.text(self, _actor(u).feedback(), "-%d" % hurt, Color("c080ff"), 56)
		u.acted = not Rules.can_act(u)
		_actor(u).set_done(u.acted and team == "player")
		_actor(u).refresh()

func _end_phase(team: String) -> void:
	for u in f.team(team):
		for k in u.status.keys():
			u.status[k] = int(u.status[k]) - 1
			if int(u.status[k]) <= 0:
				u.status.erase(k)
		var keep := []
		for b in u.buffs:
			b["turns"] = int(b["turns"]) - 1
			if int(b["turns"]) > 0:
				keep.append(b)
		u.buffs = keep
		u.acted = false
		_actor(u).set_done(false)
		_actor(u).refresh()

func _player_phase() -> void:
	state = "busy"
	hud.set_turn(turn)
	await _turn_events()
	if result != "":
		return
	_begin_phase("player")
	if not auto:
		await hud.banner("第 %d 回合 · 我方行动" % turn, 0.6)
		var lord := _lord()
		if lord:
			cam.look(_pos(lord), _home_dist)
	if auto:
		await _run_ai("player")
		if result == "":
			await _end_player_turn()
		return
	hud.show_end(true)
	hud.tip(IDLE_TIP_PHONE if Device.phone() else IDLE_TIP)
	state = "idle"

func _lord() -> Unit:
	for u in f.team("player"):
		if u.lord:
			return u
	var t := f.team("player")
	return t[0] if not t.is_empty() else null

func _end_player_turn() -> void:
	state = "busy"
	_clear_hover()
	hud.show_end(false)
	hud.hide_menu()
	hud.hide_list()
	hud.tip("")
	board.clear_tiles(["route", "move", "attack", "both", "skill", "heal", "area", "danger"])
	_end_phase("player")
	for team in ["ally", "enemy"]:
		if f.team(team).is_empty():
			continue
		_begin_phase(team)
		if not auto:
			await hud.banner("友军行动" if team == "ally" else "敌方行动", 0.5)
		await _run_ai(team)
		if result != "":
			return
		_end_phase(team)
	if stage["win"]["type"] == "survive" and turn >= int(stage["win"]["turns"]):
		await _finish("win")
		return
	turn += 1
	if auto and turn > TURN_CAP:
		await _finish("timeout")
		return
	await _player_phase()

func _run_ai(team: String) -> void:
	var list := f.team(team)
	for u in list:
		if result != "":
			return
		if u.hp <= 0 or u.acted:
			continue
		var plan := AI.plan(f, u)
		if auto and team == "player" and plan["kind"] == "wait" and plan["move"] == u.cell() and stage["win"]["type"] == "reach":
			plan = {"move": _toward(u, _goal()), "kind": "wait"}
		var moving: bool = plan["move"] != u.cell()
		if not auto and (moving or plan["kind"] != "wait"):
			cam.look(_pos(u))
			await _wait(0.25)
		if moving:
			await _walk(u, f.reachable(u), plan["move"])
		match plan["kind"]:
			"attack":
				await _attack(u, plan["target"])
			"skill":
				await _cast(u, str(plan["skill"]), plan["aim"])
		u.acted = true
		await _after()

func _toward(u: Unit, goal: Vector2i) -> Vector2i:
	var far := f.reachable(u, 999)
	var reach := f.reachable(u)
	var to := u.cell()
	if not far.has(goal):
		return to
	for step in f.path_to(far, goal):
		if reach.has(step) and reach[step]["stop"]:
			to = step
	return to

func _walk(u: Unit, reach: Dictionary, to: Vector2i) -> void:
	var pts := []
	var cells := f.path_to(reach, to)
	for i in range(1, cells.size()):
		pts.append(board.stand_pos(cells[i]))
	if cells.size() >= 2:
		u.dir = Field.step_toward(cells[-2], cells[-1])
	u.x = to.x
	u.y = to.y
	if not auto:
		cam.follow = _actor(u)
	await _actor(u).walk(pts, board)
	if not auto:
		cam.follow = null
		cam.look(_pos(u))
	_actor(u).face(u.dir, true)

# ---------------------------------------------------------------- blows
func _cinematic(on: bool, targets := []) -> void:
	hud.combat_view(on)
	for fighter in f.alive():
		_actor(fighter).map_markers(not on, fighter in targets)

func _focus(a: Vector3, b: Vector3, targets := []) -> void:
	if auto:
		return
	_cinematic(true, targets)
	cam.frame_action(a, b)

func _unfocus() -> void:
	if auto:
		return
	_cinematic(false)
	cam.end_action()

func _turn_to(u: Unit, c: Vector2i) -> void:
	Field.face(u, c)
	_actor(u).face(u.dir)

func _attack(a: Unit, d: Unit) -> void:
	_focus(_pos(a), _pos(d))
	hud.duel(a, d)
	await _wait(0.25)
	var earned := await _blow(a, d)
	var back := 0
	if d.hp > 0 and a.hp > 0 and f.can_counter(d, a, a.cell()):
		await _wait(0.15)
		back = await _blow(d, a)
	await _wait(0.3)
	hud.duel_hide()
	_unfocus()
	await _settle([a, d])
	if a.hp > 0:
		await _gain(a, earned)
	if d.hp > 0:
		await _gain(d, back)

## One swing of a's weapon at d. Returns the experience a earns for it.
func _blow(a: Unit, d: Unit) -> int:
	stats["blows"] += 1
	_turn_to(a, d.cell())
	var calc := f.phys_calc(a, d, a.cell())
	var hit := rng.randi_range(1, 100) <= int(calc["hit"])
	var crit := hit and rng.randi_range(1, 100) <= int(calc["crit"])
	var dmg := int(calc["dmg"])
	if crit:
		dmg = int(round(dmg * 1.5))
	var far := Field.dist(a.cell(), d.cell()) > 1
	var kind := Rules.weapon_kind(a)
	var caster := Rules.type_of(a) == "mage"
	var knife := far and kind == "dagger"
	var t: Array = _actor(a).cast() if caster else (_actor(a).hurl() if knife else _actor(a).strike(crit))
	if not far and not caster:
		_actor(a).lunge(_pos(d), float(t[0]))
	Sfx.play("swing_heavy" if crit else "swing")
	await _wait(float(t[0]))
	if far or caster:
		var to := _pos(d) + Vector3(0, 0.8, 0)
		if not auto:
			if knife:
				Fx.knife(self, _actor(a).loose_knife(), to, a.weapon)
			elif kind == "bow":
				Fx.arrow(self, _actor(a).release_point(), to, 0.22)
			else:
				Fx.bolt(self, _actor(a).release_point(), to, Color("b9a0ff"), 0.22)
		await _wait(Fx.KNIFE_TIME if knife else 0.22)
	if hit:
		_strike_fx(a, d, crit, str(calc["tag"]), float(calc["adv"]))
		_hurt(d, dmg, _pos(a))
	else:
		Sfx.play("dodge")
		_actor(d).dodge(_pos(a))
		Fx.text(self, _actor(d).feedback(), "闪避", Color("cfd8e0"), 60)
	hud.duel_update()
	await _wait(maxf(0.35, float(t[1]) - float(t[0]) - 0.2))
	return Rules.exp_for(a, d, d.hp <= 0) if hit else 1

func _strike_fx(a: Unit, d: Unit, crit: bool, tag: String, adv: float) -> void:
	if auto:
		return
	var at := _pos(d)
	var v := at - _pos(a)
	var kind := Rules.weapon_kind(a)
	var heavy := crit or kind in ["mace", "axe"]
	var close := Field.dist(a.cell(), d.cell()) == 1 and Rules.type_of(a) != "mage"
	var tint := Color("ffaf50") if crit else Color("ffe8b0")
	if Rules.type_of(a) == "mage":
		tint = Color("b9a0ff")
	Fx.contact(self, at + Vector3.UP, tint, heavy)
	if kind == "lance":
		Fx.lance(self, _pos(a) + Vector3.UP, at + Vector3.UP + v.normalized() * 0.7, tint)
	elif close:
		var tilt := 1.25 if heavy else (-0.44 if kind == "dagger" else 0.64)
		Fx.slash(self, at + Vector3.UP - v.normalized() * 0.76, atan2(v.x, v.z), tint, heavy, tilt)
	if heavy:
		Fx.ring(self, at, tint, 1.75, 0.38, 0.26)
	if close:
		_actor(a).hold_contact(heavy)
	Fx.sparks(self, at + Vector3(0, 0.9, 0), Color("ffd890") if not crit else Color("ff7a30"), 22 if crit else 12, 5.0 if crit else 3.5)
	Sfx.play("hit_heavy" if crit else ("slash" if Rules.weapon_kind(a) in ["sword", "axe", "dagger"] else "hit"))
	cam.impact(v, 1.15 if crit else (0.87 if heavy else 0.58))
	if crit:
		Fx.flash(self, at + Vector3(0, 1.2, 0), Color("ffc060"), 4.0)
	var note := ("暴击！" if crit else "") + tag
	if adv > 1.05:
		note += ("·" if note != "" else "") + "克制"
	elif adv < 0.95:
		note += ("·" if note != "" else "") + "被克"
	if note != "":
		Fx.text(self, _actor(d).feedback(0.72), note, Color("ffbf50" if crit else "ffe08a"), 50 if crit else 40, 0.05)

func _hurt(d: Unit, dmg: int, from: Vector3) -> void:
	d.hp = maxi(0, d.hp - dmg)
	d.status.erase("sleep")
	_actor(d).hit_flash()
	_actor(d).refresh()
	if d.hp > 0:
		_actor(d).hurt(from)
	Fx.text(self, _actor(d).feedback(), str(dmg), Color("ff5a48") if d.team != "enemy" else Color("fff2e0"), 84 if dmg >= d.mhp * 0.4 else 68)

## Anyone at zero falls; then story events and the win check.
func _settle(list: Array) -> void:
	for u in list:
		if u.hp <= 0 and _actor(u).visible:
			stats["falls"] += 1
			Sfx.play("kill")
			if u.team == "enemy" and u.drop != "" and DB.items.has(u.drop):
				Save.give(u.drop)
				hud.toast("获得 %s" % DB.items[u.drop]["name"])
			if auto:
				_actor(u).fall()
			else:
				await _actor(u).fall()

# ---------------------------------------------------------------- skills
func _cast(u: Unit, sid: String, aim: Vector2i) -> void:
	stats["skills"] += 1
	var sk: Dictionary = DB.skills[sid]
	var hits := f.skill_affected(u, sk, u.cell(), aim)
	u.mp = maxi(0, u.mp - int(sk["mp"]))
	if aim != u.cell():
		_turn_to(u, aim)
	var points := []
	for t in hits:
		points.append(_pos(t))
	if points.is_empty():
		for c in f.skill_cells(sk, u.cell(), aim):
			points.append(board.cell_pos(c))
	var mid := board.cell_pos(aim)
	_focus(_pos(u), mid, hits)
	var fx := str(sk.get("fx", "fire"))
	var phys: bool = sk["kind"] == "phys"
	var knife := fx == "knife" or (fx == "volley" and Rules.weapon_kind(u) == "dagger")
	if knife:
		fx = "knife"
	var t0 := _actor(u).hurl() if knife else _actor(u).skill(sid, phys)
	if phys and not knife and Rules.weapon_kind(u) != "bow" and Field.dist(u.cell(), aim) == 1 and not sk.has("line"):
		_actor(u).lunge(mid, float(t0[0]))
	if not auto:
		hud.skill_title(str(sk["name"]), Fx.color_of(fx))
		Fx.charge(self, fx, _pos(u), float(t0[0]), not phys)
	await _wait(float(t0[0]))
	var land := 0.0
	if not auto:
		var hand := _actor(u).loose_knife() if knife else _actor(u).release_point()
		land = Fx.spell(self, fx, _pos(u), points, hand, u.weapon)
	await _wait(land)
	var earned := 0
	var before := u.hp
	var struck := false
	for t in hits:
		var hp_before: int = t.hp
		earned += _apply_skill(u, t, sk, fx)
		struck = struck or t.hp < hp_before
	if not auto and sk.has("drain") and u.hp > before:
		# A multi-target drain gets a single readable number as the trails arrive.
		Fx.text(self, _actor(u).feedback(), "+%d" % (u.hp - before), Color("7dff9a"), 60, Fx.DRAIN_TIME)
	if not auto and struck:
		cam.impact(mid - _pos(u), 1.1 if hits.size() > 1 or Fx.SPELL[fx].get("big", false) else 0.83)
		if phys and land == 0.0:
			_actor(u).hold_contact(true)
	await _wait(0.7)
	hud.hide_skill()
	_unfocus()
	await _settle(hits)
	await _gain(u, clampi(earned, 0, 100))

func _apply_skill(u: Unit, t: Unit, sk: Dictionary, fx: String) -> int:
	var at := _pos(t)
	var up := _actor(t).feedback()
	if not auto and sk.kind not in ["phys", "magic", "status"]:
		Fx.impact(self, fx, at, _pos(u))
	match sk["kind"]:
		"phys", "magic":
			var calc := f.skill_calc(u, t, sk, u.cell())
			var hit := rng.randi_range(1, 100) <= int(calc["hit"])
			if not hit:
				Sfx.play("dodge")
				_actor(t).dodge(_pos(u))
				Fx.text(self, up, "闪避", Color("cfd8e0"), 60)
				return 1
			if not auto:
				Fx.impact(self, fx, at, _pos(u))
			var dmg := int(calc["dmg"])
			if rng.randi_range(1, 100) <= int(calc["crit"]):
				dmg = int(round(dmg * 1.5))
				Fx.text(self, _actor(t).feedback(0.94), "暴击！", Color("ffb040"), 64)
			_hurt(t, dmg, _pos(u))
			if sk.has("drain") and u.hp > 0:
				var back := mini(u.mhp - u.hp, int(round(dmg * float(sk["drain"]))))
				if back > 0:
					u.hp += back
					if not auto:
						Fx.bolt(self, at + Vector3.UP, _pos(u) + Vector3.UP, Color("ed5288"), Fx.DRAIN_TIME, false, 0.68)
					_actor(u).refresh()
			if sk.has("status") and t.hp > 0 and rng.randi_range(1, 100) <= Field.status_chance(u, t, sk):
				_afflict(t, str(sk["status"]), sk)
			return Rules.exp_for(u, t, t.hp <= 0)
		"heal":
			var amt := mini(t.mhp - t.hp, Field.heal_amount(u, sk))
			t.hp += amt
			Fx.text(self, up, "+%d" % amt, Color("7dff9a"), 68)
			_actor(t).refresh()
			return 14 if amt > 0 else 4
		"buff", "debuff":
			var amount := int(sk["amount"]) * (1 if sk["kind"] == "buff" else -1)
			var stat := str(sk["stat"])
			t.buffs = t.buffs.filter(func(b: Dictionary) -> bool: return not (b["stat"] == stat and signi(int(b["amount"])) == signi(amount)))
			t.buffs.append({"stat": stat, "amount": amount, "turns": int(sk.get("turns", 3))})
			Fx.text(self, up, "%s%s" % [Rules.STAT_NAME.get(stat, stat), "↑" if amount > 0 else "↓"], Color("ffd870") if amount > 0 else Color("c090ff"), 56)
			_actor(t).refresh()
			return 10
		"status":
			if rng.randi_range(1, 100) <= Field.status_chance(u, t, sk):
				if not auto:
					Fx.impact(self, fx, at, _pos(u))
				_afflict(t, str(sk["status"]), sk)
			else:
				Fx.text(self, up, "抵抗", Color("cfd8e0"), 56)
			return 10
		"cure":
			t.status.clear()
			t.buffs = t.buffs.filter(func(b: Dictionary) -> bool: return int(b["amount"]) > 0)
			Fx.text(self, up, "净化", Color("9af0ff"), 56)
			_actor(t).refresh()
			return 10
	return 0

func _afflict(t: Unit, st: String, sk: Dictionary) -> void:
	t.status[st] = int(sk.get("turns", STATUS_TURNS.get(st, 2)))
	Fx.text(self, _actor(t).feedback(0.64), str(Rules.STATUS_NAME.get(st, st)), Color("d9a0ff"), 56, 0.1)
	_actor(t).refresh()

func _use_item(u: Unit, t: Unit, item: String) -> void:
	var it: Dictionary = DB.items[item]
	if not Save.take(item):
		return
	_turn_to(u, t.cell())
	_actor(u).play("Consume" if t == u else "OverhandThrow", 1.3)
	_actor(u).ap.queue("Idle")
	Sfx.play("skill")
	await _wait(0.45)
	var up := _actor(t).feedback()
	if not auto:
		Fx.impact(self, "heal", _pos(t), _pos(u))
	match it.get("use", ""):
		"heal":
			var amt := mini(t.mhp - t.hp, int(it["power"]))
			t.hp += amt
			Fx.text(self, up, "+%d" % amt, Color("7dff9a"), 68)
		"mp":
			var amt := mini(t.mmp - t.mp, int(it["power"]))
			t.mp += amt
			Fx.text(self, up, "+%d MP" % amt, Color("8ac0ff"), 60)
		"cure":
			t.status.clear()
			Fx.text(self, up, "净化", Color("9af0ff"), 56)
	_actor(t).refresh()
	await _wait(0.5)

func _coin() -> String:
	return "b" if rng.randf() < 0.5 else "a"

## Someone joined above the level of a promotion: they choose it as they arrive.
func _settle_paths() -> void:
	for u in f.team("player"):
		if not Rules.pending(u):
			continue
		var res := Rules.no_gains()
		while Rules.pending(u):
			Rules.choose_path(u, _coin() if auto else await hud.choose_path(u), res)
		_actor(u).rebuild()
		_actor(u).face(u.dir, true)
		_actor(u).refresh()
		await _celebrate(u, res, "%s 晋升" % u.name)

func _celebrate(u: Unit, res: Dictionary, title := "") -> void:
	if auto:
		return
	_cinematic(true)
	cam.frame_level(_pos(u))
	await _wait(0.26)
	Sfx.play("coin")
	_actor(u).cheer(cam.yaw - 0.38)
	Fx.level_up(self, _pos(u), res.promoted)
	await _wait(0.86)
	await hud.level_up(u, res, title)
	_actor(u).face(u.dir)
	_unfocus()

# ---------------------------------------------------------------- experience
func _gain(u: Unit, amount: int) -> void:
	if not u.hero or amount <= 0 or u.lv >= Rules.LEVEL_CAP or u.hp <= 0 or result != "":
		return
	u.exp += amount
	Fx.text(self, _actor(u).feedback(), "经验 +%d" % amount, Color("9ad8ff"), 44)
	while u.exp >= 100 and u.lv < Rules.LEVEL_CAP:
		u.exp -= 100
		stats["levels"] += 1
		var res := Rules.level_up(u, rng)
		while Rules.pending(u):
			Rules.choose_path(u, _coin() if auto else await hud.choose_path(u), res)
		if res["promoted"]:
			_actor(u).rebuild()
			_actor(u).face(u.dir, true)
		_actor(u).refresh()
		await _celebrate(u, res)
	if u.lv >= Rules.LEVEL_CAP:
		u.exp = 0

# ---------------------------------------------------------------- story events, winning, losing
func _find(id: String) -> Unit:
	for u in f.units:
		if u.id == id and id != "":
			return u
	return null

func _turn_events() -> void:
	var events: Array = stage.get("events", [])
	for i in events.size():
		var e: Dictionary = events[i]
		if e.has("turn") and int(e["turn"]) == turn and not _fired.has(i):
			await _fire(i, e)

func _fire(i: int, e: Dictionary) -> void:
	_fired[i] = true
	var fresh := []
	for spec in e.get("spawn", []):
		var u := Rules.make_foe(spec, str(spec.get("team", "enemy")), 0.85 if Save.opts.get("easy", false) else 1.0)
		_add(u)
		fresh.append(u)
	if not fresh.is_empty():
		_face_foes()
		if not auto:
			cam.look(_pos(fresh[0]))
			for u in fresh:
				Fx.ring(self, _pos(u), Color("ff6a50"), 1.6, 0.6)
			Sfx.play("boom", 0.8)
			await _wait(0.7)
	await hud.dialog(e.get("say", []))

## After anything happens: hp and death events, then whether the battle is decided.
func _after() -> void:
	var events: Array = stage.get("events", [])
	for i in events.size():
		if _fired.has(i):
			continue
		var e: Dictionary = events[i]
		if e.has("hp"):
			var u := _find(str(e["hp"]))
			if u and u.hp > 0 and float(u.hp) / u.mhp < float(e.get("below", 0.5)):
				await _fire(i, e)
		elif e.has("dead"):
			var u := _find(str(e["dead"]))
			if u and u.hp <= 0:
				await _fire(i, e)
	if result != "":
		return
	var need: Array = stage.get("lose", {}).get("units", [])
	var lost := f.team("player").is_empty()
	for u in f.units:
		if u.hero and u.hp <= 0 and (u.lord or need.has(u.id)):
			lost = true
	if lost:
		await _finish("lose")
		return
	var won := false
	match stage["win"]["type"]:
		"rout":
			won = f.team("enemy").is_empty()
		"boss":
			won = true
			for u in f.units:
				if u.team == "enemy" and u.boss and u.hp > 0:
					won = false
		"reach":
			var u := f.unit_at(_goal())
			won = u != null and u.team == "player"
	if won:
		await _finish("win")

func _finish(how: String) -> void:
	if result != "":
		return
	result = how
	state = "busy"
	_clear_hover()
	hud.show_end(false)
	hud.hide_menu()
	hud.hide_list()
	hud.hide_forecast()
	hud.show_unit(null, f)
	hud.tip("")
	board.clear_tiles()
	board.set_cursor(Vector2i(-1, -1))
	if how == "win":
		for u in f.units:
			if u.hero:
				Save.party[u.id] = Rules.hero_record(u)
		if not auto:
			for u in f.team("player"):
				_actor(u).cheer(cam.yaw - 0.38)
			Sfx.play("coin")
		await hud.banner("胜　利", 1.3)
		await hud.dialog(stage.get("outro", []))
	elif how == "lose":
		await hud.banner("败　北", 1.3)
	finished.emit(how)

# ---------------------------------------------------------------- the player's orders
## Android's back button or gesture.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()

func _unhandled_input(e: InputEvent) -> void:
	if auto:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			_touch[e.index] = e.position
		else:
			_touch.erase(e.index)
		_pinch = 0.0
	elif e is InputEventScreenDrag:
		_touch[e.index] = e.position
		if _touch.size() == 2:
			var pts := _touch.values()
			var d: float = (pts[0] as Vector2).distance_to(pts[1])
			if _pinch > 0.0 and d > 1.0:
				cam.zoom(_pinch / d)
			_pinch = d
			_drag = true
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			cam.zoom(0.9)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			cam.zoom(1.1)
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			_back()
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_press = e.position
				_held = true
				_drag = false
			else:
				_held = false
				if not _drag:
					_click(board.pick(cam.cam, e.position))
	elif e is InputEventMouseMotion:
		if _held and _touch.size() < 2:
			if _drag or e.position.distance_to(_press) > 10.0:
				_drag = true
				cam.pan(e.relative)
		else:
			_point(board.pick(cam.cam, e.position))
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE:
				_back()
			KEY_Q:
				cam.turn(-1)
			KEY_E:
				cam.turn(1)
			KEY_SPACE:
				if state == "idle":
					_end_player_turn()

func _clear_hover() -> void:
	_hover = Vector2i(-1, -1)
	board.set_cursor(_hover)
	hud.show_unit(null, f)

func _point(c: Vector2i) -> void:
	if state not in ["idle", "move", "target"] or c == _hover:
		return
	_hover = c
	board.set_cursor(c)
	var u := f.unit_at(c) if f.in_map(c) else null
	hud.show_unit(u if u else _sel, f)
	if state == "move":
		if _reach.has(c) and _reach[c].stop:
			_show_ranges(f.offense(_sel, [c], _reach))
		else:
			_show_ranges(_all_ranges)
		if _reach.has(c) and _reach[c]["stop"] and c != _sel.cell():
			board.route(f.path_to(_reach, c))
			var tr := f.terr(c)
			hud.tip("%s　移动 %d / %d　防御 +%d%%　闪避 +%d%%" % [tr.name, _reach[c].c, Rules.mov_of(_sel), tr.def, tr.avoid])
		else:
			board.route([])
			hud.tip("点蓝色格子移动　·　点自己原地行动")
	if state == "target" and _pending.get("kind", "") == "skill":
		var sk: Dictionary = DB.skills[_pending["skill"]]
		board.show_tiles("area", f.skill_cells(sk, _sel.cell(), c) if _aims.has(c) else [])

func _click(c: Vector2i) -> void:
	if not f.in_map(c):
		if state == "move":
			_deselect()
		elif state == "idle":
			_clear_danger()
		return
	_point(c)
	match state:
		"idle":
			var u := f.unit_at(c)
			_clear_danger()
			if u and u.team == "player" and not u.acted:
				_select(u)
			elif u:
				_danger(u)
		"move":
			if c == _sel.cell() or (_reach.has(c) and _reach[c]["stop"]):
				_move_sel(c)
			else:
				_deselect()
		"target":
			_aim(c)

func _back() -> void:
	match state:
		"move":
			_deselect()
		"menu":
			_undo_move()
		"list":
			hud.hide_list()
			_open_menu()
		"target":
			board.clear_tiles(["attack", "both", "skill", "heal", "area"])
			_open_menu()
		"confirm":
			hud.confirmed.emit(false)
		"idle":
			_clear_danger()

func _select(u: Unit) -> void:
	Sfx.play("ui")
	_sel = u
	_actor(u).select(true)
	_origin = u.cell()
	_origin_dir = u.dir
	_reach = f.reachable(u)
	var stops := []
	for c in _reach:
		if _reach[c]["stop"]:
			stops.append(c)
	board.show_tiles("move", stops)
	_all_ranges = f.offense(u, stops, _reach)
	_show_ranges(_all_ranges)
	hud.show_unit(u, f)
	hud.show_end(false)
	hud.tip("点蓝色格子移动　·　点自己原地行动")
	state = "move"

func _show_ranges(layers: Dictionary) -> void:
	for kind in layers:
		board.show_tiles(kind, layers[kind])

func _clear_danger() -> void:
	board.clear_tiles(["danger", "attack", "both", "skill"])
	hud.show_ranges("idle")

func _danger(u: Unit) -> void:
	var reach := f.reachable(u, 0 if u.ai == "guard" else -1)
	var stops := []
	for c in reach:
		if reach[c]["stop"]:
			stops.append(c)
	board.show_tiles("danger", stops)
	_show_ranges(f.offense(u, stops, reach))
	hud.show_ranges("danger")

func _deselect() -> void:
	_actor(_sel).select(false)
	_clear_hover()
	hud.show_end(true)
	_sel = null
	board.clear_tiles(["route", "move", "attack", "both", "skill", "heal", "area"])
	hud.hide_menu()
	hud.tip(IDLE_TIP_PHONE if Device.phone() else IDLE_TIP)
	state = "idle"

func _move_sel(c: Vector2i) -> void:
	state = "busy"
	hud.tip("")
	_clear_hover()
	board.clear_tiles(["route", "move"])
	if c != _sel.cell():
		await _walk(_sel, _reach, c)
	_open_menu()

func _undo_move() -> void:
	hud.hide_menu()
	_sel.x = _origin.x
	_sel.y = _origin.y
	_sel.dir = _origin_dir
	_actor(_sel).position = board.stand_pos(_origin)
	_actor(_sel).face(_origin_dir, true)
	_select(_sel)

func _usable_items() -> Array:
	var out := []
	for id in Save.bag:
		if DB.items.get(id, {}).get("type", "") == "use":
			out.append(id)
	return out

func _open_menu() -> void:
	state = "menu"
	board.clear_tiles(["skill", "heal", "area"])
	var targets := f.targets_from(_sel, _sel.cell())
	_show_ranges(f.offense(_sel, [_sel.cell()]))
	var skills := Rules.skills_of(_sel)
	var items := [{"id": "attack", "label": "攻击", "on": not targets.is_empty()}]
	if not skills.is_empty():
		items.append({"id": "skill", "label": "技能", "on": skills.any(func(s: String) -> bool: return int(DB.skills[s]["mp"]) <= _sel.mp)})
	if not _usable_items().is_empty():
		items.append({"id": "item", "label": "道具"})
	items.append({"id": "wait", "label": "待机"})
	items.append({"id": "back", "label": "取消"})
	hud.show_menu(items)
	hud.show_unit(_sel, f)
	hud.tip("")

func _on_action(id: String) -> void:
	if state != "menu":
		return
	board.clear_tiles(["attack", "skill", "both"])
	match id:
		"attack":
			hud.hide_menu()
			_pending = {"kind": "attack"}
			_aims = []
			for t in f.targets_from(_sel, _sel.cell()):
				_aims.append(t.cell())
			var layers := f.offense(_sel, [_sel.cell()])
			board.show_tiles("attack", layers.attack + layers.both)
			hud.tip("选择攻击目标")
			state = "target"
		"skill":
			var layers := f.offense(_sel, [_sel.cell()])
			board.show_tiles("skill", layers.skill + layers.both)
			var rows := []
			for s in Rules.skills_of(_sel):
				var sk: Dictionary = DB.skills[s]
				rows.append({"id": s, "label": "%s　　MP %d" % [sk["name"], int(sk["mp"])], "sub": sk.get("desc", ""), "on": int(sk["mp"]) <= _sel.mp})
			_pending = {"kind": "skill"}
			hud.show_list("技能　（魔力 %d/%d）" % [_sel.mp, _sel.mmp], rows)
			state = "list"
		"item":
			var rows := []
			for it in _usable_items():
				rows.append({"id": it, "label": "%s　×%d" % [DB.items[it]["name"], int(Save.bag[it])], "sub": DB.items[it].get("desc", "")})
			_pending = {"kind": "item"}
			hud.show_list("道具", rows)
			state = "list"
		"wait":
			_done()
		"back":
			_undo_move()

func _on_picked(id: String) -> void:
	if state != "list":
		return
	hud.hide_list()
	if id == "":
		_open_menu()
		return
	board.clear_tiles(["attack", "skill", "both"])
	if _pending["kind"] == "skill":
		_pending["skill"] = id
		var sk: Dictionary = DB.skills[id]
		_aims = f.skill_range_cells(sk, _sel.cell())
		if not sk.has("line") and int(sk["range"][1]) == 0:
			state = "target"
			_aim(_sel.cell())
			return
		board.show_tiles("heal" if Field.helps(sk) else "skill", _aims)
		hud.tip("选择「%s」的目标" % sk["name"])
	else:
		_pending["item"] = id
		_aims = []
		for c in f.cells_in_range(_sel.cell(), 0, 1):
			var t := f.unit_at(c)
			if t and not Field.hostile(_sel, t):
				_aims.append(c)
		board.show_tiles("heal", _aims)
		hud.tip("对自己或相邻的同伴使用")
	state = "target"

func _aim(c: Vector2i) -> void:
	if not _aims.has(c):
		Sfx.play("ui", 0.7)
		return
	match _pending["kind"]:
		"attack":
			var t := f.unit_at(c)
			if await _confirm(_forecast_attack(_sel, t)):
				await _attack(_sel, t)
				_done()
		"skill":
			var sk: Dictionary = DB.skills[_pending["skill"]]
			var hits := f.skill_affected(_sel, sk, _sel.cell(), c)
			if hits.is_empty():
				hud.toast("范围内没有目标")
				if int(sk["range"][1]) == 0 and not sk.has("line"):
					_open_menu()
				return
			board.show_tiles("area", f.skill_cells(sk, _sel.cell(), c))
			if await _confirm(_forecast_skill(_sel, sk, hits)):
				board.clear_tiles(["skill", "heal", "area"])
				await _cast(_sel, str(_pending["skill"]), c)
				_done()
			elif int(sk["range"][1]) == 0 and not sk.has("line"):
				_open_menu()
		"item":
			state = "busy"
			board.clear_tiles(["heal"])
			_clear_hover()
			hud.tip("")
			await _use_item(_sel, f.unit_at(c), str(_pending["item"]))
			_done()

func _confirm(text: String) -> bool:
	state = "confirm"
	_clear_hover()
	hud.show_forecast(text)
	var ok: bool = await hud.confirmed
	hud.hide_forecast()
	state = "busy" if ok else "target"
	if ok:
		board.clear_tiles(["attack", "both", "skill", "heal", "area"])
	else:
		hud.tip("选择攻击目标" if _pending.kind == "attack" else "选择技能目标")
		hud.show_unit(_sel, f)
	return ok

static func _name(u: Unit) -> String:
	return "[color=#%s]%s[/color]" % [{"player": "6ab0ff", "ally": "7ade96", "enemy": "ff7a6e"}[u.team], u.name]

func _forecast_attack(a: Unit, d: Unit) -> String:
	var c := f.phys_calc(a, d, a.cell())
	var t := "[center]%s　→　%s\n" % [_name(a), _name(d)]
	t += "伤害 [b]%d[/b]%s　命中 %d%%　暴击 %d%%%s\n" % [c["dmg"], "（可击倒）" if int(c["dmg"]) >= d.hp else "", c["hit"], c["crit"], ("　[color=#ffe08a]%s[/color]" % c["tag"]) if c["tag"] != "" else ""]
	if f.can_counter(d, a, a.cell()):
		var b := f.phys_calc(d, a, d.cell())
		t += "[color=#ff9a8a]反击[/color]　伤害 %d　命中 %d%%　暴击 %d%%[/center]" % [b["dmg"], b["hit"], b["crit"]]
	else:
		t += "[color=#b3a78e]对方无法反击[/color][/center]"
	return t

func _forecast_skill(a: Unit, sk: Dictionary, hits: Array) -> String:
	var t := "[center]%s　「[color=#ffe08a]%s[/color]」　MP %d\n" % [_name(a), sk["name"], int(sk["mp"])]
	var rows := []
	for h in hits:
		match sk["kind"]:
			"phys", "magic":
				var c := f.skill_calc(a, h, sk, a.cell())
				rows.append("%s　伤害 %d%s　命中 %d%%" % [_name(h), c["dmg"], "（可击倒）" if int(c["dmg"]) >= h.hp else "", c["hit"]])
			"heal":
				rows.append("%s　回复 %d" % [_name(h), mini(h.mhp - h.hp, Field.heal_amount(a, sk))])
			"buff", "debuff":
				rows.append("%s　%s %s%d" % [_name(h), Rules.STAT_NAME.get(sk["stat"], sk["stat"]), "+" if sk["kind"] == "buff" else "-", int(sk["amount"])])
			"status":
				rows.append("%s　%s %d%%" % [_name(h), Rules.STATUS_NAME.get(sk["status"], sk["status"]), Field.status_chance(a, h, sk)])
			"cure":
				rows.append("%s　解除异常" % _name(h))
	return t + "\n".join(rows.slice(0, 6)) + "[/center]"

## The selected unit's turn is over.
func _done() -> void:
	state = "busy"
	hud.hide_menu()
	hud.hide_list()
	board.clear_tiles(["route", "move", "attack", "both", "skill", "heal", "area"])
	_clear_hover()
	var u := _sel
	_actor(u).select(false)
	_sel = null
	if u and u.hp > 0:
		u.acted = true
		_actor(u).set_done(true)
	await _after()
	if result != "":
		return
	hud.show_unit(null, f)
	if f.team("player").all(func(o: Unit) -> bool: return o.acted):
		await _wait(0.3)
		await _end_player_turn()
	else:
		hud.show_end(true)
		hud.tip(IDLE_TIP_PHONE if Device.phone() else IDLE_TIP)
		state = "idle"
