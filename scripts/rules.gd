class_name Rules
## Numbers and rules that do not need the map: stats, classes, levels.

const STATS := ["hp", "mp", "atk", "def", "mag", "spd"]
const STAT_NAME := {"hp": "生命", "mp": "魔力", "atk": "攻击", "def": "防御", "mag": "法力", "spd": "敏捷"}
const STATUS_NAME := {"stun": "晕眩", "slow": "迟缓", "poison": "中毒", "sleep": "沉睡", "blind": "目盲"}
const TYPE_NAME := {"sword": "剑", "lance": "枪", "axe": "斧", "bow": "弓", "mage": "法", "cleric": "圣", "dagger": "匕", "ash": "烬"}
## ADV[attacker type][defender type] = damage multiplier.
const ADV := {
	"sword": {"axe": 1.2, "lance": 0.85},
	"axe": {"lance": 1.2, "sword": 0.85},
	"lance": {"sword": 1.2, "axe": 0.85},
	"dagger": {"mage": 1.25, "cleric": 1.25, "bow": 1.2},
	"bow": {"dagger": 1.15},
	"cleric": {"ash": 1.5},
	"ash": {"cleric": 0.8},
}
const LEVEL_CAP := 30
const WEAPON_LOOK := {"sword": "sword", "lance": "lance", "axe": "axe", "bow": "bow", "staff": "staff", "mace": "mace", "dagger": "dagger"}

static func cls_of(u: Unit) -> Dictionary:
	return DB.classes[u.cls]

static func alt_of(u: Unit):
	var a = cls_of(u).get("alt")
	return a if a != null and u.path == "b" and u.tier >= int(a["at"]) else null

static func tier_def(u: Unit) -> Dictionary:
	var a = alt_of(u)
	if a != null:
		var at: Array = a["tiers"]
		return at[mini(u.tier - int(a["at"]), at.size() - 1)]
	var t: Array = cls_of(u)["tiers"]
	return t[mini(u.tier, t.size() - 1)]

static func class_title(u: Unit) -> String:
	return str(tier_def(u)["name"])

static func tier_for_level(cls_id: String, lv: int) -> int:
	var t := 0
	var tiers: Array = DB.classes[cls_id]["tiers"]
	for i in tiers.size():
		if lv >= int(tiers[i]["lv"]):
			t = i
	return t

static func growth_of(u: Unit) -> Dictionary:
	var a = alt_of(u)
	return a["growth"] if a != null else cls_of(u)["growth"]

static func type_of(u: Unit) -> String:
	return str(cls_of(u)["type"])

static func move_type(u: Unit) -> String:
	return str(cls_of(u)["move"])

static func item_stat(item: String, k: String) -> int:
	if item == "" or not DB.items.has(item):
		return 0
	return int(DB.items[item].get(k, 0))

static func gear(u: Unit, k: String) -> int:
	return item_stat(u.weapon, k) + item_stat(u.armor, k) + item_stat(u.acc, k)

static func buff(u: Unit, stat: String) -> int:
	var v := 0
	for b in u.buffs:
		if b["stat"] == stat:
			v += int(b["amount"])
	return v

static func atk_of(u: Unit) -> int:
	return maxi(0, u.atk + gear(u, "atk") + buff(u, "atk"))

static func def_of(u: Unit) -> int:
	return maxi(0, u.def + gear(u, "def") + buff(u, "def"))

static func mag_of(u: Unit) -> int:
	return maxi(0, u.mag + gear(u, "mag") + buff(u, "mag"))

static func spd_of(u: Unit) -> int:
	return maxi(0, u.spd + gear(u, "spd") + buff(u, "spd") - (4 if u.status.has("slow") else 0))

static func mov_of(u: Unit) -> int:
	var m := int(cls_of(u)["mov"]) + buff(u, "mov")
	if u.status.has("slow"):
		m -= 2
	return maxi(1, m)

static func range_of(u: Unit) -> Vector2i:
	var r: Array = tier_def(u).get("range", cls_of(u)["range"])
	return Vector2i(int(r[0]), int(r[1]))

static func can_act(u: Unit) -> bool:
	return u.hp > 0 and not u.status.has("stun") and not u.status.has("sleep")

static func skills_of(u: Unit) -> Array:
	var a = alt_of(u)
	var list: Array = a["skills"] if a != null and a.has("skills") else cls_of(u).get("skills", [])
	var out := []
	for s in list:
		if u.lv >= int(s[0]) and DB.skills.has(s[1]) and not out.has(s[1]):
			out.append(s[1])
	return out

static func weapon_kind(u: Unit) -> String:
	if u.weapon != "" and DB.items.has(u.weapon):
		return str(DB.items[u.weapon].get("kind", ""))
	var w: Array = cls_of(u).get("weapons", [])
	return str(w[0]) if w.size() > 0 else ""

static func can_equip(u: Unit, item: String) -> bool:
	var it: Dictionary = DB.items.get(item, {})
	match it.get("type", ""):
		"weapon":
			return it["kind"] in cls_of(u).get("weapons", [])
		"armor":
			if it.get("heavy", false):
				return type_of(u) in ["sword", "lance", "axe"]
			if it.has("mag"):
				return cls_of(u).get("caster", false)
			return true
		"acc":
			return true
	return false

static func adv(a: Unit, d: Unit) -> float:
	return float(ADV.get(type_of(a), {}).get(type_of(d), 1.0))

# ---------------------------------------------------------------- making units
static func _grown(cls_id: String, lv: int, bonus: Dictionary) -> Dictionary:
	var c: Dictionary = DB.classes[cls_id]
	var out := {}
	for k in STATS:
		out[k] = int(round(float(c["base"][k]) + float(c["growth"][k]) * (lv - 1) + float(bonus.get(k, 0))))
	var tier := tier_for_level(cls_id, lv)
	for t in tier:
		for k in STATS:
			out[k] += int(c.get("promo", {}).get(k, 0))
	return out

## The best weapon of a kind a fighter of this level would carry.
static func stock_weapon(cls_id: String, lv: int) -> String:
	var kinds: Array = DB.classes[cls_id].get("weapons", [])
	if kinds.is_empty():
		return ""
	var best := ""
	var budget := 150 + lv * 110
	for id in DB.items:
		var it: Dictionary = DB.items[id]
		if it.get("type") == "weapon" and it.get("kind") == kinds[0] and int(it.get("price", 0)) > 0 and int(it["price"]) <= budget:
			if best == "" or int(it["price"]) > int(DB.items[best]["price"]):
				best = id
	if best == "":
		for id in DB.items:
			var it: Dictionary = DB.items[id]
			if it.get("type") == "weapon" and it.get("kind") == kinds[0] and int(it.get("price", 0)) > 0:
				if best == "" or int(it["price"]) < int(DB.items[best]["price"]):
					best = id
	return best

static func make_foe(spec: Dictionary, team: String, hard := 1.0) -> Unit:
	var u := Unit.new()
	u.cls = str(spec["cls"])
	u.team = team
	u.lv = int(spec.get("lv", 1))
	u.tier = tier_for_level(u.cls, u.lv)
	u.path = "a"
	var s := _grown(u.cls, u.lv, {})
	u.boss = spec.get("boss", false)
	u.mhp = int(round(s["hp"] * (1.45 if u.boss else 1.0) * hard))
	u.mmp = s["mp"]
	u.atk = int(round(s["atk"] * hard)) + (1 if u.boss else 0)
	u.def = s["def"] + (1 if u.boss else 0)
	u.mag = s["mag"]
	u.spd = s["spd"]
	u.hp = u.mhp
	u.mp = u.mmp
	u.x = int(spec["x"])
	u.y = int(spec["y"])
	u.ai = str(spec.get("ai", "charge"))
	u.id = str(spec.get("id", ""))
	u.drop = str(spec.get("drop", ""))
	u.weapon = str(spec.get("weapon", stock_weapon(u.cls, u.lv)))
	u.name = str(spec.get("name", class_title(u)))
	u.look = spec.get("look", {})
	if spec.has("npc") and DB.npcs.has(spec["npc"]):
		var n: Dictionary = DB.npcs[spec["npc"]]
		u.name = str(n["name"])
		u.look = n.get("look", {})
	u.dir = Vector2i(0, 1)
	return u

## A hero's saved record, fresh from heroes.json; at least level min_lv.
static func new_hero(id: String, min_lv := 1) -> Dictionary:
	var h: Dictionary = DB.heroes[id]
	var lv := maxi(int(h["lv"]), min_lv)
	var s := _grown(str(h["cls"]), lv, h.get("bonus", {}))
	return {"id": id, "cls": h["cls"], "lv": lv, "exp": 0, "tier": tier_for_level(str(h["cls"]), lv), "path": "a" if tier_for_level(str(h["cls"]), lv) > 0 else "",
		"mhp": s["hp"], "mmp": s["mp"], "atk": s["atk"], "def": s["def"], "mag": s["mag"], "spd": s["spd"],
		"weapon": h.get("weapon", ""), "armor": h.get("armor", ""), "acc": h.get("acc", "")}

static func unit_from_hero(d: Dictionary) -> Unit:
	var h: Dictionary = DB.heroes[d["id"]]
	var u := Unit.new()
	u.id = str(d["id"])
	u.name = str(h["name"])
	u.cls = str(d["cls"])
	u.team = "player"
	u.hero = true
	u.lord = h.get("lord", false)
	u.lv = int(d["lv"])
	u.exp = int(d["exp"])
	u.tier = int(d["tier"])
	u.path = str(d["path"])
	u.weapon = str(d.get("weapon", ""))
	u.armor = str(d.get("armor", ""))
	u.acc = str(d.get("acc", ""))
	u.mhp = int(d["mhp"]) + gear(u, "hp")
	u.mmp = int(d["mmp"])
	u.atk = int(d["atk"])
	u.def = int(d["def"])
	u.mag = int(d["mag"])
	u.spd = int(d["spd"])
	u.hp = u.mhp
	u.mp = u.mmp
	u.look = h.get("look", {})
	u.dir = Vector2i(1, 0)
	return u

static func hero_record(u: Unit) -> Dictionary:
	return {"id": u.id, "cls": u.cls, "lv": u.lv, "exp": u.exp, "tier": u.tier, "path": u.path,
		"mhp": u.mhp - gear(u, "hp"), "mmp": u.mmp, "atk": u.atk, "def": u.def, "mag": u.mag, "spd": u.spd,
		"weapon": u.weapon, "armor": u.armor, "acc": u.acc}

# ---------------------------------------------------------------- experience
static func exp_for(u: Unit, t: Unit, killed: bool) -> int:
	var e := 24.0 + (t.lv - u.lv) * 6.0 + (10.0 if t.boss else 0.0)
	if killed:
		e = e * 3.0 + (40.0 if t.boss else 0.0)
	return clampi(int(round(e)), 1, 100)

static func _add(u: Unit, gains: Dictionary) -> void:
	u.mhp += int(gains.get("hp", 0))
	u.hp += int(gains.get("hp", 0))
	u.mmp += int(gains.get("mp", 0))
	u.mp += int(gains.get("mp", 0))
	u.atk += int(gains.get("atk", 0))
	u.def += int(gains.get("def", 0))
	u.mag += int(gains.get("mag", 0))
	u.spd += int(gains.get("spd", 0))

## One level up. Returns {gains, promoted, choose, from_title, new_skills}; when `choose`
## is set the caller picks a branch with choose_path() before the promotion bonus lands.
static func level_up(u: Unit, rng: RandomNumberGenerator) -> Dictionary:
	var before := skills_of(u)
	var from_title := class_title(u)
	u.lv += 1
	var g := growth_of(u)
	var gains := {}
	for k in STATS:
		var v := float(g[k])
		gains[k] = int(floor(v)) + (1 if rng.randf() < fmod(v, 1.0) else 0)
	var nt := tier_for_level(u.cls, u.lv)
	var promoted := nt > u.tier
	var c := cls_of(u)
	var choose: bool = promoted and c.has("alt") and nt == int(c["alt"]["at"]) and u.path == ""
	if promoted:
		u.tier = nt
		if not choose:
			if u.path == "":
				u.path = "a"
			var a = alt_of(u)
			var p: Dictionary = a["promo"] if a != null else c.get("promo", {})
			for k in STATS:
				gains[k] += int(p.get(k, 0))
	_add(u, gains)
	var fresh := []
	for s in skills_of(u):
		if not before.has(s):
			fresh.append(s)
	return {"gains": gains, "promoted": promoted, "choose": choose, "from_title": from_title, "new_skills": fresh}

static func choose_path(u: Unit, path: String, result: Dictionary) -> void:
	var before := skills_of(u)
	u.path = path
	var a = alt_of(u)
	var p: Dictionary = a["promo"] if a != null else cls_of(u).get("promo", {})
	var extra := {}
	for k in STATS:
		extra[k] = int(p.get(k, 0))
		result["gains"][k] += extra[k]
	_add(u, extra)
	for s in skills_of(u):
		if not before.has(s) and not result["new_skills"].has(s):
			result["new_skills"].append(s)
	if u.weapon != "" and not can_equip(u, u.weapon):
		u.weapon = ""
