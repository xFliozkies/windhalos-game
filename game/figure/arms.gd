extends SkeletonModifier3D
# Runs after the movement and changes it: legs that go another way than the eyes look, and arms that follow a gesture (gestures.gd).
const Gestures := preload("gestures.gd")
const BACK := 0.96  # so far a wrist bends back, as in gestures.gd
const TWIST := {"UpperArm": -0.8, "Hand": 0.75}  # share of the turn that the twist bones take away or take over, as in the workshop
var size := 0.88  # the hands before the eyes are drawn larger than life; on the figure they have the size that fits its body
const HANGS := [0.0, 0.05, 0.3, 0.85, 1.0, 1.0]  # of the pieces of the stole, from the shoulder down: so much of each hangs where it hung
const THIN := 0.9  # the forearm in the sleeve, so that no skin comes through
# Before the own eyes the hands lie far ahead, or they would fill the picture. A body that others see would have to stretch its arms for that and break its wrists: here they come nearer to the chest. In the space of the eyes, metres
var near := Vector3(0, 0.1, 0.13)
var bent := 0.7  # 0: the elbow lies where the gesture wants it, 1: straight behind the hand, as far as the arm allows
var wide := 0.5  # and so much to the side, so that the arm does not lie in the stole
var gestures: Gestures
var much := 0.0  # 0: the arms swing as the movement wants, 1: they follow the gesture
var eyes := Transform3D.IDENTITY  # where the gesture lies, in the space of the skeleton
var whole := false  # the right arm does not follow the eyes but the body: a tool swings (craft/held.gd, ../tools/craft/swing.py). Places are then metres from the middle of the feet
var aims := 0.0  # radians: so much higher or lower the stroke goes
var kneel := 0.0  # 0 one stands, 1 one kneels, and the head is where `eyes` is: hands that work on the ground (craft/held.gd)
var real := 0.0  # 1: the hands are exactly where they are before the own eyes, for they hold something that lies in the world
var grown := 1.0  # one metre of the world in the space of the skeleton
var _bob := Vector3.ZERO  # how far the chest is from where it is at rest, by the steps and the breath
var legs := 0.0  # radians: so far the legs are turned against the chest
static var _binds := {}
static var _laid := {}
var stole: MeshInstance3D  # its second shape "raised": the folds on the shoulder lie flat
static var _stole := {}  # how its front lies while the hands work
var _n := {}
var _back := 0.0
var _share := 1.0  # of the arm that is just being moved


static func learn(skin: Skin, s: Skeleton3D) -> void:  # the pose the clothes were made in
	for i in skin.get_bind_count():
		var n := String(skin.get_bind_name(i))
		_binds[n if n != "" else s.get_bone_name(skin.get_bind_bone(i))] = skin.get_bind_pose(i).affine_inverse()
	for side: String in ["Left", "Right"]:
		_laid.merge(Gestures.laid(_binds, side), true)
	_learn_stole()


static func _learn_stole() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://figure/stole.json"))
	var turns := func(a: Array) -> Array: return a.map(func(q: Array) -> Quaternion: return Quaternion(q[0], q[1], q[2], q[3]).normalized())
	var places := func(a: Array) -> Array: return a.map(func(p: Array) -> Vector3: return Vector3(p[0], p[1], p[2]))
	_stole = {
		"bones": d.bones,
		"wide": d.wide,
		"much": d.much,
		"back": d.back,
		"sway": d.sway,
		"still": [turns.call(d.still[0]), places.call(d.still[1])],
		"keys": d.keys.map(func(k: Array) -> Array: return [Vector3(k[0], k[1], k[2]), Vector3(k[3], k[4], k[5])]),
		"turns": d.turns.map(turns),
		"places": d.places.map(places)
	}


static func binds() -> Dictionary:
	return _binds


static func laid() -> Dictionary:
	return _laid


func as_seen() -> void:  # the player's own body: its arms are only a shadow and follow the hands before the eyes exactly
	size = 1.0
	near = Vector3.ZERO
	bent = 0.0
	wide = 0.0


func _bone(s: Skeleton3D, n: String) -> int:
	if not _n.has(n):
		_n[n] = s.find_bone(n)
	return _n[n]


func _process_modification_with_delta(_dt: float) -> void:
	var s := get_skeleton()
	if stole:
		stole.set_blend_shape_value(0, _raised())
	if absf(legs) > 0.001:
		_turn(s, "Hips", legs)
		for n: String in ["Spine", "Chest", "UpperChest"]:
			_turn(s, n, -legs / 3.0)
	if kneel > 0.001:
		_kneel(s)
	if whole and much > 0.001:
		var up := _bone(s, "UpperChest")
		_bob = s.get_bone_global_pose(up).origin - s.get_bone_global_rest(up).origin
		var hung := {}
		for n: String in _stole.bones:
			hung[n] = s.get_bone_global_pose(_bone(s, n)).orthonormalized()
		var c := gestures.chest * much
		var one := Basis.from_euler(Vector3(c.y, -c.x, c.z) / 3.0)
		for n: String in ["Spine", "Chest", "UpperChest"]:
			_bend(s, n, one)
		var back := Basis.from_euler(Vector3(c.y, -c.x, c.z) * -0.35)  # the eyes stay on the goal
		for n: String in ["Neck", "Head"]:
			_bend(s, n, back)
		_hang(s, hung)
	if much > 0.001 and gestures and not _laid.is_empty():
		_back = _short(s)
		for h in gestures.both:
			_arm(s, h, "Right" if h.s > 0.0 else "Left")
		if _raised() > 0.001:
			_drape(s)
	if kneel > 0.001:
		_settle(s)
	if not _laid.is_empty():
		for side in 2:
			_hand(s, side)


# From the space of the gesture to that of the figure: both hands together, so that they stay as they are to each other
func _lie(p: Vector3) -> Vector3:
	return eyes * (p * lerpf(size, grown, real) + near * (1.0 - real) + Vector3(0, 0, _back))


# Down on both knees, the seat on the heels, bent over what lies before them
const LEANS := 0.74  # radians
const SEAT := 0.27  # metres: lower the hips do not come
const ANKLE := 0.115
const FACE := Vector3(0, 0.08, 0.085)  # from the joint of the head to the eyes
const COAT := ["Edge", "Inner", "Front", "Outer", "Side", "Rear", "Back", "Vent"]


func _kneel(s: Skeleton3D) -> void:
	for n: String in ["Spine", "Chest", "UpperChest"]:
		_bend(s, n, Basis(Vector3.RIGHT, LEANS * kneel / 3.0))
	var hips := _bone(s, "Hips")
	var head := s.get_bone_global_pose(_bone(s, "Head"))
	var by := eyes.origin - (head.origin + Basis(Vector3.RIGHT, LEANS * kneel) * FACE)
	var at := s.get_bone_global_pose(hips).origin
	at += Vector3(by.x, by.y, by.z) * smoothstep(0.0, 0.25, kneel)
	at.y = maxf(at.y, SEAT)
	var above := s.get_bone_global_pose(s.get_bone_parent(hips)).affine_inverse()
	s.set_bone_pose_position(hips, above * at)
	if real > 0.0 and much > 0.0 and not _laid.is_empty():  # arms too short for it: the body comes nearer, for the hands must be where the things are
		for i in 2:
			at += Vector3(0, 0, _short(s) * much * 1.25)
			s.set_bone_pose_position(hips, above * at)
	for side: String in ["Left", "Right"]:
		var m := 1.0 if side == "Left" else -1.0
		var u := _bone(s, side + "UpperLeg")
		var l := _bone(s, side + "LowerLeg")
		var f := _bone(s, side + "Foot")
		var a := s.get_bone_rest(l).origin.length()
		var b := s.get_bone_rest(f).origin.length()
		var from := s.get_bone_global_pose(u).origin
		var to := Vector3(from.x + 0.03 * m * kneel, ANKLE, from.z - 0.09 * kneel) - from
		var far := clampf(to.length(), absf(a - b) + 0.01, a + b - 0.004)
		var way := to.normalized()
		var out := Vector3(0.22 * m * kneel, 0, 1)
		out = (out - way * out.dot(way)).normalized()
		var along := (a * a + far * far - b * b) / (2.0 * far)
		var knee := way * along + out * sqrt(maxf(a * a - along * along, 0.0))
		_point(s, side + "UpperLeg", side + "LowerLeg", knee)
		_point(s, side + "LowerLeg", side + "Foot", way * far - knee)
		_bend(s, side + "Foot", Basis(Vector3.RIGHT, 0.9 * kneel))


func _point(s: Skeleton3D, n: String, next: String, way: Vector3) -> void:  # the bone turns until the next one lies that way
	var d := s.get_bone_global_pose(_bone(s, next)).origin - s.get_bone_global_pose(_bone(s, n)).origin
	_bend(s, n, Basis(Quaternion(d.normalized(), way.normalized())))


# The coat lies over the thighs and round the knees on the ground, the stole hangs down and lies beside them. Nothing sinks into the earth
func _settle(s: Skeleton3D) -> void:
	var middle := s.get_bone_global_pose(_bone(s, "Hips")).origin
	for side: String in ["Left", "Right"]:
		var m := 1.0 if side == "Left" else -1.0
		var hip := s.get_bone_global_pose(_bone(s, side + "UpperLeg")).origin
		var thigh := (s.get_bone_global_pose(_bone(s, side + "LowerLeg")).origin - hip).normalized()
		for part: String in COAT:
			var chain: Array[String] = []
			for k in 5:
				chain.append("%sCoat%s%d" % [side, part, k + 1])
			var root := s.get_bone_global_pose(_bone(s, chain[0])).origin
			var out := ((root - middle) * Vector3(1, 0, 1)).normalized()
			var ways: Array[Vector3] = []
			if part in ["Edge", "Inner", "Front", "Outer"]:
				out = Vector3(m * 0.8, 0, -0.3).normalized()
				ways = [thigh, thigh, (thigh + Vector3(0.5 * m, -0.6, 0)).normalized()]
			else:
				ways = [(out + Vector3.DOWN * 0.9).normalized()]
			_fall(s, chain, ways, out, 0.02)
	for front: bool in [true, false]:
		for part: String in ["In", "Mid", "Out"]:
			var chain: Array[String] = []
			for k in 6 if front else 5:
				chain.append("Stole%s%s%d" % ["Front" if front else "Back", part, k + 1])
			_fall(s, chain, [], Vector3(1, 0, -0.35).normalized() if front else Vector3(0.5, 0, -1).normalized(), 0.075, 1)


func _fall(s: Skeleton3D, chain: Array[String], ways: Array, out: Vector3, floor_: float, first := 0) -> void:  # ways: where the first pieces go; the others hang. out: that way they lie on the ground
	for k in range(first, chain.size()):
		var i := _bone(s, chain[k])
		var pose := s.get_bone_global_pose(i)
		var d := pose.basis.y.normalized()
		var long := s.get_bone_rest(_bone(s, chain[k + 1])).origin.length() if k + 1 < chain.size() else 0.17
		if k + 1 < chain.size():
			d = (s.get_bone_global_pose(_bone(s, chain[k + 1])).origin - pose.origin).normalized()
		var to: Vector3 = ways[k] if k < ways.size() else Vector3.DOWN
		to = d.slerp(to, kneel) if d.dot(to) > -0.99 else to
		if pose.origin.y + to.y * long < floor_:
			var down := clampf((floor_ - pose.origin.y) / long, -1.0, 1.0)
			var flat := to * Vector3(1, 0, 1) * 0.3 + out
			to = flat.normalized() * sqrt(1.0 - down * down) + Vector3.UP * down
		_bend(s, chain[k], Basis(Quaternion(d, to.normalized())))


func _raised() -> float:  # how much of the left arm is up; the stole lies over its shoulder
	return much * gestures.gives if whole and gestures else much


func _stand() -> Transform3D:  # the space of a movement of the whole body: a figure looks to +z, a movement to -z. Turned about the shoulders by how high it aims
	var shoulders := Vector3(0, 1.5, 0)
	return (
		Transform3D(Basis(Vector3.UP, PI), _bob)
		* Transform3D(Basis(Vector3.RIGHT, aims), shoulders - Basis(Vector3.RIGHT, aims) * shoulders)
	)


func swings(on: bool) -> void:  # the right arm goes over from the space of the eyes to that of the body, or back, and stays where it is
	if on == whole:
		return
	var h := gestures.both[1]
	var from := (
		_stand() if whole else eyes * Transform3D(Basis.IDENTITY, near) * Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO)
	)
	whole = on
	var to := (
		_stand() if whole else eyes * Transform3D(Basis.IDENTITY, near) * Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO)
	)
	var by := to.affine_inverse() * from
	h.place = by * h.place
	h.elbow = by * h.elbow
	h.turn = (by.basis.get_rotation_quaternion() * h.turn).normalized()
	gestures.step(0.0)


func tip(finger: int) -> Vector3:
	return _lie(gestures.tip(finger))


func hollow(side: int) -> Vector3:  # where held light lies, in the space of the skeleton
	return _lie(gestures.hollow(side))


# Arms too short for a gesture: metres by which both hands come nearer to the eyes, together, so that they stay as they are to each other
func _short(s: Skeleton3D) -> float:
	var back := 0.0
	_back = 0.0
	for h in gestures.both:
		if whole and h.s > 0.0:
			continue
		var side := "Right" if h.s > 0.0 else "Left"
		var u := _bone(s, side + "UpperArm")
		var reach: float = (
			_binds[side + "UpperArm"].origin.distance_to(_binds[side + "LowerArm"].origin)
			+ _binds[side + "LowerArm"].origin.distance_to(_binds[side + "Hand"].origin)
			- 0.005
		)
		var to: Vector3 = _lie(h.place * Vector3(h.s, 1, 1)) - s.get_bone_global_pose(s.get_bone_parent(u)) * s.get_bone_pose_position(u)
		var ahead := -to.dot(eyes.basis.z)
		var over := to.length_squared() - reach * reach
		if over > 0.0:
			back = maxf(back, ahead - sqrt(maxf(ahead * ahead - over, 0.0)))
	return back


# The hands hang on bones of their own (hands.gd): they take the turns of the figure's bones, whatever moves these, a step or a gesture
func _hand(s: Skeleton3D, side: int) -> void:
	var name_ := "Right" if side else "Left"
	var first := _bone(s, "lr"[side] + "0")
	var m := Vector3(1.0 if side else -1.0, 1, 1)
	var at: Array[Transform3D] = []
	at.resize(Gestures.COUNT)
	var turn := func(n: String) -> Quaternion:
		var b: Basis = s.get_bone_global_pose(_bone(s, n)).basis.orthonormalized() * _binds[n].basis.inverse() * _laid[n].inverse()
		return b.get_rotation_quaternion()
	var hand := s.get_bone_global_pose(_bone(s, name_ + "Hand"))
	var q: Quaternion = turn.call(name_ + "Hand")
	at[1] = Transform3D(Basis(q) * size, hand.origin)
	var l := q.inverse() * (hand.origin - s.get_bone_global_pose(_bone(s, name_ + "LowerArm")).origin).normalized()
	var fore := Quaternion(Vector3.FORWARD, l)
	at[0] = Transform3D(
		Basis(q * fore) * Basis.from_scale(Vector3(THIN, THIN, 1)), hand.origin - q * fore * (Gestures.heads[1] - Gestures.heads[0])
	)
	at[19] = Transform3D(
		Basis(q * fore.slerp(Quaternion.IDENTITY, 0.5)) * ((1.0 + size) * 0.5), hand.origin + q * Gestures.arc(fore) * size
	)
	var cup := deg_to_rad(gestures.both[side].cup) * much
	for k: int in [11, 15]:
		at[k] = Gestures.on(at, k, Quaternion(Vector3.BACK, -cup * m.x * (0.45 if k == 11 else 1.0)), m)
	for n: String in Gestures.NAMES:
		var k: int = Gestures.NAMES[n]
		if k == 1:
			continue
		var above := at[Gestures.parents[k]].basis.get_rotation_quaternion()
		var own: Quaternion = above.inverse() * turn.call(name_ + n)
		at[k] = Gestures.on(at, k, own, m)
		at[19 + Gestures.half.find(k)] = Gestures.on(at, k, Quaternion.IDENTITY.slerp(own, 0.5), m)
	for k in Gestures.COUNT:
		s.set_bone_pose(first + k, at[k])


func _bend(s: Skeleton3D, n: String, by: Basis) -> void:  # in the space of the skeleton
	var i := _bone(s, n)
	var up := s.get_bone_global_pose(s.get_bone_parent(i)).basis.orthonormalized()
	s.set_bone_pose_rotation(i, (up.transposed() * by * up).get_rotation_quaternion() * s.get_bone_pose_rotation(i))


func _turn(s: Skeleton3D, n: String, a: float) -> void:  # about the upright, in the space of the skeleton
	var i := _bone(s, n)
	var up := s.get_bone_global_pose(s.get_bone_parent(i)).basis.orthonormalized()
	s.set_bone_pose_rotation(i, Quaternion((up.transposed() * Vector3.UP).normalized(), a) * s.get_bone_pose_rotation(i))


# The stole hangs beside the raised left arm, and its folds on the shoulder lie flat. How it lies there comes from a cloth simulation of these gestures: some poses, mixed by where elbow and wrist are.
# The lower a bone, the more it stays with the movement, so that knees do not come through
func _drape(s: Skeleton3D) -> void:
	var chest := s.get_bone_global_pose(_bone(s, "UpperChest")).orthonormalized().affine_inverse()
	var elbow := chest * s.get_bone_global_pose(_bone(s, "LeftLowerArm")).origin
	var wrist := chest * s.get_bone_global_pose(_bone(s, "LeftHand")).origin
	var share: Array[float] = []
	var least := INF
	for k: Array in _stole.keys:
		share.append(elbow.distance_squared_to(k[0]) + wrist.distance_squared_to(k[1]))
		least = minf(least, share[-1])
	var sum := 0.0
	for k in share.size():
		share[k] = exp(-(share[k] - least) / (_stole.wide * _stole.wide))
		sum += share[k]
	var moved := {}  # bone -> where the movement has it, before anything is changed
	for n: String in _stole.bones:
		moved[n] = s.get_bone_global_pose(_bone(s, n)).orthonormalized()
	var laid_ := {}  # the same with the pose of the raised arm
	var set_ := {}
	for j: int in _stole.bones.size():
		var n: String = _stole.bones[j]
		var i := _bone(s, n)
		var level := int(n[-1]) - 1
		var first: Quaternion = _stole.turns[0][j]
		var q := Quaternion(0, 0, 0, 0)
		var p := Vector3.ZERO
		for k in share.size():
			var one: Quaternion = _stole.turns[k][j]
			q += (one if one.dot(first) >= 0.0 else -one) * (share[k] / sum)
			p += _stole.places[k][j] * (share[k] / sum)
		var sway: float = _stole.sway[level]
		var still: Quaternion = _stole.still[0][j]
		q = q.normalized() * Quaternion.IDENTITY.slerp(still.inverse() * s.get_bone_pose_rotation(i), sway)
		p += (s.get_bone_pose_position(i) - _stole.still[1][j]) * sway
		var above := s.get_bone_parent(i)
		var name_ := String(s.get_bone_name(above))
		var up: Transform3D = laid_[name_] if laid_.has(name_) else s.get_bone_global_pose(above).orthonormalized()
		var to := up * Transform3D(Basis(q), p)
		laid_[n] = to
		var from: Transform3D = moved[n]
		var m: float = (_stole.back if "Back" in n else _stole.much)[level] * _raised()
		set_[n] = Transform3D(
			Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), m)), from.origin.lerp(to.origin, m)
		)
	for n: String in _stole.bones:
		var above := s.get_bone_parent(_bone(s, n))
		var name_ := String(s.get_bone_name(above))
		var up: Transform3D = set_[name_] if set_.has(name_) else s.get_bone_global_pose(above).orthonormalized()
		var here: Transform3D = up.affine_inverse() * set_[n]
		s.set_bone_pose_position(_bone(s, n), here.origin)
		s.set_bone_pose_rotation(_bone(s, n), here.basis.get_rotation_quaternion())


# The chest leans and turns, but the stole hangs: only its upper end goes along, or its long front would sink into the coat
func _hang(s: Skeleton3D, hung: Dictionary) -> void:
	for n: String in _stole.bones:
		var i := _bone(s, n)
		var with := s.get_bone_global_pose(i).orthonormalized()
		var still: Transform3D = hung[n]
		var own: float = HANGS[int(n[-1]) - 1]
		var to := Transform3D(
			Basis(with.basis.get_rotation_quaternion().slerp(still.basis.get_rotation_quaternion(), own)),
			with.origin.lerp(still.origin, own)
		)
		if "Front" in n and own > 0.0:  # the belly of the coat comes forward: the cloth lies on it
			to.origin.z += absf(gestures.chest.y) * much * 0.13 + absf(gestures.chest.x) * much * 0.05
		var up := s.get_bone_global_pose(s.get_bone_parent(i)).orthonormalized().affine_inverse() * to
		s.set_bone_pose_position(i, up.origin)
		s.set_bone_pose_rotation(i, up.basis.get_rotation_quaternion())


static func _axes(d: Vector3, a: Vector3) -> Basis:
	var y := d.normalized()
	var x := (a - y * a.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


func _arm(s: Skeleton3D, h: Gestures.Hand, side: String) -> void:
	var own := whole and h.s > 0.0
	_share = much
	if whole and not own:  # the left one swings along as in walking, or reaches for the void
		_share = much * gestures.gives
		if _share < 0.001:
			return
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
	var space := _stand() if own else Transform3D(eyes.basis, Vector3.ZERO)
	var to := (space * h.place if own else _lie(h.place * Vector3(h.s, 1, 1))) - from
	var far := clampf(to.length(), absf(a - b) + 0.01, a + b - 0.004)
	var way := to.normalized()
	var out := (space * h.elbow if own else _lie(h.elbow * Vector3(h.s, 1, 1))) - from
	out = (out - way * out.dot(way)).normalized()
	var ahead := -(eyes.basis * h.bones[1].basis.z).normalized()  # where the hand points: the forearm comes from the other side
	var side_ := eyes.basis.x * h.s
	if not own:
		out = (out * (1.0 - bent) - (ahead - way * ahead.dot(way)) * bent + (side_ - way * side_.dot(way)) * wide).normalized()
	var along := (a * a + far * far - b * b) / (2.0 * far)
	var elbow := way * along + out * sqrt(maxf(a * a - along * along, 0.0))
	var hinge := elbow.cross(way * far - elbow).normalized()
	var hinge0 := (pl - pu).cross(ph - pl).normalized()
	var g := base.basis.orthonormalized()
	var upper: Basis = _axes(elbow, hinge) * _axes(pl - pu, hinge0).transposed() * _binds[side + "UpperArm"].basis
	var lower: Basis = _axes(way * far - elbow, hinge) * _axes(ph - pl, hinge0).transposed() * _binds[side + "LowerArm"].basis
	var palm := space.basis * h.bones[1].basis
	var from_arm := palm.inverse() * (way * far - elbow)
	var over := atan2(from_arm.y, -from_arm.z) + BACK
	if over < 0.0:  # the short arms of the figure would break the wrist: the hand gives way
		palm = palm * Basis(Vector3.RIGHT, over)
	var hand: Basis = palm * _laid[side + "Hand"] * _binds[side + "Hand"].basis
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
	s.set_bone_pose_rotation(i, s.get_bone_pose_rotation(i).slerp(q, _share))


func _twist(s: Skeleton3D, n: String, of: int, share: float) -> void:
	var q := s.get_bone_rest(of).basis.get_rotation_quaternion().inverse() * s.get_bone_pose_rotation(of)
	var a := wrapf(2.0 * atan2(q.y, q.w), -PI, PI)
	var i := _bone(s, n)
	s.set_bone_pose_rotation(i, s.get_bone_rest(i).basis.get_rotation_quaternion() * Quaternion(Vector3.UP, a * share))
