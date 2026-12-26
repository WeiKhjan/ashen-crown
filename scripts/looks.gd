class_name Looks
## The wardrobe: what each class wears at each rank, as a look for Chibi.create().
## A northern medieval kit in earth colours: humble at rank 0, splendid by rank 2.

const STEEL := Color("8f969e")
const OLD_STEEL := Color("6f757c")
const BLACK_STEEL := Color("3a3d43")
const MAIL := Color("7b8087")
const HIDE := Color("5a3f28")
const DARK_HIDE := Color("35261b")
const TAN := Color("7d5c3a")
const LINEN := Color("8f8a7c")
const WOOL := Color("4d4438")
const GILT := Color("b3904a")
const BRASS := Color("8c7544")
const WOLF := Color("6d6459")
const BEAR := Color("3d2f24")
const SNOW := Color("cfc8ba")
const DUKE := Color("6b1f1d")
const SOOT := Color("26242a")
const ALLY := Color("4f5f3c")

## cls_id: a key of data/classes.json. tier: 0, 1, 2. path: the promotions taken ("a", "b", "aa", "ab", "ba", "bb"). team: "player", "ally" or "enemy".
## extra: overrides from the data files; colours are hex strings without "#".
static func build(cls_id: String, tier: int, path: String, team: String, extra: Dictionary, weapon_kind: String) -> Dictionary:
	tier = clampi(tier, 0, 2)
	var b := path.begins_with("b") and tier > 0
	var turn := path.substr(0, 2) if tier == 2 else ""
	var cloth := Color("4b5568")
	if team == "ally":
		cloth = ALLY
	elif team == "enemy":
		cloth = DUKE
	if extra.has("color"):
		cloth = Color(str(extra["color"]))
	var look := {}
	match cls_id:
		"squire":
			look = _duelist(tier, cloth) if b else _knight(tier, cloth)
		"guard":
			look = _halberdier(tier, cloth) if b else _guard(tier, cloth)
		"lancer":
			look = _oathknight(tier, cloth) if b else _lancer(tier, cloth)
		"archer":
			look = _crossbow(tier, cloth) if b else _ranger(tier, cloth)
		"fighter":
			look = _captain(tier, cloth) if b else _fighter(tier, cloth)
		"mage":
			look = _ashmage(tier, cloth) if b else _mage(tier, cloth)
		"cleric":
			look = _battlesister(tier, cloth) if b else _cleric(tier, cloth)
		"rogue":
			look = _thrower(tier, cloth) if b else _rogue(tier, cloth)
		"bandit":
			look = _bandit(tier, cloth if extra.has("color") or team == "ally" else Color("55432f"))
		"soldier":
			look = _soldier(tier, cloth)
		"pikeman":
			look = _pikeman(tier, cloth)
		"bowman":
			look = _bowman(tier, cloth)
		"ironclad":
			look = _ironclad(tier, cloth)
		"warlock":
			look = _warlock(tier, cloth if extra.has("color") else Color("4a474a"))
		"ashen":
			look = _ashen(tier)
		"warlord":
			look = _warlord(tier, cloth)
		_:
			look = _knight(0, cloth)
	if turn.ends_with("b"):
		look.merge(_other(cls_id, turn, cloth), true)
	if weapon_kind != "":
		look["weapon"] = _arm(cls_id, tier, b, weapon_kind)
	if not look.has("hair"):
		look["hair"] = Color("3b2a1d")
	# What the character's own data says goes over the uniform.
	for k in ["female", "beard", "hair_style", "helm", "size"]:
		if k == "helm" and (cls_id == "rogue" and b or turn.ends_with("b")):
			continue   # these promotions change what is on the head
		if extra.has(k):
			look[k] = extra[k]
	for k in ["hair", "helm_color", "cape", "fur", "skin"]:
		if extra.has(k):
			look[k] = Color(str(extra[k]))
	if extra.has("helm") and look.get("helm", "") == extra["helm"] and not extra.has("helm_color"):
		match str(extra["helm"]):
			"circlet", "crown":
				look["helm_color"] = GILT
			"hood", "veil", "wizard":
				look["helm_color"] = cloth.darkened(0.12)
			"great", "nasal", "kettle", "barbute", "sallet":
				look["helm_color"] = BLACK_STEEL.lightened(0.12) if cls_id == "warlord" else OLD_STEEL
	if look.get("helm", "") in ["circlet", "crown", "hood", "veil", "wizard"]:
		look.erase("plume")
	return look

static func _arm(cls: String, tier: int, b: bool, kind: String) -> String:
	if cls == "guard" and b and kind == "lance":
		return "halberd"
	if cls == "archer" and b and kind == "bow":
		return "crossbow"
	if cls == "pikeman" and kind == "lance":
		return "spear"
	if kind == "sword" and (cls == "warlord" or cls == "ashen" and tier > 0):
		return "greatsword"
	return kind

static func _dim(c: Color, k := 0.25) -> Color:
	return c.darkened(k)

# ---------------------------------------------------------------- heroes
static func _knight(t: int, c: Color) -> Dictionary:
	match t:
		0:
			return {"torso": [c, "quilt"], "arms": [LINEN, "cloth"], "forearms": [LINEN, "cloth"], "hands": [HIDE, "leather"],
				"legs": [WOOL, "cloth"], "feet": [HIDE, "leather"], "skirt": [c, "quilt", 0.34], "hem": _dim(c, 0.35),
				"belt": HIDE, "strap": HIDE, "bracers": [HIDE, "leather"], "pouch": TAN}
		1:
			return {"torso": [c, "cloth"], "arms": [MAIL, "mail"], "forearms": [MAIL, "mail"], "hands": [HIDE, "leather"],
				"legs": [MAIL, "mail"], "feet": [DARK_HIDE, "leather"], "underskirt": [MAIL, "mail", 0.5], "skirt": [c, "cloth", 0.32], "hem": _dim(c, 0.4),
				"belt": DARK_HIDE, "pauldrons": STEEL, "bracers": [STEEL, "plate"], "knees": STEEL, "gorget": [MAIL, "mail"],
				"cape": _dim(c, 0.3), "cape_len": 0.62, "shield": c, "shield_kind": "heater", "blade": Color("c3c8ce")}
	return {"torso": [STEEL, "plate"], "arms": [STEEL, "plate"], "forearms": [STEEL, "plate"], "hands": [STEEL, "plate"],
		"legs": [STEEL, "plate"], "feet": [STEEL, "plate"], "underskirt": [MAIL, "mail", 0.44], "tabard": [c, "cloth", 0.6], "hem": GILT,
		"belt": DARK_HIDE, "buckle": GILT, "trim": GILT, "pauldrons": Color("a4abb3"), "bracers": [Color("a4abb3"), "plate"], "knees": Color("a4abb3"),
		"gorget": [STEEL, "plate"], "cape": c, "cape_len": 0.86, "fur": SNOW, "fur_size": 0.8, "helm": "circlet", "helm_color": GILT,
		"shield": c, "shield_kind": "heater", "shield_band": GILT, "blade": Color("d6dade")}

static func _duelist(t: int, c: Color) -> Dictionary:
	if t == 1:
		return {"torso": [HIDE, "leather"], "arms": [c, "cloth"], "forearms": [c, "cloth"], "hands": [DARK_HIDE, "leather"],
			"legs": [WOOL, "cloth"], "feet": [DARK_HIDE, "leather"], "skirt": [c, "cloth", 0.42], "hem": _dim(c, 0.4), "belt": DARK_HIDE, "buckle": BRASS,
			"strap": DARK_HIDE, "bracers": [DARK_HIDE, "leather"], "pauldrons": [HIDE, "leather"], "pauldron_side": "l", "cowl": [_dim(c), "cloth"], "blade": Color("cdd2d8")}
	return {"torso": [DARK_HIDE, "scale"], "arms": [_dim(c, 0.2), "quilt"], "forearms": [_dim(c, 0.2), "quilt"], "hands": [DARK_HIDE, "leather"],
		"legs": [Color("2f2a28"), "leather"], "feet": [DARK_HIDE, "leather"], "underskirt": [DARK_HIDE, "leather", 0.3], "skirt": [c, "cloth", 0.55], "hem": GILT,
		"belt": DARK_HIDE, "buckle": GILT, "trim": GILT, "strap": HIDE, "bracers": [STEEL, "plate"], "pauldrons": STEEL, "pauldron_side": "l", "knees": STEEL,
		"cape": c, "cape_len": 0.7, "fur": WOLF, "blade": Color("dfe3e8"), "weapon_long": true}

static func _guard(t: int, c: Color) -> Dictionary:
	match t:
		0:
			return {"torso": [MAIL, "mail"], "arms": [MAIL, "mail"], "forearms": [MAIL, "mail"], "hands": [HIDE, "leather"],
				"legs": [WOOL, "quilt"], "feet": [DARK_HIDE, "leather"], "underskirt": [MAIL, "mail", 0.42], "tabard": [c, "cloth", 0.46], "hem": _dim(c, 0.4),
				"belt": HIDE, "helm": "kettle", "helm_color": OLD_STEEL, "bracers": [HIDE, "leather"], "gorget": [MAIL, "mail"],
				"shield": c, "shield_kind": "kite"}
		1:
			return {"torso": [OLD_STEEL, "plate"], "arms": [MAIL, "mail"], "forearms": [OLD_STEEL, "plate"], "hands": [OLD_STEEL, "plate"],
				"legs": [MAIL, "mail"], "feet": [OLD_STEEL, "plate"], "underskirt": [MAIL, "mail", 0.46], "skirt": [c, "cloth", 0.3], "hem": _dim(c, 0.4),
				"belt": DARK_HIDE, "helm": "barbute", "helm_color": OLD_STEEL, "bracers": [STEEL, "plate"], "pauldrons": STEEL, "knees": STEEL,
				"gorget": [MAIL, "mail"], "cape": _dim(c, 0.25), "cape_len": 0.6, "shield": c, "shield_kind": "kite"}
	return {"torso": [STEEL, "plate"], "arms": [STEEL, "plate"], "forearms": [STEEL, "plate"], "hands": [STEEL, "plate"],
		"legs": [STEEL, "plate"], "feet": [STEEL, "plate"], "underskirt": [MAIL, "mail", 0.5], "tabard": [c, "cloth", 0.62], "hem": GILT,
		"belt": DARK_HIDE, "buckle": GILT, "trim": GILT, "helm": "barbute", "helm_color": STEEL, "plume": Color("6e2320"), "bracers": [STEEL, "plate"], "pauldrons": STEEL,
		"knees": STEEL, "gorget": [STEEL, "plate"], "cape": _dim(c, 0.2), "cape_len": 0.88, "fur": WOLF, "shield": c, "shield_kind": "kite", "shield_band": GILT}

static func _halberdier(t: int, c: Color) -> Dictionary:
	if t == 1:
		return {"torso": [OLD_STEEL, "plate"], "arms": [c, "quilt"], "forearms": [c, "quilt"], "hands": [HIDE, "leather"],
			"legs": [_dim(c, 0.35), "quilt"], "feet": [DARK_HIDE, "leather"], "skirt": [c, "quilt", 0.42], "hem": _dim(c, 0.4), "belt": HIDE,
			"helm": "sallet", "helm_color": OLD_STEEL, "bracers": [OLD_STEEL, "plate"], "pauldrons": OLD_STEEL, "knees": OLD_STEEL, "strap": HIDE}
	return {"torso": [BLACK_STEEL, "plate"], "arms": [MAIL, "mail"], "forearms": [BLACK_STEEL, "plate"], "hands": [BLACK_STEEL, "plate"],
		"legs": [BLACK_STEEL, "plate"], "feet": [BLACK_STEEL, "plate"], "underskirt": [MAIL, "mail", 0.45], "skirt": [c, "cloth", 0.34], "hem": GILT, "belt": DARK_HIDE, "buckle": GILT,
		"trim": GILT, "helm": "sallet", "helm_color": Color("565b63"), "plume": Color("6e2320"), "bracers": [Color("565b63"), "plate"], "pauldrons": Color("565b63"),
		"knees": Color("565b63"), "gorget": [Color("565b63"), "plate"], "fur": BEAR, "fur_size": 1.15}

static func _lancer(t: int, c: Color) -> Dictionary:
	match t:
		0:
			return {"torso": [c, "quilt"], "arms": [c, "quilt"], "forearms": [LINEN, "cloth"], "hands": [HIDE, "leather"],
				"legs": [WOOL, "cloth"], "feet": [HIDE, "leather"], "skirt": [c, "quilt", 0.4], "hem": _dim(c, 0.4), "belt": HIDE,
				"bracers": [HIDE, "leather"], "pauldrons": [HIDE, "leather"], "strap": HIDE, "gorget": [MAIL, "mail"]}
		1:
			return {"torso": [MAIL, "scale"], "arms": [MAIL, "mail"], "forearms": [MAIL, "mail"], "hands": [HIDE, "leather"],
				"legs": [MAIL, "mail"], "feet": [DARK_HIDE, "leather"], "underskirt": [MAIL, "mail", 0.4], "skirt": [c, "cloth", 0.3], "hem": _dim(c, 0.4), "belt": DARK_HIDE, "buckle": BRASS,
				"bracers": [STEEL, "plate"], "pauldrons": STEEL, "knees": STEEL, "helm": "nasal", "helm_color": STEEL, "cape": _dim(c, 0.2), "cape_len": 0.6}
	return {"torso": [Color("a4abb3"), "scale"], "arms": [MAIL, "mail"], "forearms": [STEEL, "plate"], "hands": [STEEL, "plate"],
		"legs": [STEEL, "plate"], "feet": [STEEL, "plate"], "underskirt": [MAIL, "mail", 0.44], "tabard": [c, "cloth", 0.58], "hem": GILT, "belt": DARK_HIDE, "buckle": GILT,
		"trim": GILT, "bracers": [Color("a4abb3"), "plate"], "pauldrons": Color("a4abb3"), "knees": Color("a4abb3"), "helm": "nasal", "helm_color": Color("a4abb3"), "plume": SNOW,
		"cape": c, "cape_len": 0.84, "fur": SNOW}

static func _ranger(t: int, c: Color) -> Dictionary:
	match t:
		0:
			return {"torso": [HIDE, "leather"], "arms": [c, "cloth"], "forearms": [c, "cloth"], "hands": [DARK_HIDE, "leather"],
				"legs": [WOOL, "cloth"], "feet": [HIDE, "leather"], "skirt": [c, "cloth", 0.32], "hem": _dim(c, 0.4), "belt": DARK_HIDE, "strap": DARK_HIDE,
				"bracers": [DARK_HIDE, "leather"], "cowl": [_dim(c, 0.15), "wool"], "pouch": TAN}
		1:
			return {"torso": [HIDE, "leather"], "arms": [c, "quilt"], "forearms": [c, "quilt"], "hands": [DARK_HIDE, "leather"],
				"legs": [DARK_HIDE, "leather"], "feet": [DARK_HIDE, "leather"], "underskirt": [c, "cloth", 0.46], "skirt": [HIDE, "leather", 0.26], "belt": DARK_HIDE, "strap": DARK_HIDE, "buckle": BRASS,
				"bracers": [TAN, "leather"], "pauldrons": [HIDE, "leather"], "cowl": [_dim(c, 0.2), "wool"], "cape": _dim(c, 0.25), "cape_len": 0.66, "pouch": TAN}
	return {"torso": [HIDE, "scale"], "arms": [c, "quilt"], "forearms": [c, "quilt"], "hands": [DARK_HIDE, "leather"],
		"legs": [DARK_HIDE, "leather"], "feet": [DARK_HIDE, "leather"], "underskirt": [c, "cloth", 0.5], "skirt": [HIDE, "leather", 0.28], "hem": BRASS, "belt": DARK_HIDE, "strap": DARK_HIDE, "buckle": GILT, "trim": GILT,
		"bracers": [STEEL, "plate"], "pauldrons": [DARK_HIDE, "leather"], "cape": c, "cape_len": 0.85, "fur": WOLF, "pouch": TAN, "helm": "circlet", "helm_color": GILT}

static func _crossbow(t: int, c: Color) -> Dictionary:
	if t == 1:
		return {"torso": [HIDE, "scale"], "arms": [MAIL, "mail"], "forearms": [c, "quilt"], "hands": [DARK_HIDE, "leather"],
			"legs": [WOOL, "quilt"], "feet": [DARK_HIDE, "leather"], "underskirt": [c, "quilt", 0.44], "skirt": [HIDE, "scale", 0.26], "belt": DARK_HIDE, "strap": DARK_HIDE,
			"helm": "kettle", "helm_color": OLD_STEEL, "bracers": [DARK_HIDE, "leather"], "gorget": [MAIL, "mail"], "pouch": TAN}
	return {"torso": [OLD_STEEL, "plate"], "arms": [MAIL, "mail"], "forearms": [MAIL, "mail"], "hands": [OLD_STEEL, "plate"],
		"legs": [MAIL, "mail"], "feet": [OLD_STEEL, "plate"], "underskirt": [MAIL, "mail", 0.48], "skirt": [c, "quilt", 0.34], "hem": BRASS, "belt": DARK_HIDE, "strap": HIDE, "buckle": GILT, "trim": BRASS,
		"helm": "sallet", "helm_color": STEEL, "bracers": [STEEL, "plate"], "pauldrons": STEEL, "knees": STEEL, "gorget": [STEEL, "plate"], "pouch": TAN, "cape": _dim(c), "cape_len": 0.5}

static func _fighter(t: int, c: Color) -> Dictionary:
	match t:
		0:
			return {"torso": [HIDE, "leather"], "arms": [_dim(c, 0.15), "cloth"], "forearms": [LINEN, "cloth"], "hands": [DARK_HIDE, "leather"],
				"legs": [WOOL, "cloth"], "feet": [HIDE, "leather"], "skirt": [c, "wool", 0.32], "hem": _dim(c, 0.4), "belt": DARK_HIDE, "strap": DARK_HIDE,
				"bracers": [DARK_HIDE, "leather"], "pauldrons": [DARK_HIDE, "leather"], "pauldron_side": "l", "buckle": OLD_STEEL}
		1:
			return {"torso": [HIDE, "leather"], "arms": [_dim(c, 0.15), "quilt"], "forearms": [DARK_HIDE, "leather"], "hands": [DARK_HIDE, "leather"],
				"legs": [DARK_HIDE, "leather"], "feet": [DARK_HIDE, "leather"], "underskirt": [c, "wool", 0.42], "skirt": [HIDE, "scale", 0.24], "belt": DARK_HIDE, "strap": DARK_HIDE,
				"bracers": [OLD_STEEL, "plate"], "fur": BEAR, "fur_size": 1.15, "buckle": BRASS}
	return {"torso": [MAIL, "scale"], "arms": [MAIL, "mail"], "forearms": [MAIL, "mail"], "hands": [OLD_STEEL, "plate"],
		"legs": [DARK_HIDE, "leather"], "feet": [DARK_HIDE, "leather"], "underskirt": [MAIL, "mail", 0.44], "skirt": [c, "wool", 0.3], "hem": BRASS, "belt": DARK_HIDE, "strap": HIDE,
		"bracers": [STEEL, "plate"], "pauldrons": STEEL, "knees": STEEL, "trim": BRASS, "buckle": GILT, "fur": BEAR, "fur_size": 1.3, "cape": c, "cape_len": 0.8}

static func _mage(t: int, c: Color) -> Dictionary:
	match t:
		0:
			return {"torso": [c, "wool"], "arms": [c, "wool"], "forearms": [c, "wool"], "legs": [WOOL, "cloth"], "feet": [HIDE, "leather"],
				"skirt": [c, "wool", 0.86], "hem": _dim(c, 0.4), "belt": HIDE, "cuffs": _dim(c, 0.4), "cowl": [_dim(c, 0.2), "wool"], "pouch": TAN, "glow": Color("ffb35a")}
		1:
			return {"torso": [c, "cloth"], "arms": [c, "cloth"], "forearms": [c, "cloth"], "hands": [DARK_HIDE, "leather"], "legs": [WOOL, "cloth"], "feet": [DARK_HIDE, "leather"],
				"skirt": [c, "cloth", 0.92], "tabard": [_dim(c, 0.35), "cloth", 0.8], "hem": BRASS, "belt": DARK_HIDE, "buckle": BRASS, "cuffs": BRASS, "cowl": [_dim(c, 0.35), "wool"],
				"cape": _dim(c, 0.35), "cape_len": 0.8, "helm": "wizard", "helm_color": _dim(c, 0.2), "glow": Color("8fd0ff"), "pouch": TAN}
	return {"torso": [c, "cloth"], "arms": [c, "cloth"], "forearms": [c, "cloth"], "hands": [DARK_HIDE, "leather"], "legs": [WOOL, "cloth"], "feet": [DARK_HIDE, "leather"],
		"skirt": [c, "cloth", 0.95], "tabard": [SNOW, "cloth", 0.84], "hem": GILT, "belt": DARK_HIDE, "buckle": GILT, "trim": GILT, "cuffs": GILT,
		"cape": _dim(c, 0.3), "cape_len": 0.95, "fur": SNOW, "helm": "wizard", "helm_color": _dim(c, 0.1), "glow": Color("bfe6ff"), "bracers": [GILT, "gold"]}

static func _ashmage(t: int, c: Color) -> Dictionary:
	var ash := Color("4c4a4d").lerp(c, 0.2)
	if t == 1:
		return {"torso": [ash, "wool"], "arms": [ash, "wool"], "forearms": [SOOT, "leather"], "hands": [SOOT, "leather"], "legs": [SOOT, "cloth"], "feet": [DARK_HIDE, "leather"],
			"skirt": [ash, "wool", 0.9], "tabard": [SOOT, "cloth", 0.74], "hem": SOOT, "belt": DARK_HIDE, "buckle": OLD_STEEL, "helm": "hood", "helm_color": _dim(ash, 0.25),
			"cape": SOOT, "cape_len": 0.7, "bracers": [DARK_HIDE, "leather"], "glow": Color("ff7a3a"), "pouch": DARK_HIDE}
	return {"torso": [SOOT, "ember"], "arms": [ash, "wool"], "forearms": [SOOT, "leather"], "hands": [SOOT, "leather"], "legs": [SOOT, "cloth"], "feet": [DARK_HIDE, "leather"],
		"skirt": [ash, "wool", 0.95], "tabard": [SOOT, "ember", 0.8], "hem": Color("7a3a20"), "belt": DARK_HIDE, "buckle": Color("a05a30"), "helm": "hood", "helm_color": SOOT,
		"cape": SOOT, "cape_len": 0.95, "fur": Color("77726e"), "bracers": [BLACK_STEEL, "plate"], "pauldrons": BLACK_STEEL, "glow": Color("ff5a1e"), "eye_glow": Color("ff8a3c")}

static func _cleric(t: int, c: Color) -> Dictionary:
	match t:
		0:
			return {"torso": [c, "wool"], "arms": [c, "wool"], "forearms": [c, "wool"], "legs": [LINEN, "cloth"], "feet": [HIDE, "leather"],
				"skirt": [c, "wool", 0.88], "tabard": [Color("6d6250"), "wool", 0.7], "belt": HIDE, "cuffs": Color("6d6250"), "helm": "veil", "helm_color": Color("d8d0bd"), "glow": Color("ffe9a8")}
		1:
			return {"torso": [c, "cloth"], "arms": [c, "cloth"], "forearms": [c, "cloth"], "legs": [LINEN, "cloth"], "feet": [HIDE, "leather"],
				"skirt": [c, "cloth", 0.93], "tabard": [Color("4b5f78"), "cloth", 0.8], "hem": BRASS, "belt": HIDE, "buckle": BRASS, "cuffs": BRASS, "trim": BRASS, "helm": "veil", "helm_color": Color("e0d9c8"),
				"cape": Color("4b5f78"), "cape_len": 0.8, "glow": Color("ffe9a8")}
	return {"torso": [c.lightened(0.15), "cloth"], "arms": [c.lightened(0.15), "cloth"], "forearms": [c.lightened(0.15), "cloth"], "legs": [LINEN, "cloth"], "feet": [TAN, "leather"],
		"skirt": [c.lightened(0.15), "cloth", 0.97], "tabard": [Color("56708f"), "cloth", 0.86], "hem": GILT, "belt": TAN, "buckle": GILT, "cuffs": GILT, "trim": GILT, "helm": "crown", "helm_color": GILT,
		"pauldrons": [GILT, "gold"], "bracers": [GILT, "gold"], "cape": c.lightened(0.1), "cape_len": 0.97, "fur": SNOW.lightened(0.3), "glow": Color("fff0b8")}

static func _rogue(t: int, c: Color) -> Dictionary:
	match t:
		0:
			return {"torso": [c, "leather"], "arms": [LINEN.darkened(0.4), "cloth"], "forearms": [LINEN.darkened(0.4), "cloth"], "hands": [DARK_HIDE, "leather"],
				"legs": [WOOL, "cloth"], "feet": [DARK_HIDE, "leather"], "skirt": [c, "leather", 0.2], "belt": HIDE, "strap": HIDE, "bracers": [HIDE, "leather"],
				"cowl": [c, "wool"], "pouch": TAN, "helm": "hood", "helm_color": c}
		1:
			return {"torso": [c, "leather"], "arms": [_dim(c, 0.1), "quilt"], "forearms": [_dim(c, 0.1), "quilt"], "hands": [SOOT, "leather"],
				"legs": [SOOT, "leather"], "feet": [SOOT, "leather"], "underskirt": [_dim(c), "cloth", 0.4], "skirt": [HIDE, "leather", 0.2], "belt": HIDE, "strap": HIDE, "buckle": OLD_STEEL, "bracers": [OLD_STEEL, "plate"],
				"cowl": [_dim(c, 0.1), "wool"], "pouch": HIDE, "helm": "hood", "helm_color": c, "cape": Color("4a1f28"), "cape_len": 0.6, "pauldrons": [DARK_HIDE, "leather"]}
	return {"torso": [SOOT, "scale"], "arms": [_dim(c, 0.1), "quilt"], "forearms": [_dim(c, 0.1), "quilt"], "hands": [SOOT, "leather"],
		"legs": [SOOT, "leather"], "feet": [SOOT, "leather"], "underskirt": [Color("4a1f28"), "cloth", 0.5], "skirt": [SOOT, "leather", 0.24], "hem": OLD_STEEL, "belt": HIDE, "strap": HIDE, "buckle": STEEL, "bracers": [STEEL, "plate"],
		"pouch": HIDE, "helm": "hood", "helm_color": _dim(c, 0.2), "cape": Color("4a1f28"), "cape_len": 0.85, "pauldrons": BLACK_STEEL, "knees": BLACK_STEEL, "fur": Color("2b2a2e")}

# ---------------------------------------------------------------- the duke's men and worse
static func _bandit(t: int, c: Color) -> Dictionary:
	if t == 0:
		return {"torso": [c, "leather"], "arms": [LINEN.darkened(0.35), "cloth"], "forearms": [LINEN.darkened(0.35), "cloth"], "legs": [WOOL, "cloth"], "feet": [HIDE, "leather"],
			"skirt": [_dim(c, 0.3), "wool", 0.3], "belt": DARK_HIDE, "strap": DARK_HIDE, "bracers": [DARK_HIDE, "leather"], "fur": Color("5d4c3a"), "fur_size": 0.85,
			"beard": true, "hair": Color("2e2016"), "hair_style": "bob"}
	return {"torso": [c, "scale"], "arms": [WOOL, "quilt"], "forearms": [WOOL, "quilt"], "hands": [DARK_HIDE, "leather"], "legs": [DARK_HIDE, "leather"], "feet": [DARK_HIDE, "leather"],
		"underskirt": [_dim(c, 0.3), "wool", 0.42], "skirt": [HIDE, "leather", 0.24], "belt": DARK_HIDE, "strap": DARK_HIDE, "bracers": [OLD_STEEL, "plate"], "pauldrons": OLD_STEEL, "pauldron_side": "l",
		"fur": BEAR, "fur_size": 1.1, "beard": true, "hair": Color("2e2016"), "helm": "furcap", "helm_color": Color("4a3b2d")}

static func _soldier(t: int, c: Color) -> Dictionary:
	if t == 0:
		return {"torso": [c, "quilt"], "arms": [SOOT.lightened(0.08), "quilt"], "forearms": [SOOT.lightened(0.08), "quilt"], "hands": [DARK_HIDE, "leather"], "legs": [SOOT.lightened(0.1), "cloth"], "feet": [DARK_HIDE, "leather"],
			"skirt": [c, "quilt", 0.36], "hem": SOOT, "belt": DARK_HIDE, "bracers": [DARK_HIDE, "leather"], "helm": "nasal", "helm_color": OLD_STEEL, "gorget": [MAIL, "mail"],
			"shield": c, "shield_kind": "round"}
	return {"torso": [OLD_STEEL, "plate"], "arms": [MAIL, "mail"], "forearms": [MAIL, "mail"], "hands": [DARK_HIDE, "leather"], "legs": [MAIL, "mail"], "feet": [DARK_HIDE, "leather"],
		"underskirt": [MAIL, "mail", 0.46], "tabard": [c, "cloth", 0.5], "hem": SOOT, "belt": DARK_HIDE, "bracers": [OLD_STEEL, "plate"], "pauldrons": OLD_STEEL, "knees": OLD_STEEL, "helm": "barbute", "helm_color": OLD_STEEL,
		"cape": _dim(c), "cape_len": 0.6, "shield": c, "shield_kind": "round"}

static func _pikeman(t: int, c: Color) -> Dictionary:
	if t == 0:
		return {"torso": [SOOT.lightened(0.1), "quilt"], "arms": [c, "cloth"], "forearms": [c, "cloth"], "hands": [DARK_HIDE, "leather"], "legs": [WOOL, "cloth"], "feet": [DARK_HIDE, "leather"],
			"skirt": [SOOT.lightened(0.1), "quilt", 0.36], "tabard": [c, "cloth", 0.4], "hem": SOOT, "belt": HIDE, "bracers": [HIDE, "leather"], "helm": "kettle", "helm_color": OLD_STEEL, "cowl": [_dim(c, 0.2), "wool"]}
	return {"torso": [MAIL, "scale"], "arms": [MAIL, "mail"], "forearms": [MAIL, "mail"], "hands": [DARK_HIDE, "leather"], "legs": [SOOT, "quilt"], "feet": [DARK_HIDE, "leather"],
		"underskirt": [MAIL, "mail", 0.46], "tabard": [c, "cloth", 0.5], "hem": SOOT, "belt": DARK_HIDE, "bracers": [OLD_STEEL, "plate"], "pauldrons": OLD_STEEL, "knees": OLD_STEEL, "helm": "sallet", "helm_color": OLD_STEEL, "gorget": [MAIL, "mail"]}

static func _bowman(t: int, c: Color) -> Dictionary:
	if t == 0:
		return {"torso": [HIDE, "leather"], "arms": [c, "cloth"], "forearms": [c, "cloth"], "hands": [DARK_HIDE, "leather"], "legs": [SOOT.lightened(0.1), "cloth"], "feet": [HIDE, "leather"],
			"skirt": [c, "cloth", 0.34], "hem": SOOT, "belt": DARK_HIDE, "strap": DARK_HIDE, "bracers": [DARK_HIDE, "leather"], "cowl": [c, "wool"], "helm": "hood", "helm_color": _dim(c, 0.15), "pouch": TAN}
	return {"torso": [HIDE, "scale"], "arms": [c, "quilt"], "forearms": [c, "quilt"], "hands": [DARK_HIDE, "leather"], "legs": [SOOT.lightened(0.05), "leather"], "feet": [DARK_HIDE, "leather"],
		"underskirt": [c, "quilt", 0.42], "skirt": [HIDE, "leather", 0.24], "belt": DARK_HIDE, "strap": DARK_HIDE, "bracers": [OLD_STEEL, "plate"], "pauldrons": [DARK_HIDE, "leather"], "helm": "sallet", "helm_color": OLD_STEEL,
		"cape": _dim(c), "cape_len": 0.6, "pouch": TAN}

static func _ironclad(t: int, c: Color) -> Dictionary:
	var iron := Color("51555c")
	var look := {"torso": [iron, "plate"], "arms": [iron, "plate"], "forearms": [iron, "plate"], "hands": [iron, "plate"], "legs": [iron, "plate"], "feet": [iron, "plate"],
		"underskirt": [MAIL.darkened(0.3), "mail", 0.44], "skirt": [c, "cloth", 0.28], "hem": SOOT, "belt": DARK_HIDE, "bracers": [iron, "plate"], "pauldrons": iron, "knees": iron, "gorget": [iron, "plate"],
		"helm": "great", "helm_color": iron, "shield": c, "shield_kind": "kite", "size": 1.05}
	if t > 0:
		look.merge({"pauldrons": OLD_STEEL, "bracers": [OLD_STEEL, "plate"], "knees": OLD_STEEL, "helm_color": Color("5f646c"), "trim": BRASS, "tabard": [c, "cloth", 0.55], "cape": _dim(c), "cape_len": 0.78, "plume": c}, true)
	return look

static func _warlock(t: int, c: Color) -> Dictionary:
	if t == 0:
		return {"torso": [c, "wool"], "arms": [c, "wool"], "forearms": [c, "wool"], "hands": [SOOT, "leather"], "legs": [SOOT, "cloth"], "feet": [DARK_HIDE, "leather"],
			"skirt": [c, "wool", 0.9], "hem": _dim(c, 0.4), "belt": DARK_HIDE, "cuffs": SOOT, "cowl": [_dim(c), "wool"], "helm": "hood", "helm_color": _dim(c), "skin": Color("cdb8a8"),
			"beard": true, "hair": Color("8a8580"), "glow": Color("ff7a3a"), "pouch": DARK_HIDE}
	return {"torso": [c, "wool"], "arms": [c, "wool"], "forearms": [c, "wool"], "hands": [SOOT, "leather"], "legs": [SOOT, "cloth"], "feet": [DARK_HIDE, "leather"],
		"skirt": [c, "wool", 0.95], "tabard": [SOOT, "ember", 0.8], "hem": Color("6a2f1c"), "belt": DARK_HIDE, "buckle": Color("a05a30"), "cuffs": Color("6a2f1c"), "helm": "hood", "helm_color": SOOT, "skin": Color("cdb8a8"),
		"beard": true, "hair": Color("8a8580"), "cape": SOOT, "cape_len": 0.92, "fur": Color("5c5753"), "glow": Color("ff5a1e"), "eye_glow": Color("ff8a3c")}

static func _ashen(t: int) -> Dictionary:
	var char_ := Color("38353a")
	if t == 0:
		return {"torso": [char_, "ember"], "arms": [Color("4a4545"), "cloth"], "legs": [Color("3f3a39"), "cloth"], "feet": [SOOT, "leather"], "skirt": [Color("443e3c"), "cloth", 0.44], "belt": SOOT, "buckle": BLACK_STEEL,
			"pauldrons": [char_, "ember"], "pauldron_side": "l", "bracers": [char_, "ember"], "forearms": [char_, "cloth"], "skin": Color("8b8885"), "hair_style": "bald", "eye_glow": Color("ff7a2a"),
			"helm": "nasal", "helm_color": Color("45444a"), "blade": Color("6a6663")}
	return {"torso": [char_, "ember"], "arms": [char_, "ember"], "forearms": [char_, "ember"], "hands": [SOOT, "leather"], "legs": [char_, "ember"], "feet": [char_, "plate"], "underskirt": [Color("45444a"), "mail", 0.48], "skirt": [Color("443e3c"), "cloth", 0.36],
		"belt": SOOT, "buckle": BLACK_STEEL, "pauldrons": [char_, "ember"], "bracers": [char_, "ember"], "knees": char_, "skin": Color("8b8885"), "hair_style": "bald", "eye_glow": Color("ff7a2a"),
		"helm": "barbute", "helm_color": Color("45444a"), "cape": Color("2c2827"), "cape_len": 0.8, "blade": Color("6a6663")}

static func _warlord(_t: int, c: Color) -> Dictionary:
	var iron := BLACK_STEEL.lerp(c, 0.25)
	return {"torso": [iron, "plate"], "arms": [MAIL.darkened(0.35), "mail"], "forearms": [iron, "plate"], "hands": [iron, "plate"], "legs": [iron, "plate"], "feet": [iron, "plate"],
		"underskirt": [MAIL.darkened(0.35), "mail", 0.5], "tabard": [c.lerp(DUKE, 0.35), "cloth", 0.6], "hem": BRASS, "belt": DARK_HIDE, "buckle": GILT, "trim": BRASS, "bracers": [iron, "plate"], "pauldrons": iron, "knees": iron,
		"gorget": [iron, "plate"], "cape": DUKE, "cape_len": 0.92, "fur": BEAR, "fur_size": 1.25, "size": 1.1, "blade": Color("b9bec6")}

# ---------------------------------------------------------------- the second branch of four classes
## Elinor's armoured order: a white tabard over mail.
static func _battlesister(t: int, c: Color) -> Dictionary:
	var blue := Color("4b5f78")
	if t == 1:
		return {"torso": [MAIL, "mail"], "arms": [MAIL, "mail"], "forearms": [MAIL, "mail"], "hands": [HIDE, "leather"], "legs": [MAIL, "mail"], "feet": [DARK_HIDE, "leather"],
			"underskirt": [MAIL, "mail", 0.5], "tabard": [c, "cloth", 0.66], "hem": BRASS, "belt": DARK_HIDE, "buckle": BRASS, "trim": BRASS, "bracers": [STEEL, "plate"], "pauldrons": STEEL,
			"gorget": [MAIL, "mail"], "cape": blue, "cape_len": 0.7, "helm": "circlet", "helm_color": BRASS, "glow": Color("ffe9a8")}
	return {"torso": [STEEL, "plate"], "arms": [MAIL, "mail"], "forearms": [STEEL, "plate"], "hands": [STEEL, "plate"], "legs": [STEEL, "plate"], "feet": [STEEL, "plate"],
		"underskirt": [MAIL, "mail", 0.52], "tabard": [Color("7c2a2a"), "cloth", 0.72], "hem": GILT, "belt": DARK_HIDE, "buckle": GILT, "trim": GILT, "bracers": [GILT, "gold"], "pauldrons": Color("b4bac0"), "knees": STEEL,
		"gorget": [STEEL, "plate"], "cape": c, "cape_len": 0.92, "fur": SNOW, "helm": "circlet", "helm_color": GILT, "glow": Color("fff0b8")}

## Bruno in command: a brigandine, a sash of the company's colour, a proper cloak.
static func _captain(t: int, c: Color) -> Dictionary:
	if t == 1:
		return {"torso": [DARK_HIDE, "scale"], "arms": [c, "quilt"], "forearms": [c, "quilt"], "hands": [HIDE, "leather"], "legs": [WOOL, "quilt"], "feet": [DARK_HIDE, "leather"],
			"underskirt": [MAIL, "mail", 0.42], "skirt": [c, "quilt", 0.3], "hem": BRASS, "belt": HIDE, "strap": c, "buckle": BRASS, "bracers": [OLD_STEEL, "plate"], "pauldrons": OLD_STEEL, "pauldron_side": "l",
			"gorget": [MAIL, "mail"], "cape": _dim(c), "cape_len": 0.62, "pouch": TAN}
	return {"torso": [OLD_STEEL, "plate"], "arms": [MAIL, "mail"], "forearms": [OLD_STEEL, "plate"], "hands": [OLD_STEEL, "plate"], "legs": [MAIL, "mail"], "feet": [OLD_STEEL, "plate"],
		"underskirt": [MAIL, "mail", 0.48], "tabard": [c, "cloth", 0.56], "hem": GILT, "belt": DARK_HIDE, "strap": GILT, "buckle": GILT, "trim": GILT, "bracers": [STEEL, "plate"], "pauldrons": STEEL, "knees": STEEL,
		"gorget": [STEEL, "plate"], "cape": c, "cape_len": 0.92, "fur": WOLF, "fur_size": 1.15}

## Vera without the hood: a light jacket crossed with knife belts.
static func _thrower(t: int, c: Color) -> Dictionary:
	var wine := Color("5a2a34")
	if t == 1:
		return {"torso": [HIDE, "leather"], "arms": [wine, "cloth"], "forearms": [wine, "cloth"], "hands": [SOOT, "leather"], "legs": [SOOT, "leather"], "feet": [DARK_HIDE, "leather"],
			"underskirt": [wine, "cloth", 0.36], "skirt": [c, "leather", 0.22], "belt": TAN, "strap": TAN, "buckle": STEEL, "bracers": [DARK_HIDE, "leather"], "pauldrons": [DARK_HIDE, "leather"], "pauldron_side": "l",
			"cowl": [wine, "wool"], "pouch": TAN}
	return {"torso": [c, "scale"], "arms": [wine, "quilt"], "forearms": [wine, "quilt"], "hands": [SOOT, "leather"], "legs": [SOOT, "leather"], "feet": [SOOT, "leather"],
		"underskirt": [wine, "cloth", 0.5], "skirt": [HIDE, "leather", 0.26], "hem": BRASS, "belt": TAN, "strap": TAN, "buckle": GILT, "trim": BRASS, "bracers": [STEEL, "plate"], "pauldrons": [HIDE, "leather"],
		"cowl": [wine, "wool"], "cape": wine, "cape_len": 0.6, "pouch": TAN, "helm": "circlet", "helm_color": BRASS}

## Isolde under oath: heavier plate, white and gold.
static func _oathknight(t: int, c: Color) -> Dictionary:
	if t == 1:
		return {"torso": [STEEL, "plate"], "arms": [MAIL, "mail"], "forearms": [STEEL, "plate"], "hands": [HIDE, "leather"], "legs": [MAIL, "mail"], "feet": [STEEL, "plate"],
			"underskirt": [MAIL, "mail", 0.44], "tabard": [SNOW, "cloth", 0.52], "hem": BRASS, "belt": DARK_HIDE, "buckle": BRASS, "trim": BRASS, "bracers": [STEEL, "plate"], "pauldrons": STEEL, "knees": STEEL,
			"gorget": [MAIL, "mail"], "cape": c, "cape_len": 0.66, "helm": "circlet", "helm_color": BRASS}
	return {"torso": [Color("b8bec4"), "plate"], "arms": [STEEL, "plate"], "forearms": [Color("b8bec4"), "plate"], "hands": [STEEL, "plate"], "legs": [STEEL, "plate"], "feet": [Color("b8bec4"), "plate"],
		"underskirt": [MAIL, "mail", 0.5], "tabard": [SNOW, "cloth", 0.66], "hem": GILT, "belt": DARK_HIDE, "buckle": GILT, "trim": GILT, "bracers": [GILT, "gold"], "pauldrons": [GILT, "gold"], "knees": Color("b8bec4"),
		"gorget": [STEEL, "plate"], "cape": SNOW, "cape_len": 0.94, "fur": SNOW, "helm": "circlet", "helm_color": GILT}

## Where a second promotion turns the other way: what it changes on the branch's final outfit.
static func _other(cls: String, path: String, c: Color) -> Dictionary:
	match cls + "/" + path:
		"squire/ab":
			return {"torso": [GILT, "gold"], "cape": Color("7a1c22"), "tabard": [Color("7a1c22"), "cloth", 0.6], "fur": BEAR, "fur_size": 1.1, "helm": "nasal", "helm_color": GILT, "plume": Color("7a1c22"), "shield": Color("7a1c22"), "shield_kind": "kite"}
		"squire/bb":
			return {"torso": [SOOT, "ember"], "cape": SOOT, "skirt": [Color("3a1a20"), "cloth", 0.55], "hem": Color("a03a20"), "trim": Color("a03a20"), "fur": Color("3a3436"), "pauldrons": BLACK_STEEL, "bracers": [BLACK_STEEL, "plate"], "eye_glow": Color("ff7a3c"), "blade": Color("ff9a5a")}
		"guard/ab":
			return {"torso": [OLD_STEEL, "scale"], "fur": BEAR, "fur_size": 1.35, "helm": "great", "helm_color": OLD_STEEL, "cape": Color("4a3b2d"), "tabard": [Color("5a4632"), "wool", 0.55], "shield": OLD_STEEL, "shield_kind": "round", "hem": BRASS, "size": 1.05}
		"guard/bb":
			return {"torso": [SOOT, "leather"], "arms": [SOOT, "quilt"], "helm": "hood", "helm_color": SOOT, "skirt": [Color("4a1218"), "cloth", 0.5], "cape": Color("4a1218"), "cape_len": 0.85, "fur": Color("2b2a2e"), "hem": OLD_STEEL}
		"cleric/ab":
			var night := Color("27315a")
			return {"torso": [night, "cloth"], "arms": [night, "cloth"], "forearms": [night, "cloth"], "skirt": [night, "cloth", 0.97], "tabard": [Color("c9d2ea"), "cloth", 0.84], "hem": STEEL, "cape": night.darkened(0.2), "cuffs": STEEL, "trim": STEEL,
				"helm": "circlet", "helm_color": Color("d5deee"), "pauldrons": STEEL, "bracers": [STEEL, "plate"], "glow": Color("a8c8ff")}
		"cleric/bb":
			return {"tabard": [Color("d8dfe8"), "cloth", 0.6], "torso": [Color("c4ccd4"), "scale"], "helm": "nasal", "helm_color": GILT, "plume": SNOW, "cape": Color("9fb4cc"), "cape_len": 0.85, "pauldrons": [GILT, "gold"], "glow": Color("cfe6ff")}
		"archer/ab":
			var moss := Color("22352a")
			return {"torso": [SOOT, "leather"], "arms": [moss, "quilt"], "forearms": [moss, "quilt"], "underskirt": [moss, "cloth", 0.55], "skirt": [SOOT, "leather", 0.28], "helm": "hood", "helm_color": moss, "cape": moss, "cape_len": 0.94, "fur": Color("3a4436"), "hem": OLD_STEEL, "trim": OLD_STEEL}
		"archer/bb":
			return {"torso": [HIDE, "scale"], "arms": [Color("8a5a26"), "quilt"], "forearms": [Color("8a5a26"), "quilt"], "skirt": [Color("8a5a26"), "quilt", 0.3], "helm": "circlet", "helm_color": BRASS, "cape": Color("5a3a1e"), "strap": BRASS, "pauldron_side": "l"}
		"fighter/ab":
			return {"torso": [Color("5a1a18"), "leather"], "arms": [_dim(HIDE, 0.2), "leather"], "forearms": [DARK_HIDE, "leather"], "skirt": [Color("5a1a18"), "wool", 0.4], "cape": Color("3a0f10"), "fur": Color("5a2a22"), "fur_size": 1.5, "pauldrons": [DARK_HIDE, "leather"], "hem": SOOT, "eye_glow": Color("ff4a3a")}
		"fighter/bb":
			return {"torso": [Color("6a625a"), "scale"], "tabard": [Color("5e5140"), "wool", 0.5], "helm": "great", "helm_color": Color("6a625a"), "cape": Color("4a4238"), "cape_len": 0.6, "fur": BEAR, "fur_size": 1.4, "pauldrons": Color("7a7066"), "size": 1.08}
		"mage/ab":
			var ice := Color("6f97b8")
			return {"torso": [ice, "cloth"], "arms": [ice, "cloth"], "forearms": [ice, "cloth"], "skirt": [ice, "cloth", 0.95], "tabard": [Color("e6eef4"), "cloth", 0.84], "cape": Color("dfe9f0"), "fur": SNOW, "fur_size": 1.2, "helm": "circlet", "helm_color": Color("cfe6f5"), "hem": STEEL, "trim": STEEL, "cuffs": STEEL, "bracers": [STEEL, "plate"], "glow": Color("8fe0ff")}
		"mage/bb":
			var plum := Color("3a1f4a")
			return {"torso": [plum, "cloth"], "arms": [plum, "cloth"], "skirt": [plum, "cloth", 0.95], "tabard": [Color("1c1424"), "cloth", 0.84], "cape": Color("1c1424"), "hem": Color("8a5ab0"), "buckle": Color("8a5ab0"), "helm": "hood", "helm_color": plum, "pauldrons": [plum, "leather"], "glow": Color("c070ff"), "eye_glow": Color("c890ff")}
		"rogue/ab":
			var toxin := Color("3d4a24")
			return {"torso": [toxin, "leather"], "arms": [toxin, "quilt"], "underskirt": [toxin, "cloth", 0.5], "cape": Color("2a331a"), "helm": "hood", "helm_color": Color("2a331a"), "fur": Color("4a4a34"), "pouch": Color("7a8a3a"), "bracers": [HIDE, "leather"]}
		"rogue/bb":
			return {"torso": [DARK_HIDE, "leather"], "arms": [LINEN, "cloth"], "forearms": [LINEN, "cloth"], "skirt": [HIDE, "leather", 0.5], "underskirt": [WOOL, "cloth", 0.4], "cowl": [Color("8a3a24"), "wool"], "cape": Color("4a3524"), "cape_len": 0.92, "helm": "hood", "helm_color": Color("5a4028"), "fur": WOLF, "pauldrons": STEEL, "pauldron_side": "l"}
		"lancer/ab":
			var storm := Color("2c3e66")
			return {"torso": [Color("6c7684"), "scale"], "tabard": [storm, "cloth", 0.58], "cape": storm, "helm": "sallet", "helm_color": Color("6c7684"), "plume": Color("5a9cf0"), "fur": WOLF, "pauldrons": Color("6c7684"), "hem": STEEL}
		"lancer/bb":
			return {"torso": [OLD_STEEL, "plate"], "tabard": [Color("8fa9bf"), "wool", 0.6], "cape": Color("55697c"), "fur": BEAR.lightened(0.45), "fur_size": 1.5, "helm": "hood", "helm_color": Color("6d8296"), "pauldrons": STEEL, "bracers": [STEEL, "plate"], "hem": STEEL, "trim": STEEL}
	return {}

## A single wardrobe for camp, the field, portraits, and a prospective promotion.
## Only the parts covered by an item change. Class capes, shields and crests survive.
static func for_unit(u: Unit, preview := "", armed := true) -> Dictionary:
	var path := preview if preview != "" else u.path
	var tier := preview.length() if preview != "" else u.tier
	var look := build(u.cls, tier, path if path != "" else "a", u.team, u.look, Rules.weapon_kind(u) if armed else "")
	if armed and DB.items.has(u.weapon):
		look.merge(weapon_finish(u.weapon), true)
	for id in [u.armor, u.helmet, u.boots]:
		var item: Dictionary = DB.items.get(id, {})
		if not item.has("colors"):
			continue
		var dye := Color(item.colors[0])
		var trim := Color(item.colors[1])
		match item.type:
			"helmet":
				look.helm = item.style
				look.helm_color = dye
				look.helm_trim = trim
				look.erase("plume")
				if id == "royalHelm":
					look.plume = Color("da4146")
				elif id == "falconCap":
					look.plume = trim
				elif id == "windCirclet":
					look.gem = trim
			"boots":
				look.feet = [dye, item.style]
				look.boot_trim = trim
				look.boot_style = id
			"armor":
				_body_gear(look, id, dye, trim)
	match u.acc:
		"furCloak":
			look.fur = WOLF
			look.cape = Color("665046")
		"powerBand":
			look.bracers = [Color("b45032"), "leather"]
		"wardCharm":
			look.gorget = [GILT, "gold"]
	return look

static func weapon_finish(id: String) -> Dictionary:
	var item: Dictionary = DB.items.get(id, {})
	if not item.has("colors"):
		return {}
	var blade := Color(item.colors[0])
	var trim := Color(item.colors[1])
	var finish := {"blade": blade, "hilt": trim, "weapon_rank": int(item.rank), "wood": id == "trainingSword"}
	if item.get("variant", false):
		finish.weapon_shape = id
	if item.kind == "staff":
		finish.glow = blade
	return finish

static func _body_gear(look: Dictionary, id: String, dye: Color, trim: Color) -> void:
	look.buckle = trim
	match id:
		"paddedCoat":
			look.torso = [dye, "quilt"]
			look.skirt = [dye, "quilt", 0.35]
			look.hem = trim
		"leatherArmor":
			look.torso = [dye, "leather"]
			look.strap = DARK_HIDE
			look.bracers = [dye.darkened(0.2), "leather"]
			look.pauldron_side = "l"
			look.pauldrons = [dye, "leather"]
		"chainMail":
			look.torso = [dye, "mail"]
			look.arms = [dye, "mail"]
			look.underskirt = [dye, "mail", 0.48]
			look.gorget = [trim, "mail"]
		"plateArmor":
			look.torso = [dye, "plate"]
			look.arms = [OLD_STEEL, "mail"]
			look.pauldrons = dye
			look.erase("pauldron_side")
			look.bracers = [dye, "plate"]
			look.knees = dye
			look.trim = trim
			look.gorget = [dye, "plate"]
		"rangerMantle", "wolfCoat", "nightCoat", "obsidianPlate":
			for key in ["fur", "pauldron_side", "tabard", "cowl", "gorget", "pauldrons", "strap"]:
				look.erase(key)
			look.trim = trim
			look.hem = trim
			look.belt = DARK_HIDE
			look.arms = [dye.darkened(0.22), "quilt"]
			look.skirt = [dye, "cloth", 0.42]
			look.cape = dye
			match id:
				"rangerMantle":
					look.torso = [HIDE, "leather"]
					look.cape_len = 0.9
					look.cowl = [dye, "wool"]
					look.clasp = trim
					look.strap = TAN
					look.pauldrons = [dye, "scale"]
					look.pouch = TAN
				"wolfCoat":
					look.torso = [dye, "quilt"]
					look.fur = trim
					look.fur_size = 1.3
					look.cape_len = 0.48
					look.bracers = [DARK_HIDE, "leather"]
				"nightCoat":
					look.torso = [dye, "scale"]
					look.strap = trim
					look.cape_len = 0.38
					look.pauldrons = [dye, "scale"]
					look.pauldron_side = "l"
					look.underskirt = [dye.lightened(0.12), "cloth", 0.62]
					look.bracers = [dye, "plate"]
				"obsidianPlate":
					look.torso = [dye, "plate"]
					look.gorget = [trim, "gold"]
					look.pauldrons = dye
					look.bracers = [dye, "plate"]
					look.knees = dye
					look.erase("skirt")
					look.underskirt = [dye, "mail", 0.5]
					look.cape = Color("9d2231")
					look.cape_len = 0.96
					look.tabard = [look.cape, "cloth", 0.64]
					look.piping = trim
		"robe", "blessedRobe", "tideRobe":
			for key in ["tabard", "underskirt", "strap", "pauldrons"]:
				look.erase(key)
			look.torso = [dye, "cloth"]
			look.arms = [dye, "cloth"]
			look.forearms = [dye, "cloth"]
			look.skirt = [dye, "cloth", 0.86]
			look.hem = trim
			look.cuffs = trim
			if id == "blessedRobe":
				look.tabard = [Color("36738b"), "cloth", 0.74]
				look.gorget = [trim, "gold"]
			elif id == "tideRobe":
				look.tabard = [Color("272853"), "cloth", 0.8]
				look.piping = trim
				look.gorget = [trim, "plate"]
				look.cape = Color("253458")
				look.cape_len = 0.78
				look.trim = trim
