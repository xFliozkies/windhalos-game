extends SkeletonModifier3D
# Runs after the movement and changes it: legs that go another way than the eyes look, and arms that follow a gesture (gestures.gd).
const Gestures := preload("gestures.gd")
const Climb := preload("climb.gd")
const Casts := preload("casts.gd")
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
var joins := 0.0  # 1: the left hand is at the tool too
var stands := 1.0  # 1: the feet are still, so hips and legs may work too
var aims := 0.0  # radians: so much higher or lower the stroke goes
var kneel := 0.0  # 0 one stands, 1 one kneels, and the head is where `eyes` is: hands that work on the ground (craft/held.gd)
var reach := 0.0  # 0 one sits on the heels, 1 one reaches as far ahead as one can
var stoop := 0.0  # 0 to 1: how much of STOOPS
var tight := 0.0  # metres the farther goal lies beyond EASY, below 0: nearer
var holds_reach := -1.0  # for the workshop, which makes the cloth: it stays so
var real := 0.0  # 1: the hands are exactly where they are before the own eyes, for they hold something that lies in the world
var grown := 1.0  # one metre of the world in the space of the skeleton
var slope := Vector2.ZERO  # of the ground on which one kneels: so much higher for each metre to x and z, in the space of the skeleton
var _bob := Vector3.ZERO  # how far the chest is from where it is at rest, by the steps and the breath
var legs := 0.0  # radians: so far the legs are turned against the chest
static var _binds := {}
static var _laid := {}
var stole: MeshInstance3D  # its second shape "raised": the folds on the shoulder lie flat
static var _stole := {}  # how its front lies while the hands work
static var _kneels := {}  # how coat and stole lie while one kneels (kneel.json, kneel.bin)
var climb: Climb  # the whole body climbs (dragon/ride.gd)
var casts: Casts  # the whole body throws a word, only of friends (net/friends.gd)
var _own: Array[int] = []  # the bones of coat and stole
var _rest := 0.0
var _n := {}
var _back := 0.0
var short := [0.0, 0.0]  # the same for the left and the right hand alone: metres an arm is too short
var gaps: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  # and from where the hand should be to where it is, in the space of the skeleton
var _struck: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  # so far the hands go away from their gesture down to the ground (casts.gd)
var _share := 1.0  # of the arm that is just being moved


static func learn(skin: Skin, s: Skeleton3D) -> void:  # the pose the clothes were made in
	for i in skin.get_bind_count():
		var n := String(skin.get_bind_name(i))
		_binds[n if n != "" else s.get_bone_name(skin.get_bind_bone(i))] = skin.get_bind_pose(i).affine_inverse()
	for side: String in ["Left", "Right"]:
		_laid.merge(Gestures.laid(_binds, side), true)
	_learn_stole()
	_learn_kneeling()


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


static func _learn_kneeling() -> void:
	_kneels = JSON.parse_string(FileAccess.get_file_as_string("res://figure/kneel.json"))
	var f := FileAccess.get_file_as_bytes("res://figure/kneel.bin").to_float32_array()
	var turns: Array[Quaternion] = []
	var places := PackedVector3Array()
	for i in range(0, f.size(), 7):
		turns.append(Quaternion(f[i], f[i + 1], f[i + 2], f[i + 3]).normalized())
		places.append(Vector3(f[i + 4], f[i + 5], f[i + 6]))
	_kneels.turns = turns
	_kneels.places = places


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


func _process_modification_with_delta(dt: float) -> void:
	var s := get_skeleton()
	if stole:
		stole.set_blend_shape_value(0, _raised())
	if absf(legs) > 0.001:
		_turn(s, "Hips", legs)
		for n: String in ["Spine", "Chest", "UpperChest"]:
			_turn(s, n, -legs / 3.0)
	if kneel > 0.001:
		_kneel(s, dt)
	if much > 0.001 and not whole and gestures.chests.has(gestures.now):  # the back works along (../tools/craft/rhythm.py)
		var c := gestures.chest * much
		for n: String in ["Spine", "Chest", "UpperChest"]:
			_bend(s, n, Basis.from_euler(Vector3(c.y, -c.x, c.z) / 3.0))
		for n: String in ["Neck", "Head"]:
			_bend(s, n, Basis.from_euler(Vector3(c.y, -c.x, c.z) * -0.3))
	if casts:
		casts.pose(s, self)
	if climb:
		if climb.much > 0.001:
			climb.pose(s, self)
	elif whole and much > 0.001:
		var up := _bone(s, "UpperChest")
		_bob = s.get_bone_global_pose(up).origin - s.get_bone_global_rest(up).origin
		var hung := {}
		for n: String in _stole.bones:
			hung[n] = s.get_bone_global_pose(_bone(s, n)).orthonormalized()
		var c := gestures.chest * much
		var one := Basis.from_euler(Vector3(c.y, -c.x, c.z) / 3.0)
		for n: String in ["Spine", "Chest", "UpperChest"]:
			_bend(s, n, one)
		var t := gestures.hips_turn * much * stands
		c += t
		var back := Basis.from_euler(Vector3(c.y, -c.x, c.z) * -0.35)  # the eyes stay on the goal
		for n: String in ["Neck", "Head"]:
			_bend(s, n, back)
		if gestures.bodies.has(gestures.now) and stands > 0.0:
			_hips(s, gestures.hips * much * stands, t)
		_hang(s, hung)
	if much > 0.001 and gestures and not _laid.is_empty():
		_strikes()
		_back = _short(s)
		for h in gestures.both:
			_arm(s, h, "Right" if h.s > 0.0 else "Left")
		if _raised() > 0.001:
			_drape(s)
	if kneel > 0.001:
		_cloth(s, dt)
	else:
		_rest = 0.0
		if casts:
			casts.cloth(s, _pieces(s), stands)
	if not _laid.is_empty():
		for side in 2:
			_hand(s, side)


# From the space of the gesture to that of the figure: both hands together, so that they stay as they are to each other
# But if they hold things that lie in the world, each arm stretches as far as it can for its own (_arm), or the other would leave what it holds
func _lie(p: Vector3, side := -1) -> Vector3:
	var back := _back if side < 0 else _back * (1.0 - real)
	var to := p * lerpf(size, grown, real) + near * (1.0 - real) + Vector3(0, 0, back)
	if casts == null or side < 0:
		return _sees() * to
	return _sees() * (to + casts.hand(side)) + _struck[side]


func _strikes() -> void:
	_struck = [Vector3.ZERO, Vector3.ZERO]
	var u := casts.grounds(stands) if casts else 0.0
	if u <= 0.0:
		return
	_back = 0.0
	for side in 2:
		var h := gestures.both[side]
		_struck[side] = (casts.palm(side).origin - _lie(h.place * Vector3(h.s, 1, 1), side)) * u


func _sees() -> Transform3D:  # where the gesture lies now: a body that throws takes its hands along
	return casts.carried * eyes if casts else eyes


# Down on both knees, the seat on the heels, bent over what lies before them
const LEANS := 0.74  # radians
const HEELS := Vector3(0, 0.325, -0.24)  # there the hips are when one sits on the heels, from between the feet where one stood
const KNEE := 0.07  # metres over the ground
const ANKLE := 0.115
const FARTHER := 0.37  # metres the shoulders come forward when one reaches as far as one can: the hips by RISES, and BENDS radians
const RISES := 0.22
const BENDS := 0.5
const LIFTS := 0.95  # radians the head goes back meanwhile
const STOOPS := 0.55  # radians the back bends beyond that, if the ground is still too far for the arms
const BOWS := 34.0  # how fast: for each metre that is missing, each second
const EASY := 0.95  # an arm that works is not stretched farther than that, if the back can help
const EVEN := 0.04  # up to this slope the ground counts as even
const RESTS := 0.9  # seconds until the cloth lies still


func _kneel(s: Skeleton3D, dt: float) -> void:  # The knees stay where they are. To reach farther one rises from the heels and bends over more
	var hips := _bone(s, "Hips")
	var above := s.get_bone_global_pose(s.get_bone_parent(hips)).affine_inverse()
	var stood := s.get_bone_global_pose(hips).origin
	var sits := stood.lerp(HEELS, kneel)
	_leans(s, LEANS * kneel)
	s.set_bone_pose_position(hips, above * sits)
	if holds_reach < 0.0:  # as far as the arms needed it in the last picture
		var both_ := reach + stoop
		if real > 0.0 and much > 0.0 and not _laid.is_empty():
			both_ = clampf(both_ + clampf(tight, -0.12, 0.3) * BOWS * minf(dt, 0.05), 0.0, 2.0)
		else:
			both_ = lerpf(both_, 0.0, 1.0 - exp(-dt * 5.0))
		reach = minf(both_, 1.0)
		stoop = both_ - reach
	else:
		reach = holds_reach
		stoop = 0.0
	var u := reach * kneel
	_leans(s, BENDS * u + STOOPS * stoop * kneel)
	for n: String in ["Neck", "Head"]:  # who bends that low lifts the face to what the hands do, and the hat stays clear of it
		_bend(s, n, Basis(Vector3.RIGHT, -LIFTS * 0.5 * stoop * kneel))
	var a := s.get_bone_rest(_bone(s, "LeftLowerLeg")).origin.length()
	var b := s.get_bone_rest(_bone(s, "LeftFoot")).origin.length()
	var drop := -s.get_bone_rest(_bone(s, "LeftUpperLeg")).origin.y  # so much lower than the hips the thigh begins
	var ahead := sqrt(maxf(a * a - (HEELS.y - drop - KNEE) * (HEELS.y - drop - KNEE), 0.0)) - RISES * u
	var up := KNEE + drop + sqrt(a * a - ahead * ahead) - HEELS.y
	s.set_bone_pose_position(hips, above * (sits + Vector3(0, up * kneel, RISES * u)))
	for side: String in ["Left", "Right"]:
		var m := 1.0 if side == "Left" else -1.0
		var from := s.get_bone_global_pose(_bone(s, side + "UpperLeg")).origin
		var to := Vector3(from.x + 0.03 * m * kneel, ANKLE, sits.z - 0.09 * kneel) - from
		var long := clampf(to.length(), absf(a - b) + 0.01, a + b - 0.004)
		var way := to.normalized()
		var out := Vector3(0.22 * m * kneel, 0, 1)
		out = (out - way * out.dot(way)).normalized()
		var along := (a * a + long * long - b * b) / (2.0 * long)
		var knee := way * along + out * sqrt(maxf(a * a - along * along, 0.0))
		_point(s, side + "UpperLeg", side + "LowerLeg", knee)
		_point(s, side + "LowerLeg", side + "Foot", way * long - knee)
		_bend(s, side + "Foot", Basis(Vector3.RIGHT, 0.9 * kneel))


# Hips that work: they move and turn, the feet stay where they stand. The coat hangs down from the waist, and goes along with the thighs, or a knee would come through
const COATS := {"Edge": 0.9, "Inner": 0.9, "Front": 0.9, "Outer": 0.8, "Side": 0.55, "Rear": 0.4, "Back": 0.35, "Vent": 0.35}


func _hips(s: Skeleton3D, by: Vector3, turn: Vector3) -> void:
	var feet := {}
	var thighs := {}
	var hung := {}
	for side: String in ["Left", "Right"]:
		feet[side] = s.get_bone_global_pose(_bone(s, side + "Foot"))
		thighs[side] = s.get_bone_global_pose(_bone(s, side + "UpperLeg")).basis.get_rotation_quaternion()
		for c: String in COATS:
			hung[side + "Coat" + c + "1"] = s.get_bone_global_pose(_bone(s, side + "Coat" + c + "1")).basis.get_rotation_quaternion()
	var i := _bone(s, "Hips")
	var r := Basis.from_euler(Vector3(turn.y, -turn.x, turn.z))
	s.set_bone_pose_position(i, s.get_bone_pose_position(i) + Vector3(-by.x, by.y, -by.z))
	_bend(s, "Hips", r)
	for side: String in ["Left", "Right"]:
		var foot: Transform3D = feet[side]
		_leg(s, side, foot.origin, Basis(Vector3.UP, -turn.x * 0.4) * Vector3(0.12 if side == "Left" else -0.12, 0, 1))
		var f := _bone(s, side + "Foot")
		var above := s.get_bone_global_pose(s.get_bone_parent(f)).basis.get_rotation_quaternion()
		s.set_bone_pose_rotation(f, above.inverse() * foot.basis.get_rotation_quaternion())
		var was: Quaternion = thighs[side]
		var swung := s.get_bone_global_pose(_bone(s, side + "UpperLeg")).basis.get_rotation_quaternion() * was.inverse()
		var up := s.get_bone_global_pose(i).basis.get_rotation_quaternion().inverse()
		for c: String in COATS:
			var n := side + "Coat" + c + "1"
			var q: Quaternion = hung[n]
			s.set_bone_pose_rotation(_bone(s, n), up * Quaternion.IDENTITY.slerp(swung, COATS[c]) * q)


func _leg(s: Skeleton3D, side: String, to: Vector3, out: Vector3) -> void:  # the ankle comes to this place, the knee looks out
	var a := s.get_bone_rest(_bone(s, side + "LowerLeg")).origin.length()
	var b := s.get_bone_rest(_bone(s, side + "Foot")).origin.length()
	var from := s.get_bone_global_pose(_bone(s, side + "UpperLeg")).origin
	var far := to - from
	var long := clampf(far.length(), absf(a - b) + 0.01, a + b - 0.004)
	var way := far.normalized()
	out = (out - way * out.dot(way)).normalized()
	var along := (a * a + long * long - b * b) / (2.0 * long)
	var knee := way * along + out * sqrt(maxf(a * a - along * along, 0.0))
	_point(s, side + "UpperLeg", side + "LowerLeg", knee)
	_point(s, side + "LowerLeg", side + "Foot", way * long - knee)


func _leans(s: Skeleton3D, by: float) -> void:
	for n: String in ["Spine", "Chest", "UpperChest"]:
		_bend(s, n, Basis(Vector3.RIGHT, by / 3.0))


func _point(s: Skeleton3D, n: String, next: String, way: Vector3) -> void:  # the bone turns until the next one lies that way
	var d := s.get_bone_global_pose(_bone(s, next)).origin - s.get_bone_global_pose(_bone(s, n)).origin
	_bend(s, n, Basis(Quaternion(d.normalized(), way.normalized())))


# Coat and stole while one kneels: poses from a cloth simulation, down by how far one has knelt, then to rest by time, then by how far one reaches.
# As long as one stands they follow the movement
func _cloth(s: Skeleton3D, dt: float) -> void:
	_rest = move_toward(_rest, RESTS if kneel > 0.97 else 0.0, dt * (1.0 if kneel > 0.97 else 4.0))
	var many: int = _kneels.bones.size()
	_pieces(s)
	var turns: Array[Quaternion] = _kneels.turns
	var places: PackedVector3Array = _kneels.places
	var mix: Array[Array] = []  # [first of one pose, first of another, share of the other], each laid over the ones before by the last number
	var d := kneel * (int(_kneels.down) - 1)
	var i := mini(int(d), int(_kneels.down) - 2)
	mix.append([i * many, (i + 1) * many, d - i, 1.0])
	var last: int = int(_kneels.down) - 1
	if _rest > 0.0:
		var t: Array = _kneels.rests
		var k := 0
		while k < t.size() - 2 and _rest > t[k + 1]:
			k += 1
		mix.append([(last + k) * many, (last + k + 1) * many, (_rest - t[k]) / (t[k + 1] - t[k]), minf(_rest * 8.0, 1.0)])
		last += t.size() - 1
		if reach > 0.002:
			var r := reach * int(_kneels.reach)
			var c := mini(int(r), int(_kneels.reach) - 1)
			mix.append([(last + c) * many, (last + c + 1) * many, r - c, minf(r, 1.0) * mix[-1][3]])
	while mix.size() > 1 and mix[-1][3] > 0.999:  # what is covered wholly need not be worked out
		mix.remove_at(mix.size() - 2)
	var much_ := _knelt()
	for j in many:
		var q: Quaternion
		var p: Vector3
		for l in mix.size():
			var m := mix[l]
			var q_: Quaternion = turns[m[0] + j].slerp(turns[m[1] + j], m[2])
			var p_: Vector3 = places[m[0] + j].lerp(places[m[1] + j], m[2])
			q = q_ if l == 0 else q.slerp(q_, m[3])
			p = p_ if l == 0 else p.lerp(p_, m[3])
		var b := _own[j]
		if much_ < 1.0:
			q = s.get_bone_pose_rotation(b).slerp(q, much_)
			p = s.get_bone_pose_position(b).lerp(p, much_)
		s.set_bone_pose_rotation(b, q)
		s.set_bone_pose_position(b, p)
	if stoop > 0.01:  # the simulation knows nothing of this last bend: what hangs down the back stays on it
		for n: String in _stole.bones:
			if "Back" in n and int(n[-1]) <= 3:
				_bend(s, n, Basis(Vector3.RIGHT, -STOOPS * stoop * kneel * 0.32))
	if slope.length() > EVEN:
		_lies_on(s)


func _pieces(s: Skeleton3D) -> Array[int]:  # the bones of coat and stole
	if _own.is_empty():
		for n: String in _kneels.bones:
			_own.append(_bone(s, n))
	return _own


# The simulation knows only even ground: on a hillside what lies on the earth goes up and down with it
func _lies_on(s: Skeleton3D) -> void:
	var now := {}  # bone -> where it is on even ground
	for b in _own:
		var above := s.get_bone_parent(b)
		if not now.has(above):
			now[above] = s.get_bone_global_pose(above)
		now[b] = now[above] * s.get_bone_pose(b)
	for b in _own:
		var above: Transform3D = now[s.get_bone_parent(b)]
		var by := _lifted(now[b].origin) - (_lifted(above.origin) if s.get_bone_parent(b) in _own else 0.0)
		s.set_bone_pose_position(b, s.get_bone_pose_position(b) + above.basis.transposed() * Vector3(0, by, 0))


func _lifted(p: Vector3) -> float:
	return slope.dot(Vector2(p.x, p.z)) * (1.0 - smoothstep(0.08, 0.4, p.y)) * _knelt()


func _knelt() -> float:  # so much of coat and stole lies as the simulation has it
	return smoothstep(0.0, 0.12, kneel)


func _raised() -> float:  # how much of the left arm is up; the stole lies over its shoulder
	return (
		(much * maxf(gestures.gives, joins) if whole and gestures else much)
		* (1.0 - _knelt())
		* (1.0 - (casts.covers(stands) if casts else 0.0))
	)


func _stand() -> Transform3D:  # the space of a movement of the whole body: a figure looks to +z, a movement to -z. Turned about the shoulders by how high it aims
	if climb:
		return climb.hold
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
	return _lie(gestures.tip(finger), 1)


func hollow(side: int) -> Vector3:  # where held light lies, in the space of the skeleton
	return _lie(gestures.hollow(side), 1 if side > 0 else 0)


# Arms too short for a gesture: metres by which both hands come nearer to the eyes, together, so that they stay as they are to each other
func _short(s: Skeleton3D) -> float:
	var back := 0.0
	_back = 0.0
	short = [0.0, 0.0]
	gaps = [Vector3.ZERO, Vector3.ZERO]
	tight = -1.0
	for h in gestures.both:
		if whole and (h.s > 0.0 or joins > 0.0):
			continue
		var side := "Right" if h.s > 0.0 else "Left"
		var u := _bone(s, side + "UpperArm")
		var reach: float = (
			_binds[side + "UpperArm"].origin.distance_to(_binds[side + "LowerArm"].origin)
			+ _binds[side + "LowerArm"].origin.distance_to(_binds[side + "Hand"].origin)
			- 0.005
		)
		var to: Vector3 = (
			_lie(h.place * Vector3(h.s, 1, 1), 1 if h.s > 0.0 else 0)
			- s.get_bone_global_pose(s.get_bone_parent(u)) * s.get_bone_pose_position(u)
		)
		var ahead := -to.dot(_sees().basis.z)
		var over := to.length_squared() - reach * reach
		tight = maxf(tight, to.length() - reach * EASY)
		if over > 0.0:
			short[1 if h.s > 0.0 else 0] = to.length() - reach
			gaps[1 if h.s > 0.0 else 0] = to.normalized() * (reach - to.length())
			back = maxf(back, ahead - sqrt(maxf(ahead * ahead - over, 0.0)))
	return back * (1.0 - (casts.grounds(stands) if casts else 0.0))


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
	var own := whole and (h.s > 0.0 or joins > 0.0)
	_share = much
	if whole and h.s < 0.0:  # the left one swings along as in walking, reaches for the void, or joins the right one
		_share = much * maxf(gestures.gives, joins)
		if _share < 0.001:
			return
	var sees := _sees().basis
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
	var space := _stand() if own else Transform3D(sees, Vector3.ZERO)
	var to := (space * (h.place * Vector3(h.s, 1, 1)) if own else _lie(h.place * Vector3(h.s, 1, 1), 1 if h.s > 0.0 else 0)) - from
	var far := clampf(to.length(), absf(a - b) + 0.01, a + b - 0.004)
	var way := to.normalized()
	var out := (space * (h.elbow * Vector3(h.s, 1, 1)) if own else _lie(h.elbow * Vector3(h.s, 1, 1), 1 if h.s > 0.0 else 0)) - from
	out = (out - way * out.dot(way)).normalized()
	var ahead := -(sees * h.bones[1].basis.z).normalized()  # where the hand points: the forearm comes from the other side
	var side_ := sees.x * h.s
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
	if casts and casts.grounds(stands) > 0.0:
		var flat := casts.palm(1 if h.s > 0.0 else 0).basis.get_rotation_quaternion()
		palm = Basis(palm.get_rotation_quaternion().slerp(flat, casts.grounds(stands))) * Basis.from_scale(palm.get_scale())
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
