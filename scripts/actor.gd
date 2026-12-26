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

# Gestures with a known contact frame. Other skills use the weapon's heavy
# swing or the caster's open palm. Times are in the source clip, before speed.
const GESTURES := {
	"shieldBash": ["Shield_OneShot", 0.26, 1.0],
	"brace": ["Sword_Block", 0.33, 1.2],
	"ironWall": ["Shield_OneShot", 0.32, 0.85],
	"quickDraw": ["Sword_Light_A", 0.263, 1.26],
	"backstab": ["Sword_Dash", 0.333, 1.35],
	"earthSplit": ["Sword_GroundPound", 0.41, 0.95],
	"smokeBomb": ["OverhandThrow", 0.4, 1.1],
	"meteor": ["OverhandThrow", 0.4, 0.74],
	"blizzard": ["OverhandThrow", 0.4, 0.78],
	"thunder": ["OverhandThrow", 0.4, 0.83],
}

var unit: Unit
var model: Node3D
var ap: AnimationPlayer
var _skeleton: Skeleton3D
var quick := false
var _bar: MeshInstance3D
var _ring: MeshInstance3D
var _tag: Label3D
var _step := 0
var _rest := "Idle"
var _turn: Tween
var _drain: Tween
var _fraction := -1.0
var _shade: StandardMaterial3D

func setup(u: Unit, at: Vector3, fast := false) -> void:
	unit = u
	u.actor = self
	quick = fast
	position = at
	_ring = MeshInstance3D.new()
	var t := PlaneMesh.new()
	t.size = Vector2.ONE * (2.32 if u.boss else 1.94)
	_ring.mesh = t
	_ring.position.y = 0.08
	var rm := ShaderMaterial.new()
	rm.shader = preload("res://shaders/standard.gdshader")
	rm.set_shader_parameter("tint", TEAM_COLOR[u.team])
	rm.set_shader_parameter("boss", u.boss)
	rm.render_priority = 4
	_ring.material_override = rm
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	_bar = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.08, 0.14)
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
	model = Chibi.create(Looks.for_unit(unit))
	model.scale *= FIGURE
	add_child(model)
	_skeleton = model.find_child("Skeleton3D", true, false)
	ap = model.find_child("AnimationPlayer", true, false)
	_rest = "Sword_Idle" if Rules.weapon_kind(unit) == "sword" else "Idle"
	var tall := 1.62 * model.scale.y / Chibi.SIZE
	_bar.position.y = tall + 0.2
	_tag.position.y = tall + 0.42
	idle()
	if not quick:
		ap.seek(randf() * ap.current_animation_length, true)
	if _shade:
		_shade = null
		set_done(unit.acted)

func idle() -> void:
	if unit.hp > 0:
		ap.play(_rest, 0.2)

func play(clip: String, speed := 1.0) -> float:
	if not ap.has_animation(clip):
		clip = "Idle"
	ap.play(clip, 0.12, speed)
	return ap.get_animation(clip).length / speed

## Numbers must clear the actual health bar, including on taller bosses.
func feedback(extra := 0.0) -> Vector3:
	return position + Vector3.UP * (_bar.position.y + 0.42 + extra)

func map_markers(on: bool, show_health := false) -> void:
	_ring.visible = on
	_bar.visible = on or show_health
	_tag.visible = on or show_health

func select(on: bool) -> void:
	_ring.material_override.set_shader_parameter("selected", on)

func face(dir: Vector2i, instant := false) -> void:
	if dir == Vector2i.ZERO:
		return
	if _turn:
		_turn.kill()
	var yaw := atan2(float(dir.x), float(dir.y))
	_ring.rotation.y = yaw
	if instant or quick:
		model.rotation.y = yaw
		return
	_turn = create_tween().set_trans(Tween.TRANS_SINE)
	_turn.tween_property(model, "rotation:y", model.rotation.y + angle_difference(model.rotation.y, yaw), 0.14)

## Round the bends inside each cell. Travel by arc length, so a turn never
## restarts the gait or introduces a pause at the tile boundary.
func walk(points: Array, board: Board) -> void:
	if points.is_empty():
		return
	if quick:
		position = points[-1]
		return
	if _turn:
		_turn.kill()
	var curve := Curve3D.new()
	curve.bake_interval = 0.08
	curve.add_point(position)
	for i in points.size() - 1:
		var p: Vector3 = points[i]
		var prev := position if i == 0 else points[i - 1] as Vector3
		var incoming := p.direction_to(prev) * 0.48
		var outgoing := p.direction_to(points[i + 1]) * 0.48
		curve.add_point(p + incoming, Vector3.ZERO, -incoming * 0.66)
		curve.add_point(p + outgoing, -outgoing * 0.66)
	curve.add_point(points[-1])
	var length := curve.get_baked_length()
	var speed := 4.8 if Rules.move_type(unit) == "armor" else 5.6
	var stride := 1.02 * model.scale.y / Chibi.SIZE
	var duration := length / speed + 0.11
	_step = 0
	var cycle := ap.get_animation("Jog_Fwd").length
	ap.play("Jog_Fwd", 0.1, cycle * speed / (stride * 2.0))
	var start_yaw := model.rotation.y
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		# Short acceleration and braking ramps, with a constant cruising speed.
		var ramp := 0.11 / duration
		var run := minf(t, 1.0 - t)
		var offset := run * run / (2.0 * ramp) if run < ramp else run - ramp * 0.5
		var distance := offset * duration * speed
		var d := distance if t < 0.5 else length - distance
		position = curve.sample_baked(d)
		position.y = board.height(position.x, position.z)
		var v := curve.sample_baked(d + 0.32) - curve.sample_baked(d - 0.12)
		var yaw := lerp_angle(start_yaw, atan2(v.x, v.z), smoothstep(0.0, 0.13, t * duration))
		var ahead := curve.sample_baked(d + 0.65) - position
		var effort := smoothstep(0.0, ramp, run)
		ap.speed_scale = minf(1.0, run / ramp)
		model.rotation = Vector3(-0.1 * effort, yaw, -clampf(angle_difference(yaw, atan2(ahead.x, ahead.z)), -0.6, 0.6) * effort * 0.3)
		_ring.rotation.y = yaw
		if d >= (_step + 0.4) * stride:
			var tile := board.tile_at(board.cell_of(position))
			var foot := position + Vector3(cos(yaw), 0, -sin(yaw)) * (0.14 if _step % 2 else -0.14)
			Fx.footfall(board, foot, tile, Vector3(sin(yaw), 0, cos(yaw)))
			_step += 1, 0.0, 1.0, duration)
	await tw.finished
	ap.speed_scale = 1.0
	position = points[-1]
	if unit.team == "player":
		Fx.ring(board, position, TEAM_COLOR.player, 0.91, 0.28)
	model.rotation.x = 0.0
	model.rotation.z = 0.0
	idle()

## Start a blow; returns [seconds until it lands, seconds until the clip ends].
func strike(heavy := false) -> Array:
	var kind := Rules.weapon_kind(unit)
	var table: Dictionary = HEAVY if heavy else ATTACKS
	var clips: Array = table.get(kind, table[""])
	var clip: String = clips[randi() % clips.size()]
	return _action(clip, Chibi.IMPACT[clip], 1.15)

func _action(clip: String, contact: float, speed: float) -> Array:
	var total := play(clip, speed)
	ap.set_blend_time(clip, _rest, 0.14)
	ap.queue(_rest)
	return [contact / speed, total]

## Throw what is in the hand: a knife at someone out of reach.
func hurl() -> Array:
	return _action("OverhandThrow", Chibi.IMPACT["OverhandThrow"], 1.2)

func loose_knife() -> Vector3:
	var grip := _skeleton.get_node_or_null("WepR") as Node3D
	if grip:
		grip.hide()
		var tw := grip.create_tween()
		tw.tween_interval(Fx.KNIFE_TIME)
		tw.tween_callback(grip.show)
	return release_point(true)

func cast() -> Array:
	return _action("Spell_Simple_Shoot", Chibi.IMPACT["Spell_Simple_Shoot"], 1.0)

func skill(sid: String, physical: bool) -> Array:
	if GESTURES.has(sid):
		var gesture: Array = GESTURES[sid]
		return _action(gesture[0], gesture[1], gesture[2])
	return strike(true) if physical else cast()

## Both the casting palm and the bow are attached to the left hand.
func release_point(right := false) -> Vector3:
	var hand := _skeleton.find_bone("hand_r" if right else "hand_l")
	if hand < 0:
		return position + Vector3.UP
	return to_local(_skeleton.to_global(_skeleton.get_bone_global_pose(hand).origin)) + position

## Hold just the attacker's contact pose. The rest of the game keeps running.
func hold_contact(heavy: bool) -> void:
	if quick:
		return
	ap.speed_scale = 0.06
	ap.create_tween().tween_property(ap, "speed_scale", 1.0, 0.045).set_delay(0.075 if heavy else 0.034)

func hit_flash() -> void:
	if quick:
		return
	var hit := StandardMaterial3D.new()
	hit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hit.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hit.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hit.albedo_color = Color(1, 0.64, 0.42, 0.52)
	_overlay(hit)
	var tw := create_tween()
	tw.tween_property(hit, "albedo_color:a", 0.0, 0.14)
	tw.tween_callback(func() -> void:
		set_done(unit.acted and unit.team == "player"))

func hurt(from: Vector3) -> void:
	play("Hit_Chest", 1.2)
	ap.queue(_rest)
	if quick:
		return
	var back := (global_position - from)
	back.y = 0
	back = back.normalized() * 0.28
	var home := position
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "position", home + back, 0.07).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position", home, 0.18).set_ease(Tween.EASE_IN_OUT)

func dodge(from: Vector3) -> void:
	if quick:
		return
	var v := global_position - from
	var side := Vector3(-v.z, 0, v.x).normalized() * 0.55
	var home := position
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "position", home + side, 0.1).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(model, "rotation:z", 0.26, 0.1)
	tw.tween_interval(0.12)
	tw.tween_property(self, "position", home, 0.16)
	tw.parallel().tween_property(model, "rotation:z", 0.0, 0.16)

## Wind up, then connect on the animation's actual contact frame.
func lunge(to: Vector3, impact: float) -> void:
	if quick:
		return
	var v := to - position
	var reach := v.normalized() * clampf(v.length() - 1.24, 0.0, 1.05)
	var dash := minf(0.16, impact * 0.68)
	var tw := create_tween().set_trans(Tween.TRANS_QUAD)
	tw.tween_property(model, "position", -reach * 0.18, impact - dash).set_ease(Tween.EASE_OUT)
	tw.tween_property(model, "position", reach, dash).set_ease(Tween.EASE_IN)
	tw.tween_interval(0.065)
	tw.tween_property(model, "position", Vector3.ZERO, 0.23).set_ease(Tween.EASE_OUT)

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

func cheer(view_yaw: float) -> void:
	if quick:
		return
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_QUAD)
	tw.tween_property(model, "position:y", -0.08, 0.10)
	tw.parallel().tween_property(model, "rotation:y", model.rotation.y + angle_difference(model.rotation.y, view_yaw), 0.17)
	tw.tween_property(model, "position:y", 0.46, 0.19).set_ease(Tween.EASE_OUT)
	tw.tween_property(model, "position:y", 0.0, 0.22).set_ease(Tween.EASE_IN)

## Dim a figure that has taken its turn.
func set_done(on: bool) -> void:
	_ring.material_override.set_shader_parameter("spent", on)
	if on and _shade == null:
		_shade = StandardMaterial3D.new()
		_shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shade.albedo_color = Color(0.03, 0.03, 0.05, 0.5)
		_shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay(_shade if on else null)

func _overlay(material: Material) -> void:
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = material

func refresh() -> void:
	var mat := _bar.material_override as ShaderMaterial
	var hp := clampf(float(unit.hp) / maxf(unit.mhp, 1), 0.0, 1.0)
	mat.set_shader_parameter("frac", hp)
	if hp != _fraction:
		if _drain:
			_drain.kill()
		if hp < _fraction and not quick:
			_drain = create_tween()
			_drain.tween_interval(0.14)
			_drain.tween_property(mat, "shader_parameter/trail", hp, 0.32).set_trans(Tween.TRANS_QUAD)
		else:
			mat.set_shader_parameter("trail", hp)
		_fraction = hp
	var s := ""
	for k in unit.status:
		s += str(Rules.STATUS_NAME.get(k, k))[0]
	_tag.text = s
	_tag.modulate = Color("d9a0ff")
