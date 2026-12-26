class_name DB
## The game's data, read once from data/*.json.

static var terrain := {}
static var classes := {}
static var paths := {}      # class -> {"a", "b", "aa", "ab", "ba", "bb"} -> what that promotion is
static var skills := {}
static var items := {}
static var heroes := {}
static var npcs := {}
static var story := {}
static var stages: Array = []

static func _static_init() -> void:
	terrain = _read("res://data/terrain.json")
	classes = _read("res://data/classes.json")
	paths = _read("res://data/paths.json")
	skills = _read("res://data/skills.json")
	items = _read("res://data/items.json")
	heroes = _read("res://data/heroes.json")
	npcs = _read("res://data/npcs.json")
	story = _read("res://data/story.json")
	stages = []
	for i in range(1, 100):
		var path := "res://data/stages/%02d.json" % i
		if not FileAccess.file_exists(path):
			break
		stages.append(_read(path))

static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_error("Bad data file: " + path)
	return {}

static func col(hex, fallback := Color.WHITE) -> Color:
	return Color(str(hex)) if hex != null and str(hex) != "" else fallback
