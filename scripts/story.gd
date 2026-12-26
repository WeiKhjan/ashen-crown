class_name Story
extends Node3D
## Story told over a quiet scene: the prologue, the last choice, the endings.

var hud: Hud
var back: Backdrop

func _init() -> void:
	hud = Hud.new()

func _ready() -> void:
	add_child(hud)
	hud.bare()

func stage(kind: String, mood: String) -> void:
	if back:
		back.queue_free()
	back = Backdrop.new()
	add_child(back)
	back.setup(kind, mood)
	back.radius = 12.0
	back.height = 3.0
	back.fill_light(back.focus + Vector3(0, 1.5, 4.5), 4.5, 9.0)
	# The party, standing together.
	var n := 0
	for id in Save.order:
		var rec: Dictionary = Save.party[id]
		var h: Dictionary = DB.heroes[id]
		var u := Rules.unit_from_hero(rec)
		var c := back.board.center()
		back.add_figure(Looks.build(u.cls, u.tier, u.path if u.path != "" else "a", "player", h.get("look", {}), Rules.weapon_kind(u)), Vector2(c.x + (n - (Save.order.size() - 1) * 0.5) * 1.27, c.z + 1.5 + (n % 2) * 0.9))
		n += 1

func tell(kind: String, mood: String, lines: Array) -> void:
	stage(kind, mood)
	Sfx.music("story")
	if not hud.quiet:
		await get_tree().create_timer(0.6).timeout
	await hud.dialog(lines)

## The closing pages: what became of each hero, then the end.
func epilogue(title: String, rows: Array) -> void:
	var text := ""
	for r in rows:
		if DB.heroes.has(r[0]) and Save.party.has(r[0]):
			text += "[color=#e2bd6a]%s[/color]　%s\n\n" % [DB.heroes[r[0]]["name"], r[1]]
	await hud.modal("后来", text.strip_edges(), ["……"], 760.0)
	await hud.modal(title, "[center]%s\n\n[color=#b3a78e]—— 终 ——[/color]\n\n感谢游玩。[/center]" % DB.story.get("title", ""), ["回到标题"], 420.0)
