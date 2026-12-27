extends RefCounted
# How the dragon moves. No stored film: every foot stays where it stands on the land, then takes its next step to where the body will be, and the joints follow the feet.
# So it walks on slopes, turns and stops without a foot ever sliding. The rhythm is measured from the director's two films (2026-12-27): 1.8 s for a full stride,
# a foot stands for 60 % of it, the hind foot comes down just before the fore foot of its side.
# The model looks along -x, y is up, +z is its left. All bones rest without a turn, so the turn of a bone in the model is all one has to know.
const STRIDE := 1.8  # seconds, at full walk
const SWINGS := 0.40  # part of it in the air
const WALK := 3.3  # metres a second
const LEGS := [  # name, is it a fore leg, when it lifts (part of a stride), middle of its step under the body
	["hind_l", false, 0.0, Vector3(1.95, 0, 0.62)],
	["fore_l", true, 0.86, Vector3(-2.05, 0, 0.62)],
	["hind_r", false, 0.5, Vector3(1.95, 0, -0.62)],
	["fore_r", true, 0.36, Vector3(-2.05, 0, -0.62)]
]
const CENTER := Vector3(0, 3.3, 0)  # on a slope the trunk tilts round this point and stays over its feet
const LIES := 2.05  # metres the body goes down to lie
const DROP := 0.16  # metres the body hangs lower while walking: legs need room to reach out
const Life := preload("life.gd")
var life := Life.new()  # what it wants besides walking
var lifted := 0.0  # 0 the trunk lies as the ground wants it, 1 as the flight does (fly.gd)
var spread := 0.0  # 0 the wings as on the ground, 1 in flight
var ground: Callable  # (x, z) -> height
var skeleton: Skeleton3D
var id := {}
var up := PackedInt32Array()  # the parent of each bone
var off: Array[Vector3] = []  # from the parent to the bone, at rest
var rest: Array[Vector3] = []  # where it rests in the model
var turn: Array[Basis] = []  # of each bone, in the model
var at: Array[Vector3] = []
var legs: Array[Dictionary] = []
# where it is and what it does
var place := Vector3.ZERO  # on the ground, between its feet
var yaw := 0.0
var speed := 0.0
var turning := 0.0  # radians a second
var wants := 0.0  # speed
var wants_turn := 0.0
var eager := 1.0  # how quickly it does what it wants
var looks_at := Vector3.INF  # a place in the world
var phase := 0.0
var time := 0.0
var going := 0.0  # 0 stands, 1 walks
var worst := []  # which leg, and how it stood
var stretched := 0.0  # for the test: how much too short a leg was, metres
var _slope := Vector2.ZERO  # pitch, roll
var _high := 0.0
var _sinks := 0.0  # metres the body goes down so that every leg reaches its foot
var _head := Vector2.ZERO  # turn, tilt
var _heads := Vector2.ZERO  # how fast
var _tail: Array[Vector2] = []
var _wing := Vector2.ZERO  # how far the wings lag behind the body, and how fast
var _was_high := 0.0


func _init(s: Skeleton3D, land: Callable) -> void:
	skeleton = s
	ground = land
	for i in s.get_bone_count():
		id[s.get_bone_name(i)] = i
		up.append(s.get_bone_parent(i))
		off.append(s.get_bone_rest(i).origin)
		rest.append(off[i] + (rest[up[i]] if up[i] >= 0 else Vector3.ZERO))
	# The dragon was sculpted in the middle of a step: its right legs are bent otherwise and up to 0.3 m shorter. Both sides get the same length
	for k: String in ["fore", "hind"]:
		for n: String in ["lower", "hand", "foot"]:
			var i: int = id[k + "_r_" + n]
			var most := off[id[k + "_l_" + n]].length()
			if off[i].length() < most:
				off[i] *= most / off[i].length()
				s.set_bone_pose_position(i, off[i])
	turn.resize(s.get_bone_count())
	at.resize(s.get_bone_count())
	_tail.resize(10)
	for l: Array in LEGS:
		var b: Array = ["upper", "lower", "hand", "foot", "toes"].map(func(k: String) -> int: return id[l[0] + "_" + k])
		legs.append(
			{
				"bones": b,
				"fore": l[1],
				"lifts": l[2],
				"middle": l[3],
				"stands": Vector3(rest[b[4]].x, 0, rest[b[4]].z),  # the foot is known by its ball, the joint of the toes
				"ball": rest[b[4]].y,
				"at": Vector3.ZERO,
				"from": Vector3.ZERO,
				"to": Vector3.ZERO,
				"yaw": 0.0,
				"from_yaw": 0.0,
				"takes": 1.0,
				"short": 0.0,  # metres the leg lacks to reach its foot
				"air": -1.0,  # 0..1 while it swings
				"done": 0.0,  # 0..1 while it stands
				"heel": 0.0,
				"toes": 0.0,
				"fold": 0.0,
				"plus": Vector3.ZERO,  # what life.gd wants of this foot: elsewhere, seen from the body
				"more": 0.0  # and folded
			}
		)
	for l in legs:  # and while they walk, both bend as the left one is built
		var twin: Array = legs[legs.find(l) % 2].bones
		var m := Vector3(1, 1, signf(l.middle.z))
		l.built = (rest[twin[3]] - rest[twin[0]]) * m
		l.shin = off[twin[3]] * m


func put(p: Vector3, y: float) -> void:  # stands there at once
	place = p
	yaw = y
	speed = 0.0
	turning = 0.0
	going = 0.0
	for l in legs:
		l.at = land(_out(l.stands))
		l.yaw = yaw
		l.air = -1.0
		l.heel = 0.0
	_tail.fill(Vector2(yaw, 0.0))
	_lie(1.0)
	place.y = _high
	_was_high = _high


func land(p: Vector3) -> Vector3:
	return Vector3(p.x, ground.call(p.x, p.z), p.z)


func _out(p: Vector3, later := 0.0) -> Vector3:  # from the model into the world, now or in a moment
	var y := yaw + turning * later * 0.5
	var ahead := Basis(Vector3.UP, y) * Vector3(-speed * later, 0, 0)
	return place + ahead + Basis(Vector3.UP, yaw + turning * later) * p


func step(dt: float) -> void:
	time += dt
	if going == 0.0 and (wants != 0.0 or absf(wants_turn) > 0.02):
		phase = 0.965  # sets out with the leg that is farthest behind
	speed = move_toward(speed, wants, dt * (1.0 if absf(wants) > absf(speed) else 1.5) * eager)
	turning = lerpf(turning, wants_turn, 1.0 - exp(-dt * 2.2))
	yaw += turning * dt
	place += Basis(Vector3.UP, yaw) * Vector3(-speed * dt, 0, 0)
	var busy := clampf(maxf(absf(speed) / WALK, absf(turning) * 1.6), 0.0, 1.6)
	going = move_toward(going, minf(busy * 2.0, 1.0), dt * 1.3)
	var pace := lerpf(0.62, 1.0, minf(busy, 1.0)) if busy < 1.0 else busy  # slower steps are also shorter
	var stride := STRIDE / pace
	phase = fposmod(phase + dt / stride, 1.0)
	for l in legs:
		_foot(l, stride, dt)
	_lie(1.0 - exp(-dt * 7.0))
	place.y = _high
	_pose(dt)


func _foot(l: Dictionary, stride: float, dt: float) -> void:
	var f := fposmod(phase - l.lifts, 1.0)
	var home := (l.stands as Vector3).lerp(l.middle, going)
	if l.air < 0.0:  # shall it lift? In its turn, and not for nothing; or at once when the body has gone too far from it
		var due := f < SWINGS * 0.45
		if due:
			var off_by := Vector2(l.at.x, l.at.z).distance_to(Vector2(_out(home).x, _out(home).z))
			due = absf(speed) > 0.15 or absf(turning) > 0.06 or off_by > 0.10
		if due or l.short > 0.10 and _other(l).air < 0.0:
			l.from = l.at
			l.from_yaw = l.yaw
			l.air = 0.0
			l.takes = ((SWINGS - f) if due else SWINGS * 0.8) * stride  # seconds
	if l.air >= 0.0:
		l.air = minf(l.air + dt / l.takes, 1.0)
		var left: float = (1.0 - l.air) * l.takes
		var half := speed * (1.0 - SWINGS) * stride * 0.5
		var reach_: float = lerpf(1.1, 1.8, going) - 1.6 * absf(_slope.x)  # no farther than the leg can reach
		var ahead := clampf(home.x - half, l.middle.x - reach_, l.middle.x + reach_)
		l.to = land(_out(Vector3(ahead, 0, home.z), left))
		var s: float = l.air
		var ease_ := s * s * (3.0 - 2.0 * s)
		var flat: Vector3 = l.from.lerp(l.to, lerpf(s, ease_, 0.96))
		var soft := smoothstep(0.0, 0.26, s)  # the foot gathers its speed, it is not torn from the ground
		var far: float = clampf(l.from.distance_to(l.to) / 2.5, 0.25, 1.0)
		var lift := (
			(0.52 if l.fore else 0.44)
			* far
			* sin(PI * s ** 0.85)
			* lerpf(soft, 1.0, 0.25)
			* lerpf(smoothstep(0.0, 0.14, 1.0 - s), 1.0, 0.5)
		)
		flat.y = maxf(lerpf(l.from.y, l.to.y, ease_), ground.call(flat.x, flat.z)) + lift
		l.at = flat
		l.yaw = lerp_angle(l.from_yaw, yaw + turning * left, ease_)
		# the heel is up when the foot leaves, the wrist folds and the toes hang, then all of it opens towards the ground
		l.heel = lerpf(l.get("left_heel", 0.0), -0.10, smoothstep(0.35, 1.0, s)) + 0.35 * far * soft * sin(PI * clampf(s / 0.7, 0.0, 1.0))
		l.fold = far * sin(PI * clampf(s / 0.88, 0.0, 1.0)) ** 1.5
		l.toes = far * (0.75 * soft * sin(PI * clampf(s / 0.8, 0.0, 1.0)) - 0.22 * smoothstep(0.6, 0.95, s))
		l.done = 0.0
		if l.air >= 1.0:
			l.air = -1.0
			l.at = land(l.at)
	if l.air < 0.0:
		l.done = (f - SWINGS) / (1.0 - SWINGS) if f >= SWINGS else 1.0
		# the heel comes up when the leg is far behind
		var p: Vector3 = Basis(Vector3.UP, -yaw) * (l.at - place)
		var behind: float = p.x - l.middle.x
		var up_ := 0.85 * smoothstep(0.55, 1.9, behind) * going
		l.heel = lerpf(l.heel, up_, 1.0 - exp(-dt * 16.0))
		l.left_heel = l.heel
		l.toes = lerpf(l.toes, 0.0, 1.0 - exp(-dt * 18.0))
		l.fold = lerpf(l.fold, 0.0, 1.0 - exp(-dt * 14.0))


func _other(l: Dictionary) -> Dictionary:  # the leg beside it
	return legs[(legs.find(l) + 2) % 4]


func _lie(k: float) -> void:  # how the body lies over its feet
	var fore: float = (_under(1) + _under(3)) * 0.5
	var hind: float = (_under(0) + _under(2)) * 0.5
	var left: float = (_under(0) + _under(1)) * 0.5
	var right: float = (_under(2) + _under(3)) * 0.5
	_slope = _slope.lerp(Vector2(atan((fore - hind) / 4.2), atan((left - right) / 1.3) * 0.45), k)
	_high = lerpf(_high, (fore + hind) * 0.5, k)


func _under(i: int) -> float:  # the land under a foot; of one in the air, where it goes
	var l := legs[i]
	return lerpf(l.from.y, l.to.y, l.air) if l.air >= 0.0 else l.at.y


func _pose(dt: float) -> void:
	var w := going
	var a := phase * TAU
	var breath: float = life.breath
	skeleton.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(place.x, _high, place.z))
	var back := skeleton.transform.affine_inverse()
	# the trunk: falls onto each pair of feet, leans over the feet that stand, hips and shoulders turn against each other
	var lies := _wished(Basis(Vector3.BACK, -_slope.x) * Basis(Vector3.RIGHT, -_slope.y))
	var bob := w * (0.045 * cos(2.0 * a - 0.9) - DROP) - _sinks + 0.012 * breath * (1.0 - w)
	var sway := w * 0.07 * sin(a - 0.5)
	var hips := lies * Basis.from_euler(Vector3(w * 0.035 * sin(a - 0.3), w * 0.055 * sin(a + 0.9), w * 0.014 * cos(2.0 * a)))
	var chest := (
		lies
		* Basis.from_euler(Vector3(-w * 0.030 * sin(a - 0.9), -w * 0.050 * sin(a + 0.4) + turning * 0.16, -w * 0.018 * cos(2.0 * a - 1.6)))
	)
	_place("pelvis", CENTER + lies * (rest[id.pelvis] - CENTER) + Vector3(0, bob, -sway) + _elsewhere(), hips)
	chest = _shaken("pelvis", chest)
	_set_turn("spine", hips.slerp(chest, 0.45))
	_set_turn("chest", chest)
	_neck(chest, dt, a, w, breath)
	_tail_(hips, dt, a, w)
	for s: String in ["l", "r"]:
		_wing_(s, chest, dt, a, w, breath)
	var lacks := -1.0
	for l in legs:
		_leg(l, back)
		lacks = maxf(lacks, l.short)
	var deep := clampf(_sinks + lacks + 0.03, 0.0, 0.5)
	_sinks = lerpf(_sinks, deep, 1.0 - exp(-dt * (14.0 if deep > _sinks else 1.5)))
	_face()
	for i in turn.size():
		var p := up[i]
		skeleton.set_bone_pose_rotation(i, (turn[p].transposed() * turn[i] if p >= 0 else turn[i]).get_rotation_quaternion())
	skeleton.set_bone_pose_position(id.pelvis, at[id.pelvis])


func _place(n: String, p: Vector3, b: Basis) -> void:
	at[id[n]] = p
	turn[id[n]] = b


func _set_turn(n: String, b: Basis) -> void:
	var i: int = id[n]
	turn[i] = b
	at[i] = at[up[i]] + turn[up[i]] * off[i]


func _neck(chest: Basis, dt: float, a: float, w: float, breath: float) -> void:
	var to := life.aims(self, dt)
	const STIFF := 4.6  # it turns its head as a heavy animal does: swings off, slows down, stands
	_heads += ((to - _head) * STIFF * STIFF - _heads * 2.0 * STIFF) * dt
	_head += _heads * dt
	life.looks(_head)
	var low: float = life.v.low
	var shakes: float = life.v.shake * sin(time * 17.0)
	# the head stays calm while the body moves under it: it turns in the world, not with the chest
	var head := Basis(Vector3.UP, _head.x) * Basis(Vector3.BACK, -_head.y - _slope.x * 0.35 + w * 0.02 * sin(2.0 * a + 0.6))
	head = Basis(Vector3.UP, 0.20 * shakes) * head * Basis(Vector3.RIGHT, life.v.tilt + 0.34 * shakes)
	var n := 5
	for i in n:
		var k := (i + 1.0) / (n + 1.0)
		var b := chest.slerp(head, k * k * (3.0 - 2.0 * k))
		var nod := (w * 0.022 * sin(2.0 * a - 0.5 * i) + 0.012 * breath) * sin(PI * k)
		b = b * Basis(Vector3.RIGHT, 0.24 * life.v.shake * sin(time * 17.0 - 1.1 + 0.2 * i))
		_set_turn("neck%d" % (i + 1), b * Basis(Vector3.BACK, nod + low * [0.62, 1.12, 1.55, 1.80, 1.75][i]))
	_set_turn("head", head)


func _tail_(hips: Basis, dt: float, a: float, w: float) -> void:
	var before := yaw
	var lies := hips
	for i in 10:
		# each piece follows the one before it a little later
		var t := _tail[i]
		t.x = lerp_angle(t.x, before, 1.0 - exp(-dt * (5.5 - 0.25 * i)))
		_tail[i] = t
		before = t.x
		var lag := angle_difference(yaw, t.x)
		var far := (i + 1.0) / 10.0
		var wave := (0.035 + 0.16 * far) * (w * sin(a + 0.6 - i * 0.42) + (1.0 - w) * 0.65 * sin(time * 0.62 - i * 0.38))
		var rise := far * (0.030 * w * sin(2.0 * a - i * 0.5) + 0.028 * sin(time * 0.9 - i * 0.3))
		var alive: float = (
			0.55 * far * life.v.lash * sin(time * 5.2 - i * 0.38) + 0.30 * far * life.v.shake * sin(time * 17.0 - 2.2 - 0.45 * i)
		)
		alive += life.v.lying * life.side * 0.13 * (i + 1)  # it lies curled
		rise += life.v.tail_up * (0.5 + 0.5 * far)
		_set_turn("tail%d" % (i + 1), Basis(Vector3.UP, lag + wave + alive) * lies * Basis(Vector3.BACK, rise))
	_off_the_ground()


func _off_the_ground() -> void:  # the tail lies on the land, never in it
	for i in 10:
		var n := "tail%d" % (i + 1)
		var b := turn[id[n]]
		var long := off[id["tail%d" % mini(i + 2, 10)]]
		_set_turn(n, b)
		var end := skeleton.transform * (at[id[n]] + b * long)
		var lacks: float = ground.call(end.x, end.z) + lerpf(0.42, 0.14, i / 9.0) - end.y
		if lacks > 0.0:
			_set_turn(n, Basis(b.z.normalized(), minf(lacks / long.length(), 1.2)) * b)


func _wing_(s: String, chest: Basis, dt: float, a: float, w: float, breath: float) -> void:
	var m := 1.0 if s == "l" else -1.0
	if m > 0.0:  # a soft spring: when the body falls, the wings come after it
		var high := at[id.chest].y
		_wing.y += ((_was_high - high) / maxf(dt, 0.001) * 0.9 - _wing.x * 46.0 - _wing.y * 7.0) * dt
		_wing.x = clampf(_wing.x + _wing.y * dt, -0.12, 0.12)
		_was_high = high
	var beat: float = (
		_wing.x + 0.020 * breath * life.v.depth + w * 0.016 * sin(a + 1.2 * m) + life.v.raise + 0.09 * life.v.rustle * sin(time * 23.0 + m)
	)
	var arm := chest * Basis(Vector3.RIGHT, -m * beat)
	_set_turn("wing_%s_arm" % s, arm)
	_set_turn("wing_%s_fore" % s, arm * Basis(Vector3.RIGHT, -m * beat * 0.5))
	var hand := arm * Basis(Vector3.RIGHT, -m * beat * 0.9)
	_set_turn("wing_%s_hand" % s, hand)
	for f in [1, 2, 3]:
		var b := hand
		for c: String in "abcd":
			var n := "wing_%s_f%d%s" % [s, f, c]
			if not id.has(n):
				break
			var late := sin(time * 1.25 - 0.7 * "abcd".find(c) - 0.4 * f) * 0.010 + w * 0.012 * sin(2.0 * a - 0.8 * "abcd".find(c))
			b = b * Basis(Vector3.RIGHT, -m * (late - _wing.x * 0.35))
			_set_turn(n, b)


func _leg(l: Dictionary, back: Transform3D) -> void:
	var b: Array = l.bones
	var body: Basis = turn[up[b[0]]]
	var hip: Vector3 = at[up[b[0]]] + body * off[b[0]]
	# the foot: flat on the land, turned as it was put down
	var n := Vector3.UP
	if l.air < 0.0 or l.air > 0.6:
		var p: Vector3 = l.at
		n = (
			Vector3(
				ground.call(p.x - 0.3, p.z) - ground.call(p.x + 0.3, p.z), 0.6, ground.call(p.x, p.z - 0.3) - ground.call(p.x, p.z + 0.3)
			)
			. normalized()
		)
	l.normal = (l.get("normal", n) as Vector3).lerp(n, 0.2).normalized()
	var face := Basis(Vector3.UP, l.yaw - yaw)
	var u: Vector3 = back.basis * l.normal
	var sole := Basis(Quaternion(Vector3.UP, u)) * face
	_wishes_of(l)
	var ball: Vector3 = back * (l.at as Vector3) + (l.plus as Vector3) + u * float(l.ball)
	var fold: float = l.fold + l.more
	var foot := sole * Basis(Vector3.BACK, l.heel + 0.35 * fold)
	var ankle: Vector3 = ball - foot * off[b[4]]
	# the hand (hind: the long bone over the foot) leans with the leg and folds while it swings
	var was := (rest[b[3]] - rest[b[0]]).lerp(l.built, going)
	var now := ankle - hip
	var lean := atan2(now.x, -now.y) - atan2(was.x, -was.y)
	var tilt: float = lean * (0.55 if l.fore else 0.35) + l.heel * 0.55 + fold * (0.75 if l.fore else 0.35)
	tilt -= life.v.lying * (0.35 if l.fore else 1.25)
	var side := (face * Vector3.BACK).slerp(body * Vector3.BACK, 0.5).normalized()
	var one := off[b[1]].length()
	var two := off[b[2]].length()
	var most := (one + two) * 0.992
	var long := off[b[3]].length()
	# The leg is far behind: it rolls over the toes, the heel comes up just as far as the leg needs it, and the knee never quite straightens.
	# Exact, not in steps: a joint that jumps from step to step is seen as a stutter (director, 2026-12-27)
	var easy := (one + two) * 0.965 + long * 0.985
	var reach := lerpf(now.length(), _at_most(now.length(), easy, 0.05), smoothstep(0.0, 0.6, now.x))
	if now.length() > reach + 0.0005 and l.heel < 1.35:
		var less: float = l.heel
		var more := 1.35
		for i in 14:
			var k := (less + more) * 0.5
			if (ball - sole * Basis(Vector3.BACK, k + 0.35 * fold) * off[b[4]] - hip).length() > reach:
				less = k
			else:
				more = k
		tilt += (more - l.heel) * 0.55
		l.heel = more
		foot = sole * Basis(Vector3.BACK, more + 0.35 * fold)
		ankle = ball - foot * off[b[4]]
		if l.air < 0.0:
			l.left_heel = l.heel
	var bone := _swung(off[b[3]].lerp(l.shin, going).normalized() * long, tilt, side)
	var firm := (one + two) * 0.975
	firm = _at_most((ankle - bone - hip).length(), firm, 0.045)
	if (ankle - bone - hip).length() > firm + 0.0005:  # too far: the hand stretches towards the hip, again only as far as needed
		var to := (ankle - hip).normalized() * long
		var less := 0.0
		var more := 1.0
		for i in 14:
			var k := (less + more) * 0.5
			if (ankle - bone.slerp(to, k) - hip).length() > firm:
				less = k
			else:
				more = k
		bone = bone.slerp(to, more)
	var wrist := ankle - bone
	var way := wrist - hip
	var d := way.length()
	l.short = d - (one + two)
	if d - (one + two) > stretched:
		stretched = d - (one + two)
		worst = [l.fore, l.air, l.done, ankle - hip, l.heel, time]
	d = clampf(d, absf(one - two) + 0.02, most)
	way = way.normalized()
	# elbows point back, knees forward
	var bend := side.cross(way).normalized() * (1.0 if l.fore else -1.0)
	if bend.x * (1.0 if l.fore else -1.0) < 0.0:
		bend = -bend
	var c := clampf((one * one + d * d - two * two) / (2.0 * one * d), -1.0, 1.0)
	var elbow := hip + (way * c + bend * sqrt(1.0 - c * c)) * one
	at[b[0]] = hip
	turn[b[0]] = _towards(off[b[1]], elbow - hip, side)
	at[b[1]] = elbow
	turn[b[1]] = _towards(off[b[2]], wrist - elbow, side)
	at[b[2]] = wrist
	turn[b[2]] = _towards(off[b[3]], ankle - wrist, side)
	at[b[3]] = ankle
	turn[b[3]] = foot
	at[b[4]] = ball
	turn[b[4]] = sole * Basis(Vector3.BACK, l.toes)


func _at_most(x: float, most: float, soft: float) -> float:  # no more than that, and it gets there without a kink
	return x if x < most - 8.0 * soft else most - soft * log(1.0 + exp((most - x) / soft))


func _swung(v: Vector3, tilt: float, side: Vector3) -> Vector3:
	return Basis(side, tilt) * (Basis(Quaternion(Vector3.BACK, side)) * v)


func _towards(was: Vector3, now: Vector3, side: Vector3) -> Basis:  # the turn that brings a bone from its rest to its new way, without twisting it
	return _frame(now, side) * _frame(was, Vector3.BACK).transposed()


func _frame(x: Vector3, side: Vector3) -> Basis:
	x = x.normalized()
	var y := side.cross(x).normalized()
	return Basis(x, y, x.cross(y))


# ---- what life.gd wants, laid over any movement
func _wished(lies: Basis) -> Basis:
	return (
		lies
		* Basis(Vector3.BACK, life.v.front + 0.14 * sin(PI * life.v.lying))
		* Basis(Vector3.RIGHT, life.v.roll)
		* Basis(Vector3.UP, life.v.twist)
	)


func _elsewhere() -> Vector3:
	return Vector3(life.v.along, -life.v.dip - LIES * life.v.lying, life.v.side)


func _shaken(_from: String, chest: Basis) -> Basis:  # a shiver runs from the head to the tail
	return chest * Basis(Vector3.RIGHT, 0.13 * life.v.shake * sin(time * 17.0 - 1.6))


func _wishes_of(l: Dictionary) -> void:
	var lying: float = life.v.lying
	l.plus = Vector3(-1.25, 0.0, 0.14 * signf(l.middle.z)) * lying if l.fore else Vector3(-0.45, 0.0, 0.42 * signf(l.middle.z)) * lying
	l.more = 0.0
	if l.fore and life.v.paw > 0.01 and signf(l.middle.z) == life.side:  # it scrapes the ground: up, ahead, and back through the grass
		var c := fposmod(life.t * 0.85, 1.0)
		var lift := sin(PI * smoothstep(0.0, 0.55, c)) if c < 0.55 else 0.0
		var ahead := lerpf(0.35, -0.75, smoothstep(0.05, 0.5, c)) if c < 0.5 else lerpf(-0.75, 0.35, smoothstep(0.5, 1.0, c))
		l.plus += Vector3(ahead, 0.62 * lift + 0.05, 0.0) * life.v.paw
		l.more = 0.9 * lift * life.v.paw


func _face() -> void:
	if not id.has("jaw"):
		return
	var head := turn[id.head]
	_set_turn("jaw", head * Basis(Vector3.BACK, life.v.jaw + 0.006 * life.breath))
	for s: String in ["l", "r"]:
		var m := 1.0 if s == "l" else -1.0
		_set_turn("eye_" + s, head * Basis(Vector3.UP, life.gaze.x) * Basis(Vector3.BACK, -life.gaze.y))
		var look := Vector3(-0.62, -0.02, 0.78 * m).normalized()
		var hinge := look.cross(Vector3.UP).normalized()
		var shut := life.shut(m > 0.0)
		var wide := 0.12 * clampf(-life.v.low * 3.0, 0.0, 1.0)
		_set_turn("lid_up_" + s, head * Basis(hinge, (1.0 - shut) * (0.66 + wide + 0.6 * life.gaze.y) - 0.10 * shut))
		_set_turn("lid_low_" + s, head * Basis(hinge, -(1.0 - shut) * (0.72 + wide)))
		_moved("ribs_" + s, "spine", Vector3(0, 0.012, 0.060 * m) * life.breath * life.v.depth)
	_moved("belly", "spine", Vector3(0, -0.050, 0) * life.breath * life.v.depth)


func _moved(n: String, on: String, by: Vector3) -> void:
	turn[id[n]] = turn[id[on]]
	skeleton.set_bone_pose_position(id[n], off[id[n]] + by)
