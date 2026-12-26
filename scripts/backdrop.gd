class_name Backdrop
extends Node3D
## A little piece of the world behind the title, the camp and the story screens:
## a patch of land in some mood, a few figures standing on it, and a slow camera.

const MAPS := {
	"title": ["FFGGGGGGGFFF", "FGGGHHGGGGFF", "GGGGGRRGGGGF", "GGVGGRGGGVGG", "GGGGRRGGGGGG", "GGGGRGGGGGGG", "FGGGRGGGGGFF"],
	"camp": ["FFFGGGGFFF", "FGGGGGGGGF", "GGGGGGGGGG", "GGGGAGGGGG", "GGGGGGGGGG", "FGGGGGGGFF"],
	"hall": ["XXXXXXXXX", "XCCCKCCCX", "XCYCKCYCX", "XCCCKCCCX", "XCYCKCYCX", "XCCCKCCCX"],
}

var board: Board
var cam: Camera3D
var figures: Array = []
var focus := Vector3.ZERO
var radius := 9.0
var height := 3.2
var sway := 0.12
var _t := 0.0
var _lens: CameraAttributesPractical
var _framed_radius := -1.0

func setup(kind: String, mood: String) -> void:
	var f := Field.new()
	f.setup(MAPS[kind])
	board = Board.new()
	add_child(board)
	board.build(f, mood)
	cam = Camera3D.new()
	cam.fov = 34.0
	add_child(cam)
	cam.current = true
	# Keep haze off the subjects. Near and far planes follow the camera framing.
	if kind != "hall":
		board.env.fog_mode = Environment.FOG_MODE_DEPTH
		board.env.fog_density = 0.6
		board.env.fog_depth_curve = 0.82
		board.env.fog_sky_affect = 0.06
		if RenderingServer.get_current_rendering_method() == "forward_plus":
			_lens = CameraAttributesPractical.new()
			_lens.dof_blur_far_enabled = true
			_lens.dof_blur_far_transition = 7.5
			_lens.dof_blur_amount = 0.065
			cam.attributes = _lens
	focus = board.center() + Vector3(0, 1.0, 0)
	_place()

## Soft warm key for the cast on the non-tactical screens.
func fill_light(at: Vector3, energy: float, reach := 6.0) -> void:
	var key := OmniLight3D.new()
	key.position = at
	key.light_color = Color("ffdfae")
	key.light_energy = energy
	key.omni_range = reach
	add_child(key)

## Stand a figure at a world point (x, z), facing the camera. Returns it.
func add_figure(look: Dictionary, at: Vector2, yaw := 0.0, clip := "Idle") -> Node3D:
	var fig := Chibi.create(look)
	fig.scale *= 1.2
	fig.position = Vector3(at.x, board.height(at.x, at.y) if board else 0.0, at.y)
	fig.rotation.y = yaw
	add_child(fig)
	var shade := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.68, 1.21)
	shade.mesh = plane
	shade.position.y = 0.08
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/contact.gdshader")
	shade.material_override = mat
	fig.add_child(shade)
	var ap: AnimationPlayer = fig.find_child("AnimationPlayer", true, false)
	if clip == "Idle" and look.get("weapon", "") in ["sword", "greatsword"]:
		clip = "Sword_Idle"
	if ap and ap.has_animation(clip):
		ap.play(clip)
		ap.seek(randf() * 1.5)
	figures.append(fig)
	return fig

func clear_figures() -> void:
	for fig in figures:
		fig.queue_free()
	figures = []

func _place() -> void:
	if board and radius != _framed_radius and board.env.fog_mode == Environment.FOG_MODE_DEPTH:
		_framed_radius = radius
		board.env.fog_depth_begin = radius + 0.4
		board.env.fog_depth_end = radius + 16.0
		if _lens:
			_lens.dof_blur_far_distance = radius + 0.55
	var a := sin(_t * 0.25) * sway
	cam.look_at_from_position(focus + Vector3(sin(a) * radius, height, cos(a) * radius), focus)

func _process(delta: float) -> void:
	_t += delta
	_place()
