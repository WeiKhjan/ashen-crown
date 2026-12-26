class_name Armory
extends Backdrop
## A level turntable with soft light on the face and a cold edge on metal.
## Shares the same rig, idle clips and contact shadow as story scenes.

func build() -> void:
	cam = Camera3D.new()
	cam.fov = 34.0
	add_child(cam)
	cam.current = true
	focus = Vector3(0, 0.94, 0)
	height = 1.04
	sway = 0.018
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("7894bd")
	sky.sky_horizon_color = Color("ffe9d5")
	sky.ground_horizon_color = Color("acb4c3")
	sky.ground_bottom_color = Color("1a1422")
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d0d8f5")
	env.ambient_light_energy = 0.53
	cam.environment = env
	_light(Vector3(-31, -32, 0), Color("ffe4c8"), 1.35)
	_light(Vector3(-20, 142, 0), Color("88cdff"), 2.4)
	var cloth := QuadMesh.new()
	cloth.size = Vector2(18, 18)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/armory.gdshader")
	_mesh(cloth, mat, Vector3(-0.18, 0.99, -1.6))
	# Concentric bevels and a gilt inlay, all below the character's feet.
	_disc(1.19, 1.26, -0.31, 0.11, Color("26394c"))
	_disc(1.12, 1.19, -0.20, 0.16, Color("162134"))
	_disc(1.18, 1.16, -0.04, 0.023, Color("d79b4a"))
	_disc(1.16, 1.18, -0.017, 0.017, Color("40526a"))
	_disc(1.055, 1.055, 0, 0.003, Color("cb994e"))
	_disc(1.025, 1.025, 0.003, 0.003, Color("324961"))
	_place()

func _light(angles: Vector3, tint: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angles
	light.light_color = tint
	light.light_energy = energy
	light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(light)

func _disc(top: float, bottom: float, y: float, depth: float, tint: Color) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = 64
	cylinder.top_radius = top * 0.83
	cylinder.bottom_radius = bottom * 0.83
	cylinder.height = depth
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.68
	mat.metallic = 0.42
	_mesh(cylinder, mat, Vector3.UP * (y + depth * 0.5))

func _mesh(mesh: Mesh, mat: Material, at: Vector3) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = at
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
