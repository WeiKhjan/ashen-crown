class_name Chibi
## A Q版 medieval figure: the Quaternius Universal Base Characters body (CC0), fattened
## and re-proportioned into a chubby 2.7-heads figure, dressed in clothes and armour that
## are built once per look as skinned meshes, and driven by the Universal Animation Library.
##
## Look keys (all optional):
##   female: bool, skin: Color, hair: Color, hair_style: "short"|"bob"|"long"|"buns"|"bald"
##   beard: bool, eye_glow: Color, size: float
##   torso, arms, forearms, hands, legs, feet: [Color, kind]   leave a part out for bare skin
##     kind: cloth quilt leather mail scale plate gold ember wool
##   skirt, underskirt: [Color, kind, length 0 (hip) .. 1 (ankle)], hem: Color (edge band)
##   tabard: [Color, kind, length]  front and back panels, belt: Color, buckle: Color,
##   strap: Color (baldric), pouch: Color, trim: Color (gilt edges, hat bands, sword hilts)
##   pauldrons: Color or [Color, kind], pauldron_side: "both"|"l", knees: Color (steel cops)
##   bracers: [Color, kind], cuffs: Color (sleeve and boot edges), boot_fur: Color
##   gorget: [Color, kind], cowl: [Color, kind], fur: Color (shoulder mantle), fur_size: float
##   cape: Color, cape_len: 0..1, helm_color: Color, plume: Color
##   helm: kettle nasal great barbute sallet coif hood veil wizard circlet crown furcap
##   weapon: sword greatsword dagger axe lance spear halberd staff mace bow crossbow
##   blade: Color, glow: Color, shield: Color, shield_kind: "kite"|"round"|"heater", shield_band: Color

const BODY_M := "res://assets/chars/ubc/Superhero_Male_FullBody.gltf"
const BODY_F := "res://assets/chars/ubc/Superhero_Female_FullBody.gltf"
const UBC := "res://assets/chars/ubc/"
const ANIM_FILES := ["res://assets/chars/mann.glb", "res://assets/chars/ual2_set.glb", "res://assets/chars/spear_mocap.glb"]
## The spear clips were captured side-on: turn each so the thrust goes where the figure faces.
const TURN := {"Spear_Thrust_A": -98.0, "Spear_Thrust_B": -108.0, "Spear_Lunge": -109.0}
const LOOPS := ["Idle", "Sword_Idle", "Walk", "Jog_Fwd", "Sprint", "Walk_Formal", "Idle_Talking", "Idle_FoldArms"]
## When the blow lands inside each clip (seconds at normal speed).
const IMPACT := {
	"Sword_Regular_A": 0.267, "Sword_Regular_B": 0.267, "Sword_Regular_C": 0.693, "Sword_Heavy_A": 0.5,
	"Sword_Heavy_B": 0.38, "Sword_Heavy_C": 0.508, "Sword_Heavy_D": 1.0, "Sword_Light_A": 0.263, "Sword_Light_B": 0.25,
	"Sword_Light_C": 0.473, "Sword_Dash": 0.333, "Sword_GroundPound": 0.45, "Sword_UpperCut": 0.22,
	"Melee_Hook": 0.267, "Melee_Knee": 0.30, "Punch_Jab": 0.2, "Punch_Cross": 0.25, "Melee_Uppercut": 0.233,
	"Melee_Combo": 1.133, "OverhandThrow": 0.4, "Bow_Draw": 0.75, "Spell_Simple_Shoot": 0.45,
	"Spear_Thrust_A": 0.27, "Spear_Thrust_B": 0.24, "Spear_Lunge": 0.72,
}

# Q版 proportions, as sizes relative to the original body.
const HEAD := 2.35
const NECK := 0.5
const TORSO := 0.9
const LEG := 0.45
const ARM := 0.68
const HAND := 1.35
const FOOT := 0.92
const SHOULDER := 1.2
## The whole figure, so one stands about 1.35 m on a 2 m tile.
const SIZE := 0.92
## How far the thickened soles lift the hips.
const LIFT := {false: 0.092, true: 0.09}

## Weapons are drawn stout so they read from the battle camera.
const HEFT := 1.15
const PALM_R := Vector3(-0.033, 0.084, 0.004)
const PALM_L := Vector3(0.033, 0.084, 0.004)
const HOLD_BASIS := Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT)

const KINDS := ["cloth", "quilt", "leather", "mail", "scale", "plate", "gold", "ember", "wool"]
const PUFF := {"cloth": 0.012, "quilt": 0.022, "leather": 0.017, "mail": 0.016, "scale": 0.022, "plate": 0.028, "gold": 0.028, "ember": 0.022, "wool": 0.02}
enum { R_SKIN, R_TORSO, R_ARM, R_FOREARM, R_HAND, R_LEG, R_FOOT }
const REGION_KEY := ["", "torso", "arms", "forearms", "hands", "legs", "feet"]

static var _lib: AnimationLibrary
static var _weave: Texture2D
static var _shared := {}
static var _bases := {}
static var _meshes := {}
static var _mats := {}

static func create(look: Dictionary = {}) -> Node3D:
	var female: bool = look.get("female", false)
	var root: Node3D = load(BODY_F if female else BODY_M).instantiate()
	var skel: Skeleton3D = root.find_child("Skeleton3D", true, false)
	var body: MeshInstance3D = root.find_child("Super*", true, false)
	body.name = "Body"
	var base := _base(skel, body, female)
	_proportion(skel)
	skel.position.y = LIFT[female]
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	ap.root_node = NodePath("..")
	ap.add_animation_library("", library())
	_dress(body, base, look)
	_complexion(root, body, base, look)
	if look.get("hair_style", "") in ["long", "buns"] and female and not look.get("helm", "") in LIDS:
		_wear_model(skel, base, "Hair_Long" if look["hair_style"] == "long" else "Hair_Buns", look.get("hair", HAIR), look.get("helm", "") == "wizard")
	if look.get("beard", false) and look.get("helm", "") != "great":
		_wear_model(skel, base, "Hair_Beard", look.get("hair", HAIR))
	if look.has("weapon"):
		hold(skel, str(look["weapon"]), look)
	root.scale = Vector3.ONE * SIZE * float(look.get("size", 1.0))
	return root

static func _proportion(skel: Skeleton3D) -> void:
	var set_scale := func(bone: String, s: float) -> void:
		var i := skel.find_bone(bone)
		if i >= 0:
			skel.set_bone_pose_scale(i, Vector3.ONE * s)
	set_scale.call("pelvis", TORSO)
	set_scale.call("neck_01", NECK)
	set_scale.call("Head", HEAD / (TORSO * NECK))
	for side in ["_l", "_r"]:
		set_scale.call("clavicle" + side, SHOULDER)
		set_scale.call("upperarm" + side, ARM / (TORSO * SHOULDER))
		set_scale.call("hand" + side, HAND / ARM)
		set_scale.call("thigh" + side, LEG / TORSO)
		set_scale.call("foot" + side, FOOT / LEG)

# ---------------------------------------------------------------- animation
static func library() -> AnimationLibrary:
	if _lib:
		return _lib
	_lib = AnimationLibrary.new()
	for path in ANIM_FILES:
		if not ResourceLoader.exists(path):
			continue
		var src: Node = load(path).instantiate()
		var sap: AnimationPlayer = src.find_child("AnimationPlayer", true, false)
		# The base body's hips sit a little higher than the mannequin's; the short legs bring them down.
		var k := 0.9491 / 0.9167 * LEG
		for n in sap.get_animation_list():
			if _lib.has_animation(n):
				continue
			var a: Animation = sap.get_animation(n).duplicate(true)
			var short := n.trim_suffix("_Loop")
			var turn := Quaternion(Vector3(0, 0, 1), deg_to_rad(TURN.get(n, 0.0)))
			for t in a.get_track_count():
				var path_s := str(a.track_get_path(t))
				var pelvis := path_s.ends_with(":pelvis") and TURN.has(n)
				# Lift the gaze in the two resting poses while retaining the recorded head motion.
				if short in ["Idle", "Sword_Idle"] and path_s.ends_with(":Head") and a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
					var lift := Quaternion(Vector3.RIGHT, -0.44 if short == "Sword_Idle" else -0.14)
					for i in a.track_get_key_count(t):
						a.track_set_key_value(t, i, a.track_get_key_value(t, i) * lift)
				elif TURN.has(n) and path_s.ends_with(":hand_r") and a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
					for i in a.track_get_key_count(t):
						var q: Quaternion = a.track_get_key_value(t, i)
						a.track_set_key_value(t, i, q * Quaternion(Vector3.UP, PI * 0.5))
				elif a.track_get_type(t) == Animation.TYPE_POSITION_3D:
					for i in a.track_get_key_count(t):
						var v: Vector3 = a.track_get_key_value(t, i) * k
						a.track_set_key_value(t, i, turn * v if pelvis else v)
				elif pelvis and a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
					for i in a.track_get_key_count(t):
						a.track_set_key_value(t, i, turn * a.track_get_key_value(t, i))
				elif a.track_get_type(t) == Animation.TYPE_SCALE_3D:
					a.track_set_enabled(t, false)
			if n.ends_with("_Loop") or short in LOOPS:
				a.loop_mode = Animation.LOOP_LINEAR
			_lib.add_animation(short, a)
		src.free()
	# The archer's draw is posed by BowPose over a planted stance.
	var draw := _lib.get_animation("Sword_Idle").duplicate() as Animation
	draw.loop_mode = Animation.LOOP_NONE
	draw.length = 1.25
	_lib.add_animation("Bow_Draw", draw)
	return _lib

# ---------------------------------------------------------------- materials
static func weave() -> Texture2D:
	if _weave:
		return _weave
	var n := FastNoiseLite.new()
	n.frequency = 0.09
	n.fractal_octaves = 3
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.as_normal_map = true
	t.bump_strength = 3.0
	t.noise = n
	_weave = t
	return t

## One material each for all garments, all fur and hair, and all cloaks: the dyes are in the vertices.
static func garment_mat(which := "garment") -> ShaderMaterial:
	if not _shared.has(which):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s.gdshader" % which)
		m.set_shader_parameter("weave", weave())
		_shared[which] = m
	return _shared[which]

## A plain surface: kind is cloth, leather, mail, plate, wood, gold or glow.
static func mat(c: Color, kind := "cloth") -> StandardMaterial3D:
	var key := c.to_html() + kind
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	match kind:
		"blade":
			m.metallic = 0.60
			m.roughness = 0.32
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = 0.13
		"plate":
			m.metallic = 0.85
			m.roughness = 0.36
		"mail":
			m.metallic = 0.8
			m.roughness = 0.5
		"gold":
			m.metallic = 0.8
			m.roughness = 0.5
		"leather":
			m.roughness = 0.6
		"wood":
			m.roughness = 0.75
		"glow":
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = 1.6
			m.roughness = 0.3
		"hair":
			m.roughness = 0.6
			m.metallic_specular = 0.4
		_:
			m.roughness = 0.9
	if kind in ["cloth", "leather", "mail"]:
		m.normal_enabled = true
		m.normal_texture = weave()
		m.normal_scale = 1.4 if kind == "mail" else 0.6
		m.uv1_scale = Vector3(6, 6, 6)
	_mats[key] = m
	return m

## Helms that leave no room for the big modelled hair.
const LIDS := ["great", "coif", "veil", "furcap", "barbute", "sallet", "nasal", "kettle"]
const SKIN := Color("e2b496")
const HAIR := Color("3a2a1c")

static func _complexion(root: Node3D, body: MeshInstance3D, base: Dictionary, look: Dictionary) -> void:
	var tone: Color = look.get("skin", SKIN)
	var female: bool = look.get("female", false)
	var key := "skin" + tone.to_html() + str(female)
	if not _mats.has(key):
		var src: BaseMaterial3D = base["skin_mat"]
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/char_skin.gdshader")
		m.set_shader_parameter("skin_map", src.albedo_texture)
		m.set_shader_parameter("bump_map", src.normal_texture)
		m.set_shader_parameter("tone", tone)
		m.set_shader_parameter("blush", 0.0 if tone.s < 0.15 else 1.0)
		_mats[key] = m
	body.material_override = _mats[key]
	var brows := root.find_child("Eyebrows", true, false) as MeshInstance3D
	if brows:
		var s := brows.skin
		brows.mesh = base["brows"]
		brows.skin = s
		brows.material_override = mat((look.get("hair", HAIR) as Color).darkened(0.3), "hair")
	var eyes := root.find_child("Eyes", true, false) as MeshInstance3D
	if eyes:
		var s := eyes.skin
		eyes.mesh = base["eyes"]
		eyes.skin = s
		if look.has("eye_glow"):
			eyes.material_override = mat(look["eye_glow"], "glow")
		else:
			if not base.has("eye_mat"):
				var paint := eyes.mesh.surface_get_material(0) as BaseMaterial3D
				var m := ShaderMaterial.new()
				m.shader = preload("res://shaders/eyes.gdshader")
				m.set_shader_parameter("eye_map", paint.albedo_texture)
				base["eye_mat"] = m
			eyes.material_override = base["eye_mat"]

# ---------------------------------------------------------------- the fattened body
## Everything measured from one body, once: the chubby vertices, smoothed for clothes, the
## metric cloth coordinates, and tables of how far the trunk and limbs reach.
const BANDS := 28
const SECT := 24
const Y0 := 0.78
const Y1 := 1.56
const ZC := -0.02
const BOOT := 0.34

static func _region(bone: String) -> int:
	if bone.begins_with("spine") or bone.begins_with("clavicle") or bone == "pelvis":
		return R_TORSO
	if bone.begins_with("upperarm"):
		return R_ARM
	if bone.begins_with("lowerarm"):
		return R_FOREARM
	if bone.begins_with("thigh") or bone.begins_with("calf"):
		return R_LEG
	if bone.begins_with("foot") or bone.begins_with("ball"):
		return R_FOOT
	if bone == "Head" or bone.begins_with("neck") or bone == "root":
		return R_SKIN
	return R_HAND

## Thickness of each part, across the bone, on top of the bone's own scale.
static func _girth(bone: String, female: bool) -> Vector2:
	if bone == "pelvis" or bone == "spine_01":
		return Vector2(1.42, 1.5) if female else Vector2(1.7, 1.75)
	if bone == "spine_02":
		return Vector2(1.42, 1.4) if female else Vector2(1.58, 1.65)
	if bone.begins_with("spine") or bone.begins_with("clavicle"):
		return Vector2(1.24, 1.25) if female else Vector2(1.18, 1.35)
	if bone.begins_with("upperarm"):
		return Vector2(1.9, 1.9) if female else Vector2(1.6, 1.6)
	if bone.begins_with("lowerarm"):
		return Vector2(2.0, 2.0) if female else Vector2(1.85, 1.85)
	if bone.begins_with("thigh"):
		return Vector2(1.75, 1.85) if female else Vector2(1.8, 1.9)
	if bone.begins_with("calf"):
		return Vector2(2.7, 2.4) if female else Vector2(2.7, 2.3)
	if bone.begins_with("foot") or bone.begins_with("ball"):
		return Vector2(1.7, 1.2)
	if bone.begins_with("neck"):
		return Vector2(1.5, 1.4)
	return Vector2.ONE

## Big eyes, round cheeks, small nose and chin.
static func _head_warp(p: Vector3, eye: Vector3) -> Vector3:
	var s := signf(p.x)
	var ax := absf(p.x)
	if p.z > 0.02:
		var d := Vector2(ax - eye.x, p.y - eye.y)
		var g := 0.65 * exp(-d.length_squared() / (0.025 * 0.025))
		ax += d.x * g
		p.y += d.y * g * 1.28
		p.z += 0.10 * g * maxf(0.0, p.z - 0.05)
	var c := exp(-Vector3(ax - 0.05, p.y - eye.y + 0.05, p.z - 0.05).length_squared() / (0.036 * 0.036))
	ax += 0.016 * c
	p.z += 0.007 * c
	var snout := smoothstep(0.03, 0.012, ax) * smoothstep(eye.y + 0.01, eye.y - 0.02, p.y) * smoothstep(eye.y - 0.075, eye.y - 0.05, p.y)
	if p.z > eye.z + 0.012:
		p.z -= (p.z - eye.z - 0.012) * 0.4 * snout
	if p.y < eye.y:
		p.y = eye.y + (p.y - eye.y) * 0.9
		ax *= 1.0 + 0.18 * smoothstep(0.02, 0.09, eye.y - p.y)
	if ax > 0.074 and p.z < 0.03:
		ax = 0.074 + (ax - 0.074) * 0.6
	return Vector3(s * ax * 1.05, p.y, p.z)

static func _weld(verts: PackedVector3Array) -> PackedInt32Array:
	var seen := {}
	var out := PackedInt32Array()
	out.resize(verts.size())
	for v in verts.size():
		var key := Vector3i((verts[v] * 20000.0).round())
		if not seen.has(key):
			seen[key] = v
		out[v] = seen[key]
	return out

static func _smooth_normals(verts: PackedVector3Array, index: PackedInt32Array, weld: PackedInt32Array) -> PackedVector3Array:
	var sum := PackedVector3Array()
	sum.resize(verts.size())
	for i in range(0, index.size(), 3):
		var a := weld[index[i]]
		var b := weld[index[i + 1]]
		var c := weld[index[i + 2]]
		var n := (verts[c] - verts[a]).cross(verts[b] - verts[a])
		sum[a] += n
		sum[b] += n
		sum[c] += n
	for v in verts.size():
		sum[v] = sum[weld[v]].normalized()
	return sum

static func _base(skel: Skeleton3D, body: MeshInstance3D, female: bool) -> Dictionary:
	if _bases.has(female):
		return _bases[female]
	var arrays := body.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var n := verts.size()
	var base := {"female": female, "skin_mat": body.mesh.surface_get_material(0)}
	# Bones, and an extra bind that follows the hips but is as short as the legs, for skirts and cloaks.
	var skin := body.skin.duplicate() as Skin
	var bind := {}
	var regs := PackedByteArray()
	var girths := PackedVector2Array()
	for i in skin.get_bind_count():
		var nm := str(skin.get_bind_name(i))
		if nm == "":
			nm = skel.get_bone_name(skin.get_bind_bone(i))
		bind[nm] = i
		regs.append(_region(nm))
		girths.append(_girth(nm, female))
	var hip := skel.get_bone_global_rest(skel.find_bone("thigh_l")).origin
	var arm := skel.get_bone_global_rest(skel.find_bone("upperarm_l")).origin
	var foot := skel.get_bone_global_rest(skel.find_bone("foot_l")).origin
	var k := LEG / TORSO
	var short := Transform3D(Basis.from_scale(Vector3(0.92, k, 0.92)), Vector3(0, hip.y * (1.0 - k), hip.z * 0.08))
	skin.add_named_bind("pelvis", skin.get_bind_pose(bind["pelvis"]) * short)
	bind["hem"] = skin.get_bind_count() - 1
	base["skin"] = skin
	base["bind"] = bind
	base["hip"] = hip
	base["arm"] = arm
	# Eyes first: the head is shaped around them.
	var eyes := body.get_parent().find_child("Eyes", true, false) as MeshInstance3D
	var brows := body.get_parent().find_child("Eyebrows", true, false) as MeshInstance3D
	var eb := eyes.mesh.get_aabb()
	var eye := Vector3(eb.end.x * 0.68, eb.get_center().y, eb.end.z)
	base["eye"] = eye
	base["eyes"] = _warped(eyes.mesh, eye)
	base["brows"] = _warped(brows.mesh, eye)
	var fat := PackedVector3Array()
	fat.resize(n)
	var region := PackedByteArray()
	region.resize(n)
	var ease := PackedFloat32Array()
	ease.resize(n)
	var belly := 0.05 if female else 0.1
	for v in n:
		var p := verts[v]
		var best := 0
		var bw := -1.0
		var q := Vector3.ZERO
		var trunk := 0.0
		var headw := 0.0
		for j in 4:
			var w := weights[v * 4 + j]
			if w <= 0.0:
				continue
			var b := bones[v * 4 + j]
			if w > bw:
				bw = w
				best = b
			var g := girths[b]
			match regs[b]:
				R_TORSO:
					q += w * Vector3(p.x * g.x, p.y, ZC + (p.z - ZC) * g.y)
					trunk += w
				R_ARM, R_FOREARM:
					q += w * Vector3(p.x, arm.y + (p.y - arm.y) * g.x, arm.z + (p.z - arm.z) * g.x)
				R_LEG:
					var side := signf(p.x) * hip.x
					var lz := _leg_z(hip, p.y)
					q += w * Vector3(side + (p.x - side) * g.x, p.y, lz + (p.z - lz) * g.y)
				R_FOOT:
					var side := signf(p.x) * hip.x
					q += w * Vector3(side + (p.x - side) * g.x, p.y * 1.3, p.z * g.y)
				R_SKIN:
					q += w * Vector3(p.x * g.x, p.y, p.z * g.y)
					headw += w * float(g.x == 1.0)
				_:
					q += w * p
		if trunk > 0.0:
			var f := maxf(0.0, (p.z - ZC) / 0.13)
			q.z += trunk * belly * f * exp(-pow((p.y - 1.1) / 0.13, 2.0))
			q.x += trunk * belly * 0.5 * (p.x / 0.15) * exp(-pow((p.y - 1.08) / 0.12, 2.0))
		if headw > 0.0:
			q = q.lerp(_head_warp(p, eye), headw)
		fat[v] = q
		var r := regs[best]
		if r == R_LEG and p.y < BOOT:
			r = R_FOOT
		region[v] = r
		ease[v] = [0.0, 0.3, 0.25, 0.2, 0.0, 0.3, 0.9][r] if female else [0.0, 0.6, 0.45, 0.4, 0.0, 0.45, 0.9][r]
	var weld := _weld(verts)
	base["bare"] = fat.duplicate()
	base["bare_n"] = _smooth_normals(fat, index, weld)
	# Iron the muscles and toes out of what the clothes are cut from.
	var soft := PackedInt32Array()
	for i in range(0, index.size(), 3):
		if ease[index[i]] + ease[index[i + 1]] + ease[index[i + 2]] > 0.0:
			soft.append_array([weld[index[i]], weld[index[i + 1]], weld[index[i + 2]]])
	for pass_i in 9:
		var sum := PackedVector3Array()
		sum.resize(n)
		var cnt := PackedInt32Array()
		cnt.resize(n)
		for i in range(0, soft.size(), 3):
			var a := soft[i]
			var b := soft[i + 1]
			var c := soft[i + 2]
			var s := fat[a] + fat[b] + fat[c]
			sum[a] += s
			sum[b] += s
			sum[c] += s
			cnt[a] += 3
			cnt[b] += 3
			cnt[c] += 3
		for v in n:
			var w := weld[v]
			if cnt[w] > 0:
				fat[v] = fat[v].lerp(sum[w] / cnt[w], ease[w])
	base["fat"] = fat
	base["fat_n"] = _smooth_normals(fat, index, weld)
	base["region"] = region
	base["verts"] = verts
	base["index"] = index
	base["bones"] = bones
	base["weights"] = weights
	base["uv"] = arrays[Mesh.ARRAY_TEX_UV]
	base["tangent"] = arrays[Mesh.ARRAY_TANGENT]
	_measure(base)
	_lay_cloth(base)
	_bases[female] = base
	return base

static func _warped(mesh: Mesh, eye: Vector3) -> ArrayMesh:
	var a := mesh.surface_get_arrays(0)
	var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in p.size():
		p[i] = _head_warp(p[i], eye)
	a[Mesh.ARRAY_VERTEX] = p
	for extra in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV2]:
		a[extra] = null
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	out.surface_set_material(0, mesh.surface_get_material(0))
	return out

static func _measure(base: Dictionary) -> void:
	var fat: PackedVector3Array = base["fat"]
	var region: PackedByteArray = base["region"]
	var table := PackedFloat32Array()
	table.resize(BANDS * SECT)
	# Limbs as [centre, half extents] in 20 slices of the left side: arms in (y, z), legs in (x, z).
	var arm := []
	var leg := []
	for i in 20:
		arm.append(Rect2(9, 9, -18, -18))
		leg.append(Rect2(9, 9, -18, -18))
	var grow := func(t: Array, i: int, q: Vector2) -> void:
		var lo2 := (t[i] as Rect2).position.min(q)
		var hi2 := (t[i] as Rect2).end.max(q)
		t[i] = Rect2(lo2, hi2 - lo2)
	var eye: Vector3 = base["eye"]
	var lo := Vector3(9, 9, 9)
	var hi := Vector3(-9, -9, -9)
	var top := 0.0
	for v in fat.size():
		var p := fat[v]
		match region[v]:
			R_TORSO:
				var b := int((p.y - Y0) / (Y1 - Y0) * BANDS)
				if b >= 0 and b < BANDS:
					var s := posmod(roundi(atan2(p.x, p.z - ZC) / TAU * SECT), SECT)
					table[b * SECT + s] = maxf(table[b * SECT + s], Vector2(p.x, p.z - ZC).length())
			R_ARM, R_FOREARM:
				if p.x > 0.0:
					grow.call(arm, clampi(int(p.x / 0.8 * 20), 0, 19), Vector2(p.y, p.z))
			R_LEG, R_FOOT:
				if p.y > 0.12 and p.x > 0.0:
					grow.call(leg, clampi(int(p.y * 20), 0, 19), Vector2(p.x, p.z))
				if p.y > Y0 and p.y < 0.97:
					var b := int((p.y - Y0) / (Y1 - Y0) * BANDS)
					var s := posmod(roundi(atan2(p.x, p.z - ZC) / TAU * SECT), SECT)
					table[b * SECT + s] = maxf(table[b * SECT + s], Vector2(p.x, p.z - ZC).length())
			R_SKIN:
				if p.y > eye.y + 0.02 and p.y < eye.y + 0.055:
					lo = lo.min(p)
					hi = hi.max(p)
				top = maxf(top, p.y)
	# Fill gaps from the nearest band, then soften.
	for s in SECT:
		var last := 0.17
		for b in range(BANDS):
			if table[b * SECT + s] <= 0.02:
				table[b * SECT + s] = last
			last = table[b * SECT + s]
	for pass_i in 2:
		var t2 := table.duplicate()
		for b in BANDS:
			for s in SECT:
				var up := table[mini(b + 1, BANDS - 1) * SECT + s]
				var dn := table[maxi(b - 1, 0) * SECT + s]
				var l := table[b * SECT + (s + 1) % SECT]
				var r := table[b * SECT + (s + SECT - 1) % SECT]
				t2[b * SECT + s] = maxf(table[b * SECT + s] * 0.4 + (up + dn + l + r) * 0.15, table[b * SECT + s] * 0.985)
		table = t2
	base["table"] = table
	base["arm_r"] = arm
	base["leg_r"] = leg
	var brow := eye.y + 0.016
	base["hc"] = Vector3(0, brow, (lo.z + hi.z) * 0.5)
	base["hr"] = Vector3(hi.x, top - brow, (hi.z - lo.z) * 0.5)

## The shins slope back: the middle of the leg at height y.
static func _leg_z(hip: Vector3, y: float) -> float:
	return hip.z - 0.05 * smoothstep(0.65, 0.4, y)

## How far the clothed trunk reaches at height y in direction a (0 is the front).
static func _reach(base: Dictionary, y: float, a: float) -> float:
	var t: PackedFloat32Array = base["table"]
	var fy := clampf((y - Y0) / (Y1 - Y0) * BANDS - 0.5, 0.0, BANDS - 1.001)
	var fs := fposmod(a / TAU * SECT, SECT)
	var b := int(fy)
	var s := int(fs)
	var s2 := (s + 1) % SECT
	var ky := fy - b
	var ks := fs - s
	return lerpf(lerpf(t[b * SECT + s], t[b * SECT + s2], ks), lerpf(t[(b + 1) * SECT + s], t[(b + 1) * SECT + s2], ks), ky)

static func _around(base: Dictionary, y: float, a: float, off: float) -> Vector3:
	var r := _reach(base, y, a) + off
	return Vector3(sin(a) * r, y, ZC + cos(a) * r)

## Give every garment triangle straight cloth coordinates in metres, across and along the limb.
static func _lay_cloth(base: Dictionary) -> void:
	var fat: PackedVector3Array = base["fat"]
	var region: PackedByteArray = base["region"]
	var index: PackedInt32Array = base["index"]
	var normal: PackedVector3Array = base["fat_n"]
	var arm: Vector3 = base["arm"]
	var hip: Vector3 = base["hip"]
	var src := PackedInt32Array()
	var uv := PackedVector2Array()
	var tan := PackedFloat32Array()
	var idx := PackedInt32Array()
	var dup := {}
	var angle := func(p: Vector3, dom: int) -> float:
		match dom:
			R_TORSO:
				return atan2(p.x, p.z - ZC)
			R_ARM, R_FOREARM, R_HAND:
				return atan2((p.z - arm.z) * signf(p.x), p.y - arm.y)
		return atan2(p.x - signf(p.x) * hip.x, p.z - hip.z)
	for i in range(0, index.size(), 3):
		var tri := [index[i], index[i + 1], index[i + 2]]
		var dom: int = region[tri[0]] if region[tri[0]] == region[tri[1]] else region[tri[2]]
		if region[tri[0]] == R_SKIN or region[tri[1]] == R_SKIN or region[tri[2]] == R_SKIN:
			continue
		var ang := [angle.call(fat[tri[0]], dom), angle.call(fat[tri[1]], dom), angle.call(fat[tri[2]], dom)]
		var wide: bool = maxf(ang[0], maxf(ang[1], ang[2])) - minf(ang[0], minf(ang[1], ang[2])) > PI
		for c in 3:
			var v: int = tri[c]
			var a: float = ang[c]
			var wrap := wide and a < 0.0
			var key := v * 20 + dom * 2 + int(wrap)
			if not dup.has(key):
				dup[key] = src.size()
				src.append(v)
				var p := fat[v]
				var t := Vector3.RIGHT
				if wrap:
					a += TAU
				if dom == R_TORSO:
					uv.append(Vector2(a * 0.17, p.y))
					t = Vector3(cos(a), 0, -sin(a))
				elif dom == R_LEG or dom == R_FOOT:
					uv.append(Vector2(a * 0.09, p.y))
					t = Vector3(cos(a), 0, -sin(a))
				else:
					uv.append(Vector2(a * 0.07, -absf(p.x)))
					t = Vector3(0, -sin(a), cos(a) * signf(p.x))
				t = t.slide(normal[v]).normalized()
				tan.append_array([t.x, t.y, t.z, 1.0])
			idx.append(dup[key])
	var bones: PackedInt32Array = base["bones"]
	var weights: PackedFloat32Array = base["weights"]
	var gb := PackedInt32Array()
	var gw := PackedFloat32Array()
	var gn := PackedVector3Array()
	for v in src:
		gn.append(normal[v])
		gb.append_array(bones.slice(v * 4, v * 4 + 4))
		gw.append_array(weights.slice(v * 4, v * 4 + 4))
	base["g_b"] = gb
	base["g_w"] = gw
	base["g_n"] = gn
	base["g_src"] = src
	base["g_uv"] = uv
	base["g_tan"] = tan
	base["g_idx"] = idx

# ---------------------------------------------------------------- clothes
## A skinned mesh under construction.
class Kit:
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var c := PackedColorArray()
	var b := PackedInt32Array()
	var w := PackedFloat32Array()
	var i := PackedInt32Array()

	func weigh(ws: Array) -> void:
		for k in 4:
			if k * 2 < ws.size():
				b.append(ws[k * 2])
				w.append(ws[k * 2 + 1])
			else:
				b.append(0)
				w.append(0.0)

	## Skin a grid of points (rows run down, columns run from the front to the figure's left).
	## col: a Color or one per row. ws: [bind, weight, ...] or a callable of the point.
	func sheet(g: Array, col: Variant, ws: Variant, closed := false, flip := false) -> void:
		var rows := g.size()
		var cols: int = g[0].size()
		var at := p.size()
		var mid: PackedVector3Array = g[rows / 2]
		var us := PackedFloat32Array([0.0])
		for j in range(1, cols):
			us.append(us[j - 1] + mid[j].distance_to(mid[j - 1]))
		var half := us[cols - 1] * 0.5
		var v := 0.0
		for r in rows:
			var row: PackedVector3Array = g[r]
			var up: PackedVector3Array = g[maxi(r - 1, 0)]
			var dn: PackedVector3Array = g[mini(r + 1, rows - 1)]
			if r > 0:
				v -= row[0].distance_to(up[0])
			var rc: Color = col[r] if col is Array else col
			for j in cols:
				var jl := j - 1
				var jr := j + 1
				if closed:
					jl = cols - 2 if j == 0 else jl
					jr = 1 if j == cols - 1 else jr
				var dj := row[mini(jr, cols - 1)] - row[maxi(jl, 0)]
				if dj.length_squared() < 1e-10:
					dj = dn[mini(jr, cols - 1)] - dn[maxi(jl, 0)] + up[mini(jr, cols - 1)] - up[maxi(jl, 0)]
				var di := dn[j] - up[j]
				var nn := di.cross(dj).normalized() * (-1.0 if flip else 1.0)
				p.append(row[j])
				n.append(nn)
				var tt := dj.normalized()
				t.append_array([tt.x, tt.y, tt.z, -1.0 if flip else 1.0])
				uv.append(Vector2(us[j] - half, v))
				uv2.append(Vector2.ONE)
				c.append(rc)
				weigh(ws.call(row[j]) if ws is Callable else ws)
		for r in rows - 1:
			for j in cols - 1:
				var a := at + r * cols + j
				if flip:
					i.append_array([a, a + cols + 1, a + 1, a, a + cols, a + cols + 1])
				else:
					i.append_array([a, a + 1, a + cols + 1, a, a + cols + 1, a + cols])

	func commit(mesh: ArrayMesh) -> bool:
		if i.is_empty():
			return false
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = p
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TANGENT] = t
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = uv2
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_BONES] = b
		a[Mesh.ARRAY_WEIGHTS] = w
		a[Mesh.ARRAY_INDEX] = i
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return true

static func _dye(c: Color, kind: String) -> Color:
	if kind != "gold":
		# Old vegetable dyes: greyer and a little darker than the swatch.
		var l := c.get_luminance()
		c = c.lerp(Color(l, l, l), 0.18 + 0.22 * c.s).darkened(0.1)
		if l > 0.7:
			c = c.darkened(0.12)
	return Color(c.r, c.g, c.b, KINDS.find(kind) / 10.0)

static func _dress(body: MeshInstance3D, base: Dictionary, look: Dictionary) -> void:
	var parts := look.duplicate()
	for k in ["weapon", "blade", "glow", "size", "skin", "eye_glow", "weapon_rank", "weapon_shape", "hilt", "wood"]:
		parts.erase(k)
	var key := str(parts)
	if not _meshes.has(key):
		# Cap combinations retained after trying on gear. Active figures keep
		# their own mesh references even after eviction.
		if _meshes.size() >= 64:
			_meshes.erase(_meshes.keys()[0])
		_meshes[key] = _tailor(base, look)
	var made: Array = _meshes[key]
	body.mesh = made[0]
	body.skin = base["skin"]
	if made[1]:
		var g := MeshInstance3D.new()
		g.name = "Garment"
		g.mesh = made[1]
		g.skin = base["skin"]
		body.get_parent().add_child(g)
		g.transform = body.transform
		g.skeleton = body.skeleton

static func _tailor(base: Dictionary, look: Dictionary) -> Array:
	var region: PackedByteArray = base["region"]
	var index: PackedInt32Array = base["index"]
	var worn := PackedByteArray([0, 0, 0, 0, 0, 0, 0])
	for r in range(1, 7):
		worn[r] = int(look.get(REGION_KEY[r]) != null)
	var bare := PackedInt32Array()
	for i in range(0, index.size(), 3):
		if not (worn[region[index[i]]] and worn[region[index[i + 1]]] and worn[region[index[i + 2]]]):
			bare.append_array([index[i], index[i + 1], index[i + 2]])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = base["bare"]
	a[Mesh.ARRAY_NORMAL] = base["bare_n"]
	a[Mesh.ARRAY_TANGENT] = base["tangent"]
	a[Mesh.ARRAY_TEX_UV] = base["uv"]
	a[Mesh.ARRAY_BONES] = base["bones"]
	a[Mesh.ARRAY_WEIGHTS] = base["weights"]
	a[Mesh.ARRAY_INDEX] = bare
	var skin_mesh := ArrayMesh.new()
	skin_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var cloth := Kit.new()
	var fur := Kit.new()
	var cloak := Kit.new()
	_shell(cloth, base, look)
	_layers(cloth, base, look)
	_armour(cloth, base, look)
	_headwear(cloth, fur, base, look)
	_hair(fur, base, look)
	_mantle(cloth, fur, base, look)
	_cloak(cloak, base, look)
	var garment := ArrayMesh.new()
	for pair in [[cloth, "garment"], [fur, "char_fur"], [cloak, "cape"]]:
		if (pair[0] as Kit).commit(garment):
			garment.surface_set_material(garment.get_surface_count() - 1, garment_mat(pair[1]))
	return [skin_mesh, garment if garment.get_surface_count() > 0 else null]

## The close-fitting layer, straight from the body.
static func _shell(kit: Kit, base: Dictionary, look: Dictionary) -> void:
	var fat: PackedVector3Array = base["fat"]
	var normal: PackedVector3Array = base["fat_n"]
	var region: PackedByteArray = base["region"]
	var src: PackedInt32Array = base["g_src"]
	var idx: PackedInt32Array = base["g_idx"]
	var dyes := PackedColorArray()
	var puffs := PackedFloat32Array()
	var scale_of := [1.0, TORSO, ARM, ARM, HAND, LEG, LEG]
	for r in 7:
		var spec = look.get(REGION_KEY[r]) if r > 0 else null
		dyes.append(_dye(spec[0], spec[1]) if spec != null else Color(0, 0, 0, 0))
		puffs.append(PUFF[spec[1]] * TORSO / scale_of[r] * (0.35 if r == R_HAND else (1.5 if r == R_FOOT else 1.0)) if spec != null else -1.0)
	var m := src.size()
	kit.p.resize(m)
	kit.c.resize(m)
	kit.n = (base["g_n"] as PackedVector3Array).duplicate()
	kit.b = (base["g_b"] as PackedInt32Array).duplicate()
	kit.w = (base["g_w"] as PackedFloat32Array).duplicate()
	kit.uv = (base["g_uv"] as PackedVector2Array).duplicate()
	kit.t = (base["g_tan"] as PackedFloat32Array).duplicate()
	kit.uv2.resize(m)
	kit.uv2.fill(Vector2.ONE)
	for k in m:
		var v := src[k]
		var r := region[v]
		kit.p[k] = fat[v] + normal[v] * maxf(puffs[r], 0.0)
		kit.c[k] = dyes[r]
	if puffs.slice(1).count(-1.0) == 0:
		kit.i = idx.duplicate()
		return
	for i in range(0, idx.size(), 3):
		if puffs[region[src[idx[i]]]] >= 0.0 and puffs[region[src[idx[i + 1]]]] >= 0.0 and puffs[region[src[idx[i + 2]]]] >= 0.0:
			kit.i.append_array([idx[i], idx[i + 1], idx[i + 2]])

# Which bones carry a point of cloth hung on the trunk, the skirts, the shoulders or the cloak.
static func _w_trunk(base: Dictionary) -> Callable:
	var b: Dictionary = base["bind"]
	var at := [0.98, 1.09, 1.22, 1.36]
	var id := [b["pelvis"], b["spine_01"], b["spine_02"], b["spine_03"]]
	return func(p: Vector3) -> Array:
		if p.y <= at[0]:
			return [id[0], 1.0]
		for i in 3:
			if p.y < at[i + 1]:
				var t: float = (p.y - at[i]) / (at[i + 1] - at[i])
				return [id[i], 1.0 - t, id[i + 1], t]
		return [id[3], 1.0]

static func _w_skirt(base: Dictionary) -> Callable:
	var b: Dictionary = base["bind"]
	var trunk := _w_trunk(base)
	var hip: float = base["hip"].y
	return func(p: Vector3) -> Array:
		if p.y >= hip:
			return trunk.call(p)
		var leg := smoothstep(hip, hip - 0.3, p.y) * 0.8
		var l := clampf(0.5 + p.x / 0.22, 0.0, 1.0)
		var low := smoothstep(0.5, 0.2, p.y) * 0.5
		return [b["hem"], 1.0 - leg, b["thigh_l"], leg * l, b["thigh_r"], leg * (1.0 - l)] if low <= 0.0 else \
			[b["hem"], 1.0 - leg * (1.0 - low * 0.6), b["thigh_l"], leg * l * (1.0 - low * 0.6), b["thigh_r"], leg * (1.0 - l) * (1.0 - low * 0.6)]

static func _w_mantle(base: Dictionary) -> Callable:
	var b: Dictionary = base["bind"]
	return func(p: Vector3) -> Array:
		var k := smoothstep(0.08, 0.3, absf(p.x)) * 0.55
		var s := "_l" if p.x > 0.0 else "_r"
		return [b["spine_03"], 1.0 - k, b["clavicle" + s], k * 0.65, b["upperarm" + s], k * 0.35]

static func _w_cloak(base: Dictionary) -> Callable:
	var b: Dictionary = base["bind"]
	var hip: float = base["hip"].y
	var mantle := _w_mantle(base)
	return func(p: Vector3) -> Array:
		if p.y > 1.42:
			return mantle.call(p)
		if p.y > hip:
			var t := (p.y - hip) / (1.42 - hip)
			return [b["pelvis"], 1.0 - t, b["spine_03"], t]
		return [b["hem"], 1.0]

## Rings of points at the given [height, offset] rows around the trunk.
static func _wrap(base: Dictionary, rows: Array, a0 := -PI, a1 := PI, seg := 28, wave := Callable()) -> Array:
	var g := []
	for r in rows:
		var line := PackedVector3Array()
		for j in seg + 1:
			var a := lerpf(a0, a1, float(j) / seg)
			var off: float = r[1]
			if wave.is_valid():
				off += wave.call(a, r[0])
			line.append(_around(base, r[0], a, off))
		g.append(line)
	return g

static func _hem_y(length: float) -> float:
	return lerpf(0.84, 0.1, length)

static func _skirt(kit: Kit, base: Dictionary, spec: Array, lift: float, hem: Variant, a0 := -PI, a1 := PI, seg := 30, piping: Variant = null) -> void:
	var hip: float = base["hip"].y
	var length: float = spec[2] if spec.size() > 2 else 0.4
	var y1 := _hem_y(length)
	var off: float = PUFF[spec[1]] + 0.006 + lift
	var rows := [[1.03, off * 0.7], [hip, off + 0.012]]
	var n := 3 + int(length * 5.0)
	for i in range(1, n + 1):
		var t := float(i) / n
		var y := lerpf(hip, y1, t)
		rows.append([y, off + 0.02 + (hip - y) * (0.17 + 0.06 * length)])
	var drape := func(a: float, y: float) -> float:
		return (hip - y) * 0.07 * sin(a * 9.0 + 0.6) * float(y < hip)
	var g := _wrap(base, rows, a0, a1, seg, drape)
	var closed := a1 - a0 > TAU - 0.01
	kit.sheet(g, _dye(spec[0], spec[1]), _w_skirt(base), closed)
	if hem is Color:
		var last: Array = rows[rows.size() - 1]
		var band := _wrap(base, [[y1 + 0.075, last[1] - 0.004 - 0.012], [y1 + 0.07, last[1] - 0.004], [y1 - 0.004, last[1] + 0.008]], a0, a1, seg, drape)
		kit.sheet(band, _dye(hem, "cloth"), _w_skirt(base), closed)
	if piping is Color:
		# Bind the two open edges to the same folds and bone weights as the tabard.
		var border := rows.duplicate(true)
		for row in border:
			row[1] += 0.006
		for start in [a0, a1 - 0.09]:
			kit.sheet(_wrap(base, border, start, start + 0.09, 2, drape), _dye(piping, "gold"), _w_skirt(base))

static func _layers(kit: Kit, base: Dictionary, look: Dictionary) -> void:
	var trim: Variant = look.get("hem")
	if look.has("underskirt"):
		_skirt(kit, base, look["underskirt"], 0.0, null)
	if look.has("skirt"):
		_skirt(kit, base, look["skirt"], 0.016 if look.has("underskirt") else 0.0, trim)
	var w_trunk := _w_trunk(base)
	if look.has("tabard"):
		var spec: Array = look["tabard"]
		var dye := _dye(spec[0], spec[1])
		for side in [0.0, PI]:
			var h := 0.62
			var line := []
			for y in [1.47, 1.4, 1.32, 1.22, 1.12, 1.02]:
				line.append([y, 0.045])
			kit.sheet(_wrap(base, line, side - h, side + h, 10), dye, w_trunk)
			if look.has("piping"):
				var piping := _dye(look.piping, "gold")
				for sign_x in [-1, 1]:
					var a: float = side + sign_x * (h - 0.06)
					kit.sheet(_wrap(base, [[1.46, 0.054], [1.32, 0.057], [1.20, 0.057], [1.02, 0.054]], a - 0.05, a + 0.05, 2), piping, w_trunk)
			_skirt(kit, base, spec, 0.03, trim, side - h, side + h, 10, look.get("piping"))
	if look.has("belt"):
		var c := _dye(look["belt"], "leather")
		var o := 0.06 if look.has("tabard") else 0.034
		kit.sheet(_wrap(base, [[1.06, o - 0.02], [1.055, o], [1.0, o + 0.004], [0.99, o - 0.02]]), c, w_trunk, true)
		var metal := _dye(look.get("buckle", Color("a8905a")), "gold")
		_boss(kit, _around(base, 1.028, 0.0, o + 0.004), Vector3(0.034, 0.036, 0.014), metal, w_trunk)
		if look.has("pouch"):
			for a in [-1.05, 0.85]:
				_boss(kit, _around(base, 0.975, a, o + 0.02), Vector3(0.036, 0.05, 0.034), _dye(look["pouch"], "leather"), w_trunk)
	if look.has("strap"):
		var hi := PackedVector3Array()
		var lo := PackedVector3Array()
		var lay := PackedVector3Array()
		for j in 37:
			var a := lerpf(-PI, PI, j / 36.0)
			var y := 1.275 + 0.175 * sin(-a)
			var o := 0.05
			hi.append(_around(base, y + 0.028, a, o - 0.012))
			lay.append(_around(base, y, a, o))
			lo.append(_around(base, y - 0.028, a, o - 0.012))
		kit.sheet([hi, lay, lo], _dye(look["strap"], "leather"), w_trunk, true)
	if look.has("gorget"):
		var spec: Array = look["gorget"]
		kit.sheet(_ring([[1.60, 0.10, 0.095], [1.55, 0.115, 0.11], [1.51, 0.16, 0.135], [1.46, 0.215, 0.165], [1.42, 0.22, 0.17]], Vector3(0, 0, -0.02)), _dye(spec[0], spec[1]), _w_mantle(base), true)

## Elliptical rings: rows of [height, half width, half depth, optional forward shift].
static func _ring(rows: Array, c: Vector3, seg := 24, a0 := -PI, a1 := PI, wave := Callable()) -> Array:
	var g := []
	for r in rows:
		var line := PackedVector3Array()
		for j in seg + 1:
			var a := lerpf(a0, a1, float(j) / seg)
			var k: float = 1.0 + (wave.call(a, r[0]) if wave.is_valid() else 0.0)
			line.append(c + Vector3(sin(a) * r[1] * k, r[0], cos(a) * r[2] * k + (r[3] if r.size() > 3 else 0.0)))
		g.append(line)
	return g

## A rounded lump (buckle, pouch, knee cop) of half size s, facing out from the trunk or along `out`.
static func _boss(kit: Kit, at: Vector3, s: Vector3, col: Color, ws: Variant, out := Vector3.ZERO, up := Vector3.UP) -> void:
	if out == Vector3.ZERO:
		out = Vector3(at.x, 0, at.z - ZC).normalized()
	var right := up.cross(out).normalized()
	var top := out.cross(right)
	var g := []
	for i in 5:
		var line := PackedVector3Array()
		var e: float = [1.0, 0.98, 0.8, 0.45, 0.0][i]
		var d: float = [-0.6, 0.2, 0.75, 0.97, 1.0][i]
		for j in 13:
			var a := TAU * j / 12.0
			var sq := 1.0 / maxf(absf(cos(a)), absf(sin(a)))
			sq = lerpf(1.0, sq, 0.45)
			line.append(at + right * cos(a) * s.x * e * sq + top * sin(a) * s.y * e * sq + out * s.z * d)
		g.append(line)
	kit.sheet(g, col, ws, true, true)

static func _limb(table: Array, at: float, span: float) -> Rect2:
	var f := clampf(at / span * 20 - 0.5, 0.0, 18.99)
	var a: Rect2 = table[int(f)]
	var b: Rect2 = table[int(f) + 1]
	if a.size.x <= 0.0 or b.size.x <= 0.0:
		return a if b.size.x <= 0.0 else b
	return Rect2(a.position.lerp(b.position, f - int(f)), a.size.lerp(b.size, f - int(f)))

static func _limb_r(table: Array, at: float, span: float) -> float:
	var q := _limb(table, at, span).size
	return maxf(q.x, q.y) * 0.5

## A band round an arm (along x) or a leg (along y): rows of [distance along, radius].
static func _cuff(kit: Kit, base: Dictionary, limb: String, side: float, rows: Array, col: Variant, arc := PI, seg := 14) -> void:
	var b: Dictionary = base["bind"]
	var s := "_l" if side > 0.0 else "_r"
	var g := []
	if limb == "arm":
		var o: Vector3 = base["arm"]
		for r in rows:
			var line := PackedVector3Array()
			var c := _limb(base["arm_r"], maxf(r[0], o.x + 0.06), 0.8).get_center()
			for j in seg + 1:
				var a := lerpf(-arc, arc, float(j) / seg)
				line.append(Vector3(side * r[0], c.x + cos(a) * r[1], c.y + sin(a) * r[1]))
			g.append(line)
		var elbow := 0.463 if not base["female"] else 0.392
		var ws := func(p: Vector3) -> Array:
			var k := smoothstep(elbow - 0.05, elbow + 0.05, absf(p.x))
			var c := smoothstep(o.x + 0.06, o.x - 0.06, absf(p.x)) * 0.6
			return [b["upperarm" + s], (1.0 - k) * (1.0 - c), b["lowerarm" + s], k * (1.0 - c), b["clavicle" + s], c]
		kit.sheet(g, col, ws, arc >= PI, side < 0.0)
	else:
		for r in rows:
			var line := PackedVector3Array()
			var c := _limb(base["leg_r"], r[0], 1.0).get_center()
			for j in seg + 1:
				var a := lerpf(-arc, arc, float(j) / seg)
				line.append(Vector3(side * c.x + sin(a) * r[1], r[0], c.y + cos(a) * r[1]))
			g.append(line)
		var ws := func(p: Vector3) -> Array:
			var k := smoothstep(0.6, 0.48, p.y)
			return [b["thigh" + s], 1.0 - k, b["calf" + s], k]
		kit.sheet(g, col, ws, arc >= PI)

static func _armour(kit: Kit, base: Dictionary, look: Dictionary) -> void:
	var arm_r: Array = base["arm_r"]
	var leg_r: Array = base["leg_r"]
	var o: Vector3 = base["arm"]
	var b: Dictionary = base["bind"]
	var elbow := 0.392 if base["female"] else 0.463
	var wrist := 0.641 if base["female"] else 0.706
	for side in [1.0, -1.0]:
		var s := "_l" if side > 0.0 else "_r"
		if look.has("pauldrons") and (side > 0.0 or look.get("pauldron_side", "both") == "both"):
			var spec: Array = look["pauldrons"] if look["pauldrons"] is Array else [look["pauldrons"], "plate"]
			var c := _dye(spec[0], spec[1])
			var edge := _dye(look["trim"], "gold") if look.has("trim") else c
			var r := _limb_r(arm_r, o.x + 0.08, 0.8) + 0.035
			var x := o.x
			# Lowest lame first, each tucked under the next.
			_cuff(kit, base, "arm", side, [[x + 0.1, r * 0.95], [x + 0.17, r * 0.97], [x + 0.175, r * 0.9]], [c, c, edge], 2.0)
			_cuff(kit, base, "arm", side, [[x + 0.04, r * 1.0], [x + 0.115, r * 1.05], [x + 0.12, r * 0.98]], [c, c, edge], 2.1)
			_cuff(kit, base, "arm", side, [[x - 0.1, r * 0.5], [x - 0.085, r * 0.8], [x - 0.04, r * 1.05], [x + 0.02, r * 1.16], [x + 0.06, r * 1.17], [x + 0.068, r * 1.08]], [edge, c, c, c, edge, edge], 2.2, 18)
		if look.has("bracers"):
			var spec: Array = look["bracers"]
			var c := _dye(spec[0], spec[1])
			var r0 := _limb_r(arm_r, elbow + 0.07, 0.8) + 0.03
			var r1 := _limb_r(arm_r, wrist - 0.05, 0.8) + 0.024
			_cuff(kit, base, "arm", side, [[elbow + 0.035, r0 - 0.02], [elbow + 0.04, r0 + 0.012], [elbow + 0.065, r0 + 0.004], [lerpf(elbow, wrist, 0.6), lerpf(r0, r1, 0.55)], [wrist - 0.02, r1], [wrist, r1 + 0.014], [wrist + 0.004, r1 - 0.02]], c)
			var band := _dye(look.get("belt", Color("3a2a1c")), "leather")
			for t in [0.35, 0.7]:
				var x := lerpf(elbow, wrist, t)
				var r := lerpf(r0, r1, t) + 0.008
				_cuff(kit, base, "arm", side, [[x - 0.012, r - 0.01], [x - 0.01, r], [x + 0.01, r], [x + 0.012, r - 0.01]], band)
		elif look.has("cuffs") and look.has("forearms"):
			var r1 := _limb_r(arm_r, wrist - 0.05, 0.8) + 0.022
			_cuff(kit, base, "arm", side, [[wrist - 0.05, r1 - 0.012], [wrist - 0.045, r1 + 0.006], [wrist + 0.002, r1 + 0.014], [wrist + 0.004, r1 - 0.02]], _dye(look["cuffs"], "cloth"))
		if look.has("knees"):
			var q := _limb(leg_r, 0.53, 1.0)
			var r := q.size.x * 0.5
			_boss(kit, Vector3(side * q.get_center().x, 0.53, q.end.y - 0.03), Vector3(r * 0.95, 0.1, 0.075), _dye(look["knees"], "plate"), [b["thigh" + s], 0.4, b["calf" + s], 0.6], Vector3.BACK)
		if look.has("feet"):
			var r := _limb_r(leg_r, BOOT - 0.03, 1.0) + 0.035
			var spec: Array = look["feet"]
			var c := _dye((spec[0] as Color).darkened(0.12), spec[1])
			if look.has("boot_trim"):
				c = _dye(look.boot_trim, "gold")
				var leather := _dye(spec[0], spec[1])
				match look.boot_style:
					"steelBoots":
						# Overlapping plates on the front of the shin.
						for y in [0.17, 0.23, 0.29]:
							_cuff(kit, base, "leg", side, [[y + 0.04, r], [y, r + 0.018], [y - 0.01, r + 0.024]], [leather, leather, c], 1.28)
					"windBoots":
						_cuff(kit, base, "leg", side, [[0.43, r + 0.035], [0.39, r + 0.012], [0.35, r]], [c, leather, leather])
					"trailBoots":
						_cuff(kit, base, "leg", side, [[0.23, r], [0.21, r + 0.01], [0.19, r]], c)
			elif look.has("cuffs"):
				c = _dye(look["cuffs"], "leather")
			_cuff(kit, base, "leg", side, [[BOOT + 0.04, r - 0.03], [BOOT + 0.045, r + 0.004], [BOOT + 0.02, r + 0.022], [BOOT - 0.05, r + 0.016], [BOOT - 0.055, r - 0.02]], c)
	if look.has("shield"):
		_shield(kit, base, look)

static func _shield(kit: Kit, base: Dictionary, look: Dictionary) -> void:
	var b: Dictionary = base["bind"]
	var o: Vector3 = base["arm"]
	var kind: String = look.get("shield_kind", "kite")
	var elbow := 0.392 if base["female"] else 0.463
	var c := Vector3(elbow + 0.13, o.y + 0.13, o.z)
	# In the arm's rest the shield lies over the forearm, its top towards the thumb.
	var up: Vector3 = SHIELD_UP.normalized()
	var out := Vector3.UP
	var right := up.cross(out).normalized()
	var ws := [b["lowerarm_l"], 1.0]
	var paint := _dye(look["shield"], "leather")
	var band := _dye(look.get("shield_band", Color("7c828a")), "plate")
	var outline := func(a: float) -> Vector2:
		var p := Vector2(sin(a), cos(a)) * 0.37
		if kind == "round":
			return p
		p.x *= 0.88
		if p.y > 0.0:
			p.y = minf(p.y * 1.25, 0.27 + 0.02 * cos(a))
		else:
			p.y *= 1.65 if kind == "kite" else 1.3
			p.x *= 1.0 - 0.35 * pow(absf(p.y) / 0.45, 2.0)
		return p
	var rows := [[0.0, 0.075], [0.45, 0.062], [0.86, 0.022], [0.861, 0.034], [1.0, 0.012], [1.02, -0.006], [0.98, -0.014], [0.5, 0.025], [0.0, 0.04]]
	var cols := [paint, paint, paint, band, band, band, band, _dye(Color("5a4630"), "leather"), _dye(Color("5a4630"), "leather")]
	var g := []
	for r in rows:
		var line := PackedVector3Array()
		for j in 25:
			var q: Vector2 = outline.call(-TAU * j / 24.0) * r[0]
			line.append(c + right * q.x + up * q.y + out * r[1])
		g.append(line)
	kit.sheet(g, cols, ws, true)
	_boss(kit, c + out * 0.07, Vector3(0.075, 0.075, 0.05), band, ws, out, up)

# ---------------------------------------------------------------- shoulders and back
static func _mantle(kit: Kit, fur: Kit, base: Dictionary, look: Dictionary) -> void:
	var w := _w_mantle(base)
	var f := 0.9 if base["female"] else 1.0
	if look.has("cowl"):
		var spec: Array = look["cowl"]
		var fold := func(a: float, y: float) -> float: return 0.03 * sin(a * 5.0 + y * 40.0)
		kit.sheet(_ring([[1.585, 0.12 * f, 0.11], [1.60, 0.17 * f, 0.15], [1.57, 0.225 * f, 0.185], [1.52, 0.285 * f, 0.205], [1.44, 0.325 * f, 0.225], [1.37, 0.335 * f, 0.235], [1.365, 0.31 * f, 0.215]], Vector3(0, 0, -0.03), 28, -PI, PI, fold), _dye(spec[0], spec[1]), w, true)
		if look.has("clasp"):
			var band := _dye(look.clasp, "gold")
			kit.sheet(_ring([[1.41, 0.337 * f, 0.236], [1.38, 0.34 * f, 0.242]], Vector3(0, 0, -0.03), 28, -PI, PI, fold), band, w, true)
			_boss(kit, Vector3(0, 1.44, 0.207), Vector3(0.05, 0.062, 0.018), band, w)
			_boss(kit, Vector3(0, 1.44, 0.226), Vector3(0.028, 0.04, 0.01), _dye(Color("54cfa0"), "gold"), w)
	if look.has("fur"):
		var big: float = look.get("fur_size", 1.0)
		var rows := [[1.59, 0.11 * f, 0.10], [1.60, 0.17 * f, 0.15], [1.575, 0.24 * f, 0.19], [1.52, 0.30 * f, 0.215], [1.45, 0.335 * f, 0.235], [1.38, 0.335 * f, 0.23]]
		var g := _ring(rows, Vector3(0, 0, -0.035), 28)
		_shells(fur, g, look["fur"], w, 0.075 * big, 8)

## Layer a sheet outwards; char_fur.gdshader keeps fewer strands in each layer.
static func _shells(fur: Kit, g: Array, dye: Color, ws: Variant, depth: float, layers: int, closed := true, fade_top := 0.0, fade_low := 0.0) -> void:
	var probe := Kit.new()
	probe.sheet(g, dye, ws, closed)
	var m := probe.p.size()
	var cols: int = g[0].size()
	for l in layers:
		var h := float(l) / (layers - 1)
		var at := fur.p.size()
		for v in m:
			var q := probe.p[v]
			fur.p.append(q + (probe.n[v] + Vector3(0, -0.55, 0) * h) * depth * h)
			fur.uv.append(Vector2(q.x, q.y))
			var row := float(v / cols) / (g.size() - 1)
			var keep := 1.0
			if fade_top > 0.0:
				keep *= smoothstep(0.0, fade_top, row)
			if fade_low > 0.0:
				keep *= smoothstep(1.0, 1.0 - fade_low, row)
			fur.uv2.append(Vector2(q.z, keep))
			fur.c.append(Color(dye.r, dye.g, dye.b, h))
		fur.n.append_array(probe.n)
		fur.t.append_array(probe.t)
		fur.b.append_array(probe.b)
		fur.w.append_array(probe.w)
		for k in probe.i:
			fur.i.append(at + k)

static func _cloak(kit: Kit, base: Dictionary, look: Dictionary) -> void:
	if not look.has("cape"):
		return
	var length: float = look.get("cape_len", 0.75)
	var f := 0.9 if base["female"] else 1.0
	var low := lerpf(0.75, 0.06, length)
	var g := []
	var n := 11
	for i in n + 1:
		var t := float(i) / n
		var y := lerpf(1.575, low, t)
		var line := PackedVector3Array()
		var spread := lerpf(1.55, 1.25, t)
		var rx := lerpf(0.24, 0.42, smoothstep(0.0, 1.0, t)) * f
		var rz := lerpf(0.17, 0.46, t)
		rx = maxf(rx, 0.30 * f) if t > 0.08 else rx
		for j in 19:
			var a := PI + lerpf(-spread, spread, j / 18.0)
			var fold := 1.0 + 0.10 * t * sin((a - PI) * 7.0 + 0.8) + 0.04 * t * sin((a - PI) * 13.0)
			var body := _reach(base, maxf(y, 0.95), a) + 0.06
			var r := Vector2(sin(a) * rx, cos(a) * rz) * fold
			if r.length() < body and t > 0.05:
				r = r.normalized() * body
			line.append(Vector3(r.x, y, ZC - 0.02 + r.y))
		g.append(line)
	var at := kit.p.size()
	kit.sheet(g, _dye(look["cape"], "cloth"), _w_cloak(base))
	# The sway grows down the cloth.
	for v in range(at, kit.p.size()):
		var y := kit.p[v].y
		kit.uv2[v] = Vector2(clampf((1.45 - y) / 1.3, 0.0, 1.0), 1.0)

# ---------------------------------------------------------------- head
## Rings round the head: rows of [height, width, optional forward shift] with height 0 at the
## brows and 1 at the crown (the chin is near -1.1), and width 1 at the skull.
static func _hat(base: Dictionary, rows: Array, a0 := -PI, a1 := PI, seg := 26, wave := Callable()) -> Array:
	var c: Vector3 = base["hc"]
	var r: Vector3 = base["hr"]
	var rr := []
	for q in rows:
		rr.append([q[0] * r.y, q[1] * r.x, q[1] * r.z, q[2] * r.z if q.size() > 2 else 0.0])
	return _ring(rr, c, seg, a0, a1, wave)

static func _headwear(kit: Kit, fur: Kit, base: Dictionary, look: Dictionary) -> void:
	var helm: String = look.get("helm", "")
	if helm == "":
		return
	var w := [base["bind"]["Head"], 1.0]
	var col: Color = look.get("helm_color", Color("868d96"))
	var steel := _dye(col, "plate")
	var dark := _dye(col.darkened(0.35), "plate")
	var trim: Color = look.get("helm_trim", look.get("trim", Color("9a7b3a")))
	var gilt := _dye(trim, "gold") if look.has("helm_trim") or look.has("trim") else dark
	var hr: Vector3 = base["hr"]
	var hc: Vector3 = base["hc"]
	var aventail := func(face: float) -> void:
		var ws := func(p: Vector3) -> Array:
			var t := smoothstep(hc.y - hr.y * 0.95, hc.y - hr.y * 1.5, p.y) * 0.5
			return [base["bind"]["Head"], 1.0 - t, base["bind"]["spine_03"], t]
		kit.sheet(_hat(base, [[0.25, 1.12], [0.0, 1.24], [-0.4, 1.26], [-0.85, 1.18], [-1.2, 1.14], [-1.5, 1.25]], face, TAU - face, 24), _dye(Color("7d838b"), "mail"), ws)
	match helm:
		"kettle":
			kit.sheet(_hat(base, [[1.3, 0.0], [1.27, 0.3], [1.12, 0.72], [0.85, 0.98], [0.45, 1.13], [0.4, 1.17]]), steel, w, true)
			kit.sheet(_hat(base, [[0.52, 1.14], [0.5, 1.18], [0.4, 1.2], [0.36, 1.16]]), dark, w, true)
			kit.sheet(_hat(base, [[0.42, 1.12], [0.36, 1.3], [0.18, 1.66], [0.13, 1.68], [0.14, 1.62], [0.33, 1.1]]), [steel, steel, steel, dark, dark, dark], w, true)
		"nasal":
			kit.sheet(_hat(base, [[1.42, 0.0], [1.3, 0.22], [1.05, 0.68], [0.7, 1.02], [0.3, 1.17], [0.12, 1.18]]), steel, w, true)
			kit.sheet(_hat(base, [[0.32, 1.17], [0.3, 1.215], [0.1, 1.22], [0.08, 1.15]]), gilt, w, true)
			for a in [0.0, PI * 0.5, PI, PI * 1.5]:
				kit.sheet(_hat(base, [[1.44, 0.02], [1.08, 0.7], [0.72, 1.05], [0.28, 1.2]], a - 0.1, a + 0.1, 2), gilt, w)
			_nose(kit, base, w, gilt, 0.2, -0.55)
			aventail.call(1.0)
		"barbute":
			kit.sheet(_hat(base, [[1.28, 0.0], [1.22, 0.35], [1.02, 0.78], [0.65, 1.08], [0.25, 1.17], [0.1, 1.17]]), steel, w, true)
			kit.sheet(_hat(base, [[0.1, 1.17], [-0.4, 1.19], [-0.85, 1.14], [-1.1, 1.06], [-1.25, 1.12]], 0.62, TAU - 0.62, 24), steel, w)
			for s in [-1.0, 1.0]:
				kit.sheet(_hat(base, [[0.12, 1.195], [-0.4, 1.215], [-0.85, 1.165], [-1.12, 1.08]], 0.6 * s - 0.05, 0.6 * s + 0.05, 2), gilt, w)
			kit.sheet(_hat(base, [[0.2, 1.18], [0.18, 1.21], [0.05, 1.21], [0.04, 1.17]], -0.64, 0.64, 10), gilt, w)
			_nose(kit, base, w, gilt, 0.15, -0.42)
			kit.sheet(_hat(base, [[1.33, 0.04], [1.08, 0.78], [0.7, 1.12], [0.2, 1.21]], PI - 0.09, PI + 0.09, 2), gilt, w)
			kit.sheet(_hat(base, [[1.33, 0.04], [1.08, 0.78], [0.7, 1.12], [0.2, 1.21]], -0.09, 0.09, 2), gilt, w)
		"sallet":
			kit.sheet(_hat(base, [[1.25, 0.0], [1.2, 0.32], [1.02, 0.75], [0.65, 1.06], [0.3, 1.16], [0.2, 1.2], [0.17, 1.17]]), steel, w, true)
			var tail := func(a: float, y: float) -> float: return maxf(0.0, -cos(a)) * 0.5 * pow(clampf((hr.y * 0.2 - y) / (hr.y * 0.9), 0.0, 1.0), 1.5)
			kit.sheet(_hat(base, [[0.3, 1.16], [0.0, 1.2], [-0.3, 1.2], [-0.62, 1.2], [-0.66, 1.17]], 1.15, TAU - 1.15, 22, tail), steel, w)
			kit.sheet(_hat(base, [[0.33, 1.155], [0.31, 1.2], [0.2, 1.21], [0.18, 1.17]]), gilt, w, true)
		"great":
			kit.sheet(_hat(base, [[1.24, 0.0], [1.2, 0.72], [1.1, 0.98], [0.55, 1.16], [0.0, 1.22], [-0.7, 1.2], [-1.25, 1.12], [-1.45, 1.16]]), steel, w, true)
			var black := _dye(Color("050506"), "cloth")
			for s in [-1.0, 1.0]:
				kit.sheet(_hat(base, [[-0.02, 1.235], [-0.2, 1.235]], 0.42 * s - 0.33, 0.42 * s + 0.33, 6), black, w)
				for i in 3:
					for j in 2:
						kit.sheet(_hat(base, [[-0.6 - 0.2 * i, 1.215 - 0.02 * i], [-0.7 - 0.2 * i, 1.21 - 0.02 * i]], s * (0.3 + 0.2 * j) - 0.045, s * (0.3 + 0.2 * j) + 0.045, 2), black, w)
			kit.sheet(_hat(base, [[1.12, 1.0], [0.55, 1.19], [0.0, 1.25], [-0.7, 1.23], [-1.4, 1.17]], -0.1, 0.1, 2), gilt, w)
			kit.sheet(_hat(base, [[0.12, 1.21], [0.1, 1.255], [0.0, 1.26], [-0.02, 1.22]]), gilt, w, true)
			kit.sheet(_hat(base, [[1.16, 0.96], [1.14, 1.02], [1.04, 1.045], [1.02, 1.0]]), dark, w, true)
			kit.sheet(_hat(base, [[-1.33, 1.12], [-1.34, 1.18], [-1.45, 1.2], [-1.47, 1.14]]), dark, w, true)
		"coif", "hood", "veil":
			var stuff := _dye(col, "mail" if helm == "coif" else "cloth")
			var ws := func(p: Vector3) -> Array:
				var t := smoothstep(hc.y - hr.y * 0.9, hc.y - hr.y * 1.5, p.y) * 0.6
				return [base["bind"]["Head"], 1.0 - t, base["bind"]["spine_03"], t]
			var top := {"coif": 1.12, "hood": 1.2, "veil": 1.14}[helm] as float
			var fat := {"coif": 1.13, "hood": 1.24, "veil": 1.18}[helm] as float
			var peak := 0.16 if helm == "hood" else 0.0
			# Closed over the crown, then open at the face: the edge follows an arch.
			var low := [[top, 0.0, -0.05], [top - 0.02, 0.35, -0.05], [lerpf(top, 0.7, 0.45), 0.8 * fat / 1.13, 0.0], [0.7, fat * 0.94, peak * 0.5], [0.3, fat, peak * 0.6], [-0.2, fat * 1.03, peak * 0.4], [-0.7, fat * 1.02, 0.0], [-1.1, fat * 0.98, 0.0], [-1.45, fat * 1.12, 0.0]]
			if helm == "veil":
				low.append([-2.1, fat * 1.4, 0.0])
			var face := [0.0, 0.0, 0.0, 0.0, 0.62, 0.84, 0.76, 0.5, 0.36, 0.5]
			var g := []
			var rim_a := PackedVector3Array()
			for i in low.size():
				var line: Array = _hat(base, [low[i]], face[i], TAU - face[i], 26)
				g.append(line[0])
			kit.sheet(g, stuff, ws)
			# A rolled edge round the face.
			var arch := []
			for lift in [[1.0, 0.0], [1.05, 0.02], [1.04, -0.05], [0.96, -0.06]]:
				var line := PackedVector3Array()
				for i in range(low.size() - 1, 2, -1):
					line.append_array(_hat(base, [[low[i][0], low[i][1] * lift[0], low[i][2] + lift[1]]], face[i] - (0.0 if lift[1] >= 0.0 else 0.09), face[i], 1)[0].slice(0, 1))
				for i in range(4, low.size()):
					line.append_array(_hat(base, [[low[i][0], low[i][1] * lift[0], low[i][2] + lift[1]]], -face[i] + (0.0 if lift[1] >= 0.0 else 0.09), -face[i], 1)[0].slice(0, 1))
				arch.append(line)
			kit.sheet(arch, _dye(col.darkened(0.2), "mail" if helm == "coif" else "wool"), ws, false, true)
			if helm == "veil":
				kit.sheet(_hat(base, [[0.62, fat * 0.95], [0.6, fat * 0.99], [0.44, fat * 1.02], [0.42, fat * 0.98]]), gilt, w, true)
		"wizard":
			var felt := _dye(col, "wool")
			var sag := func(a: float, y: float) -> float: return 0.05 * sin(a * 3.0 + y * 30.0)
			kit.sheet(_hat(base, [[2.5, 0.0, -1.05], [2.35, 0.12, -0.95], [2.0, 0.3, -0.55], [1.5, 0.58, -0.18], [1.0, 0.92, 0.0], [0.5, 1.16, 0.0]], -PI, PI, 26, sag), felt, w, true)
			kit.sheet(_hat(base, [[0.52, 1.14], [0.44, 1.35], [0.3, 1.85], [0.27, 1.9], [0.26, 1.85], [0.36, 1.1]], -PI, PI, 30, func(a: float, _y: float) -> float: return 0.04 * sin(a * 3.0 + 1.0)), felt, w, true)
			kit.sheet(_hat(base, [[0.74, 1.08], [0.72, 1.12], [0.52, 1.2], [0.5, 1.15]]), _dye(trim, "gold" if look.has("helm_trim") or look.has("trim") else "leather"), w, true)
		"circlet":
			var g := _hat(base, [[0.52, 1.13], [0.5, 1.17], [0.4, 1.18], [0.38, 1.14]])
			kit.sheet(g, _dye(col, "gold"), w, true)
			_boss(kit, hc + Vector3(0, hr.y * 0.47, hr.z * 1.18), Vector3(0.011, 0.016, 0.008), _dye(look.get("gem", Color("3a6a8a")), "gold"), w, Vector3.BACK)
		"crown":
			var spike := []
			for j in 41:
				spike.append(1.16 if j % 5 == 0 else (0.98 if j % 5 in [1, 4] else 0.8))
			var g := []
			for row in [[1.0, 1.24], [0.62, 1.2], [0.42, 1.18], [0.4, 1.12]]:
				var line: PackedVector3Array = _hat(base, [row], -PI, PI, 40)[0]
				if row[0] == 1.0:
					for j in 41:
						line[j].y = hc.y + hr.y * spike[j]
				g.append(line)
			kit.sheet(g, _dye(col, "gold"), w, true)
			for j in 8:
				var a := TAU * j / 8.0
				_boss(kit, hc + Vector3(sin(a) * hr.x * 1.2, hr.y * 0.56, cos(a) * hr.z * 1.2), Vector3(0.008, 0.01, 0.006), _dye(look.get("gem", Color("6a1a1a")), "gold"), w, Vector3(sin(a), 0, cos(a)))
		"furcap":
			_shells(fur, _hat(base, [[1.22, 0.0], [1.15, 0.4], [0.95, 0.82], [0.62, 1.08], [0.35, 1.14], [0.3, 1.05]]), col, w, 0.022, 7)
	if look.has("plume"):
		var a := []
		for k in 3:
			var line := PackedVector3Array()
			for j in 13:
				var t := j / 12.0
				var ang := lerpf(0.95, 3.6, t)
				var r := lerpf(1.0, 1.0 + 0.42 * sin(pow(t, 0.8) * PI * 0.85 + 0.2), [1.0, 0.6, 0.0][k])
				line.append(hc + Vector3(0, hr.y * 1.2 * sin(ang) * r, hr.z * 1.12 * cos(ang) * r) + Vector3(0, 0, -hr.z * 0.05))
			a.append(line)
		for x in [-1.0, 1.0]:
			var g := []
			for k in 3:
				var line := PackedVector3Array()
				for q in a[k]:
					line.append(q + Vector3(x * [0.003, 0.013, 0.01][k], 0, 0))
				g.append(line)
			kit.sheet(g, _dye(look["plume"], "wool"), w, false, x > 0.0)

static func _nose(kit: Kit, base: Dictionary, w: Variant, col: Color, h0: float, h1: float) -> void:
	var rows := []
	for h in [h0, lerpf(h0, h1, 0.5), h1]:
		rows.append([h, 1.23 + 0.05 * (h0 - h)])
	kit.sheet(_hat(base, rows, -0.09, 0.09, 2), col, w)

## Hair grown from the scalp itself, as layers of strands.
static func _hair(fur: Kit, base: Dictionary, look: Dictionary) -> void:
	var female: bool = base["female"]
	var style: String = look.get("hair_style", "long" if female else "short")
	var helm: String = look.get("helm", "")
	if style == "bald" or helm in ["great", "coif", "veil", "furcap", "nasal", "barbute", "sallet", "hood"]:
		return
	if female and style in ["long", "buns"]:
		if helm != "kettle":
			return
		style = "bob"
	var dye: Color = look.get("hair", HAIR)
	var hc: Vector3 = base["hc"]
	var hr: Vector3 = base["hr"]
	var roof := 9.0
	if helm in ["kettle", "nasal", "barbute", "sallet", "wizard", "hood"]:
		roof = hc.y + hr.y * 0.3
	var bare: PackedVector3Array = base["bare"]
	var normal: PackedVector3Array = base["bare_n"]
	var region: PackedByteArray = base["region"]
	var index: PackedInt32Array = base["index"]
	var head: int = base["bind"]["Head"]
	# How far inside the hairline each point of the scalp is, 0..1.
	var line := func(p: Vector3) -> float:
		var a := absf(atan2(p.x, p.z - hc.z))
		var low: float
		if a < 0.75:
			low = lerpf(0.62, 0.52, a / 0.75)
		elif a < 1.3:
			low = lerpf(0.52, 0.0, (a - 0.75) / 0.55)
		elif a < 1.5:
			low = lerpf(0.0, -0.45, (a - 1.3) / 0.2)
		elif a < 1.95:
			low = 0.12
		else:
			low = lerpf(-0.25, -0.8, clampf((a - 1.95) / 0.5, 0.0, 1.0))
		return clampf(((p.y - hc.y) / hr.y - low) / 0.22 + 0.25, 0.0, 1.0)
	var pick := {}
	var ids := PackedInt32Array()
	var tris := PackedInt32Array()
	for i in range(0, index.size(), 3):
		var ok := 0.0
		for c in 3:
			var v := index[i + c]
			if region[v] != R_SKIN or bare[v].y > roof:
				ok = -9.0
				break
			ok += line.call(bare[v])
		if ok <= 0.0:
			continue
		for c in 3:
			var v := index[i + c]
			if not pick.has(v):
				pick[v] = ids.size()
				ids.append(v)
			tris.append(pick[v])
	var layers := 7
	var deep := 0.026 if style == "short" else 0.024
	for l in layers:
		var h := float(l) / (layers - 1)
		var at := fur.p.size()
		for v in ids:
			var p := bare[v]
			var nn := normal[v]
			var crown := clampf((p.y - hc.y) / hr.y, 0.0, 1.0)
			var comb := Vector3(p.x * 2.0, -0.6 + 0.8 * smoothstep(0.02, 0.08, p.z), -0.5 * crown + 0.6 * smoothstep(0.03, 0.09, p.z))
			fur.p.append(p + nn * 0.002 + (nn * (0.55 + 0.75 * crown) + comb * h * 0.8) * deep * h)
			fur.n.append(nn)
			fur.t.append_array([1.0, 0.0, 0.0, 1.0])
			fur.uv.append(Vector2(p.x, p.y))
			fur.uv2.append(Vector2(p.z + 10.0, line.call(p)))
			fur.c.append(Color(dye.r, dye.g, dye.b, h))
			fur.weigh([head, 1.0])
		for k in tris:
			fur.i.append(at + k)
	if style in ["bob", "long"]:
		var end := -1.05 if style == "bob" else -1.55
		var g := _hat(base, [[0.5, 1.07], [0.2, 1.12], [-0.2, 1.15], [-0.6, 1.15], [lerpf(-0.6, end, 0.6), 1.12], [end, 1.08]], 0.98, TAU - 0.98, 24, func(a: float, y: float) -> float: return 0.025 * sin(a * 11.0 + y * 20.0))
		var from := fur.p.size()
		_shells(fur, g, dye, [head, 1.0], 0.012, 5, false, 0.0, 0.25)
		for v in range(from, fur.p.size()):
			fur.uv2[v].x += 10.0

static func _wear_model(skel: Skeleton3D, base: Dictionary, style: String, dye: Color, tucked := false) -> void:
	var female: bool = base["female"]
	var key := style + str(female) + str(tucked)
	if not _meshes.has(key):
		var src: Node3D = load(UBC + style + ".gltf").instantiate()
		var mi: MeshInstance3D = src.find_children("*", "MeshInstance3D", true, false)[0]
		var placed := Transform3D.IDENTITY
		var n: Node = mi
		while n != src and n is Node3D:
			placed = (n as Node3D).transform * placed
			n = n.get_parent()
		var a := mi.mesh.surface_get_arrays(0)
		var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var inv := skel.get_bone_global_rest(skel.find_bone("Head")).affine_inverse()
		for i in p.size():
			var out_n := (placed.basis * nn[i]).normalized()
			var q := _head_warp(placed * p[i], base["eye"])
			if tucked:
				var center: Vector3 = base.hc
				var level: float = (q.y - center.y) / base.hr.y
				q = q.lerp(center, smoothstep(0.12, 0.72, level) * 0.38)
			if style == "Hair_Beard":
				q += Vector3(0, -0.004, 0.006) + out_n * 0.004
			p[i] = inv * q
			nn[i] = (inv.basis * out_n).normalized()
		a[Mesh.ARRAY_VERTEX] = p
		a[Mesh.ARRAY_NORMAL] = nn
		for extra in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV2]:
			a[extra] = null
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(0, mi.mesh.surface_get_material(0))
		_meshes[key] = out
		src.free()
	var mesh: ArrayMesh = _meshes[key]
	var mk := style + dye.to_html()
	if not _mats.has(mk):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/char_hair.gdshader")
		var sm := mesh.surface_get_material(0) as BaseMaterial3D
		m.set_shader_parameter("strands", sm.albedo_texture)
		m.set_shader_parameter("bump_map", sm.normal_texture)
		m.set_shader_parameter("dye", dye)
		_mats[mk] = m
	var part := MeshInstance3D.new()
	part.name = style
	part.mesh = mesh
	part.material_override = _mats[mk]
	_on_bone(skel, "Head", style + "At").add_child(part)

static func _on_bone(skel: Skeleton3D, bone: String, nm: String) -> BoneAttachment3D:
	var at := BoneAttachment3D.new()
	at.name = nm
	at.bone_name = bone
	skel.add_child(at)
	return at

const SHIELD_UP := Vector3(-0.9, 0, 0.8)

static func _lathe(rows: Array, seg := 18, flat := false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1 if flat else 0)
	for i in rows.size() - 1:
		for s in seg:
			var q := []
			for k in [[i, s], [i, s + 1], [i + 1, s + 1], [i + 1, s]]:
				var a := TAU * float(k[1]) / seg
				var row: Array = rows[k[0]]
				var squash: float = row[2] if row.size() > 2 else 1.0
				var offset: float = row[3] if row.size() > 3 else 0.0
				q.append([Vector3(offset + sin(a) * row[1], row[0], cos(a) * row[1] * squash), Vector2(float(k[1]) / seg * 4.0, row[0] * 4.0)])
			for tri in [[0, 2, 1], [0, 3, 2]]:
				for k in tri:
					st.set_uv(q[k][1])
					st.add_vertex(q[k][0])
	st.generate_normals()
	st.index()
	return st.commit()

# ---------------------------------------------------------------- weapons
static var _weapons := {}

## Weapon meshes point along +Y with the grip at the origin.
static func weapon(kind: String, look: Dictionary = {}) -> Node3D:
	var rank := int(look.get("weapon_rank", 1))
	var shape := str(look.get("weapon_shape", ""))
	var steel := mat(look.get("blade", Color("cfd6de")), "wood" if look.get("wood", false) else "blade")
	var wood := mat(look.get("hilt", Color("6b4a2c")), "wood")
	var gold := mat(look.get("hilt", look.get("trim", Color("8c7544"))), "gold")
	var n := Node3D.new()
	n.name = "Weapon"
	var part := func(mesh: Mesh, m: Material, at: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = m
		mi.position = at
		mi.rotation = rot
		n.add_child(mi)
		return mi
	var rod := func(r: float, h: float) -> CylinderMesh:
		var c := CylinderMesh.new()
		c.top_radius = r
		c.bottom_radius = r
		c.height = h
		c.radial_segments = 10
		c.rings = 1
		return c
	var box := func(s: Vector3) -> BoxMesh:
		var b := BoxMesh.new()
		b.size = s
		return b
	var blade := func(length: float, width: float) -> ArrayMesh:
		return _lathe([[0.0, width, 0.18], [length * 0.82, width * 0.8, 0.16], [length, 0.0, 0.1]], 4, true)
	match kind:
		"sword", "greatsword", "dagger":
			var l: float = {"sword": 0.72, "greatsword": 1.0, "dagger": 0.34}[kind]
			var w: float = {"sword": 0.05, "greatsword": 0.065, "dagger": 0.04}[kind]
			l *= 0.88 + 0.07 * rank
			w *= 0.85 + 0.09 * rank
			if rank >= 3:
				for side in [-1, 1]:
					part.call(blade.call(w * 2.2, w * 0.42), gold, Vector3(side * w, 0.1, 0), Vector3(0, PI * 0.25, -side * 0.64))
			if rank == 5:
				part.call(box.call(Vector3(0.014, l * 0.76, 0.022)), mat(Color("ffb537"), "glow"), Vector3(0, 0.11 + l * 0.39, 0))
			part.call(rod.call(0.018, 0.17), wood, Vector3(0, 0.0, 0))
			part.call(box.call(Vector3(w * 4.2, 0.03, 0.035)), gold, Vector3(0, 0.1, 0))
			if shape == "windSabre":
				# Offset successive diamond sections to sweep the tip back.
				part.call(_lathe([[0, w, 0.22], [l * 0.42, w, 0.22, 0.02], [l * 0.74, w * 1.2, 0.2, 0.01], [l * 0.9, w, 0.18, -0.03], [l, 0, 0.1, -0.14]], 4, true), steel, Vector3(0, 0.11, 0))
				var edge := mat(Color("ccffff"), "glow")
				part.call(_lathe([[0, 0.006, 0.5, w], [l * 0.42, 0.008, 0.5, w + 0.02], [l * 0.74, 0.009, 0.5, w * 1.2 + 0.01], [l * 0.9, 0.008, 0.5, w - 0.03], [l, 0, 0.1, -0.14]], 4, true), edge, Vector3(0, 0.11, 0))
				part.call(_lathe([[-0.1, 0.012, 1, 0], [-0.06, 0.015, 1, 0.072], [0.1, 0.015, 1, 0.1]], 6), gold, Vector3.ZERO)
			elif shape == "ravenKnife":
				part.call(_lathe([[0, w, 0.32], [l * 0.37, w * 1.7, 0.2, -0.04], [l * 0.72, w, 0.22, -0.03], [l, 0, 0.1, 0.07]], 4, true), steel, Vector3(0, 0.11, 0))
				part.call(blade.call(0.15, 0.036), gold, Vector3(-0.06, 0.1, 0), Vector3(0, 0, 0.61))
			else:
				part.call(blade.call(l, w), steel, Vector3(0, 0.11, 0), Vector3(0, PI * 0.25, 0))
			var pm := SphereMesh.new()
			pm.radius = 0.03
			pm.height = 0.06
			part.call(pm, gold, Vector3(0, -0.1, 0))
		"axe":
			part.call(rod.call(0.02, 0.85), wood, Vector3(0, 0.26, 0))
			part.call(_axe_head(), steel, Vector3(0, 0.6, 0)).scale *= 0.8 + 0.16 * rank
			if shape == "breakerAxe":
				part.call(_lathe([[0, 0.055, 0.48], [0.09, 0.045, 0.45, -0.025], [0.19, 0, 0.5, -0.1]], 4, true), steel, Vector3(0, 0.6, 0), Vector3(0, 0, PI * 0.5))
				part.call(rod.call(0.049, 0.15), gold, Vector3(0, 0.6, 0))
			if rank == 3:
				part.call(_axe_head(), steel, Vector3(0, 0.6, 0), Vector3(0, PI, 0))
		"halberd":
			part.call(rod.call(0.022, 1.65), wood, Vector3(0, 0.32, 0))
			part.call(_axe_head(), steel, Vector3(0, 0.98, 0))
			part.call(blade.call(0.16, 0.035), steel, Vector3(-0.02, 0.98, 0), Vector3(0, 0, PI * 0.5 + 0.25))
			part.call(blade.call(0.3, 0.035), steel, Vector3(0, 1.12, 0), Vector3(0, PI * 0.25, 0))
			part.call(rod.call(0.032, 0.14), gold, Vector3(0, 0.98, 0))
			if shape == "sentinelPike":
				part.call(blade.call(0.23, 0.038), gold, Vector3(-0.055, 1.00, 0), Vector3(0, 0, 0.38))
		"lance", "spear":
			var l2 := 1.75 if kind == "lance" else 1.5
			part.call(rod.call(0.018, l2), wood, Vector3(0, l2 * 0.5 - 0.5, 0))
			part.call(blade.call(0.22 + 0.05 * rank, 0.035 + 0.009 * rank), steel, Vector3(0, l2 - 0.5, 0), Vector3(0, PI * 0.25, 0))
			if rank >= 2:
				part.call(rod.call(0.04, 0.11), gold, Vector3(0, l2 - 0.53, 0))
			if shape == "sentinelPike":
				for side in [-1, 1]:
					part.call(_lathe([[0, 0.028, 0.8], [0.08, 0.033, 0.47, side * 0.09], [0.24, 0, 0.4, side * 0.11]], 4, true), steel, Vector3(0, l2 - 0.55, 0))
			if kind == "lance" and look.has("cape"):
				var flag := _dye(look["cape"], "cloth")
				flag.a = 1.0
				part.call(_pennant(), mat(flag, "cloth"), Vector3(0.018, l2 - 0.6, 0))
		"staff":
			part.call(rod.call(0.018, 1.25), wood, Vector3(0, 0.3, 0))
			var orb := SphereMesh.new()
			orb.radius = 0.045 + 0.021 * rank
			orb.height = orb.radius * 2.0
			if shape == "moonStaff":
				orb.radius = 0.052
				orb.height = 0.12
				for side in [-1, 1]:
					part.call(_lathe([[0, 0.045, 0.8], [0.055, 0.043, 0.8, 0.09 * side], [0.14, 0.03, 0.85, 0.133 * side], [0.21, 0.02, 0.8, 0.115 * side], [0.27, 0, 0.8, 0.06 * side]], 6), gold, Vector3(0, 0.86, 0))
			elif rank == 2:
				orb.radial_segments = 5
				orb.rings = 1
				orb.height *= 1.6
			elif rank == 3:
				var halo := TorusMesh.new()
				halo.inner_radius = 0.14
				halo.outer_radius = 0.17
				part.call(halo, gold, Vector3(0, 0.98, 0), Vector3(PI * 0.5, 0, 0))
			part.call(orb, mat(look.get("glow", Color("7fd8ff")), "glow"), Vector3(0, 0.98, 0))
			part.call(_lathe([[0.86, 0.02], [0.9, 0.075], [0.95, 0.08]], 8), gold, Vector3.ZERO)
		"mace":
			part.call(rod.call(0.02, 0.6), wood, Vector3(0, 0.2, 0))
			var ball := SphereMesh.new()
			ball.radius = 0.085
			ball.height = 0.17
			ball.radial_segments = 8
			ball.rings = 4
			part.call(ball, steel, Vector3(0, 0.52, 0))
			if shape == "sunMace":
				part.call(box.call(Vector3(0.32, 0.095, 0.1)), steel, Vector3(0, 0.52, 0))
				for side in [-1, 1]:
					part.call(box.call(Vector3(0.065, 0.15, 0.14)), gold, Vector3(side * 0.15, 0.52, 0))
				part.call(blade.call(0.165, 0.055), steel, Vector3(0, 0.52, 0))
			elif rank > 1:
				for i in 6:
					var spin := TAU * i / 6.0
					part.call(blade.call(0.13 if rank == 2 else 0.17, 0.04), steel, Vector3(0, 0.52, 0), Vector3(0, 0, spin))
		"bow", "crossbow":
			var bow := _bow(BOW_HALF * (0.86 + rank * 0.09)) if kind == "bow" else _bow(0.27, 0.2, 0.03, 0.026)
			if look.has("blade"):
				bow.material_override = mat(look.blade, "wood")
			n.add_child(bow)
			if shape == "falconBow":
				for side in [-1, 1]:
					var base := Vector3(-0.04, side * 0.23, 0) if kind == "bow" else Vector3(0.18, side * 0.12, 0.03)
					for wing in 2:
						part.call(blade.call(0.2 - wing * 0.045, 0.029), gold, base, Vector3(0, 0, (PI if side < 0 else 0.0) - side * (0.25 + wing * 0.5)))
			if kind == "bow":
				part.call(rod.call(0.031, 0.18), gold, Vector3.ZERO)
				return n
			# Stock and stirrup lie along X; +Z is up when it is levelled.
			part.call(box.call(Vector3(0.62, 0.05, 0.055)), wood, Vector3(-0.06, 0, 0.03))
			part.call(box.call(Vector3(0.16, 0.055, 0.10)), wood, Vector3(-0.36, 0, 0.015))
			part.call(box.call(Vector3(0.10, 0.075, 0.03)), steel, Vector3(0.20, 0, 0.03))
			part.call(box.call(Vector3(0.07, 0.03, 0.03)), gold, Vector3(-0.13, 0, 0.065))
	return n

static func _pennant() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in 2:
		st.set_smooth_group(face)
		for i in 5:
			var q := []
			for k in [[i, 1.0], [i + 1, 1.0], [i + 1, -1.0], [i, -1.0]]:
				var t: float = k[0] / 5.0
				q.append(Vector3(t * 0.3, k[1] * 0.075 * (1.0 - t) - 0.05 * t * t, 0.015 * sin(t * 7.0)))
			for k in ([0, 1, 2, 0, 2, 3] if face == 0 else [0, 2, 1, 0, 3, 2]):
				st.set_uv(Vector2(q[k].x, q[k].y))
				st.add_vertex(q[k])
	st.generate_normals()
	st.generate_tangents()
	st.index()
	return st.commit()

## A bearded blade: a thick eye at the haft, drawn out to a curved bright edge.
static func _axe_head() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := func(u: float, v: float, face: float) -> Vector3:
		var half := lerpf(0.05, 0.165, pow(u, 1.7))
		var x := lerpf(-0.035, 0.22, u) - 0.05 * u * v * v
		var thick := lerpf(0.032, 0.012, minf(u * 1.5, 1.0)) * (1.0 - smoothstep(0.82, 1.0, u))
		return Vector3(x, v * half - 0.035 * u * u, face * thick)
	for face in [1.0, -1.0]:
		st.set_smooth_group(0 if face > 0.0 else 1)
		for i in 6:
			for j in 6:
				var q := []
				for k in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
					q.append(at.call(k[0] / 6.0, k[1] / 3.0 - 1.0, face))
				for v in ([q[0], q[2], q[1], q[0], q[3], q[2]] if face > 0.0 else [q[0], q[1], q[2], q[0], q[2], q[3]]):
					st.set_uv(Vector2(v.x, v.y) * 3.0)
					st.add_vertex(v)
	st.set_smooth_group(-1)
	for v in [-1.0, 1.0]:
		for i in 6:
			var q := [at.call(i / 6.0, v, -1.0), at.call(i / 6.0, v, 1.0), at.call((i + 1) / 6.0, v, 1.0), at.call((i + 1) / 6.0, v, -1.0)]
			for k in ([0, 1, 2, 0, 2, 3] if v > 0.0 else [0, 2, 1, 0, 3, 2]):
				st.set_uv(Vector2.ZERO)
				st.add_vertex(q[k])
	st.generate_normals()
	st.index()
	return st.commit()

const BOW_HALF := 0.48
const BOW_BACK := -0.15
const BOW_DRAW := 0.24

## A stave along Y with its string on the -X side. Crossbows are short and sit forward on the stock.
static func _bow(half := BOW_HALF, forward := 0.0, up := 0.0, thick := 0.021) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 16
	var ring := 7
	var cross := half < 0.4
	var back := -0.1 if cross else BOW_BACK
	var pts := []
	for i in seg + 1:
		var t := float(i) / seg * 2.0 - 1.0
		# The tips curl forward again on a hunting bow.
		var x := back * t * t if cross else back * (1.25 * t * t - 0.25 * pow(absf(t), 5.0))
		pts.append([Vector3(forward + x, t * half, up), thick * (1.0 - 0.5 * absf(t)) * (1.35 if absf(t) < 0.14 and not cross else 1.0)])
	for i in seg:
		for j in ring:
			var q := []
			for k in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
				var a := TAU * float(k[1]) / ring
				var c: Vector3 = pts[k[0]][0]
				var rr: float = pts[k[0]][1]
				q.append(c + Vector3(cos(a) * rr * 0.75, 0, sin(a) * rr))
			for tri in [[0, 1, 2], [0, 2, 3]]:
				for k in tri:
					st.set_uv(Vector2.ZERO)
					st.add_vertex(q[k])
	st.index()
	st.generate_normals()
	var bow := MeshInstance3D.new()
	bow.name = "Bow"
	bow.mesh = st.commit()
	bow.material_override = mat(Color("7d838b"), "plate") if cross else mat(Color("6b4526"), "wood")
	bow.set_meta("tip", Vector3(forward + back, half, up))
	bow.set_meta("bolt", cross)
	for nm in ["StrA", "StrB", "Arrow"]:
		var p := MeshInstance3D.new()
		p.name = nm
		var c := CylinderMesh.new()
		c.radial_segments = 5
		c.rings = 1
		if nm == "Arrow":
			c.top_radius = 0.009
			c.bottom_radius = 0.009
			c.height = 0.3 if cross else 0.56
			p.material_override = mat(Color("c9b88e"), "wood")
			p.visible = false
			var tip := MeshInstance3D.new()
			tip.mesh = _lathe([[0.0, 0.02, 0.4], [0.07, 0.0, 0.4]], 4, true)
			tip.material_override = mat(Color("cfd6de"), "plate")
			tip.position.y = c.height * 0.5
			p.add_child(tip)
			for a in 3:
				var vane := MeshInstance3D.new()
				var vm := BoxMesh.new()
				vm.size = Vector3(0.05, 0.09, 0.003)
				vane.mesh = vm
				vane.material_override = mat(Color("d8d2c4"), "cloth")
				vane.position.y = -c.height * 0.5 + 0.06
				vane.rotation.y = TAU * a / 3.0
				p.add_child(vane)
		else:
			c.top_radius = 0.0035
			c.bottom_radius = 0.0035
			c.height = 1.0
			p.material_override = mat(Color("d8d0ba"), "cloth")
		p.mesh = c
		bow.add_child(p)
	string(bow, 0.0)
	return bow

## Bend the string to its nock `pull` (0..1) of the way back, and show the arrow on it.
static func string(bow: MeshInstance3D, pull: float) -> void:
	var tip: Vector3 = bow.get_meta("tip")
	var bolt: bool = bow.get_meta("bolt")
	var nock := Vector3(tip.x - (0.12 if bolt else BOW_DRAW) * pull, 0, tip.z + (0.03 if bolt else 0.0))
	for side in 2:
		var part := bow.get_child(side) as MeshInstance3D
		var end := Vector3(tip.x, tip.y * (1 - side * 2), tip.z)
		var run := nock - end
		var y := run.normalized()
		var x := y.cross(Vector3.BACK).normalized()
		part.transform = Transform3D(Basis(x, y * run.length(), x.cross(y)), (nock + end) * 0.5)
	var arrow := bow.get_child(2) as MeshInstance3D
	arrow.visible = pull > 0.03
	arrow.transform = Transform3D(Basis(Vector3.DOWN, Vector3.RIGHT, Vector3.BACK), nock + Vector3(0.15 if bolt else 0.28, 0, 0))

static func hold(skel: Skeleton3D, kind: String, look: Dictionary = {}) -> void:
	var left := kind in ["bow", "crossbow"]
	var at := _on_bone(skel, "hand_l" if left else "hand_r", "WepL" if left else "WepR")
	var w := weapon(kind, look)
	at.add_child(w)
	w.transform = Transform3D(HOLD_BASIS, PALM_L if left else PALM_R)
	# The hand is drawn larger; keep the weapon its true size.
	w.scale = Vector3.ONE / HAND * (1.0 if left else HEFT)
	if left:
		var pose := BowPose.new()
		pose.name = "BowPose"
		pose.player = skel.owner.find_child("AnimationPlayer", true, false) if skel.owner else null
		skel.add_child(pose)
