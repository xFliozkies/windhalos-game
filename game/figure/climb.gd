extends RefCounted
# The figure climbs up to the seat on the dragon, or down again (dragon/ride.gd): where hips, feet and hands are at every moment was worked out on the dragon itself (../tools/dragon/climb.py, dragon/climb.bin).
# Places are in the space of the dragon while it makes itself small, metres. Who climbs looks to -z there. arms.gd asks for the pose, and moves the arms itself.
const Gestures := preload("gestures.gd")
const LOOKS := 0.35  # radians: up to where one climbs, or down to where one jumps
static var about := {}
static var _rows := {}  # climb_up, climb_down: the body, the same numbers for each moment
var much := 0.0  # 1: hips and legs climb
var arms := 0.0  # 1: and so do the arms
var hold := Transform3D.IDENTITY  # from that space to the space of the skeleton
var hips := Vector3.ZERO
var turn := Vector3.ZERO  # radians: to the left, forward, over to the right
var back := Vector3.ZERO  # to the right, forward, over to the right
var feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  # the ankles, left and right
var toes: Array[Vector3] = [Vector3.FORWARD, Vector3.FORWARD]
var splay := Vector2.ZERO
var sits := 0.0
var looks := 0.0


static func learn() -> void:
	if not about.is_empty():
		return
	about = JSON.parse_string(FileAccess.get_file_as_string("res://dragon/climb.json"))
	var all := FileAccess.get_file_as_bytes("res://dragon/climb.bin").to_float32_array()
	var two := 2 * Gestures.ROW
	var wide: int = int(about.columns)
	var at := 0
	for n: String in ["up", "down"]:
		var many := int(about[n])
		var hands := all.slice(at, at + many * two)
		at += many * two
		_rows["climb_" + n] = all.slice(at, at + many * wide)
		at += many * wide
		Gestures.works["climb_" + n] = hands
		var other := PackedFloat32Array()  # from the other side everything is as in a mirror: the hands change places
		for i in many:
			other.append_array(hands.slice(i * two + Gestures.ROW, i * two + two))
			other.append_array(hands.slice(i * two, i * two + Gestures.ROW))
		Gestures.works["climb_" + n + "_"] = other


static func lasts(way: int) -> float:
	return (about.up if way > 0 else about.down) / float(about.rate) - 1.0 / float(about.rate)


func moment(way: int, x: float, side: int) -> void:  # x seconds after the first grip. side: -1 from the right of the dragon
	var r: PackedFloat32Array = _rows["climb_up" if way > 0 else "climb_down"]
	var wide := int(about.columns)
	@warning_ignore("integer_division")
	var many := r.size() / wide
	var at := clampf(x * float(about.rate), 0.0, many - 1.001)
	var o := int(at) * wide
	var u := at - int(at)
	var three := func(k: int) -> Vector3:
		return Vector3(r[o + k], r[o + k + 1], r[o + k + 2]).lerp(Vector3(r[o + wide + k], r[o + wide + k + 1], r[o + wide + k + 2]), u)
	hips = three.call(0)
	turn = three.call(3)
	back = three.call(6)
	feet = [three.call(9), three.call(15)]
	toes = [three.call(12), three.call(18)]
	sits = lerpf(r[o + 21], r[o + wide + 21], u)
	splay = Vector2(r[o + 22], r[o + 23]).lerp(Vector2(r[o + wide + 22], r[o + wide + 23]), u)
	if side < 0:
		var m := Vector3(-1, 1, 1)
		hips *= m
		turn *= Vector3(-1, 1, -1)
		back *= Vector3(-1, 1, -1)
		feet = [feet[1] * m, feet[0] * m]
		toes = [toes[1] * m, toes[0] * m]
		splay = Vector2(splay.y, splay.x)


func pose(s: Skeleton3D, a: SkeletonModifier3D) -> void:  # before the arms are moved
	var space := hold.basis.orthonormalized()
	var body := space * Basis.from_euler(Vector3(-turn.y, turn.x, -turn.z))
	var round_ := Basis(Vector3.UP, PI)  # the figure looks to +z, a movement to -z
	var hung := {}
	var stole := {}
	var thighs := {}
	var stood := {}
	for side: String in ["Left", "Right"]:
		stood[side] = s.get_bone_global_pose(a._bone(s, side + "Foot"))
		thighs[side] = s.get_bone_global_pose(a._bone(s, side + "UpperLeg")).basis.get_rotation_quaternion()
		for c: String in a.COATS:
			var n: String = side + "Coat" + c + "1"
			hung[n] = s.get_bone_global_pose(a._bone(s, n)).basis.get_rotation_quaternion()
	for n: String in a._stole.bones:
		stole[n] = s.get_bone_global_pose(a._bone(s, n)).orthonormalized()
	var i: int = a._bone(s, "Hips")
	var above := s.get_bone_global_pose(s.get_bone_parent(i)).affine_inverse()
	s.set_bone_pose_position(i, s.get_bone_pose_position(i).lerp(above * (hold * hips), much))
	a._bend(s, "Hips", _part(body * round_, much))
	var c := body * Basis.from_euler(Vector3(-back.y, -back.x, -back.z)) * body.transposed()
	for n: String in ["Spine", "Chest", "UpperChest"]:
		a._bend(s, n, _part(c, much / 3.0))
	var up := body * Basis(Vector3.RIGHT, looks + (back.y + turn.y) * 0.5) * body.transposed()
	for n: String in ["Neck", "Head"]:
		a._bend(s, n, _part(up, much * 0.5))
	for k in 2:
		var side: String = ["Left", "Right"][k]
		var m := -1.0 if k == 0 else 1.0
		var foot: Transform3D = stood[side]
		a._leg(s, side, foot.origin.lerp(hold * feet[k], much), body * Vector3(m * (0.30 + splay[k]), 0.1, -1.0).normalized())
		var f: int = a._bone(s, side + "Foot")
		var points := Basis.looking_at(space * toes[k], space.y, true).get_rotation_quaternion()
		points = foot.basis.get_rotation_quaternion().slerp(points * s.get_bone_global_rest(f).basis.get_rotation_quaternion(), much)
		s.set_bone_pose_rotation(f, s.get_bone_global_pose(s.get_bone_parent(f)).basis.get_rotation_quaternion().inverse() * points)
		var was: Quaternion = thighs[side]
		var swung := s.get_bone_global_pose(a._bone(s, side + "UpperLeg")).basis.get_rotation_quaternion() * was.inverse()
		var over := s.get_bone_global_pose(i).basis.get_rotation_quaternion().inverse()
		for d: String in a.COATS:
			var n: String = side + "Coat" + d + "1"
			var q: Quaternion = hung[n]
			s.set_bone_pose_rotation(a._bone(s, n), over * Quaternion.IDENTITY.slerp(swung, a.COATS[d]) * q)
	a._hang(s, stole)


func _part(b: Basis, share: float) -> Basis:
	return Basis(Quaternion.IDENTITY.slerp(b.orthonormalized().get_rotation_quaternion(), share))
