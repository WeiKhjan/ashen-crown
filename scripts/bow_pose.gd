class_name BowPose
extends SkeletonModifier3D
## Poses the archer over the planted stance: the trunk turns side-on, the bow arm goes out
## to the mark, the string hand draws back to the jaw, then lets go at the clip's impact.
## A crossbow is levelled at the chest instead, its bolt loosed at the same moment.

var player: AnimationPlayer
var _aim := 0.0
var _left := Vector3i(-1, -1, -1)
var _right: Vector3i
var _spine: Array[int] = []
var _head: Array[int] = []
var _bow: MeshInstance3D

func _arm(sk: Skeleton3D, s: String) -> Vector3i:
	return Vector3i(sk.find_bone("upperarm" + s), sk.find_bone("lowerarm" + s), sk.find_bone("hand" + s))

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or player == null:
		return
	if _left.x < 0:
		_left = _arm(sk, "_l")
		_right = _arm(sk, "_r")
		_spine = [sk.find_bone("spine_01"), sk.find_bone("spine_02"), sk.find_bone("spine_03")]
		_head = [sk.find_bone("neck_01"), sk.find_bone("Head")]
		_bow = sk.get_node_or_null("WepL/Weapon/Bow")
	if _bow == null:
		return
	var bolt: bool = _bow.get_meta("bolt")
	var on := false
	var pull := 0.0
	var follow := 0.0
	if player.current_animation == "Bow_Draw" and player.is_playing():
		var t := player.current_animation_position
		var at: float = Chibi.IMPACT["Bow_Draw"]
		on = t < at + 0.3
		if t >= at:
			follow = 1.0 - smoothstep(at + 0.06, at + 0.3, t)
		pull = smoothstep(0.1, at * 0.85, t) if t < at else 0.0
		if player.speed_scale == 0.0:
			_aim = 1.0
	_aim = move_toward(_aim, 1.0 if on else 0.0, (9.0 if on else 6.0) * get_process_delta_time())
	Chibi.string(_bow, (1.0 if on and pull > 0.0 else 0.0) if bolt else (pull if _aim > 0.5 else 0.0))
	if _aim <= 0.0:
		return
	var w := smoothstep(0.0, 1.0, _aim)
	# Side-on for the bow, a quarter turn for the crossbow; the head stays on the mark.
	var yaw := (-0.45 if bolt else -0.95) * w
	for id in _spine:
		_yaw(sk, id, yaw / 3.0, w)
	_face(sk, w)
	var ls := sk.get_bone_global_pose(_left.x).origin
	var rs := sk.get_bone_global_pose(_right.x).origin
	var fore := Vector3.BACK
	var y := (ls.y + rs.y) * 0.5
	if bolt:
		# Palm up under the stock, the other hand on the tiller.
		var grip := _hand(fore, Vector3(1.0, 0.12, 0.0))
		var palm := Vector3(-0.02, y + 0.02, ls.z + 0.27)
		_reach(sk, _left, palm - grip * Chibi.PALM_L * Chibi.HAND, grip, Vector3(0.6, -0.9, 0.0), w)
		var hold := _hand(Vector3(0.25, 0.25, 1.0).normalized(), Vector3(0.25, 1.0, -0.25))
		_reach(sk, _right, palm + Vector3(-0.01, -0.01, -0.27) - hold * Chibi.PALM_R * Chibi.HAND, hold, Vector3(-0.9, -0.25, -0.3), w)
		return
	var grip := _hand(fore, Vector3(0.18, 0.98, 0.0))
	var palm := Vector3(0.03, y + 0.03, ls.z + 0.40)
	_reach(sk, _left, palm - grip * Chibi.PALM_L * Chibi.HAND, grip, Vector3(0.9, -0.5, 0.0), w)
	var nock := palm + fore * (Chibi.BOW_BACK - Chibi.BOW_DRAW * maxf(pull, follow))
	var draw := _hand(Vector3(0.45, 0.0, 0.9).normalized(), Vector3.UP)
	_reach(sk, _right, nock - draw * Vector3(-0.02, 0.105, 0.0) * Chibi.HAND, draw, Vector3(-0.8, 0.45, -0.4), w)

## A hand reaching along `fore` with its thumb side to `up`.
func _hand(fore: Vector3, up: Vector3) -> Basis:
	var z := up.slide(fore).normalized()
	return Basis(fore.cross(z), fore, z)

func _yaw(sk: Skeleton3D, id: int, angle: float, w: float) -> void:
	var rot := sk.get_bone_global_pose(id).basis.orthonormalized()
	# Stand up out of the crouch while turning.
	var lean := Quaternion(rot.y, rot.y.lerp(Vector3.UP, 0.5 * w).normalized())
	_turn(sk, id, Basis(Vector3.UP, angle) * Basis(lean) * rot)

func _face(sk: Skeleton3D, w: float) -> void:
	for id in _head:
		var rot := sk.get_bone_global_pose(id).basis.orthonormalized()
		var want := sk.get_bone_global_rest(id).basis.orthonormalized()
		_turn(sk, id, rot.slerp(want, w))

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
