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

## cls_id: a key of data/classes.json. tier: 0, 1, 2. path: "a" or "b". team: "player", "ally" or "enemy".
## extra: overrides from the data files; colours are hex strings without "#".
static func build(cls_id: String, tier: int, path: String, team: String, extra: Dictionary, weapon_kind: String) -> Dictionary:
	tier = clampi(tier, 0, 2)
	var b := path == "b" and tier > 0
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
			look = _lancer(tier, cloth)
		"archer":
			look = _crossbow(tier, cloth) if b else _ranger(tier, cloth)
		"fighter":
			look = _fighter(tier, cloth)
		"mage":
			look = _ashmage(tier, cloth) if b else _mage(tier, cloth)
		"cleric":
			look = _cleric(tier, cloth)
		"rogue":
			look = _rogue(tier, cloth)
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
	if weapon_kind != "":
		look["weapon"] = _arm(cls_id, tier, b, weapon_kind)
	if not look.has("hair"):
		look["hair"] = Color("3b2a1d")
	# What the character's own data says goes over the uniform.
	for k in ["female", "beard", "hair_style", "helm", "size"]:
		if extra.has(k):
			look[k] = extra[k]
	for k in ["hair", "helm_color", "cape", "fur", "skin"]:
		if extra.has(k):
			look[k] = Color(str(extra[k]))
	if extra.has("helm") and not extra.has("helm_color"):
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
