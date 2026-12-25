class_name Fx
## Short-lived effects on the battlefield: numbers, sparks, blade trails, spells.

const SPELL := {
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

static var _glow := {}

static func _glow_mat(col: Color, shape: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/glow.gdshader")
	m.set_shader_parameter("tint", col)
	m.set_shader_parameter("shape", shape)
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
	l.pixel_size = 0.0075
	l.render_priority = 9
	l.position = at
	l.visible = delay <= 0.0
	parent.add_child(l)
	var tw := l.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
		tw.tween_callback(func() -> void: l.visible = true)
	tw.tween_property(l, "position:y", at.y + 0.5, 0.12).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", at.y + 0.95, 0.75)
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
	q.size = Vector2(size, size)
	p.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = col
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

## A blade's arc in the air in front of the striker.
static func slash(parent: Node3D, at: Vector3, yaw: float, col: Color, big := false) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 12
	var r := 1.2 if big else 0.9
	for i in seg:
		var q := []
		for k in [[i, 0.0], [i + 1, 0.0], [i + 1, 1.0], [i, 1.0]]:
			var t := float(k[0]) / seg
			var a := lerpf(-1.2, 1.2, t)
			var rr: float = r * (0.62 + 0.38 * k[1])
			q.append([Vector3(sin(a) * rr, 0.25 * sin(t * PI) - 0.1, cos(a) * rr), Vector2(t, k[1])])
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_uv(q[k][1])
			st.add_vertex(q[k][0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := _glow_mat(col, 0.0)
	mi.material_override = m
	mi.position = at
	mi.rotation = Vector3(randf_range(-0.5, 0.5), yaw, randf_range(-0.6, 0.6))
	parent.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("fade", v), 1.6, 0.0, 0.26)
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
	tw.tween_property(mi, "scale", Vector3.ONE * radius, dur).set_ease(Tween.EASE_OUT)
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

## A glowing shot from one point to another; calls `landed` when it arrives.
static func bolt(parent: Node3D, from: Vector3, to: Vector3, col: Color, dur: float, big := false, arc := 0.0) -> void:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.2 if big else 0.12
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
	var tw := mi.create_tween()
	tw.tween_method(func(t: float) -> void:
		mi.position = from.lerp(to, t) + Vector3(0, sin(t * PI) * arc, 0)
		if randf() < 0.6:
			sparks(parent, mi.position, col, 2, 0.6, 0.3, 0.07, 0.0), 0.0, 1.0, dur)
	tw.tween_callback(mi.queue_free)

static func arrow(parent: Node3D, from: Vector3, to: Vector3, dur: float) -> void:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.012
	c.bottom_radius = 0.012
	c.height = 0.7
	c.radial_segments = 5
	mi.mesh = c
	mi.material_override = Chibi.mat(Color("e0d2a8"), "wood")
	parent.add_child(mi)
	var arc := from.distance_to(to) * 0.12
	var tw := mi.create_tween()
	tw.tween_method(func(t: float) -> void:
		var p := from.lerp(to, t) + Vector3(0, sin(t * PI) * arc, 0)
		var ahead := from.lerp(to, t + 0.02) + Vector3(0, sin((t + 0.02) * PI) * arc, 0)
		mi.position = p
		var d := (ahead - p).normalized()
		if d.length() > 0.5:
			mi.basis = Basis(Quaternion(Vector3.UP, d)), 0.0, 1.0, dur)
	tw.tween_callback(mi.queue_free)

## The show for a skill: from the caster to each struck point. Returns seconds until it lands.
static func spell(parent: Node3D, kind: String, from: Vector3, points: Array) -> float:
	var s: Dictionary = SPELL.get(kind, SPELL["fire"])
	var col := Color(str(s["col"]))
	var big: bool = s.get("big", false)
	var land := 0.0
	match s["shape"]:
		"bolt":
			land = 0.35
			for p in points:
				bolt(parent, from + Vector3(0, 1.0, 0), p + Vector3(0, 0.7, 0), col, land, big, 0.6 if big else 0.2)
		"arrow":
			land = 0.3
			for p in points:
				arrow(parent, from + Vector3(0, 1.0, 0), p + Vector3(0, 0.7, 0), land)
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
			land = 0.12
		"ring":
			land = 0.15
		"slash":
			land = 0.0
	Sfx.play(str(s["sfx"]))
	return land

## What happens where a skill lands.
static func impact(parent: Node3D, kind: String, at: Vector3) -> void:
	var s: Dictionary = SPELL.get(kind, SPELL["fire"])
	var col := Color(str(s["col"]))
	var big: bool = s.get("big", false)
	match s["shape"]:
		"bolt", "rain":
			sparks(parent, at + Vector3(0, 0.6, 0), col, 26 if big else 16, 5.0 if big else 3.5, 0.5, 0.12)
			flash(parent, at + Vector3(0, 1, 0), col, 5.0 if big else 3.0)
			if big:
				ring(parent, at, col, 2.4, 0.5)
		"pillar":
			pillar(parent, at, col, 0.55, 1.4 if big else 1.0)
			flash(parent, at + Vector3(0, 1, 0), col, 5.0)
			sparks(parent, at + Vector3(0, 0.4, 0), col, 14, 3.0, 0.5, 0.1, -2.0)
		"ring":
			ring(parent, at, col, 1.5, 0.7, 1.2)
			sparks(parent, at + Vector3(0, 0.3, 0), col, 12, 1.6, 0.9, 0.09, 2.5)
		"slash":
			sparks(parent, at + Vector3(0, 0.8, 0), col, 12, 3.5, 0.35, 0.08)
		"arrow":
			sparks(parent, at + Vector3(0, 0.7, 0), col, 6, 2.0, 0.3, 0.06)
