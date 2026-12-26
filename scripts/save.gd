extends Node
## The player's progress (autoload "Save").

const PATH := "user://save.json"

var party := {}          # hero id -> record (see Rules.new_hero)
var order: Array = []    # hero ids in marching order
var gold := 0
var bag := {}            # item id -> count
var stage := 0           # index of the next battle
var shop: Array = []
var flags := {}
var opts := {"speed": 1.0, "sound": true, "music": true, "easy": false}

func new_game() -> void:
	party = {}
	order = []
	gold = 200
	bag = {"herb": 3}
	stage = 0
	shop = ["herb"]
	flags = {}
	add_hero("rayne")

func add_hero(id: String) -> void:
	if party.has(id) or not DB.heroes.has(id):
		return
	party[id] = Rules.new_hero(id, maxi(1, avg_level() - 1))
	order.append(id)

func avg_level() -> int:
	if party.is_empty():
		return 1
	var t := 0
	for id in party:
		t += int(party[id]["lv"])
	return int(round(float(t) / party.size()))

func give(item: String, n := 1) -> void:
	bag[item] = int(bag.get(item, 0)) + n

func take(item: String, n := 1) -> bool:
	if int(bag.get(item, 0)) < n:
		return false
	bag[item] = int(bag[item]) - n
	if int(bag[item]) <= 0:
		bag.erase(item)
	return true

func has_save() -> bool:
	return FileAccess.file_exists(PATH)

func store() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"party": party, "order": order, "gold": gold, "bag": bag, "stage": stage, "shop": shop, "flags": flags, "opts": opts}))

func restore() -> bool:
	if not has_save():
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not (d is Dictionary) or not d.has("party"):
		return false
	party = d["party"]
	order = d.get("order", party.keys())
	gold = int(d.get("gold", 0))
	bag = d.get("bag", {})
	stage = int(d.get("stage", 0))
	shop = d.get("shop", [])
	# Older saves store a snapshot of the merchant from the previous chapter.
	if stage > 0 and stage <= DB.stages.size():
		for item in DB.stages[stage - 1].get("shop", []):
			if DB.items[item].type in ["boots", "helmet"] and not shop.has(item):
				shop.append(item)
	flags = d.get("flags", {})
	for k in d.get("opts", {}):
		opts[k] = d["opts"][k]
	return true
