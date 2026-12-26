class_name TacCam
extends Node3D
## The tactical camera: looks down at a point on the field; drag to pan, wheel to zoom.

var cam: Camera3D
var target := Vector3.ZERO
var dist := 24.0
var yaw := 0.0
var _yaw_to := 0.0
var follow: Node3D
var pitch := deg_to_rad(50.0)
var bounds := Rect2(0, 0, 40, 30)
var _to := Vector3.ZERO
var _dist_to := 24.0
var _focus_pitch := deg_to_rad(50.0)
var _return_dist := 24.0
var _focus_yaw := 0.0
var _trauma := 0.0
var _kick := Vector3.ZERO
var slow := 6.0

func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 34.0
	cam.near = 0.5
	cam.far = 260.0
	add_child(cam)
	cam.current = true
	_apply()

func look(at: Vector3, d := -1.0, instant := false) -> void:
	_to = Vector3(clampf(at.x, bounds.position.x, bounds.end.x), at.y, clampf(at.z, bounds.position.y, bounds.end.y))
	if d > 0.0:
		_dist_to = d
	if instant:
		target = _to
		dist = _dist_to
		_apply()

func frame_action(a: Vector3, b: Vector3) -> void:
	_return_dist = _dist_to
	# If the two actors line up in the view, ease around to a three-quarter angle.
	# Keep the player's chosen map rotation independent of the temporary offset.
	var axis := (b - a).rotated(Vector3.UP, -_yaw_to)
	var side := -1.0 if axis.x * axis.z > 0.001 else 1.0
	_focus_yaw = side * maxf(0.0, deg_to_rad(30.0) - atan2(absf(axis.x), absf(axis.z))) if absf(axis.z) > 0.1 else 0.0
	var span := a.distance_to(b)
	_focus_pitch = deg_to_rad(lerpf(40.0, 50.0, smoothstep(2.0, 8.0, span)))
	look((a + b) * 0.5 + Vector3.UP * 1.1, clampf(8.2 + span * 1.38, 11.5, 24.0))

func frame_level(at: Vector3) -> void:
	_return_dist = _dist_to
	_focus_yaw = 0.32
	_focus_pitch = deg_to_rad(24.0)
	look(at + Vector3.UP * 1.28, 8.6)

func end_action() -> void:
	_focus_yaw = 0.0
	_focus_pitch = deg_to_rad(50.0)
	look(Vector3(target.x, 0, target.z), _return_dist)

func pan(screen_delta: Vector2) -> void:
	var k := dist * 0.0021
	var right := Basis(Vector3.UP, yaw) * Vector3.RIGHT
	var fwd := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	look(_to - right * screen_delta.x * k + fwd * screen_delta.y * k * 1.35)

func zoom(factor: float) -> void:
	_dist_to = clampf(_dist_to * factor, 11.0, 44.0)

func turn(quarter: int) -> void:
	_yaw_to += quarter * PI * 0.5

func shake(amount: float) -> void:
	_trauma = minf(1.0, _trauma + amount)

## Track the blow for an instant, then ease back independently of map rotation.
func impact(direction: Vector3, strength: float) -> void:
	var axis := direction.rotated(Vector3.UP, -yaw).normalized()
	_kick = Vector3(axis.x * 0.24, 0.07, -0.74) * strength
	shake(strength * 0.44)

func _process(delta: float) -> void:
	yaw = lerpf(yaw, _yaw_to + _focus_yaw, 1.0 - exp(-9.0 * delta))
	if is_instance_valid(follow):
		look(follow.position)
	var k := 1.0 - exp(-slow * delta)
	pitch = lerpf(pitch, _focus_pitch, k)
	target = target.lerp(_to, k)
	dist = lerpf(dist, _dist_to, k)
	_trauma = maxf(0.0, _trauma - delta * 1.8)
	_kick *= exp(-11.0 * delta)
	_apply()

func _apply() -> void:
	var rot := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)
	var jolt := Vector3.ZERO
	if _trauma > 0.0:
		jolt = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _trauma * _trauma * 0.35
	cam.transform = Transform3D(rot, target + rot * (Vector3(0, 0, dist) + jolt + _kick))
