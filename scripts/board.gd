class_name Board
extends Node3D
## The battlefield in 3D: ground shaped from the tile map, woods, rocks, houses,
## walls, water, the sky and light of the stage's mood, and the tile highlights.

const TILE := 2.0
const STEP := 0.5
const NATURE := "res://assets/nature/"
const TEX := "res://assets/tex/"
const GROUND := {
	"G": "5f8a3c", "R": "8a7150", "F": "4d7034", "H": "76893f", "M": "7d7a72", "S": "c8b684", "N": "e3e9ee",
	"T": "75806a", "W": "4a5a52", "B": "6a705c", "V": "6f8f45", "C": "77736c", "K": "77736c", "X": "66625c",
	"Y": "77736c", "A": "858078",
}
const MOODS := {
	"day": {"sun": Vector3(-52, -32, 0), "light": "fff1d6", "energy": 1.6, "top": "4f86c6", "horizon": "b9d3e8", "ambient": 0.75, "fog": "c5d6e4", "fog_d": 0.004},
	"dusk": {"sun": Vector3(-30, -58, 0), "light": "ffbe86", "energy": 1.7, "top": "3d4f86", "horizon": "f0a070", "ambient": 0.85, "fog": "d8a888", "fog_d": 0.006},
	"night": {"sun": Vector3(-48, 30, 0), "light": "9db4ee", "energy": 0.85, "top": "0a1028", "horizon": "25355c", "ambient": 0.9, "fog": "141c30", "fog_d": 0.008, "lamps": true},
	"fog": {"sun": Vector3(-60, -20, 0), "light": "e0e6ea", "energy": 0.8, "top": "8a979f", "horizon": "b8c2c6", "ambient": 0.9, "fog": "b4bec2", "fog_d": 0.011},
	"snow": {"sun": Vector3(-40, -25, 0), "light": "fff4e6", "energy": 1.45, "top": "6f8cb0", "horizon": "c9d6e2", "ambient": 0.6, "fog": "cfdbe6", "fog_d": 0.004, "snow": true},
	"hall": {"sun": Vector3(-62, 25, 0), "light": "d8c8b0", "energy": 0.6, "top": "050506", "horizon": "0c0a0a", "ambient": 0.5, "fog": "0a0808", "fog_d": 0.01, "lamps": true, "indoor": true},
}

var f: Field
var mood := "day"
var rng := RandomNumberGenerator.new()
var sun: DirectionalLight3D
var env: Environment
var _noise := FastNoiseLite.new()
var _hl := {}
var _cursor: MeshInstance3D
var _detail: NoiseTexture2D
var _detail_n: NoiseTexture2D
var _apron := "G"
var _mats := {}

func build(field: Field, stage_mood: String) -> void:
	f = field
	mood = stage_mood if MOODS.has(stage_mood) else "day"
	rng.seed = hash(str(f.map))
	_noise.seed = 11
	_noise.frequency = 0.21
	_apron = "N" if mood == "snow" else ("C" if mood == "hall" else "G")
	_sky()
	_ground()
	_paving()
	_structures()
	if mood != "hall":
		_plants()
	_weather()
	_cursor = _tiles_node(Color(1.0, 0.92, 0.5, 0.8), 0.25)
	_cursor.material_override.set_shader_parameter("cursor", true)
	_cursor.material_override.render_priority = 3
	_cursor.visible = false

# ---------------------------------------------------------------- shape
func tile_at(c: Vector2i) -> String:
	if f.in_map(c):
		return f.tile(c)
	var e := Vector2i(clampi(c.x, 0, f.w - 1), clampi(c.y, 0, f.h - 1))
	var t := f.tile(e)
	return t if t in ["W", "T"] and mood != "hall" else _apron

func _base(c: Vector2i) -> float:
	return float(DB.terrain[tile_at(c)].get("h", 0.0))

## Height of the ground at a world point: flat across the middle of each tile, eased between.
func height(wx: float, wz: float) -> float:
	var gx := wx / TILE - 0.5
	var gy := wz / TILE - 0.5
	var ix := int(floor(gx))
	var iy := int(floor(gy))
	var fx := smoothstep(0.22, 0.78, gx - ix)
	var fy := smoothstep(0.22, 0.78, gy - iy)
	var h00 := _base(Vector2i(ix, iy))
	var h10 := _base(Vector2i(ix + 1, iy))
	var h01 := _base(Vector2i(ix, iy + 1))
	var h11 := _base(Vector2i(ix + 1, iy + 1))
	return lerpf(lerpf(h00, h10, fx), lerpf(h01, h11, fx), fy)

func _rough(c: Vector2i) -> float:
	return 1.0 if tile_at(c) in ["G", "F", "H", "M", "S", "N", "V", "T", "W"] else 0.0

func cell_pos(c: Vector2i) -> Vector3:
	var x := (c.x + 0.5) * TILE
	var z := (c.y + 0.5) * TILE
	return Vector3(x, height(x, z), z)

## Where a figure stands on a tile (in front of the house on a village tile).
func stand_pos(c: Vector2i) -> Vector3:
	var p := cell_pos(c)
	if f.in_map(c) and f.tile(c) == "V":
		p.x += 0.42
		p.z -= 0.4
		p.y = height(p.x, p.z)
	return p

func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(int(floor(p.x / TILE)), int(floor(p.z / TILE)))

## The tile under a screen point, or (-1, -1).
func pick(cam: Camera3D, screen: Vector2) -> Vector2i:
	var from := cam.project_ray_origin(screen)
	var dir := cam.project_ray_normal(screen)
	var t := 0.0
	while t < 160.0:
		var p := from + dir * t
		if p.y <= height(p.x, p.z) + 0.02:
			var c := cell_of(p)
			return c if f.in_map(c) else Vector2i(-1, -1)
		t += 0.2
	return Vector2i(-1, -1)

func center() -> Vector3:
	return Vector3(f.w * TILE * 0.5, 0, f.h * TILE * 0.5)

# ---------------------------------------------------------------- sky and light
func _sky() -> void:
	var m: Dictionary = MOODS[mood]
	var we := WorldEnvironment.new()
	env = Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(m["top"])
	sm.sky_horizon_color = Color(m["horizon"])
	sm.ground_horizon_color = Color(m["horizon"]).darkened(0.25)
	sm.ground_bottom_color = Color(m["horizon"]).darkened(0.6)
	sm.sun_angle_max = 12.0
	sky.sky_material = sm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = float(m["ambient"])
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 3.2
	env.ssao_enabled = RenderingServer.get_current_rendering_method() == "forward_plus"
	env.ssao_radius = 0.8
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.65
	env.glow_bloom = 0.015
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.07
	env.adjustment_saturation = 1.09
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_light_color = Color(m["fog"])
	env.fog_density = float(m["fog_d"]) * 0.68
	env.fog_sky_affect = 0.25
	if m.get("indoor", false):
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("8a7c72")
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = m["sun"]
	sun.light_color = Color(m["light"])
	sun.light_energy = float(m["energy"])
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	sun.shadow_bias = 0.04
	sun.shadow_blur = 1.4
	if Device.phone():
		# Every layer draws the woods again, which is most of the work in a frame.
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 46.0
	add_child(sun)
	# A cool edge opposite the sun keeps silhouettes legible at dusk.
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-24, 145, 0)
	fill.light_color = Color("b7d8ff")
	fill.light_energy = 0.46 if mood in ["hall", "night", "dusk"] else 0.28
	add_child(fill)

# ---------------------------------------------------------------- ground
func _noise_tex(freq: float, normal: bool) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.frequency = freq
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.width = 512
	t.height = 512
	t.seamless = true
	t.as_normal_map = normal
	t.bump_strength = 6.0
	t.noise = n
	return t

func _ground_color(c: Vector2i) -> Color:
	if mood == "hall" and not f.in_map(c):
		return Color(0.03, 0.028, 0.03)   # darkness beyond the hall's walls
	var col := Color(GROUND[tile_at(c)])
	if mood == "snow" and tile_at(c) in ["G", "F", "H", "V", "M", "R"]:
		col = col.lerp(Color("e3e9ee"), 0.55 if tile_at(c) != "R" else 0.25)
	return col

func _ground() -> void:
	var indoor: bool = MOODS[mood].get("indoor", false)
	var border := 3.0 * TILE if indoor else 18.0 * TILE
	var x0 := -border
	var z0 := -border
	var nx := int((f.w * TILE + border * 2.0) / STEP)
	var nz := int((f.h * TILE + border * 2.0) / STEP)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	verts.resize((nx + 1) * (nz + 1))
	cols.resize(verts.size())
	uvs.resize(verts.size())
	for j in nz + 1:
		for i in nx + 1:
			var wx := x0 + i * STEP
			var wz := z0 + j * STEP
			var c := cell_of(Vector3(wx, 0, wz))
			var hgt := height(wx, wz)
			var gx := wx / TILE - 0.5
			var gy := wz / TILE - 0.5
			var ix := int(floor(gx))
			var iy := int(floor(gy))
			var fx := smoothstep(0.3, 0.7, gx - ix)
			var fy := smoothstep(0.3, 0.7, gy - iy)
			var rough := lerpf(lerpf(_rough(Vector2i(ix, iy)), _rough(Vector2i(ix + 1, iy)), fx), lerpf(_rough(Vector2i(ix, iy + 1)), _rough(Vector2i(ix + 1, iy + 1)), fx), fy)
			hgt += _noise.get_noise_2d(wx * 2.0, wz * 2.0) * 0.07 * rough
			var far := 0.0
			if not f.in_map(c):
				var dx := maxf(maxf(-wx, wx - f.w * TILE), 0.0)
				var dz := maxf(maxf(-wz, wz - f.h * TILE), 0.0)
				far = maxf(dx, dz)
				if not indoor and tile_at(c) == _apron:
					hgt += (_noise.get_noise_2d(wx * 0.35, wz * 0.35) + 0.25) * minf(far * 0.18, 2.6)
			var col := lerp(lerp(_ground_color(Vector2i(ix, iy)), _ground_color(Vector2i(ix + 1, iy)), fx), lerp(_ground_color(Vector2i(ix, iy + 1)), _ground_color(Vector2i(ix + 1, iy + 1)), fx), fy) as Color
			col.a = 1.0 if far <= 0.0 else 0.0
			var k := j * (nx + 1) + i
			verts[k] = Vector3(wx, hgt, wz)
			cols[k] = col
			uvs[k] = Vector2(wx, wz) * 0.25
	var idx := PackedInt32Array()
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			idx.append_array([a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in verts.size():
		st.set_color(cols[k])
		st.set_uv(uvs[k])
		st.add_vertex(verts[k])
	for i in idx:
		st.add_index(i)
	st.generate_normals()
	st.generate_tangents()
	_detail = _noise_tex(0.02, false)
	_detail_n = _noise_tex(0.05, true)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/terrain.gdshader")
	m.set_shader_parameter("detail", _detail)
	m.set_shader_parameter("detail_n", _detail_n)
	_chunks(st, m, "Ground")
	_water(verts, nx + 1, nz + 1)

func _tex_mat(folder: String, scale := 0.5, tint := Color.WHITE) -> StandardMaterial3D:
	var key := folder + str(scale) + tint.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(TEX + folder + "/diff.jpg")
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load(TEX + folder + "/nor.jpg")
	var arm: Texture2D = load(TEX + folder + "/arm.jpg")
	m.roughness_texture = arm
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.ao_enabled = true
	m.ao_texture = arm
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	_mats[key] = m
	return m

func _flat(c: Color, rough := 0.9, glow := 0.0) -> StandardMaterial3D:
	var key := "flat" + c.to_html() + str(rough) + str(glow)
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	_mats[key] = m
	return m

static func _box(st: SurfaceTool, at: Vector3, size: Vector3, yaw := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	var hx := size * 0.5
	var faces := [
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)], [Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)], [Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)], [Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
	]
	for fc in faces:
		var n: Vector3 = fc[0]
		var u: Vector3 = fc[1]
		var v: Vector3 = fc[2]
		var o := n * hx
		var pts := [o - u * hx - v * hx, o + u * hx - v * hx, o + u * hx + v * hx, o - u * hx + v * hx]
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_normal(b * n)
			st.set_uv(Vector2((pts[k] * u).length(), (pts[k] * v).length()))
			st.add_vertex(at + b * pts[k])

const CHUNK := 6.0

func _commit(st: SurfaceTool, m: Material, nm: String, shadows := true) -> void:
	st.generate_tangents()
	_chunks(st, m, nm, shadows)

## Add a finished mesh in square pieces. The phone renderer lights each mesh with only
## its 8 nearest lamps, so one mesh across the whole field would leave rooms dark.
func _chunks(st: SurfaceTool, m: Material, nm: String, shadows := true) -> void:
	var a := st.commit_to_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
	var lots := {}
	for i in range(0, idx.size(), 3):
		var c := (v[idx[i]] + v[idx[i + 1]] + v[idx[i + 2]]) / 3.0
		var key := Vector2i(int(floor(c.x / CHUNK)), int(floor(c.z / CHUNK)))
		if not lots.has(key):
			lots[key] = []
		lots[key].append(i)
	for key in lots:
		var used := {}
		var order := PackedInt32Array()
		var out_idx := PackedInt32Array()
		for i in lots[key]:
			for k in 3:
				var old := idx[i + k]
				if not used.has(old):
					used[old] = order.size()
					order.append(old)
				out_idx.append(used[old])
		var piece := []
		piece.resize(Mesh.ARRAY_MAX)
		for ch in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV]:
			if a[ch] == null:
				continue
			var src = a[ch]
			var dst = src.duplicate()
			var n := 4 if ch == Mesh.ARRAY_TANGENT else 1
			dst.resize(order.size() * n)
			for j in order.size():
				for q in n:
					dst[j * n + q] = src[order[j] * n + q]
			piece[ch] = dst
		piece[Mesh.ARRAY_INDEX] = out_idx
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, piece)
		var mi := MeshInstance3D.new()
		mi.name = "%s_%d_%d" % [nm, key.x, key.y]
		mi.mesh = mesh
		mi.material_override = m
		if not shadows:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

func _each(letters: String, fn: Callable) -> int:
	var n := 0
	for y in f.h:
		for x in f.w:
			if f.tile(Vector2i(x, y)) in letters:
				fn.call(Vector2i(x, y))
				n += 1
	return n

# ---------------------------------------------------------------- paving, walls, houses
func _paving() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := _each("CKAYX", func(c: Vector2i) -> void:
		var p := cell_pos(c)
		_box(st, Vector3(p.x, p.y - 0.14, p.z), Vector3(TILE, 0.4, TILE)))
	if n > 0:
		_commit(st, _tex_mat("cobblestone_large_01", 0.42, Color(0.82, 0.8, 0.78)), "Paving")
	var carpet := SurfaceTool.new()
	carpet.begin(Mesh.PRIMITIVE_TRIANGLES)
	if _each("K", func(c: Vector2i) -> void:
		var p := cell_pos(c)
		_box(carpet, Vector3(p.x, p.y + 0.07, p.z), Vector3(TILE * 0.82, 0.03, TILE))) > 0:
		_commit(carpet, _flat(Color("7a1c22"), 0.95), "Carpet", false)

func _structures() -> void:
	var wall := SurfaceTool.new()
	wall.begin(Mesh.PRIMITIVE_TRIANGLES)
	var indoor: bool = MOODS[mood].get("indoor", false)
	var nwall := _each("X", func(c: Vector2i) -> void:
		var p := cell_pos(c)
		# Seen from the south, a wall hides the tile behind it: keep it low when someone can stand there.
		var behind := c + Vector2i(0, -1)
		var tall := 1.75 if indoor else 1.5
		if f.in_map(behind) and int(f.terr(behind)["cost"]["foot"]) < 99:
			tall = 0.8
		_box(wall, Vector3(p.x, tall * 0.5, p.z), Vector3(TILE, tall, TILE))
		var rim := c.x == 0 or c.y == 0 or c.x == f.w - 1 or c.y == f.h - 1
		if not indoor and tall > 1.0 and rim:
			for k in 4:
				var o := Vector3((k % 2) * 2 - 1, 0, (k / 2) * 2 - 1) * 0.66
				_box(wall, Vector3(p.x + o.x, tall + 0.16, p.z + o.z), Vector3(0.62, 0.32, 0.62)))
	if nwall > 0:
		_commit(wall, _tex_mat("medieval_blocks_02", 0.6), "Walls")
	var lamps: bool = MOODS[mood].get("lamps", false)
	var pillar := SurfaceTool.new()
	pillar.begin(Mesh.PRIMITIVE_TRIANGLES)
	if _each("Y", func(c: Vector2i) -> void:
		var p := cell_pos(c)
		_box(pillar, Vector3(p.x, 0.25, p.z), Vector3(1.25, 0.5, 1.25))
		_box(pillar, Vector3(p.x, 1.25, p.z), Vector3(0.8, 1.6, 0.8), PI * 0.25)
		_box(pillar, Vector3(p.x, 2.2, p.z), Vector3(1.15, 0.3, 1.15))
		if lamps:
			_lamp(Vector3(p.x, 1.55, p.z + 0.72), Color("ffb060"), 6.0, 2.4)) > 0:
		_commit(pillar, _tex_mat("stone_wall", 0.5, Color(0.9, 0.88, 0.85)), "Pillars")
	# Bridges: a deck of planks, railed on the sides that face water.
	var deck := SurfaceTool.new()
	deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	if _each("B", func(c: Vector2i) -> void:
		var p := cell_pos(c)
		_box(deck, Vector3(p.x, p.y - 0.05, p.z), Vector3(TILE, 0.14, TILE))
		for d in Field.DIRS:
			if tile_at(c + d) in ["W", "T"]:
				var side := Vector3(d.x, 0, d.y) * (TILE * 0.5 - 0.08)
				var along := Vector3(absf(d.y), 0, absf(d.x))
				_box(deck, Vector3(p.x, p.y + 0.42, p.z) + side, Vector3(0.1, 0.1, 0.1) + along * (TILE - 0.1))
				for e in [-0.8, 0.0, 0.8]:
					_box(deck, Vector3(p.x, p.y + 0.18, p.z) + side + along * e, Vector3(0.12, 0.6, 0.12))) > 0:
		_commit(deck, _tex_mat("weathered_brown_planks", 0.6), "Bridges")
	# Shrines: a stone dais with a lit brazier.
	var dais := SurfaceTool.new()
	dais.begin(Mesh.PRIMITIVE_TRIANGLES)
	if _each("A", func(c: Vector2i) -> void:
		var p := cell_pos(c)
		_box(dais, Vector3(p.x, p.y - 0.02, p.z), Vector3(1.7, 0.2, 1.7))
		_box(dais, Vector3(p.x - 0.62, p.y + 0.45, p.z - 0.62), Vector3(0.3, 0.9, 0.3))
		_lamp(Vector3(p.x - 0.62, p.y + 1.1, p.z - 0.62), Color("ffe6a0"), 6.0, 1.8, true)) > 0:
		_commit(dais, _tex_mat("stone_wall", 0.6, Color(1.0, 0.98, 0.94)), "Shrines")
	_houses(lamps)

func _lamp(at: Vector3, c: Color, reach: float, energy: float, flame := true) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = c
	l.omni_range = reach
	l.light_energy = energy
	l.shadow_enabled = false
	add_child(l)
	if flame:
		var mi := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.09
		s.height = 0.24
		mi.mesh = s
		mi.material_override = _flat(c, 0.4, 4.0)
		mi.position = at
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

func _houses(lamps: bool) -> void:
	var walls := SurfaceTool.new()
	var beams := SurfaceTool.new()
	var roofs := SurfaceTool.new()
	var stone := SurfaceTool.new()
	for st in [walls, beams, roofs, stone]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := _each("V", func(c: Vector2i) -> void:
		var p := cell_pos(c)
		# A cottage in the tile's near left corner, where it hides nobody standing on the tiles around.
		var wd := rng.randf_range(1.15, 1.3)
		var dp := rng.randf_range(0.85, 0.95)
		var ht := rng.randf_range(0.7, 0.82)
		var o := Vector3(p.x - TILE * 0.5 + wd * 0.5 + 0.08, p.y, p.z + TILE * 0.5 - dp * 0.5 - 0.1)
		_box(stone, o + Vector3(0, 0.08, 0), Vector3(wd + 0.06, 0.2, dp + 0.06))
		_box(walls, o + Vector3(0, 0.18 + ht * 0.5, 0), Vector3(wd, ht, dp))
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				_box(beams, o + Vector3(sx * wd * 0.5, 0.18 + ht * 0.5, sz * dp * 0.5), Vector3(0.09, ht, 0.09))
		_box(beams, o + Vector3(0, 0.2 + ht, dp * 0.5), Vector3(wd + 0.06, 0.09, 0.07))
		_box(beams, o + Vector3(0, 0.2 + ht * 0.5, dp * 0.5 + 0.005), Vector3(wd, 0.06, 0.03))
		_box(beams, o + Vector3(wd * 0.22, 0.18 + 0.33, dp * 0.5 + 0.01), Vector3(0.34, 0.66, 0.05))
		# Gable roof.
		var top := 0.18 + ht
		var rise := wd * 0.48
		var e := 0.14
		var a := o + Vector3(-wd * 0.5 - e, top, 0)
		var b := o + Vector3(wd * 0.5 + e, top, 0)
		var r := o + Vector3(0, top + rise, 0)
		for sz in [-1.0, 1.0]:
			var zf := Vector3(0, 0, sz * (dp * 0.5 + e))
			var tri := [a + zf, b + zf, r + zf]
			if sz < 0:
				tri.reverse()
			for q in tri:
				walls.set_normal(Vector3(0, 0, sz))
				walls.set_uv(Vector2(q.x, q.y))
				walls.add_vertex(q - Vector3(0, 0, sz * e))
		for side in [[a, r, Vector3(-rise, wd * 0.5 + e, 0)], [r, b, Vector3(rise, wd * 0.5 + e, 0)]]:
			var lo: Vector3 = side[0]
			var hi: Vector3 = side[1]
			var nrm: Vector3 = (side[2] as Vector3).normalized()
			var z1 := Vector3(0, 0, dp * 0.5 + e)
			var quad := [lo + z1, hi + z1, hi - z1, lo - z1]
			for k in [0, 1, 2, 0, 2, 3]:
				roofs.set_normal(nrm)
				roofs.set_uv(Vector2(quad[k].z, quad[k].y))
				roofs.add_vertex(quad[k] + nrm * 0.03)
			# The underside, so a low sun does not shine through.
			for k in [0, 2, 1, 0, 3, 2]:
				roofs.set_normal(-nrm)
				roofs.set_uv(Vector2(quad[k].z, quad[k].y))
				roofs.add_vertex(quad[k])
		_box(stone, o + Vector3(-wd * 0.28, top + rise * 0.75, -dp * 0.15), Vector3(0.2, 0.55, 0.2))
		if lamps:
			_lamp(o + Vector3(-wd * 0.2, 0.75, dp * 0.5 + 0.25), Color("ffb860"), 4.5, 1.6, false)
			var win := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(0.26, 0.26)
			win.mesh = q
			win.material_override = _flat(Color("ffc870"), 0.5, 3.0)
			win.position = o + Vector3(-wd * 0.2, 0.72, dp * 0.5 + 0.012)
			add_child(win))
	if n == 0:
		return
	var snow := Color(0.92, 0.94, 0.98) if mood == "snow" else Color(0.78, 0.72, 0.68)
	_commit(walls, _tex_mat("damaged_plaster", 0.9, Color(0.95, 0.9, 0.82)), "HouseWalls")
	_commit(beams, _tex_mat("dark_wood", 1.2), "HouseBeams")
	_commit(roofs, _tex_mat("grey_roof_tiles", 0.9, snow), "HouseRoofs")
	_commit(stone, _tex_mat("stone_wall", 0.8), "HouseStone")

# ---------------------------------------------------------------- plants and rocks
var _models := {}

## The meshes of a model with their placing, and its height.
func _model(nm: String) -> Dictionary:
	if _models.has(nm):
		return _models[nm]
	var file := NATURE + nm + ".gltf"
	if not ResourceLoader.exists(file):
		file = "res://assets/props/" + nm + ".gltf"
	var src: Node3D = load(file).instantiate()
	var parts := []
	var box := AABB()
	var first := true
	for mi in src.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n != src and n is Node3D:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			var m := mesh.surface_get_material(s)
			if m is BaseMaterial3D and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				(m as BaseMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				(m as BaseMaterial3D).alpha_scissor_threshold = 0.35
				(m as BaseMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
		parts.append([mesh, xf])
		var bb := xf * mesh.get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	src.free()
	_models[nm] = {"parts": parts, "h": maxf(box.size.y, 0.01), "w": maxf(maxf(box.size.x, box.size.z), 0.01)}
	return _models[nm]

## Many copies of one model, in patches. One batch over the whole map would always be drawn
## in full detail, seen or not; a patch is skipped off screen and simplified far away.
func _scatter(nm: String, places: Array, shadows := true) -> void:
	if places.is_empty():
		return
	var phone := Device.phone()
	var small := nm.begins_with("Grass") or nm.begins_with("Flower")
	var side := 12.0 if phone else 8.0
	var patches := {}
	for i in places.size():
		if phone and small and i % 2:
			continue
		var at: Vector3 = (places[i] as Transform3D).origin
		var key := Vector3i(floori(at.x / side), floori(at.z / side), 0)
		if phone and shadows:
			# On a phone only what stands on the map, or right beside it, casts a shadow.
			key.z = 0 if Rect2(0, 0, f.w * TILE, f.h * TILE).grow(TILE * 1.5).has_point(Vector2(at.x, at.z)) else 1
		if not patches.has(key):
			patches[key] = []
		patches[key].append(places[i])
	# All patches share one wind material in world space.
	var grass: ShaderMaterial
	if nm.begins_with("Grass"):
		if not _mats.has("grass"):
			grass = ShaderMaterial.new()
			grass.shader = preload("res://shaders/grass.gdshader")
			_mats["grass"] = grass
		grass = _mats["grass"]
	for part in _model(nm)["parts"]:
		for key in patches:
			var lot: Array = patches[key]
			var mid := Vector3((key.x + 0.5) * side, 0, (key.y + 0.5) * side)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part[0]
			mm.instance_count = lot.size()
			for i in lot.size():
				var t: Transform3D = lot[i]
				mm.set_instance_transform(i, Transform3D(t.basis, t.origin - mid) * (part[1] as Transform3D))
			var mmi := MultiMeshInstance3D.new()
			mmi.name = nm
			mmi.multimesh = mm
			mmi.position = mid
			if grass:
				mmi.material_override = grass
			if not shadows or key.z == 1:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)

func _place(nm: String, wx: float, wz: float, tall: float, by_width := false) -> Transform3D:
	var model := _model(nm)
	var s: float = tall / (model["w"] if by_width else model["h"])
	return Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(wx, height(wx, wz) - 0.03, wz))

func _plants() -> void:
	var lots := {}
	var add := func(nm: String, t: Transform3D) -> void:
		if not lots.has(nm):
			lots[nm] = []
		lots[nm].append(t)
	var snowy := mood == "snow"
	var trees := ["Pine_1", "Pine_2", "Pine_3"] if snowy else ["CommonTree_1", "CommonTree_2", "CommonTree_3", "CommonTree_5", "Pine_1"]
	if mood in ["fog", "night"]:
		trees = ["Pine_1", "Pine_2", "Pine_3", "CommonTree_2", "DeadTree_1"]
	var grasses := ["Grass_Common_Short", "Grass_Common_Tall", "Grass_Wispy_Short"]
	var border := 9
	for y in range(-border, f.h + border):
		for x in range(-border, f.w + border):
			var c := Vector2i(x, y)
			var t := tile_at(c)
			var inside := f.in_map(c)
			var ox := (x + 0.5) * TILE
			var oz := (y + 0.5) * TILE
			if t == "F" or (not inside and t == _apron and rng.randf() < 0.42):
				# Woods: trunks at the back and corners, the middle left clear for whoever stands there.
				var spots := [Vector2(-0.62, -0.7), Vector2(0.66, -0.55), Vector2(-0.7, 0.62)] if inside else [Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6))]
				for sp in spots:
					if inside and rng.randf() < 0.18:
						continue
					var nm: String = trees[rng.randi() % trees.size()]
					add.call(nm, _place(nm, ox + sp.x + rng.randf_range(-0.12, 0.12), oz + sp.y + rng.randf_range(-0.12, 0.12), rng.randf_range(2.7, 3.6) if inside else rng.randf_range(3.2, 5.0)))
				if inside and not snowy:
					add.call("Bush_Common", _place("Bush_Common", ox + 0.68, oz + 0.68, 0.55))
					add.call("Fern_1", _place("Fern_1", ox - 0.2, oz + 0.75, 0.4))
			if t == "V" and inside:
				# Village clutter in the near left corner, clear of the cottage and of whoever stands here.
				var pr: String = ["Barrel", "Crate_Wooden", "Bucket_Wooden_1"][rng.randi() % 3]
				add.call(pr, _place(pr, ox + 0.7, oz + 0.68, {"Barrel": 0.62, "Crate_Wooden": 0.5, "Bucket_Wooden_1": 0.34}[pr]))
				if rng.randf() < 0.5:
					add.call("Crate_Wooden", _place("Crate_Wooden", ox - 0.62, oz - 0.7, 0.4))
			if t == "M":
				for sp in [Vector2(-0.6, -0.55), Vector2(0.62, -0.6), Vector2(0.7, 0.6), Vector2(-0.68, 0.62)]:
					var nm: String = ["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3"][rng.randi() % 3]
					add.call(nm, _place(nm, ox + sp.x, oz + sp.y, rng.randf_range(1.1, 1.6), true))
			if t == "H" and rng.randf() < 0.7:
				add.call("Rock_Medium_2", _place("Rock_Medium_2", ox + rng.randf_range(0.5, 0.8) * (1 if rng.randf() < 0.5 else -1), oz - 0.7, 0.6, true))
			if t in ["G", "H", "F", "V"] and not snowy:
				var count := 7 if inside else 3
				for i in count:
					var gx := rng.randf_range(-0.95, 0.95)
					var gz := rng.randf_range(-0.95, 0.95)
					if inside and Vector2(gx, gz).length() < 0.42:
						continue
					var nm: String = grasses[rng.randi() % grasses.size()]
					add.call(nm, _place(nm, ox + gx, oz + gz, rng.randf_range(0.22, 0.4)))
				if rng.randf() < 0.16:
					var fl: String = ["Flower_3_Group", "Flower_4_Group"][rng.randi() % 2]
					add.call(fl, _place(fl, ox + rng.randf_range(-0.8, 0.8), oz + rng.randf_range(0.5, 0.9), 0.3))
			if t in ["R", "S", "T"] and rng.randf() < 0.3:
				var pb: String = ["Pebble_Round_1", "Pebble_Round_3", "Pebble_Square_2"][rng.randi() % 3]
				add.call(pb, _place(pb, ox + rng.randf_range(-0.85, 0.85), oz + rng.randf_range(-0.85, 0.85), 0.22, true))
	for nm in lots:
		_scatter(nm, lots[nm], not nm.begins_with("Grass") and not nm.begins_with("Flower"))

# ---------------------------------------------------------------- water, weather
func _water(ground: PackedVector3Array, width: int, depth: int) -> void:
	var wet := false
	for row in f.map:
		if "W" in str(row) or "T" in str(row):
			wet = true
	if not wet:
		return
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(f.w * TILE + 80.0, f.h * TILE + 80.0)
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/water.gdshader")
	m.set_shader_parameter("waves", _detail_n)
	# Sample the very same heights as the terrain mesh, even on mobile where
	# reading the frame depth would require an additional render pass.
	var heights := PackedByteArray()
	heights.resize(ground.size())
	for i in ground.size():
		heights[i] = clampi(roundi((0.1 - ground[i].y) * 255.0), 0, 255)
	var image := Image.create_from_data(width, depth, false, Image.FORMAT_R8, heights)
	m.set_shader_parameter("bed", ImageTexture.create_from_image(image))
	m.set_shader_parameter("origin", Vector2(ground[0].x, ground[0].z))
	m.set_shader_parameter("spacing", STEP)
	if mood == "night":
		m.set_shader_parameter("shallow", Color(0.1, 0.18, 0.28))
		m.set_shader_parameter("deep", Color(0.02, 0.05, 0.1))
	mi.material_override = m
	mi.position = Vector3(f.w * TILE * 0.5, -0.2, f.h * TILE * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Water"
	add_child(mi)

func _weather() -> void:
	if not MOODS[mood].get("snow", false):
		if mood in ["dusk", "night", "hall"]:
			_motes()
		return
	var p := CPUParticles3D.new()
	p.amount = 500
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(f.w * TILE * 0.6, 0.5, f.h * TILE * 0.6)
	p.direction = Vector3(0.2, -1, 0.1)
	p.spread = 12.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 1.6
	p.initial_velocity_max = 2.4
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	p.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(1, 1, 1, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p.material_override = m
	p.position = Vector3(f.w * TILE * 0.5, 12.0, f.h * TILE * 0.5)
	add_child(p)

## A few fireflies near the grass, or sparks drifting in the throne hall.
func _motes() -> void:
	var p := CPUParticles3D.new()
	p.amount = clampi(f.w * f.h / 2, 45, 140)
	p.lifetime = 5.0
	p.preprocess = p.lifetime
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(f.w, 0.36, f.h)
	p.position = center() + Vector3.UP * 0.46
	p.direction = Vector3(0.36, 1.0, 0.1)
	p.spread = 46.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.15
	p.initial_velocity_max = 0.45
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.23
	p.mesh = q
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/motes.gdshader")
	m.set_shader_parameter("light_color", Color("ff9754" if mood == "hall" else "ffda77"))
	p.material_override = m
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.25, Color.WHITE)
	fade.add_point(0.65, Color.WHITE)
	p.color_ramp = fade
	add_child(p)

# ---------------------------------------------------------------- highlights
func _tiles_node(tint: Color, pulse := 0.12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/tiles.gdshader")
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("pulse", pulse)
	m.render_priority = 2
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func _tiles_mesh(cells: Array, inset := 0.07, lift := 0.11) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 3
	for c in cells:
		var x0: float = c.x * TILE + inset
		var z0: float = c.y * TILE + inset
		var span := TILE - inset * 2.0
		for j in n:
			for i in n:
				var q := []
				for k in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
					var u := float(k[0]) / n
					var v := float(k[1]) / n
					var wx := x0 + u * span
					var wz := z0 + v * span
					q.append([Vector3(wx, maxf(height(wx, wz), -0.18) + lift, wz), Vector2(u, v)])
				for k in [0, 1, 2, 0, 2, 3]:
					st.set_uv(q[k][1])
					st.add_vertex(q[k][0])
	return st.commit()

const HL := {
	"move": Color(0.3, 0.62, 1.0, 0.36), "attack": Color("ff2138a8"), "skill": Color("ffdb10ad"),
	"both": Color("ff2138a8"),
	"heal": Color(0.3, 0.9, 0.45, 0.5), "danger": Color("bd72ff61"), "goal": Color(1.0, 0.85, 0.3, 0.55),
	"area": Color(1.0, 0.9, 0.4, 0.6),
}

func show_tiles(kind: String, cells: Array) -> void:
	if not _hl.has(kind):
		_hl[kind] = _tiles_node(HL[kind])
	if kind == "both":
			_hl[kind].material_override.set_shader_parameter("secondary", HL.skill)
	var mi: MeshInstance3D = _hl[kind]
	mi.mesh = _tiles_mesh(cells) if not cells.is_empty() else null
	mi.visible = not cells.is_empty()

func clear_tiles(kinds: Array = []) -> void:
	for k in _hl:
		if kinds.is_empty() or k in kinds:
			(_hl[k] as MeshInstance3D).visible = false

func set_cursor(c: Vector2i) -> void:
	if not f.in_map(c):
		_cursor.visible = false
		return
	_cursor.mesh = _tiles_mesh([c], 0.02, 0.13)
	_cursor.visible = true

## A chain of inlaid chevrons follows the actual path, including pass-through cells.
func route(cells: Array) -> void:
	if cells.size() < 2:
		clear_tiles(["route"])
		return
	if not _hl.has("route"):
		var marker := MeshInstance3D.new()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color("fff1a3")
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.render_priority = 4
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		marker.material_override = mat
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(marker)
		_hl["route"] = marker
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, cells.size()):
		var start := cell_pos(cells[i - 1])
		var end := cell_pos(cells[i])
		var dir := (end - start).normalized()
		var side := dir.cross(Vector3.UP).normalized()
		for k in [0.46, 0.83]:
			var p := start.lerp(end, k)
			var scale := 1.55 if i == cells.size() - 1 and k > 0.5 else 1.0
			for sign_x in [-1, 1]:
				var points := [Vector2(0, 0.24), Vector2(0.26, -0.08), Vector2(0.26, -0.25), Vector2(0, 0.02)]
				for j in [0, 1, 2, 0, 2, 3]:
					var local: Vector2 = points[j] * scale
					var v: Vector3 = p + side * (sign_x * local.x) + dir * local.y
					v.y = maxf(-0.18, height(v.x, v.z)) + 0.17
					st.add_vertex(v)
	_hl.route.mesh = st.commit()
	_hl.route.visible = true
