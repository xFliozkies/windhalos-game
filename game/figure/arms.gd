extends SkeletonModifier3D
# Runs after the movement and changes it: legs that go another way than the eyes look, and arms that follow a gesture (gestures.gd).
const Gestures := preload("gestures.gd")
const TWIST := {"UpperArm": -0.8, "Hand": 0.75}  # share of the turn that the twist bones take away or take over, as in the workshop
var gestures: Gestures
var much := 0.0  # 0: the arms swing as the movement wants, 1: they follow the gesture
var eyes := Transform3D.IDENTITY  # where the gesture lies, in the space of the skeleton
var legs := 0.0  # radians: so far the legs are turned against the chest
static var _binds := {}
static var _laid := {}
var _n := {}


static func learn(skin: Skin, s: Skeleton3D) -> void:  # the pose the clothes were made in
	for i in skin.get_bind_count():
		var n := String(skin.get_bind_name(i))
		_binds[n if n != "" else s.get_bone_name(skin.get_bind_bone(i))] = skin.get_bind_pose(i).affine_inverse()
	for side: String in ["Left", "Right"]:
		_laid.merge(Gestures.laid(_binds, side), true)


static func binds() -> Dictionary:
	return _binds


static func laid() -> Dictionary:
	return _laid


func _bone(s: Skeleton3D, n: String) -> int:
	if not _n.has(n):
		_n[n] = s.find_bone(n)
	return _n[n]


func _process_modification_with_delta(_dt: float) -> void:
	var s := get_skeleton()
	if absf(legs) > 0.001:
		_turn(s, "Hips", legs)
		for n: String in ["Spine", "Chest", "UpperChest"]:
			_turn(s, n, -legs / 3.0)
	if much > 0.001 and gestures and not _laid.is_empty():
		for h in gestures.both:
			_arm(s, h, "Right" if h.s > 0.0 else "Left")


func _turn(s: Skeleton3D, n: String, a: float) -> void:  # about the upright, in the space of the skeleton
	var i := _bone(s, n)
	var up := s.get_bone_global_pose(s.get_bone_parent(i)).basis.orthonormalized()
	s.set_bone_pose_rotation(i, Quaternion((up.transposed() * Vector3.UP).normalized(), a) * s.get_bone_pose_rotation(i))


static func _axes(d: Vector3, a: Vector3) -> Basis:
	var y := d.normalized()
	var x := (a - y * a.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


func _arm(s: Skeleton3D, h: Gestures.Hand, side: String) -> void:
	var u := _bone(s, side + "UpperArm")
	var l := _bone(s, side + "LowerArm")
	var f := _bone(s, side + "Hand")
	var pu: Vector3 = _binds[side + "UpperArm"].origin
	var pl: Vector3 = _binds[side + "LowerArm"].origin
	var ph: Vector3 = _binds[side + "Hand"].origin
	var a := pu.distance_to(pl)
	var b := pl.distance_to(ph)
	var base := s.get_bone_global_pose(s.get_bone_parent(u))
	var from := base * s.get_bone_pose_position(u)
	var to := eyes * h.place - from
	var far := clampf(to.length(), absf(a - b) + 0.01, a + b - 0.004)
	var way := to.normalized()
	var out := eyes * h.elbow - from
	out = (out - way * out.dot(way)).normalized()
	var along := (a * a + far * far - b * b) / (2.0 * far)
	var elbow := way * along + out * sqrt(maxf(a * a - along * along, 0.0))
	var hinge := elbow.cross(way * far - elbow).normalized()
	var hinge0 := (pl - pu).cross(ph - pl).normalized()
	var g := base.basis.orthonormalized()
	var upper: Basis = _axes(elbow, hinge) * _axes(pl - pu, hinge0).transposed() * _binds[side + "UpperArm"].basis
	var lower: Basis = _axes(way * far - elbow, hinge) * _axes(ph - pl, hinge0).transposed() * _binds[side + "LowerArm"].basis
	var hand: Basis = eyes.basis * h.bones[1].basis * _laid[side + "Hand"] * _binds[side + "Hand"].basis
	_put(s, u, g, upper)
	_put(s, l, upper, lower)
	_put(s, f, lower, hand)
	_twist(s, side + "UpperArmTwist", u, TWIST.UpperArm)
	_twist(s, side + "LowerArmTwist", f, TWIST.Hand)
	for n: String in Gestures.NAMES:
		if n == "Hand":
			continue
		var k: int = Gestures.NAMES[n]
		var i := _bone(s, side + n)
		var p := String(s.get_bone_name(s.get_bone_parent(i)))
		var kp: int = Gestures.NAMES[p.trim_prefix(side)]
		var mine: Basis = h.bones[k].basis * _laid[side + n] * _binds[side + n].basis
		var above: Basis = h.bones[kp].basis * _laid[p] * _binds[p].basis
		_put(s, i, above, mine)


func _put(s: Skeleton3D, i: int, above: Basis, mine: Basis) -> void:
	var q := (above.orthonormalized().transposed() * mine.orthonormalized()).get_rotation_quaternion()
	s.set_bone_pose_rotation(i, s.get_bone_pose_rotation(i).slerp(q, much))


func _twist(s: Skeleton3D, n: String, of: int, share: float) -> void:
	var q := s.get_bone_rest(of).basis.get_rotation_quaternion().inverse() * s.get_bone_pose_rotation(of)
	var a := wrapf(2.0 * atan2(q.y, q.w), -PI, PI)
	var i := _bone(s, n)
	s.set_bone_pose_rotation(i, s.get_bone_rest(i).basis.get_rotation_quaternion() * Quaternion(Vector3.UP, a * share))
