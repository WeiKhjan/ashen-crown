class_name TacCam
extends Node3D
## The tactical camera: looks down at a point on the field; drag to pan, wheel to zoom.

var cam: Camera3D
var target := Vector3.ZERO
var dist := 24.0
var yaw := 0.0
var pitch := deg_to_rad(50.0)
var bounds := Rect2(0, 0, 40, 30)
var _to := Vector3.ZERO
var _dist_to := 24.0
var _trauma := 0.0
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
	_to = Vector3(clampf(at.x, bounds.position.x, bounds.end.x), 0.0, clampf(at.z, bounds.position.y, bounds.end.y))
	if d > 0.0:
		_dist_to = d
	if instant:
		target = _to
		dist = _dist_to
		_apply()

func pan(screen_delta: Vector2) -> void:
	var k := dist * 0.0021
	var right := Basis(Vector3.UP, yaw) * Vector3.RIGHT
	var fwd := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	look(_to - right * screen_delta.x * k + fwd * screen_delta.y * k * 1.35)

func zoom(factor: float) -> void:
	_dist_to = clampf(_dist_to * factor, 11.0, 44.0)

func turn(quarter: int) -> void:
	yaw += quarter * PI * 0.5

func shake(amount: float) -> void:
	_trauma = minf(1.0, _trauma + amount)

func _process(delta: float) -> void:
	var k := 1.0 - exp(-slow * delta)
	target = target.lerp(_to, k)
	dist = lerpf(dist, _dist_to, k)
	_trauma = maxf(0.0, _trauma - delta * 1.8)
	_apply()

func _apply() -> void:
	var rot := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)
	var jolt := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _trauma * _trauma * 0.35
	cam.transform = Transform3D(rot, target + rot * (Vector3(0, 0, dist) + jolt))
