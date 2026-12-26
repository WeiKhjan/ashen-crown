class_name Field
extends RefCounted
## The battlefield as a grid: who stands where, where they can go, what a blow would do.

const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var map: Array = []
var w := 0
var h := 0
var units: Array = []
var rng := RandomNumberGenerator.new()

func setup(rows: Array) -> void:
	map = rows
	h = rows.size()
	w = str(rows[0]).length()

func in_map(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < w and c.y < h

func tile(c: Vector2i) -> String:
	return str(map[c.y])[c.x]

func terr(c: Vector2i) -> Dictionary:
	return DB.terrain[tile(c)]

func level(c: Vector2i) -> int:
	return int(terr(c).get("level", 0))

func alive() -> Array:
	return units.filter(func(u: Unit) -> bool: return u.hp > 0)

func team(t: String) -> Array:
	return units.filter(func(u: Unit) -> bool: return u.hp > 0 and u.team == t)

func unit_at(c: Vector2i) -> Unit:
	for u in units:
		if u.hp > 0 and u.x == c.x and u.y == c.y:
			return u
	return null

func by_id(id: String) -> Unit:
	for u in units:
		if u.id == id and id != "":
			return u
	return null

static func hostile(a: Unit, b: Unit) -> bool:
	return (a.team == "enemy") != (b.team == "enemy")

static func dist(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

func cost(u: Unit, c: Vector2i) -> int:
	return int(terr(c)["cost"][Rules.move_type(u)])

## Every tile the unit can get to: cell -> {c: cost, prev: cell or null, stop: may end there}.
func reachable(u: Unit, budget := -1) -> Dictionary:
	var mov := Rules.mov_of(u) if budget < 0 else budget
	var best := {u.cell(): {"c": 0, "prev": null, "stop": true}}
	var open := [u.cell()]
	while not open.is_empty():
		var bi := 0
		for i in open.size():
			if best[open[i]]["c"] < best[open[bi]]["c"]:
				bi = i
		var cur: Vector2i = open[bi]
		open.remove_at(bi)
		for d in DIRS:
			var n: Vector2i = cur + d
			if not in_map(n):
				continue
			var nc: int = best[cur]["c"] + cost(u, n)
			if nc > mov:
				continue
			var o := unit_at(n)
			if o and hostile(o, u):
				continue
			if best.has(n) and best[n]["c"] <= nc:
				continue
			best[n] = {"c": nc, "prev": cur, "stop": o == null}
			open.append(n)
	return best

func path_to(reach: Dictionary, c: Vector2i) -> Array:
	var path := []
	var k = c
	while k != null and reach.has(k):
		path.push_front(k)
		k = reach[k]["prev"]
	return path

func cells_in_range(c: Vector2i, r0: int, r1: int) -> Array:
	var out := []
	for dy in range(-r1, r1 + 1):
		for dx in range(-r1, r1 + 1):
			var d := absi(dx) + absi(dy)
			var n := c + Vector2i(dx, dy)
			if d >= r0 and d <= r1 and in_map(n):
				out.append(n)
	return out

func targets_from(u: Unit, from: Vector2i) -> Array:
	var r := Rules.range_of(u)
	var out := []
	for o in units:
		if o.hp > 0 and hostile(u, o):
			var d := dist(from, o.cell())
			if d >= r.x and d <= r.y:
				out.append(o)
	return out

# ---------------------------------------------------------------- skills
static func helps(sk: Dictionary) -> bool:
	return sk["kind"] in ["heal", "buff", "cure"]

static func step_toward(from: Vector2i, to: Vector2i) -> Vector2i:
	var v := to - from
	if v == Vector2i.ZERO:
		return Vector2i(0, 1)
	return Vector2i(signi(v.x), 0) if absi(v.x) >= absi(v.y) else Vector2i(0, signi(v.y))

## Where the skill may be aimed from `from`.
func skill_range_cells(sk: Dictionary, from: Vector2i) -> Array:
	var r: Array = sk["range"]
	if sk.has("line"):
		var out := []
		for d in DIRS:
			for i in range(1, int(sk["line"]) + 1):
				if in_map(from + d * i):
					out.append(from + d * i)
		return out
	return cells_in_range(from, int(r[0]), int(r[1]))

## The tiles the skill covers when aimed at `aim`.
func skill_cells(sk: Dictionary, from: Vector2i, aim: Vector2i) -> Array:
	if sk.has("line"):
		var d := step_toward(from, aim)
		var out := []
		for i in range(1, int(sk["line"]) + 1):
			if in_map(from + d * i):
				out.append(from + d * i)
		return out
	if sk.has("area"):
		return cells_in_range(aim, 0, int(sk["area"]))
	return [aim]

## Disjoint layers for the move preview and the action menu. A splash can
## reach beyond the aim radius. Support spells never imply a hostile target.
func offense(u: Unit, origins: Array, movement := {}) -> Dictionary:
	var reach := {}
	var weapon := Rules.range_of(u)
	var spells := []
	for id in Rules.skills_of(u):
		var sk: Dictionary = DB.skills[id]
		if not helps(sk) and int(sk.mp) <= u.mp:
			spells.append(sk)
	for origin in origins:
		for c in cells_in_range(origin, weapon.x, weapon.y):
			reach[c] = int(reach.get(c, 0)) | 1
		for sk in spells:
			for aim in skill_range_cells(sk, origin):
				# A line's legal aims already cover all cells along that line.
				if sk.has("area"):
					for c in skill_cells(sk, origin, aim):
						reach[c] = int(reach.get(c, 0)) | 2
				else:
					reach[aim] = int(reach.get(aim, 0)) | 2
	var layers := {"attack": [], "skill": [], "both": []}
	for c in reach:
		if movement.has(c) and movement[c].stop:
			continue
		var occupant := unit_at(c)
		if (occupant and not hostile(u, occupant)) or (not occupant and cost(u, c) >= 99):
			continue
		var layer: String = ["", "attack", "skill", "both"][reach[c]]
		layers[layer].append(c)
	return layers

## Who the skill touches when u casts it from `from` at `aim` (u counts as standing on `from`).
func skill_affected(u: Unit, sk: Dictionary, from: Vector2i, aim: Vector2i) -> Array:
	var out := []
	var friendly := helps(sk)
	for c in skill_cells(sk, from, aim):
		var o := unit_at(c)
		if o == u and c != from:
			o = null
		if c == from:
			o = u
		if o == null or out.has(o):
			continue
		if friendly != hostile(u, o):
			out.append(o)
	return out

# ---------------------------------------------------------------- blows
## Flank and high-ground multiplier for a blow from `from` on d.
func pos_mult(from: Vector2i, d: Unit) -> Dictionary:
	var m := 1.0
	var tag := ""
	var toward := step_toward(d.cell(), from)
	var dot := toward.x * d.dir.x + toward.y * d.dir.y
	if from != d.cell():
		if dot < 0:
			m *= 1.3
			tag = "背袭"
		elif dot == 0:
			m *= 1.15
			tag = "侧袭"
	var dh := clampi(level(from) - level(d.cell()), -2, 2)
	if dh != 0:
		m *= 1.0 + dh * 0.1
		tag += ("·" if tag != "" else "") + ("居高" if dh > 0 else "仰攻")
	return {"m": m, "tag": tag}

func phys_calc(a: Unit, d: Unit, from: Vector2i, sk: Dictionary = {}) -> Dictionary:
	if sk.is_empty() and Rules.type_of(a) == "mage":
		return mag_calc(a, d, {"power": 2})   # a mage's plain attack is a small bolt of magic
	var t := terr(d.cell())
	var power := int(sk.get("power", 0))
	var dmg: float = float(Rules.atk_of(a) + power) - round(Rules.def_of(d) * (1.0 + float(t["def"]) / 100.0) * 0.75)
	var pos := pos_mult(from, d)
	var adv := Rules.adv(a, d)
	var holy := 1.0
	if Rules.type_of(d) == "ash":
		if sk.has("holy"):
			holy = float(sk["holy"])
		elif DB.items.get(a.weapon, {}).get("holy", false):
			holy = 1.3
	dmg = maxf(1.0, round(dmg * adv * pos["m"] * holy))
	var sure: bool = sk.get("sure", false)
	var speed_gap := Rules.spd_of(a) - Rules.spd_of(d)
	var accuracy := 88 + speed_gap * 2 + Rules.gear(a, "hit") - (35 if a.status.has("blind") else 0)
	var dodge := int(t["avoid"]) + int(Rules.node(d).get("avoid", 0)) + Rules.gear(d, "avoid")
	var hit := 100 if sure else clampi(accuracy - dodge, 30, 100)
	if d.status.has("sleep") or d.status.has("stun"):
		hit = 100
	var crit := clampi(3 + maxi(0, speed_gap) + Rules.gear(a, "crit") + (5 if Rules.type_of(a) == "bow" else 0) + (5 if a.boss else 0) + int(sk.get("crit", 0)) + int(Rules.node(a).get("crit", 0)), 0, 70)
	return {"dmg": int(dmg), "hit": hit, "crit": crit, "adv": adv * holy, "tag": pos["tag"]}

func mag_calc(a: Unit, d: Unit, sk: Dictionary) -> Dictionary:
	var dmg := float(sk.get("power", 0)) + Rules.mag_of(a) * 0.85 - (Rules.def_of(d) * 0.35 + Rules.mag_of(d) * 0.35)
	var adv := Rules.adv(a, d)
	if sk.has("holy") and Rules.type_of(d) == "ash":
		adv *= float(sk["holy"])
	return {"dmg": int(maxf(1.0, round(dmg * adv))), "hit": 100, "crit": 0, "adv": adv, "tag": ""}

func skill_calc(a: Unit, d: Unit, sk: Dictionary, from: Vector2i) -> Dictionary:
	return mag_calc(a, d, sk) if sk["kind"] == "magic" else phys_calc(a, d, from, sk)

static func heal_amount(a: Unit, sk: Dictionary) -> int:
	return int(sk.get("power", 0)) + int(round(Rules.mag_of(a) * 0.8))

static func status_chance(a: Unit, d: Unit, sk: Dictionary) -> int:
	if d.boss and str(sk.get("status", "")) in ["stun", "sleep"]:
		return 0
	if DB.items.get(d.acc, {}).get("immune", false):
		return 0
	return clampi(int(sk.get("chance", 0)) + (Rules.mag_of(a) - Rules.mag_of(d)) * 2, 10, 95)

func can_counter(d: Unit, a: Unit, a_cell: Vector2i) -> bool:
	if not Rules.can_act(d):
		return false
	var r := Rules.range_of(d)
	var dd := dist(a_cell, d.cell())
	return dd >= r.x and dd <= r.y

static func face(u: Unit, to: Vector2i) -> void:
	if to != u.cell():
		u.dir = step_toward(u.cell(), to)
