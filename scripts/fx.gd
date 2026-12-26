class_name Fx
## Short-lived effects on the battlefield: numbers, sparks, blade trails, spells.

const KNIFE_TIME := 0.29
const DRAIN_TIME := 0.35
const SPELL := {
	"knife": {"col": "afe7ff", "shape": "knife", "sfx": "stab"},
	"burst": {"col": "ffda88", "shape": "burst", "sfx": "swing"},
	"fire": {"col": "ff8a2a", "shape": "bolt", "sfx": "skill"}, "fireball": {"col": "ff6a1a", "shape": "bolt", "big": true, "sfx": "boom"},
	"ice": {"col": "9adfff", "shape": "bolt", "sfx": "skill"}, "blizzard": {"col": "cfeeff", "shape": "rain", "sfx": "skill"},
	"thunder": {"col": "fff2a0", "shape": "pillar", "sfx": "boom"}, "meteor": {"col": "ff5a20", "shape": "rain", "big": true, "sfx": "boom"},
	"ash": {"col": "b0a8a0", "shape": "bolt", "sfx": "skill"}, "void": {"col": "9a50ff", "shape": "pillar", "sfx": "boom"},
	"holy": {"col": "fff6c0", "shape": "pillar", "sfx": "skill"}, "heal": {"col": "7dffa0", "shape": "ring", "sfx": "skill"},
	"buff": {"col": "ffd870", "shape": "ring", "sfx": "skill"}, "debuff": {"col": "b070ff", "shape": "ring", "sfx": "skill"},
	"smoke": {"col": "8a8a8a", "shape": "ring", "sfx": "dodge"}, "quake": {"col": "c8a070", "shape": "ring", "sfx": "boom"},
	"volley": {"col": "e8dcc0", "shape": "rain", "sfx": "swing"}, "arrow": {"col": "e8dcc0", "shape": "arrow", "sfx": "swing"},
	"slash": {"col": "fff0c0", "shape": "slash", "sfx": "slash"}, "cross": {"col": "fff0c0", "shape": "slash", "sfx": "slash_heavy"},
	"thrust": {"col": "e0f0ff", "shape": "slash", "sfx": "thrust"}, "stab": {"col": "e0c0ff", "shape": "slash", "sfx": "stab"},
	"bash": {"col": "ffe0a0", "shape": "slash", "sfx": "hit_heavy"},
}

static func color_of(kind: String) -> Color:
	return Color(str(SPELL.get(kind, SPELL["fire"])["col"]))

static func _glow_mat(col: Color, shape: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/glow.gdshader")
	m.set_shader_parameter("tint", col)
	m.set_shader_parameter("shape", shape)
	m.set_shader_parameter("fade", 1.0)
	return m

static func _later(node: Node, sec: float) -> void:
	node.get_tree().create_timer(sec).timeout.connect(node.queue_free)

static func text(parent: Node3D, at: Vector3, s: String, col: Color, size := 72, delay := 0.0) -> void:
	var l := Label3D.new()
	l.text = s
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = size
	l.outline_size = 18
	l.outline_modulate = Color(0.05, 0.03, 0.02)
	l.modulate = col
	l.pixel_size = 0.0065
	l.render_priority = 9
	l.position = at
	l.visible = delay <= 0.0
	parent.add_child(l)
	var tw := l.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
		tw.tween_callback(func() -> void: l.visible = true)
	tw.tween_property(l, "position:y", at.y + 0.32, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "pixel_size", 0.0073, 0.1).from(0.004)
	tw.tween_property(l, "pixel_size", 0.0065, 0.08)
	tw.tween_property(l, "position:y", at.y + 0.65, 0.75)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.75).set_ease(Tween.EASE_IN)
	tw.tween_callback(l.queue_free)

static func sparks(parent: Node3D, at: Vector3, col: Color, n := 14, speed := 4.0, life := 0.45, size := 0.09, grav := -9.0) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = n
	p.lifetime = life
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, grav, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var q := QuadMesh.new()
	q.size = Vector2(size * 0.6, size * 1.55)
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = col
	m.vertex_color_use_as_albedo = true
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p.material_override = m
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = ramp
	p.position = at
	parent.add_child(p)
	p.emitting = true
	_later(p, life + 0.3)

static func flash(parent: Node3D, at: Vector3, col: Color, energy := 4.0, dur := 0.25) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = 7.0
	l.position = at
	parent.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, dur)
	tw.tween_callback(l.queue_free)

## Glowing shapes share the same material controls. All motion is bound to
## the effect itself so leaving battle interrupts the entire sequence.
static func _sprite(parent: Node3D, mesh: Mesh, at: Vector3, col: Color, shape: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = _glow_mat(col, shape)
	parent.add_child(mi)
	return mi

static func flare(parent: Node3D, at: Vector3, col: Color, size := 2.0, duration := 0.32) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var mi := _sprite(parent, quad, at, col, 4.0)
	var cam := parent.get_viewport().get_camera_3d()
	if cam:
		mi.global_basis = cam.global_basis
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(1.5, 0.65, 1), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mi.material_override, "shader_parameter/fade", 0.0, duration)
	tw.tween_callback(mi.queue_free)

## Fast expanding rays in the camera plane. Keep the core below damage text.
static func contact(parent: Node3D, at: Vector3, col: Color, heavy := false) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * (4.1 if heavy else 2.65)
	var mi := _sprite(parent, quad, at, col, 5.0)
	var cam := parent.get_viewport().get_camera_3d()
	if cam:
		mi.global_basis = cam.global_basis
		mi.global_position += cam.global_basis.z * 0.52
	mi.rotate_object_local(Vector3.BACK, 0.36)
	var duration := 0.28 if heavy else 0.19
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * 1.14, duration).from(Vector3.ONE * 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mi.material_override, "shader_parameter/fade", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)

## Motes converge on the caster at release or wind upwards on promotion.
static func _orbit(parent: Node3D, at: Vector3, col: Color, duration: float, rising: bool) -> void:
	var group := Node3D.new()
	parent.add_child(group)
	group.position = at
	var quad := QuadMesh.new()
	quad.size = Vector2(0.56, 0.86)
	var count := 12 if rising else 7
	var cam := parent.get_viewport().get_camera_3d()
	for i in count:
		var spark := _sprite(group, quad, Vector3.ZERO, col, 4.0)
		if cam:
			spark.global_basis = cam.global_basis
	var tw := group.create_tween()
	tw.tween_method(func(t: float) -> void:
		for i in count:
			var spark := group.get_child(i) as MeshInstance3D
			var phase := TAU * i / count + t * (4.8 if rising else -3.4)
			var radius := 1.14 + sin(t * PI) * 0.23 if rising else 1.7 - t * 1.48
			var h := t * (3.5 if rising else 1.5) + 0.16 * (i % 3)
			spark.position = Vector3(cos(phase) * radius, h, sin(phase) * radius)
			spark.scale = Vector3.ONE * maxf(0.001, sin(t * PI) * (0.94 if rising else 0.82)), 0.0, 1.0, duration)
	tw.tween_callback(group.queue_free)

static func level_up(parent: Node3D, at: Vector3, promoted: bool) -> void:
	var gold := Color("ffbf42") if promoted else Color("ffe090")
	seal(parent, at, gold, 1.7, 0.86)
	_orbit(parent, at, gold, 1.12, true)
	ring(parent, at, gold, 1.54, 0.72, 2.3)
	flash(parent, at + Vector3.UP * 1.8, gold, 4.0, 0.85)
	sparks(parent, at + Vector3.UP * 0.32, gold, 26, 2.0, 0.96, 0.085, 5.8)
	if promoted:
		pillar(parent, at, Color("fff4b2"), 0.72, 0.55)
	var tw := parent.create_tween()
	tw.tween_interval(0.24)
	tw.tween_callback(func() -> void:
		ring(parent, at, gold, 2.4, 0.61)
		flare(parent, at + Vector3.UP * 2.75, gold, 2.4, 0.48))

static func seal(parent: Node3D, at: Vector3, col: Color, radius: float, hold: float) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	var mi := _sprite(parent, plane, at + Vector3.UP * 0.14, col, 3.0)
	mi.material_override.render_priority = 5
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE, hold * 0.65).from(Vector3.ONE * 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mi, "rotation:y", 1.15, hold)
	tw.tween_property(mi.material_override, "shader_parameter/fade", 0.0, 0.26)
	tw.parallel().tween_property(mi, "scale", Vector3.ONE * 1.26, 0.26)
	tw.tween_callback(mi.queue_free)

static func charge(parent: Node3D, kind: String, at: Vector3, release: float, magic: bool) -> void:
	var col := color_of(kind)
	if magic:
		_orbit(parent, at, col, release, false)
		seal(parent, at, col, 1.38, release)
		var light := OmniLight3D.new()
		light.position = at + Vector3.UP * 1.5
		light.light_color = col
		light.omni_range = 3.8
		light.light_energy = 0.0
		parent.add_child(light)
		var tw := light.create_tween()
		tw.tween_property(light, "light_energy", 3.0, release)
		tw.tween_property(light, "light_energy", 0.0, 0.2)
		tw.tween_callback(light.queue_free)
	else:
		ring(parent, at, col, 1.2, release, 0.3)
	sparks(parent, at + Vector3.UP * 0.15, col, 12, 1.65, release, 0.08, 5.0)

## Prisms rise and fracture for ice, earth, and volcanic spells.
static func eruption(parent: Node3D, at: Vector3, kind: String, col: Color) -> void:
	var frost := kind in ["ice", "blizzard"]
	var rock := kind == "quake"
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0 if not rock else 0.12
	mesh.bottom_radius = 0.21
	mesh.height = 1.0
	mesh.radial_segments = 5
	mesh.rings = 0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("65bdeb") if frost else (Color("88614a") if rock else Color("ff7a28"))
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 0.8 if frost else (0.05 if rock else 1.7)
	mesh.material = mat
	for i in 7:
		var dir := Vector3.BACK.rotated(Vector3.UP, TAU * i / 7.0)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = at + dir * 0.5
		var axis := (Vector3.UP + dir * randf_range(0.24, 0.95)).normalized()
		mi.basis = Basis(Quaternion(Vector3.UP, axis))
		var height := randf_range(1.0, 2.1) * (1.0 if frost else 0.65)
		parent.add_child(mi)
		var tw := mi.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(mi, "scale", Vector3(1, height, 1), 0.16).from(Vector3.ONE * 0.01)
		tw.parallel().tween_property(mi, "position", mi.position + axis * height * 0.43, 0.16)
		tw.tween_interval(0.22 if frost else 0.04)
		tw.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.29).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(mi, "position", at + dir * 1.3, 0.29)
		tw.tween_callback(mi.queue_free)

## A single mesh per branching lightning strike, with a bright return stroke.
static func lightning(parent: Node3D, at: Vector3, col: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cam := parent.get_viewport().get_camera_3d()
	var right := cam.global_basis.x if cam else Vector3.RIGHT
	for branch in 3:
		var prev := Vector3.ZERO
		for i in range(1, 13):
			var next := Vector3(randf_range(-0.48, 0.48), i * 0.64, randf_range(-0.42, 0.42))
			next += right * (branch - 1) * i * 0.15
			var w := right * (0.19 if branch == 1 else 0.085)
			var vertices := [prev - w, prev + w, next + w, next - w]
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_uv(Vector2(1.0 if k in [1, 2] else 0.0, 0.6))
				st.add_vertex(vertices[k])
			prev = next
	var mi := _sprite(parent, st.commit(), at, col, 2.0)
	var tw := mi.create_tween()
	tw.tween_property(mi.material_override, "shader_parameter/fade", 0.18, 0.11)
	tw.tween_property(mi.material_override, "shader_parameter/fade", 1.6, 0.045)
	tw.tween_property(mi.material_override, "shader_parameter/fade", 0.0, 0.2)
	tw.tween_callback(mi.queue_free)

## A tapered lance between points, also used by piercing physical attacks.
static func lance(parent: Node3D, from: Vector3, to: Vector3, col: Color, wide := 0.16) -> void:
	var shaft := CylinderMesh.new()
	shaft.height = maxf(0.01, from.distance_to(to))
	shaft.top_radius = 0.01
	shaft.bottom_radius = wide
	shaft.radial_segments = 8
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col * 2.0
	mat.albedo_color.a = 1.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var mi := MeshInstance3D.new()
	mi.mesh = shaft
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = (from + to) * 0.5
	mi.basis = Basis(Quaternion(Vector3.UP, from.direction_to(to)))
	parent.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(0.01, 1.0, 0.01), 0.28)
	tw.tween_callback(mi.queue_free)

## A blade's arc in the air in front of the striker.
static func slash(parent: Node3D, at: Vector3, yaw: float, col: Color, big := false, tilt := 0.64) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 24
	var r := 1.58 if big else 1.12
	for i in seg:
		var q := []
		for k in [[i, 0.0], [i + 1, 0.0], [i + 1, 1.0], [i, 1.0]]:
			var t := float(k[0]) / seg
			var a := lerpf(-1.2, 1.2, t)
			var rr: float = r * (0.46 + 0.54 * k[1])
			q.append([Vector3(sin(a) * rr, 0.25 * sin(t * PI) - 0.1, cos(a) * rr), Vector2(t, k[1])])
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_uv(q[k][1])
			st.add_vertex(q[k][0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := _glow_mat(col, 0.0)
	mi.material_override = m
	mi.position = at
	mi.rotation = Vector3(0.08, yaw - 0.45, tilt)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mi, "rotation:y", yaw + 0.64, 0.27).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(m, "shader_parameter/fade", 0.0, 0.32).from(1.8)
	tw.tween_callback(mi.queue_free)

static func ring(parent: Node3D, at: Vector3, col: Color, radius := 1.6, dur := 0.6, rise := 0.0) -> void:
	var mi := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(2, 2)
	mi.mesh = q
	var m := _glow_mat(col, 1.0)
	mi.material_override = m
	mi.position = at + Vector3(0, 0.12, 0)
	mi.scale = Vector3.ONE * 0.2
	parent.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * radius, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mi, "position:y", at.y + 0.12 + rise, dur)
	tw.parallel().tween_method(func(v: float) -> void: m.set_shader_parameter("fade", v), 1.5, 0.0, dur)
	tw.tween_callback(mi.queue_free)

static func pillar(parent: Node3D, at: Vector3, col: Color, dur := 0.5, wide := 1.0) -> void:
	for turn in 2:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1.4 * wide, 9.0)
		mi.mesh = q
		var m := _glow_mat(col, 2.0)
		mi.material_override = m
		mi.position = at + Vector3(0, 4.5, 0)
		mi.rotation.y = turn * PI * 0.5
		parent.add_child(mi)
		var tw := mi.create_tween()
		tw.tween_method(func(v: float) -> void: m.set_shader_parameter("fade", v), 2.0, 0.0, dur)
		tw.tween_callback(mi.queue_free)

## The tapered tail samples the same arc as the projectile, independent of FPS.
static func bolt(parent: Node3D, from: Vector3, to: Vector3, col: Color, dur: float, big := false, arc := 0.0) -> void:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.28 if big else 0.14
	s.radial_segments = 12
	s.rings = 6
	s.height = s.radius * 2.0
	mi.mesh = s
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col.lightened(0.4)
	mi.material_override = m
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 2.5
	l.omni_range = 4.0
	mi.add_child(l)
	mi.position = from
	parent.add_child(mi)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var halo := QuadMesh.new()
	halo.size = Vector2.ONE * s.radius * 7.0
	var glow := _sprite(mi, halo, Vector3.ZERO, col, 4.0)
	var cam := parent.get_viewport().get_camera_3d()
	if cam:
		glow.global_basis = cam.global_basis
	var tail := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = s.radius
	cone.bottom_radius = 0.002
	cone.height = 1.0
	cone.radial_segments = 8
	tail.mesh = cone
	tail.material_override = m
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(tail)
	var tw := mi.create_tween()
	tw.tween_method(func(t: float) -> void:
		mi.position = from.lerp(to, t) + Vector3.UP * sin(t * PI) * arc
		var prev := maxf(0.0, t - 0.29)
		var delta := mi.position - (from.lerp(to, prev) + Vector3.UP * sin(prev * PI) * arc)
		tail.visible = delta.length_squared() > 0.0001
		if tail.visible:
			tail.position = -delta * 0.5
			tail.basis = Basis(Quaternion(Vector3.UP, delta.normalized())).scaled_local(Vector3(1, delta.length(), 1)), 0.0, 1.0, dur)
	tw.tween_callback(mi.queue_free)

## Rotate around the balance point. Finish tip-first along the descending tangent.
static func knife(parent: Node3D, from: Vector3, to: Vector3, weapon := "") -> void:
	var pivot := Node3D.new()
	var blade := Chibi.weapon("dagger", Looks.weapon_finish(weapon))
	blade.scale *= 1.6
	blade.position.y = -0.23
	pivot.add_child(blade)
	pivot.position = from
	parent.add_child(pivot)
	var arc := from.distance_to(to) * 0.1
	var axis := Vector3.UP.cross(to - from).normalized()
	if axis.is_zero_approx():
		axis = Vector3.RIGHT
	var tw := pivot.create_tween()
	tw.tween_method(func(t: float) -> void:
		pivot.position = from.lerp(to, t) + Vector3.UP * sin(t * PI) * arc
		var tangent := (to - from + Vector3.UP * cos(t * PI) * arc * PI).normalized()
		pivot.basis = Basis(axis, TAU * t) * Basis(Quaternion(Vector3.UP, tangent)), 0.0, 1.0, KNIFE_TIME)
	tw.tween_callback(pivot.queue_free)
	flare(parent, from, color_of("knife"), 1.2, 0.16)

static func arrow(parent: Node3D, from: Vector3, to: Vector3, dur: float, delay := 0.0) -> void:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.023
	c.bottom_radius = 0.022
	c.height = 0.7
	c.radial_segments = 5
	mi.mesh = c
	mi.material_override = Chibi.mat(Color("e0d2a8"), "wood")
	mi.position = from
	var head := MeshInstance3D.new()
	var tip := CylinderMesh.new()
	tip.top_radius = 0.0
	tip.bottom_radius = 0.092
	tip.height = 0.25
	tip.radial_segments = 4
	head.mesh = tip
	head.position.y = 0.41
	mi.add_child(head)
	parent.add_child(mi)
	var arc := from.distance_to(to) * 0.12
	var tw := mi.create_tween()
	if delay > 0.0:
		mi.hide()
		tw.tween_interval(delay)
		tw.tween_callback(mi.show)
	tw.tween_method(func(t: float) -> void:
		var p := from.lerp(to, t) + Vector3(0, sin(t * PI) * arc, 0)
		var ahead := from.lerp(to, t + 0.02) + Vector3(0, sin((t + 0.02) * PI) * arc, 0)
		mi.position = p
		var d := (ahead - p).normalized()
		if d.length() > 0.5:
			mi.basis = Basis(Quaternion(Vector3.UP, d)), 0.0, 1.0, dur)
	tw.tween_callback(mi.queue_free)

## The show for a skill: from the caster to each struck point. Returns seconds until it lands.
static func spell(parent: Node3D, kind: String, from: Vector3, points: Array, hand: Vector3, weapon := "") -> float:
	var s: Dictionary = SPELL.get(kind, SPELL["fire"])
	var col := Color(str(s["col"]))
	var big: bool = s.get("big", false)
	var land := 0.0
	if kind in ["meteor", "blizzard", "volley", "thunder", "holy"]:
		for point in points:
			seal(parent, point, col, 1.25, 0.43)
	match s["shape"]:
		"bolt":
			flare(parent, hand, col, 1.6, 0.23)
			land = 0.35
			for p in points:
				bolt(parent, hand, p + Vector3(0, 0.7, 0), col, land, big, 0.6 if big else 0.2)
		"knife":
			land = KNIFE_TIME
			for p in points:
				knife(parent, hand, p + Vector3.UP * 0.92, weapon)
		"burst":
			land = 0.38
			for p in points:
				for i in 3:
					arrow(parent, hand, p + Vector3.UP * (0.66 + i * 0.17), 0.22, i * 0.08)
		"arrow":
			land = 0.3
			for p in points:
				arrow(parent, hand, p + Vector3(0, 0.7, 0), land)
		"rain":
			land = 0.45
			for p in points:
				for i in (3 if kind != "meteor" else 1):
					var off := Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5))
					if kind == "volley":
						arrow(parent, p + Vector3(-2.0, 9.0, -1.0) + off, p + off + Vector3(0, 0.3, 0), land + i * 0.05)
					else:
						bolt(parent, p + Vector3(-2.5, 10.0, -1.5) + off, p + off + Vector3(0, 0.4, 0), col, land + i * 0.05, big)
		"pillar":
			land = 0.28
		"ring":
			land = 0.18
		"slash":
			land = 0.0
	if kind in ["thrust", "stab", "void"]:
		for point in points:
			var direction := from.direction_to(point)
			if direction.length_squared() > 0.001:
				lance(parent, from + Vector3.UP, point + Vector3.UP + direction * 0.84, col, 0.32 if kind == "void" else 0.16)
	Sfx.play(str(s["sfx"]))
	return land

## What happens where a skill lands.
static func impact(parent: Node3D, kind: String, at: Vector3, source: Vector3) -> void:
	var s: Dictionary = SPELL.get(kind, SPELL["fire"])
	var col := Color(str(s["col"]))
	var big: bool = s.get("big", false)
	var center := at + Vector3.UP
	var dir := at - source
	var yaw := atan2(dir.x, dir.z)
	if kind in ["heal", "buff", "debuff", "smoke"]:
		flare(parent, center, col, 2.3)
	else:
		contact(parent, center, col, big or kind in ["thunder", "cross", "holy", "void"])
	if big or kind in ["thunder", "quake", "bash"]:
		ring(parent, at, col, 2.05, 0.38, 0.75)
	match kind:
		"slash", "cross":
			var origin := center - dir.normalized() * 0.86
			slash(parent, origin, yaw, col, true)
			if kind == "cross":
				slash(parent, origin, yaw, Color("ff9e4f"), true, -0.82)
		"bash", "stab", "thrust", "arrow", "burst", "knife":
			ring(parent, at, col, 1.24, 0.35, 0.5)
		"ice", "blizzard", "quake", "fire", "fireball", "meteor":
			eruption(parent, at, kind, col)
			ring(parent, at, col, 2.45 if big else 1.6, 0.52)
		"thunder":
			lightning(parent, at, col)
		"heal", "buff", "holy", "debuff", "void", "ash":
			seal(parent, at, col, 1.34, 0.56)
			if kind in ["heal", "buff"]:
				for i in 5:
					var p := at + Vector3.BACK.rotated(Vector3.UP, TAU * i / 5.0) * 0.8
					flare(parent, p + Vector3.UP * randf_range(0.5, 1.8), col, 1.25, 0.65)
	match s["shape"]:
		"bolt", "rain":
			sparks(parent, at + Vector3(0, 0.6, 0), col, 26 if big else 16, 5.0 if big else 3.5, 0.5, 0.12)
			flash(parent, at + Vector3(0, 1, 0), col, 5.0 if big else 3.0)
		"pillar":
			if kind != "thunder":
				pillar(parent, at, col, 0.55, 1.4 if big else 1.0)
			flash(parent, at + Vector3(0, 1, 0), col, 5.0)
			sparks(parent, at + Vector3(0, 0.4, 0), col, 14, 3.0, 0.5, 0.1, -2.0)
		"ring":
			ring(parent, at, col, 1.5, 0.7, 1.2)
			sparks(parent, at + Vector3(0, 0.3, 0), col, 12, 1.6, 0.9, 0.09, 2.5)
		"slash":
			sparks(parent, at + Vector3(0, 0.8, 0), col, 12, 3.5, 0.35, 0.08)
		"arrow", "burst", "knife":
			sparks(parent, at + Vector3(0, 0.7, 0), col, 6, 2.0, 0.3, 0.06)

## Each planted foot leaves a short, terrain-specific trace.
static func footfall(parent: Node3D, at: Vector3, tile: String, direction := Vector3.ZERO) -> void:
	var stone := tile in ["C", "A", "B", "K", "V"]
	Sfx.play("step_stone" if stone else "step_soft", 1.0, -5.0)
	if tile == "T":
		ring(parent, at + Vector3.UP * 0.12, Color("a7edff"), 0.54, 0.42)
	else:
		var dust := CPUParticles3D.new()
		dust.one_shot = true
		dust.amount = 3 if stone else 7
		dust.lifetime = 0.32
		dust.explosiveness = 1.0
		dust.direction = (Vector3.UP - direction * 0.9).normalized()
		dust.spread = 42
		dust.gravity = Vector3.DOWN * 4.0
		dust.initial_velocity_min = 0.55
		dust.initial_velocity_max = 1.7
		var mesh := SphereMesh.new()
		mesh.radius = 0.07
		mesh.height = 0.12
		mesh.radial_segments = 5
		mesh.rings = 2
		dust.mesh = mesh
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("eaf5ff") if tile == "N" else Color("9b9c99" if stone else "dbc390")
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		dust.material_override = m
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 0.65))
		fade.set_color(1, Color(1, 1, 1, 0))
		dust.color_ramp = fade
		dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dust.position = at + Vector3.UP * 0.05
		parent.add_child(dust)
		_later(dust, 0.48)
