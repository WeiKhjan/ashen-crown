class_name Actor
extends Node3D
## A unit's figure on the battlefield: the Q版 body, its ring and health bar, and
## the moves it makes (walk, strike, flinch, fall).

const FIGURE := 1.42   # figures are drawn larger than life so they read from the tactical camera
const TEAM_COLOR := {"player": Color("4a9aff"), "ally": Color("58d07a"), "enemy": Color("ff5046")}
const ATTACKS := {
	"sword": ["Sword_Regular_A", "Sword_Regular_B", "Sword_Light_C"], "mace": ["Sword_Regular_A", "Sword_Heavy_A"],
	"axe": ["Sword_Heavy_A", "Sword_Heavy_B", "Sword_Heavy_C"], "lance": ["Spear_Thrust_A", "Spear_Thrust_B"],
	"dagger": ["Sword_Light_A", "Sword_Light_B"], "staff": ["Sword_Regular_A"], "bow": ["Bow_Draw"], "": ["Punch_Cross", "Melee_Hook"],
}
const HEAVY := {
	"sword": ["Sword_Heavy_A", "Sword_Heavy_B", "Sword_Dash"], "mace": ["Sword_Heavy_C"], "axe": ["Sword_Heavy_C", "Sword_GroundPound"],
	"lance": ["Spear_Lunge"], "dagger": ["Sword_Dash", "Sword_UpperCut"], "staff": ["Sword_Heavy_A"], "bow": ["Bow_Draw"], "": ["Melee_Combo"],
}

var unit: Unit
var model: Node3D
var ap: AnimationPlayer
var quick := false
var _bar: MeshInstance3D
var _ring: MeshInstance3D
var _tag: Label3D
var _shade: StandardMaterial3D

func setup(u: Unit, at: Vector3, fast := false) -> void:
	unit = u
	u.actor = self
	quick = fast
	position = at
	_ring = MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.68 if not u.boss else 0.8
	t.outer_radius = 0.8 if not u.boss else 0.94
	t.rings = 28
	t.ring_segments = 6
	_ring.mesh = t
	_ring.scale = Vector3(1, 0.12, 1)
	_ring.position.y = 0.06
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = TEAM_COLOR[u.team] if not u.boss else Color("ffb030")
	_ring.material_override = rm
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	_bar = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 0.12)
	_bar.mesh = q
	var bm := ShaderMaterial.new()
	bm.shader = preload("res://shaders/bar.gdshader")
	bm.set_shader_parameter("tint", TEAM_COLOR[u.team])
	bm.render_priority = 5
	_bar.material_override = bm
	_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bar)
	_tag = Label3D.new()
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.no_depth_test = true
	_tag.font_size = 40
	_tag.outline_size = 10
	_tag.pixel_size = 0.006
	_tag.render_priority = 6
	add_child(_tag)
	rebuild()
	face(u.dir, true)
	refresh()

## Dress the figure again (after a promotion or a change of weapon).
func rebuild() -> void:
	if model:
		model.queue_free()
	var path := unit.path if unit.path != "" else "a"
	model = Chibi.create(Looks.build(unit.cls, unit.tier, path, unit.team, unit.look, Rules.weapon_kind(unit)))
	model.scale *= FIGURE
	add_child(model)
	ap = model.find_child("AnimationPlayer", true, false)
	var tall := 1.62 * model.scale.y / Chibi.SIZE
	_bar.position.y = tall + 0.2
	_tag.position.y = tall + 0.42
	idle()
	if _shade:
		_shade = null
		set_done(unit.acted)

func idle() -> void:
	if unit.hp > 0:
		ap.play("Idle", 0.2)

func play(clip: String, speed := 1.0) -> float:
	if not ap.has_animation(clip):
		clip = "Idle"
	ap.play(clip, 0.12, speed)
	return ap.get_animation(clip).length / speed

func face(dir: Vector2i, instant := false) -> void:
	if dir == Vector2i.ZERO:
		return
	var yaw := atan2(float(dir.x), float(dir.y))
	if instant or quick:
		model.rotation.y = yaw
		return
	var tw := create_tween()
	tw.tween_property(model, "rotation:y", model.rotation.y + wrapf(yaw - model.rotation.y, -PI, PI), 0.12)

func face_point(p: Vector3) -> void:
	var v := p - global_position
	if Vector2(v.x, v.z).length() > 0.05:
		model.rotation.y = atan2(v.x, v.z)

func walk(points: Array, speed := 7.0) -> void:
	if quick or points.is_empty():
		if not points.is_empty():
			position = points[-1]
		return
	ap.play("Jog_Fwd", 0.1, 1.5)
	for p in points:
		var d := position.distance_to(p)
		if d < 0.01:
			continue
		face_point(p)
		var tw := create_tween()
		tw.tween_property(self, "position", p, d / speed)
		await tw.finished
		Sfx.play("step_soft", 1.0, -6.0)
	idle()

## Start a blow; returns [seconds until it lands, seconds until the clip ends].
func strike(heavy := false) -> Array:
	var kind := Rules.weapon_kind(unit)
	var table: Dictionary = HEAVY if heavy else ATTACKS
	var clips: Array = table.get(kind, table[""])
	var clip: String = clips[randi() % clips.size()]
	var speed := 1.15
	var total := play(clip, speed)
	ap.queue("Idle")
	return [float(Chibi.IMPACT.get(clip, total * 0.45)) / speed, total]

## Throw what is in the hand: a knife at someone out of reach.
func hurl() -> Array:
	var total := play("OverhandThrow", 1.2)
	ap.queue("Idle")
	return [float(Chibi.IMPACT["OverhandThrow"]) / 1.2, total]

func cast() -> Array:
	var total := play("Spell_Simple_Shoot", 1.0)
	ap.queue("Idle")
	return [float(Chibi.IMPACT["Spell_Simple_Shoot"]), total]

func hurt(from: Vector3) -> void:
	play("Hit_Chest", 1.2)
	ap.queue("Idle")
	if quick:
		return
	var back := (global_position - from)
	back.y = 0
	back = back.normalized() * 0.28
	var home := position
	var tw := create_tween()
	tw.tween_property(self, "position", home + back, 0.07)
	tw.tween_property(self, "position", home, 0.18)

func dodge(from: Vector3) -> void:
	if quick:
		return
	var v := global_position - from
	var side := Vector3(-v.z, 0, v.x).normalized() * 0.55
	var home := position
	var tw := create_tween()
	tw.tween_property(self, "position", home + side, 0.1).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.12)
	tw.tween_property(self, "position", home, 0.16)

func lunge(to: Vector3, back_after: float) -> void:
	if quick:
		return
	var home := position
	var v := to - home
	v.y = 0
	var reach := maxf(v.length() - 1.25, 0.0)
	var tw := create_tween()
	tw.tween_property(self, "position", home + v.normalized() * reach, 0.16).set_ease(Tween.EASE_OUT)
	tw.tween_interval(back_after)
	tw.tween_property(self, "position", home, 0.2)

func fall() -> void:
	_bar.visible = false
	_tag.visible = false
	_ring.visible = false
	if quick:
		visible = false
		return
	play("Death01", 1.3)
	await get_tree().create_timer(0.95).timeout
	var tw := create_tween()
	tw.tween_property(model, "position:y", -0.9, 0.5)
	await tw.finished
	visible = false

func cheer() -> void:
	if quick:
		return
	var tw := create_tween()
	tw.tween_property(model, "position:y", 0.45, 0.14).set_ease(Tween.EASE_OUT)
	tw.tween_property(model, "position:y", 0.0, 0.16).set_ease(Tween.EASE_IN)

## Dim a figure that has taken its turn.
func set_done(on: bool) -> void:
	if on and _shade == null:
		_shade = StandardMaterial3D.new()
		_shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shade.albedo_color = Color(0.03, 0.03, 0.05, 0.5)
		_shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = _shade if on else null

func refresh() -> void:
	(_bar.material_override as ShaderMaterial).set_shader_parameter("frac", clampf(float(unit.hp) / maxf(unit.mhp, 1), 0.0, 1.0))
	var s := ""
	for k in unit.status:
		s += str(Rules.STATUS_NAME.get(k, k))[0]
	_tag.text = s
	_tag.modulate = Color("d9a0ff")
