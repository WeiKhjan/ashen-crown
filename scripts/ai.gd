class_name AI
## Chooses what a unit does this turn.
## plan() -> {move: Vector2i, kind: "attack"|"skill"|"wait", target: Unit, skill: String, aim: Vector2i}

static func plan(f: Field, u: Unit) -> Dictionary:
	var here := u.cell()
	var foes := f.alive().filter(func(o: Unit) -> bool: return Field.hostile(u, o))
	var wait := {"move": here, "kind": "wait"}
	if foes.is_empty():
		return wait
	var reach := f.reachable(u, 0 if u.ai == "guard" else -1)
	if u.ai == "hold":
		var near := 99
		for o in foes:
			near = mini(near, Field.dist(here, o.cell()))
		if near > Rules.mov_of(u) + Rules.range_of(u).y + 1 and u.hp >= u.mhp:
			return wait
		u.ai = "charge"
	var best := {}
	var best_score := 0.0
	# Heroes played by the AI (tests, auto-battle) weigh the blows they would take.
	var danger := threats(f, u) if u.team == "player" else {}
	var skills := Rules.skills_of(u).filter(func(s: String) -> bool: return int(DB.skills[s]["mp"]) <= u.mp)
	var friends := f.alive().filter(func(o: Unit) -> bool: return not Field.hostile(u, o))
	for c in reach:
		if not reach[c]["stop"]:
			continue
		var ground := float(f.terr(c)["def"]) * 0.08 - float(reach[c]["c"]) * 0.01 - _risk(u, danger, c)
		for t in f.targets_from(u, c):
			var calc := f.phys_calc(u, t, c)
			var s := _strike_score(f, u, t, c, calc, true) + ground
			if s > best_score:
				best_score = s
				best = {"move": c, "kind": "attack", "target": t}
		for sid in skills:
			var sk: Dictionary = DB.skills[sid]
			var r: Array = sk["range"]
			var aims := []
			if sk.has("line") or (int(r[1]) == 0):
				aims = f.skill_range_cells(sk, c) if sk.has("line") else [c]
			else:
				for o in (friends if Field.helps(sk) else foes):
					var d := Field.dist(c, o.cell() if o != u else c)
					if d >= int(r[0]) and d <= int(r[1]):
						aims.append(o.cell() if o != u else c)
			for aim in aims:
				var hit := f.skill_affected(u, sk, c, aim)
				if hit.is_empty():
					continue
				var s := _skill_score(f, u, sk, c, hit) + ground
				if s > best_score:
					best_score = s
					best = {"move": c, "kind": "skill", "skill": sid, "aim": aim}
	if not best.is_empty():
		return best
	if u.ai == "guard":
		return wait
	# Nothing in reach: close in on the nearest foe.
	var far := f.reachable(u, 999)
	var goal = null
	var goal_cost := 99999
	for o in foes:
		for d in Field.DIRS:
			var n: Vector2i = o.cell() + d
			if far.has(n) and int(far[n]["c"]) < goal_cost and (far[n]["stop"] or n == here):
				goal = n
				goal_cost = int(far[n]["c"])
	if goal == null:
		return wait
	var to := here
	for step in f.path_to(far, goal):
		if reach.has(step) and reach[step]["stop"] and float(danger.get(step, 0.0)) < u.hp * (0.3 if u.lord else 0.5):
			to = step
	return {"move": to, "kind": "wait"}

## For each tile, the damage u could expect there from every foe able to reach it next turn.
static func threats(f: Field, u: Unit) -> Dictionary:
	var out := {}
	for e in f.alive():
		if not Field.hostile(u, e) or not Rules.can_act(e):
			continue
		var calc := f.phys_calc(e, u, e.cell())
		var dmg := float(calc["dmg"]) * float(calc["hit"]) / 100.0
		var r := Rules.range_of(e)
		for sid in Rules.skills_of(e):
			var sk: Dictionary = DB.skills[sid]
			if sk["kind"] in ["phys", "magic"] and int(sk["mp"]) <= e.mp:
				dmg = maxf(dmg, float(f.skill_calc(e, u, sk, e.cell())["dmg"]))
				r.y = maxi(r.y, int(sk["range"][1]) + int(sk.get("area", 0)))
		var reach := f.reachable(e, 0 if e.ai == "guard" else -1)
		var seen := {}
		for c in reach:
			if reach[c]["stop"]:
				for n in f.cells_in_range(c, mini(r.x, 1), r.y):
					seen[n] = true
		for n in seen:
			out[n] = float(out.get(n, 0.0)) + dmg
	return out

static func _risk(u: Unit, danger: Dictionary, c: Vector2i) -> float:
	var t := float(danger.get(c, 0.0))
	if t <= 0.0:
		return 0.0
	var k := 0.35 if t < u.hp * 0.5 else (0.9 if t < u.hp else 1.6)
	return t * k * (1.6 if u.lord else 1.0)

static func _strike_score(f: Field, u: Unit, t: Unit, from: Vector2i, calc: Dictionary, counters: bool) -> float:
	var dmg := minf(float(calc["dmg"]), float(t.hp))
	var s := dmg * float(calc["hit"]) / 100.0
	if calc["dmg"] >= t.hp:
		s += 30.0
	if t.lord:
		s += 8.0
	if counters and calc["dmg"] < t.hp and f.can_counter(t, u, from):
		var back := f.phys_calc(t, u, t.cell())
		s -= float(back["dmg"]) * float(back["hit"]) / 100.0 * (0.9 if back["dmg"] >= u.hp else 0.3)
	return maxf(s, 0.5)

static func _skill_score(f: Field, u: Unit, sk: Dictionary, from: Vector2i, hit: Array) -> float:
	var s := 0.0
	for t in hit:
		match sk["kind"]:
			"phys", "magic":
				s += _strike_score(f, u, t, from, f.skill_calc(u, t, sk, from), false) * 1.05
			"heal":
				var lost: int = t.mhp - t.hp
				if lost * 10 >= t.mhp * 3:
					s += minf(float(lost), float(Field.heal_amount(u, sk))) * 1.3
			"buff":
				if Rules.buff(t, str(sk["stat"])) <= 0:
					s += 3.0
			"debuff":
				if Rules.buff(t, str(sk["stat"])) >= 0:
					s += 6.0
			"status":
				if not t.status.has(sk["status"]):
					s += float(Field.status_chance(u, t, sk)) * 0.12
			"cure":
				if not t.status.is_empty():
					s += 10.0
	# A buff only earns its turn when a fight is near.
	if sk["kind"] == "buff":
		var near := 99
		for o in f.alive():
			if Field.hostile(u, o):
				near = mini(near, Field.dist(from, o.cell()))
		if near > 5:
			return 0.0
	return s - float(sk["mp"]) * 0.05
