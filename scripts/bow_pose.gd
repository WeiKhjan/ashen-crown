class_name BowPose
extends SkeletonModifier3D
## Poses the archer's arms over the planted stance: the bow hand goes out to the
## mark, the string hand draws back to the jaw, then lets go at the clip's impact.

var player: AnimationPlayer
var _aim := 0.0
var _left: Vector3i
var _right: Vector3i
var _bow: MeshInstance3D

func _arm(sk: Skeleton3D, s: String) -> Vector3i:
	return Vector3i(sk.find_bone("upperarm" + s), sk.find_bone("lowerarm" + s), sk.find_bone("hand" + s))

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or player == null:
		return
	if _left == Vector3i.ZERO:
		_left = _arm(sk, "_l")
		_right = _arm(sk, "_r")
		_bow = sk.get_node_or_null("WepL/Weapon/Bow")
	var clip := player.current_animation
	var on := false
	var pull := 0.0
	var follow := 0.0
	if clip == "Bow_Draw" and player.is_playing():
		var t := player.current_animation_position
		var at: float = Chibi.IMPACT["Bow_Draw"]
		on = t < at + 0.3
		if t >= at:
			follow = 1.0 - smoothstep(at + 0.06, at + 0.3, t)
		pull = smoothstep(0.1, at * 0.85, t) if t < at else 0.0
	_aim = move_toward(_aim, 1.0 if on else 0.0, (9.0 if on else 6.0) * get_process_delta_time())
	if _bow:
		Chibi.string(_bow, pull if _aim > 0.5 else 0.0)
	if _aim <= 0.0:
		return
	var w := smoothstep(0.0, 1.0, _aim)
	var chest := sk.get_bone_global_pose(_left.x).origin.lerp(sk.get_bone_global_pose(_right.x).origin, 0.5)
	var up := Vector3(0.3, 0.95, 0.0).normalized()
	var fore := Vector3.BACK
	var grip := Basis(fore.cross(up).normalized(), fore, fore.cross(up).normalized().cross(fore) * -1.0)
	grip = Basis(up.cross(fore).normalized() * -1.0, fore, up).orthonormalized()
	var palm := chest + Vector3(0.1, 0.0, 0.34)
	_reach(sk, _left, palm - grip * Chibi.PALM_L, grip, Vector3(0.7, -0.7, -0.1), w)
	var nock := palm + fore * (Chibi.BOW_BACK - Chibi.BOW_DRAW * maxf(pull, follow)) / Chibi.HAND
	var draw := Basis(fore.cross(Vector3.UP).normalized(), fore, Vector3.UP)
	_reach(sk, _right, nock - draw * Chibi.PALM_R, draw, Vector3(-0.75, 0.25, -0.6), w)

func _turn(sk: Skeleton3D, id: int, rot: Basis) -> void:
	var t := sk.get_bone_global_pose(id)
	var s := t.basis.get_scale()
	t.basis = rot.orthonormalized().scaled_local(s)
	sk.set_bone_global_pose(id, t)

## Two-bone reach: put the wrist at `at` with the hand turned to `basis`.
func _reach(sk: Skeleton3D, ids: Vector3i, at: Vector3, basis: Basis, bend_to: Vector3, blend: float) -> void:
	var upper := sk.get_bone_global_pose(ids.x)
	var elbow := sk.get_bone_global_pose(ids.y)
	var wrist := sk.get_bone_global_pose(ids.z)
	var delta := at - upper.origin
	var a := upper.origin.distance_to(elbow.origin)
	var b := elbow.origin.distance_to(wrist.origin)
	var dist := clampf(delta.length(), absf(a - b) + 0.001, a + b - 0.001)
	var dir := delta.normalized()
	var along := (a * a + dist * dist - b * b) / (2.0 * dist)
	var bend := bend_to.slide(dir).normalized()
	var to_elbow := dir * along + bend * sqrt(maxf(0.0, a * a - along * along))
	var top := Quaternion((elbow.origin - upper.origin).normalized(), to_elbow.normalized())
	var low := Quaternion((wrist.origin - elbow.origin).normalized(), (dir * dist - to_elbow).normalized())
	var ur := upper.basis.orthonormalized()
	_turn(sk, ids.x, ur.slerp(Basis(top) * ur, blend))
	var er := sk.get_bone_global_pose(ids.y).basis.orthonormalized()
	_turn(sk, ids.y, er.slerp(Basis(low) * elbow.basis.orthonormalized(), blend))
	var wr := sk.get_bone_global_pose(ids.z).basis.orthonormalized()
	_turn(sk, ids.z, wr.slerp(basis.orthonormalized(), blend))
