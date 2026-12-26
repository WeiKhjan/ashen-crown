class_name Rules
## Numbers and rules that do not need the map: stats, classes, levels.

const STATS := ["hp", "mp", "atk", "def", "mag", "spd"]
const STAT_NAME := {"hp": "生命", "mp": "魔力", "atk": "攻击", "def": "防御", "mag": "法力", "spd": "敏捷", "mov": "移动", "hit": "命中", "avoid": "闪避", "crit": "暴击"}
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

## The promotions a unit counts as having: a choice not made yet reads as the first branch.
static func path_of(u: Unit) -> String:
	return u.path.rpad(u.tier, "a").substr(0, u.tier)

## The promotion the unit stands on ({} before the first one, or for classes without a tree).
static func node(u: Unit) -> Dictionary:
	return DB.paths.get(u.cls, {}).get(path_of(u), {})

static func tier_def(u: Unit) -> Dictionary:
	var n := node(u)
	if not n.is_empty():
		return n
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
	return node(u).get("growth", cls_of(u)["growth"])

static func type_of(u: Unit) -> String:
	return str(cls_of(u)["type"])

static func move_type(u: Unit) -> String:
	return str(cls_of(u)["move"])

static func item_stat(item: String, k: String) -> int:
	if item == "" or not DB.items.has(item):
		return 0
	return int(DB.items[item].get(k, 0))

static func gear(u: Unit, k: String) -> int:
	return item_stat(u.weapon, k) + item_stat(u.armor, k) + item_stat(u.acc, k) + item_stat(u.helmet, k) + item_stat(u.boots, k)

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
	var m := int(node(u).get("mov", cls_of(u)["mov"])) + gear(u, "mov") + buff(u, "mov")
	if u.status.has("slow"):
		m -= 2
	return maxi(1, m)

static func range_of(u: Unit) -> Vector2i:
	var r: Array = tier_def(u).get("range", cls_of(u)["range"])
	return Vector2i(int(r[0]), int(r[1]))

static func can_act(u: Unit) -> bool:
	return u.hp > 0 and not u.status.has("stun") and not u.status.has("sleep")

static func skills_of(u: Unit) -> Array:
	var list: Array = (cls_of(u).get("skills", []) as Array).duplicate()
	var tree: Dictionary = DB.paths.get(u.cls, {})
	var p := path_of(u)
	for i in range(1, p.length() + 1):
		list.append_array(tree.get(p.substr(0, i), {}).get("skills", []))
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
	if it.get("caster", false) and not cls_of(u).get("caster", false):
		return false
	match it.get("type", ""):
		"weapon":
			return it["kind"] in cls_of(u).get("weapons", [])
		"armor":
			if it.get("heavy", false):
				return type_of(u) in ["sword", "lance", "axe"]
			if it.has("mag"):
				return cls_of(u).get("caster", false)
			return true
		"helmet", "boots", "acc":
			return not it.get("heavy", false) or type_of(u) in ["sword", "lance", "axe"]
	return false

static func adv(a: Unit, d: Unit) -> float:
	return float(ADV.get(type_of(a), {}).get(type_of(d), 1.0))

# ---------------------------------------------------------------- making units
static func _grown(cls_id: String, lv: int, bonus: Dictionary, promos := true) -> Dictionary:
	var c: Dictionary = DB.classes[cls_id]
	var out := {}
	for k in STATS:
		out[k] = int(round(float(c["base"][k]) + float(c["growth"][k]) * (lv - 1) + float(bonus.get(k, 0))))
	var tier := tier_for_level(cls_id, lv)
	for t in (tier if promos else 0):
		var p: Dictionary = DB.paths[cls_id]["a".repeat(t + 1)]["promo"] if DB.paths.has(cls_id) else c.get("promo", {})
		for k in STATS:
			out[k] += int(p.get(k, 0))
	return out

## Keep optional specialist gear out of the level-based enemy progression.
static func stock_weapon(cls_id: String, lv: int) -> String:
	var kinds: Array = DB.classes[cls_id].get("weapons", [])
	if kinds.is_empty():
		return ""
	var best := ""
	var fallback := ""
	var budget := 150 + lv * 110
	for id in DB.items:
		var it: Dictionary = DB.items[id]
		if it.type != "weapon" or it.kind != kinds[0] or it.get("variant", false):
			continue
		var price := int(it.get("price", 0))
		if price <= 0:
			continue
		if fallback == "" or price < int(DB.items[fallback].price):
			fallback = id
		if price <= budget and (best == "" or price > int(DB.items[best].price)):
			best = id
	return best if best != "" else fallback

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

## A hero's saved record, fresh from heroes.json; at least level min_lv. Promotions they
## are already due stay open (see pending) so that the player chooses them.
static func new_hero(id: String, min_lv := 1) -> Dictionary:
	var h: Dictionary = DB.heroes[id]
	var lv := maxi(int(h["lv"]), min_lv)
	var s := _grown(str(h["cls"]), lv, h.get("bonus", {}), false)
	return {"id": id, "cls": h["cls"], "lv": lv, "exp": 0, "tier": tier_for_level(str(h["cls"]), lv), "path": "",
		"mhp": s["hp"], "mmp": s["mp"], "atk": s["atk"], "def": s["def"], "mag": s["mag"], "spd": s["spd"],
		"weapon": h.get("weapon", ""), "armor": h.get("armor", ""), "acc": h.get("acc", ""),
		"helmet": h.get("helmet", ""), "boots": h.get("boots", "")}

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
	u.tier = tier_for_level(u.cls, u.lv)
	u.path = str(d["path"])
	u.weapon = str(d.get("weapon", ""))
	u.armor = str(d.get("armor", ""))
	u.acc = str(d.get("acc", ""))
	u.helmet = str(d.get("helmet", ""))
	u.boots = str(d.get("boots", ""))
	u.mhp = int(d["mhp"]) + gear(u, "hp")
	u.mmp = int(d["mmp"]) + gear(u, "mp")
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
		"mhp": u.mhp - gear(u, "hp"), "mmp": u.mmp - gear(u, "mp"), "atk": u.atk, "def": u.def, "mag": u.mag, "spd": u.spd,
		"weapon": u.weapon, "armor": u.armor, "acc": u.acc, "helmet": u.helmet, "boots": u.boots}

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
	if promoted:
		u.tier = nt
	_add(u, gains)
	var fresh := []
	for s in skills_of(u):
		if not before.has(s):
			fresh.append(s)
	return {"gains": gains, "promoted": promoted, "choose": promoted and pending(u), "from_title": from_title, "new_skills": fresh}

## A promotion is due and its branch has not been chosen.
static func pending(u: Unit) -> bool:
	return u.hero and DB.paths.has(u.cls) and u.path.length() < u.tier

static func no_gains() -> Dictionary:
	return {"gains": {"hp": 0, "mp": 0, "atk": 0, "def": 0, "mag": 0, "spd": 0}, "promoted": true, "choose": true, "from_title": "", "new_skills": []}

## Take branch "a" or "b" of the next promotion; adds its bonus and skills to `result`.
static func choose_path(u: Unit, branch: String, result: Dictionary) -> void:
	var before := skills_of(u)
	if result["from_title"] == "":
		result["from_title"] = title_at(u, u.path)
	u.path += branch
	var p: Dictionary = DB.paths[u.cls][u.path]["promo"]
	var extra := {}
	for k in STATS:
		extra[k] = int(p.get(k, 0))
		result["gains"][k] += extra[k]
	_add(u, extra)
	result["new_skills"] = result["new_skills"].filter(func(s: String) -> bool: return skills_of(u).has(s))
	for s in skills_of(u):
		if not before.has(s) and not result["new_skills"].has(s):
			result["new_skills"].append(s)
	# A first choice can still have the old branch's skills in `before`: list the branch's own.
	for s in DB.paths[u.cls][u.path]["skills"]:
		if u.lv >= int(s[0]) and not result["new_skills"].has(s[1]):
			result["new_skills"].append(s[1])

static func title_at(u: Unit, path: String) -> String:
	return str(cls_of(u)["tiers"][0]["name"]) if path == "" else str(DB.paths[u.cls][path]["name"])

## What a promotion changes besides numbers and skills, in words.
static func traits(n: Dictionary) -> String:
	var out := []
	if n.has("range"):
		out.append("射程 %d–%d" % [int(n["range"][0]), int(n["range"][1])])
	if n.has("mov"):
		out.append("移动 %d" % int(n["mov"]))
	if n.has("crit"):
		out.append("暴击 +%d%%" % int(n["crit"]))
	if n.has("avoid"):
		out.append("闪避 +%d%%" % int(n["avoid"]))
	if n.has("regen"):
		out.append("每回合回复 %d%% 生命" % int(n["regen"]))
	return "　".join(out)
