extends "walk.gd"
# How the dragon flies: crouches, leaps off its hind legs, beats its wings, glides, comes down on its feet. On the ground everything is as walk.gd does it.
# The beat is read from the director's film walking_to_flying.mp4 and dragon_flies_toward_camera.mp4 (2026-12-27): 1.27 s, down in 0.6 s, then the wrist leads up and the fingers trail.
enum { GROUND, LEAPS, AIR, LANDS }
const BEAT := 1.27  # seconds
const CROUCH := 0.72  # seconds until it throws up its chest
const OFF := 1.0  # and until it leaves the ground
# Where the bones of the left wing point (ahead is -x, up y, out z): upper arm, forearm, first, second, third finger; and when in a beat.
# Measured from the front in dragon_flies_toward_camera.mp4: the elbow is always bent and the wrist over the shoulder, the arm moves little, the fingers sweep far
const KEYS := [
	[
		0.00,
		[
			Vector3(0.75, 0.28, 0.60),
			Vector3(-0.35, 0.80, 0.50),
			Vector3(0.12, 0.32, 1.00),
			Vector3(0.50, -0.35, 0.75),
			Vector3(0.68, -0.68, 0.18)
		]
	],
	[
		0.11,
		[
			Vector3(0.52, 0.18, 0.80),
			Vector3(-0.45, 0.70, 0.60),
			Vector3(0.05, 0.04, 1.00),
			Vector3(0.42, -0.50, 0.75),
			Vector3(0.65, -0.70, 0.18)
		]
	],
	[
		0.23,
		[
			Vector3(0.35, 0.03, 0.95),
			Vector3(-0.52, 0.62, 0.68),
			Vector3(-0.02, -0.36, 1.00),
			Vector3(0.35, -0.72, 0.60),
			Vector3(0.60, -0.76, 0.14)
		]
	],
	[
		0.35,
		[
			Vector3(0.22, -0.05, 0.96),
			Vector3(-0.56, 0.58, 0.55),
			Vector3(-0.15, -0.80, 0.62),
			Vector3(0.25, -0.90, 0.34),
			Vector3(0.55, -0.82, 0.05)
		]
	],
	[
		0.49,
		[
			Vector3(0.28, -0.03, 0.92),
			Vector3(-0.50, 0.64, 0.45),
			Vector3(-0.22, -0.95, 0.26),
			Vector3(0.14, -1.00, 0.06),
			Vector3(0.48, -0.86, -0.12)
		]
	],
	[
		0.64,
		[
			Vector3(0.55, 0.14, 0.78),
			Vector3(-0.34, 0.85, 0.32),
			Vector3(0.16, -0.72, 0.62),
			Vector3(0.44, -0.85, 0.30),
			Vector3(0.65, -0.76, 0.00)
		]
	],
	[
		0.80,
		[
			Vector3(0.74, 0.30, 0.60),
			Vector3(-0.27, 0.90, 0.40),
			Vector3(0.34, -0.18, 0.95),
			Vector3(0.60, -0.55, 0.58),
			Vector3(0.75, -0.66, 0.10)
		]
	]
]
const GLIDES := [
	Vector3(0.42, 0.20, 0.90), Vector3(-0.58, 0.34, 0.72), Vector3(0.15, 0.0, 1.0), Vector3(0.65, -0.10, 0.75), Vector3(0.94, -0.18, 0.25)
]
const TUCKED_WINGS := [
	Vector3(0.80, 0.34, 0.48),
	Vector3(-0.70, 0.36, 0.42),
	Vector3(0.93, -0.04, 0.36),
	Vector3(0.98, -0.08, 0.16),
	Vector3(1.0, -0.14, -0.02)
]  # in a dive
# How the legs hang, turns against the body: upper, lower, hand, foot, toes. Hovering and in quick flight
const HANGS := {true: [-0.15, 0.25, 0.75, 0.95, 1.2], false: [0.05, 0.15, 0.45, 0.95, 1.2]}
const TUCKED := {true: [0.65, 0.95, 1.25, 1.5, 1.7], false: [0.75, 0.45, 1.15, 1.5, 1.65]}
# Rising it climbs the air (the director's wish): with every beat of the wings one fore leg reaches up and pulls, the hind leg across from it kicks.
# When in the cycle of two beats, then the turns of upper, lower, hand, foot, toes against the body: reaches, pulls, has pulled through, comes forward folded
const CLIMBS := {
	true:
	[
		[0.0, [-1.40, -1.75, -1.55, -0.90, -0.35]],
		[0.27, [-0.55, -1.20, -1.05, -0.15, 0.45]],
		[0.52, [0.35, -0.10, 0.35, 0.85, 1.20]],
		[0.78, [-0.30, -0.85, 0.15, 1.05, 1.45]]
	],
	false:
	[
		[0.0, [-1.05, -0.45, -0.35, 0.15, 0.35]],
		[0.25, [-0.40, -0.50, -0.05, 0.50, 0.70]],
		[0.48, [0.30, -0.60, 0.30, 1.05, 1.20]],
		[0.76, [-0.35, 0.10, 0.45, 1.05, 1.35]]
	]
}
var climbs := 0.0  # how much it climbs with its legs, 0..1
var _second := false  # the second of the two beats
var _apart := 0.0  # leaping, both fore legs reach up together, then they take turns
var mode := GROUND
var climb := 0.0  # metres a second
var wants_climb := 0.0
var beats := 0  # how many times the wings have come down
var beat := 0.94  # 0..1, at 0 the wings begin to come down
var glides := 0.0
var nose := 0.0  # up, radians
var bank := 0.0  # to the left
var since := 0.0  # seconds in this mode
var gives := 0.0  # metres the legs give way
var _gives := 0.0
var _keys := []  # for every key the turns of the five parts
var _glide: Array[Quaternion] = []
var _tucked: Array[Quaternion] = []
var _hang := [0.0, 0.0, 0.0, 0.0]


func _init(s: Skeleton3D, land_: Callable) -> void:
	super(s, land_)
	for k: Array in KEYS:
		_keys.append([k[0], _wings(k[1])])
	_glide = _wings(GLIDES)
	_tucked = _wings(TUCKED_WINGS)


func flies() -> bool:
	return mode != GROUND


func leap() -> void:
	if mode != GROUND:
		return
	mode = LEAPS
	since = 0.0
	beat = 0.94
	climb = 0.0
	_second = true
	_apart = 0.0


func aloft(p: Vector3, y: float, v: float) -> void:  # in the middle of a flight, at once
	put(p, y)
	mode = AIR
	since = 9.0
	place = p
	_high = p.y
	speed = v
	wants = v
	turning = 0.0
	lifted = 1.0
	spread = 1.0
	_apart = 1.0
	_hang = [1.0, 1.0, 1.0, 1.0]


func comes_down() -> void:  # the last metres, onto its feet
	if mode == AIR:
		mode = LANDS
		since = 0.0


func stays_up() -> void:
	if mode == LANDS:
		mode = AIR
		since = 9.0


func high() -> float:  # metres over the ground under its feet
	return place.y - _floor()


func _floor() -> float:
	var s := 0.0
	for l in legs:
		var p := _out(l.stands)
		s += ground.call(p.x, p.z)
	return s * 0.25


func put(p: Vector3, y: float) -> void:
	super(p, y)
	mode = GROUND
	spread = 0.0
	lifted = 0.0
	climb = 0.0
	climbs = 0.0
	gives = 0.0
	_hang = [0.0, 0.0, 0.0, 0.0]


func step(dt: float) -> void:
	since += dt
	if mode == GROUND:
		spread = move_toward(spread, 0.0, dt / 1.3)
		lifted = move_toward(lifted, 0.0, dt / 0.7)
		glides = move_toward(glides, 0.0, dt * 2.0)
		beat = move_toward(beat, 0.94, dt * 0.7) if spread > 0.0 else 0.94  # the wings close from above
		_gives += (-gives * 60.0 - _gives * 11.0) * dt  # the legs give way under the weight and stretch again
		gives += _gives * dt
		if spread <= 0.0 and lifted <= 0.0 and absf(gives) < 0.002:
			gives = 0.0
			_gives = 0.0
		super(dt)
		return
	time += dt
	going = move_toward(going, 0.0, dt * 2.0)
	if mode == LEAPS:
		_leaps(dt)
	else:
		_flies(dt)
	_pose(dt)


func _leaps(dt: float) -> void:
	speed = move_toward(speed, 0.0, dt * 4.0)
	turning = move_toward(turning, 0.0, dt * 2.0)
	place += Basis(Vector3.UP, yaw) * Vector3(-speed * dt, 0, 0)
	_lie(1.0 - exp(-dt * 7.0))
	var throws := smoothstep(CROUCH, OFF, since)
	spread = smoothstep(0.0, 0.6, since)
	gives = 0.50 * smoothstep(0.0, 0.5, since) * (1.0 - throws)
	lifted = throws
	nose = 0.42 * throws
	bank = 0.0
	place.y = _high
	for i in 4:
		if legs[i].air >= 0.0:  # a foot that was just stepping comes down
			_foot(legs[i], STRIDE, dt)
		elif legs[i].fore and throws > 0.35:
			_hang[i] = move_toward(_hang[i], 1.0, dt / 0.4)
	climbs = throws
	if since > CROUCH + 0.1:
		_beats(dt / BEAT * 1.25)
	if since >= OFF:
		mode = AIR
		since = 0.0
		climb = 3.0
		gives = 0.0


func _beats(by: float) -> void:
	if beat + by >= 1.0:
		_second = not _second
		beats += 1
	beat = fposmod(beat + by, 1.0)


func _turn_of(i: int) -> float:  # where in its climb is this leg
	var t := (beat + (1.0 if _second else 0.0)) * 0.5
	return fposmod(t + [0.58, 0.0, 0.08, 0.5][i] * (1.0 if i % 2 == 0 else _apart), 1.0)


func _flies(dt: float) -> void:
	var up_first := mode == AIR and since < 1.3  # it still leaps
	speed = move_toward(speed, wants, dt * (5.5 if wants > speed else 7.0))
	turning = lerpf(turning, wants_turn, 1.0 - exp(-dt * 1.8))
	yaw += turning * dt
	var rises := maxf(wants_climb, 6.5) if up_first else wants_climb
	climb = lerpf(climb, rises, 1.0 - exp(-dt * (4.0 if up_first else 1.7)))
	if mode == LANDS:
		climb = maxf(climb, -maxf(high() * 1.1, 0.9)) if climb < 0.0 else climb
	place += Basis(Vector3.UP, yaw) * Vector3(-speed * dt, climb * dt, 0)
	_high = place.y
	var quick := clampf(speed / 14.0, 0.0, 1.3)
	var lands := 1.0 if mode == LANDS else 0.0
	nose = lerpf(
		nose,
		0.26 * climbs + lerpf(0.30, 0.03, minf(quick, 1.0)) + clampf(climb * 0.035, -0.32, 0.28) * minf(quick + 0.3, 1.0) + 0.10 * lands,
		1.0 - exp(-dt * 2.6)
	)
	bank = lerpf(bank, clampf(turning * (0.25 + 0.75 * quick), -0.75, 0.75), 1.0 - exp(-dt * 2.5))
	lifted = 1.0
	spread = 1.0
	# it glides when it sinks, and now and then when it is quick
	var may := quick > 0.55 and mode == AIR and climb < 0.8 and not up_first
	var glide := 1.0 if may and (climb < -1.5 or sin(time * 0.75) > -0.1) else 0.0
	glides = move_toward(glides, glide, dt * 1.5)
	_beats(dt / BEAT * (1.0 + 0.18 * clampf(climb * 0.2, -0.5, 1.2) + 0.1 * lands))
	_apart = move_toward(_apart, 1.0, dt / 0.9)
	var rises_ := smoothstep(1.0, 4.5, climb) * (1.0 - 0.55 * minf(quick, 1.0)) if mode == AIR else 0.0
	climbs = lerpf(climbs, rises_, 1.0 - exp(-dt * 3.0))
	var down_ := high()
	for i in 4:
		var l := legs[i]
		if mode == LANDS and down_ < (1.5 if l.fore else 2.2):  # the hind feet reach first
			_hang[i] = move_toward(_hang[i], 0.0, dt / 0.55)
			l.at = land(_out(l.stands))
			l.yaw = yaw
			l.air = -1.0
		elif l.fore or down_ > 0.75 or _hang[i] > 0.0:
			_hang[i] = move_toward(_hang[i], 1.0, dt / 0.45)
	if mode == LANDS and down_ <= 0.02:
		_touches()


func _touches() -> void:
	mode = GROUND
	since = 0.0
	_gives = clampf(-climb, 0.5, 3.0) * 1.6
	gives = 0.0
	climb = 0.0
	bank = 0.0
	climbs = 0.0
	going = 0.0
	for l in legs:
		l.at = land(_out(l.stands))
		l.yaw = yaw
		l.air = -1.0
		l.heel = 0.0
		l.fold = 0.0
		l.toes = 0.0
	_lie(1.0)
	place.y = _high
	_was_high = 0.0


func _pose(dt: float) -> void:
	if mode == GROUND and spread <= 0.0 and lifted <= 0.0 and gives == 0.0 and life.v.wings < 0.001:
		super(dt)
		return
	var a := phase * TAU
	var w := going
	var breath: float = life.breath
	skeleton.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(place.x, _high, place.z))
	var back := skeleton.transform.affine_inverse()
	var b := beat * TAU
	var works := lifted * (1.0 - glides)  # how hard the wings beat
	var stands := Basis(Vector3.BACK, -_slope.x) * Basis(Vector3.RIGHT, -_slope.y)
	var flight := Basis(Vector3.RIGHT, bank) * Basis(Vector3.BACK, -nose - 0.05 * works * sin(b - 0.6))
	var lies := _wished(stands.slerp(flight, lifted))
	# the body rises while the wings come down
	var quick := clampf(speed / 14.0, 0.0, 1.0)
	var bob := w * (0.045 * cos(2.0 * a - 0.9) - DROP) - _sinks * (1.0 - lifted) - gives
	bob += works * lerpf(0.40, 0.24, quick) * sin(b - 1.3) * (1.0 if mode != LEAPS else 0.0)
	# nothing alive is even: it drifts and rolls a little, slower than it beats
	var drift := Vector2(sin(time * 1.13) + 0.6 * sin(time * 1.91 + 1.0), sin(time * 0.87 + 2.0) + 0.6 * sin(time * 1.57)) * lifted
	lies = lies * Basis(Vector3.RIGHT, 0.030 * drift.x) * Basis(Vector3.UP, 0.022 * drift.y)
	var pivot := CENTER.lerp(rest[id.pelvis], 1.0 if mode == LEAPS else 0.0)  # it rears up over its hind legs
	_place(
		"pelvis",
		pivot + lies * (rest[id.pelvis] - pivot) + Vector3(0, bob, 0.10 * drift.x) + _elsewhere(),
		lies * Basis(Vector3.BACK, 0.075 * works * sin(b - 0.5)) * Basis(Vector3.UP, 0.05 * drift.x)
	)
	var chest := lies * Basis(Vector3.UP, turning * 0.12 - 0.03 * drift.x) * Basis(Vector3.BACK, -0.07 * works * sin(b - 0.1))
	var reach := climbs * lifted * _apart * cos((beat + (1.0 if _second else 0.0)) * PI)  # the shoulder goes up with the leg that reaches
	chest = chest * Basis(Vector3.UP, -0.15 * reach) * Basis(Vector3.RIGHT, -0.12 * reach)
	chest = _shaken("pelvis", chest)
	_set_turn("spine", turn[id.pelvis].slerp(chest, 0.45))
	_set_turn("chest", chest)
	_neck(chest, dt, a, w, breath)
	_stretch(chest)
	_tail_(turn[id.pelvis], dt, a, w)
	for i in 10:
		var far := (i + 1.0) / 10.0
		var n := "tail%d" % (i + 1)
		var up_down := works * 0.20 * far * sin(b - 0.9 - i * 0.42) + lifted * 0.10 * far * sin(time * 0.8 - i * 0.3)
		var aside := lifted * (0.10 + 0.42 * far) * sin(time * 2.05 - i * 0.40) * (1.0 - 0.45 * quick)  # it swings over two beats, the tip last
		_set_turn(n, Basis(Vector3.UP, aside) * turn[id[n]] * Basis(Vector3.BACK, up_down))
	for s: String in ["l", "r"]:
		_wing_(s, chest, dt, a, w, breath)
		_spread(s, chest)
	var lacks := -1.0
	for i in 4:
		if _hang[i] < 1.0:
			_leg(legs[i], back)
		if _hang[i] > 0.0 or mode != GROUND:
			_hangs(i)
		if mode == GROUND:
			lacks = maxf(lacks, legs[i].short)
	if mode == GROUND:
		for i in 4:
			_hang[i] = move_toward(_hang[i], 0.0, dt / 0.3)
		var deep := clampf(_sinks + lacks + 0.03, 0.0, 0.5)
		_sinks = lerpf(_sinks, deep, 1.0 - exp(-dt * (14.0 if deep > _sinks else 1.5)))
	else:
		_sinks = move_toward(_sinks, 0.0, dt)
	_face()
	for i in turn.size():
		var p := up[i]
		skeleton.set_bone_pose_rotation(i, (turn[p].transposed() * turn[i] if p >= 0 else turn[i]).get_rotation_quaternion())
	skeleton.set_bone_pose_position(id.pelvis, at[id.pelvis])


func _stretch(chest: Basis) -> void:  # the quicker, the farther the neck reaches ahead; the head stays level
	var much := lifted * (0.18 + 0.62 * clampf(speed / 16.0, 0.0, 1.0))
	var head := turn[id.head]
	var sways := lifted * 0.07 * sin(time * 1.13 + 0.6)
	much += lifted * (1.0 - glides) * 0.10 * sin(beat * TAU - 1.0)  # it catches the up and down of the body, so that the head stays calm
	for i in 5:
		var n := "neck%d" % (i + 1)
		_set_turn(
			n,
			(
				Basis(Vector3.RIGHT, sways * [1.0, 0.9, 0.3, -0.5, -1.0][i])
				* chest.slerp(turn[id[n]], 0.6)
				* Basis(Vector3.BACK, much * [0.55, 0.9, 1.0, 0.85, 0.5][i])
			)
		)
	_set_turn("head", head)


# ---- wings
func _way(n: String, to: String) -> Vector3:
	return (rest[id[to]] - rest[id[n]]).normalized()


func _wings(ways: Array) -> Array[Quaternion]:  # turns of upper arm, forearm and the three fingers that point them that way. The skin between them gives the twist
	var was := [
		_way("wing_l_arm", "wing_l_fore"),
		_way("wing_l_fore", "wing_l_hand"),
		_way("wing_l_f1a", "wing_l_f1d"),
		_way("wing_l_f2a", "wing_l_f2c"),
		_way("wing_l_f3a", "wing_l_f3c")
	]
	var now := ways.map(func(v: Vector3) -> Vector3: return v.normalized())
	var out: Array[Quaternion] = []
	for i in 5:
		var one := [0, 1] if i < 2 else [4, 2]
		var skin_was := (was[one[0]] as Vector3).cross(was[one[1]]).normalized()
		var skin_now := (now[one[0]] as Vector3).cross(now[one[1]]).normalized()
		var q := (_frame(now[i], skin_now) * _frame(was[i], skin_was).transposed()).get_rotation_quaternion()
		out.append(q)
	return out


func _beaten(i: int, t: float) -> Quaternion:  # one part of the wing at this time of the beat, softly through the keys
	t = fposmod(t, 1.0)
	var n := _keys.size()
	var k := n - 1
	while k > 0 and _keys[k][0] > t:
		k -= 1
	var from: float = _keys[k][0]
	var to: float = _keys[(k + 1) % n][0] + (1.0 if k + 1 == n else 0.0)
	var before: float = _keys[(k - 1 + n) % n][0] - (1.0 if k == 0 else 0.0)
	var after: float = _keys[(k + 2) % n][0] + (1.0 if k + 2 >= n else 0.0)
	var a: Quaternion = _keys[k][1][i]
	var b: Quaternion = _keys[(k + 1) % n][1][i]
	return a.spherical_cubic_interpolate_in_time(
		b, _keys[(k - 1 + n) % n][1][i], _keys[(k + 2) % n][1][i], (t - from) / (to - from), to - from, before - from, after - from
	)


func _spread(s: String, chest: Basis) -> void:
	var opened := maxf(spread, life.v.wings)
	if opened <= 0.0:
		return
	var m := 1.0 if s == "l" else -1.0
	var parts: Array[Basis] = []
	var quick := clampf(speed / 14.0, 0.0, 1.0)
	# each wing for itself: a little earlier or later, a little more or less, and in a glide it feels for the air
	var own := sin(time * 0.93 + m) + 0.6 * sin(time * 2.17 + 2.4 * m)
	var shallow := (0.55 * (1.0 - smoothstep(1.0, 7.0, high())) if mode != LEAPS else 0.0) + 0.05 * (1.0 + own)  # no room under it: smaller beats
	# hovering the skin stands against the wind like a sail, in quick flight it lies flat
	var tilt := lerpf(0.12 + nose, 0.80 * (1.0 - 0.6 * maxf(cos(beat * TAU), 0.0)), quick) * (1.0 - glides) * lifted  # raised, it does not lean ahead
	var high_up := 1.0 - smoothstep(CROUCH + 0.05, OFF, since) if mode == LEAPS else 0.0  # before the leap they reach up
	for i in 5:
		var q := _beaten(
			i, beat + 0.05 * life.v.wings * (1.0 - lifted) * sin(time * 3.1 + 0.5 * m) + 0.012 * own - [0.0, 0.015, 0.04, 0.035, 0.03][i]
		)  # the tip comes a little later than the shoulder
		q = q.slerp(_keys[2][1][i], shallow)
		q = q.slerp(_glide[i], glides * 0.96)
		q = q.slerp(_tucked[i], clampf(life.v.tuck + 0.30 * maxf(bank * m, 0.0), 0.0, 1.0) * lifted)  # diving both, in a turn the inner one
		var b := Basis(Vector3.BACK, tilt) * Basis(q)
		if high_up > 0.0:
			b = Basis(Vector3.BACK, -0.25 * high_up) * Basis(Vector3.RIGHT, -0.42 * high_up) * b
		if glides > 0.0:  # the tips rise and sink in the wind
			b = Basis(Vector3.RIGHT, -glides * [0.02, 0.04, 0.09, 0.08, 0.05][i] * own) * b
		if m < 0.0:  # the other side is its mirror
			b = Basis(b.x * Vector3(1, 1, -1), b.y * Vector3(1, 1, -1), -b.z * Vector3(1, 1, -1))
		parts.append(b)
	var k: float = opened
	var lay := func(n: String, b: Basis) -> void:
		_set_turn(n, turn[id[n]].slerp(chest * b, k).orthonormalized() if k < 1.0 else (chest * b).orthonormalized())
	lay.call("wing_%s_arm" % s, parts[0])
	lay.call("wing_%s_fore" % s, parts[1])
	lay.call("wing_%s_hand" % s, parts[1].slerp(parts[2], 0.6))
	# the fingers bend against the air: up while the wing comes down, down while it goes up
	var push := (
		(1.0 - glides) * 0.17 * sin((beat - 0.02) * TAU)
		+ 0.05 * glides * (1.0 + 0.6 * sin(time * 2.1 + m) + 0.4 * sin(time * 3.7 + 2.0 * m))
	)
	for f in [1, 2, 3]:
		var b := parts[f + 1]
		for c: String in "abcd":
			var n := "wing_%s_f%d%s" % [s, f, c]
			if not id.has(n):
				break
			if c != "a":
				b = b * Basis(Vector3(0.1, 1.0, 0.0).normalized(), m * push * [1.0, 0.85, 0.7][f - 1])
			lay.call(n, b)


# ---- legs in the air
func _hangs(i: int) -> void:
	var l := legs[i]
	var k := smoothstep(0.0, 1.0, _hang[i])
	if k <= 0.0:
		return
	var b: Array = l.bones
	var body: Basis = turn[up[b[0]]]
	var quick := clampf(speed / 13.0, 0.0, 1.0)
	at[b[0]] = at[up[b[0]]] + body * off[b[0]]
	var pulls := _climbing(l.fore, _turn_of(i)) if climbs > 0.001 else []
	for n in 5:
		var angle: float = lerpf(HANGS[l.fore][n], TUCKED[l.fore][n], quick)
		angle += (0.07 + 0.02 * n) * sin(time * 1.3 + 1.9 * i - 0.4 * n)  # no leg hangs like the other
		angle += (0.05 + 0.035 * n) * sin(beat * TAU - 0.5 * n - (0.0 if l.fore else 0.8) + (0.9 if i > 1 else 0.0)) * (1.0 - glides * 0.8)
		if climbs > 0.001:
			angle = lerpf(angle, pulls[n] + 0.04 * sin(time * 1.3 + 1.9 * i - 0.4 * n), climbs)
		turn[b[n]] = turn[b[n]].slerp(body * Basis(Vector3.BACK, angle), k).orthonormalized()
		if n > 0:
			at[b[n]] = at[b[n - 1]] + turn[b[n - 1]] * off[b[n]]


func _climbing(fore: bool, t: float) -> Array:  # softly through the four poses
	var keys: Array = CLIMBS[fore]
	var k := 3
	while keys[k][0] > t:
		k -= 1
	var next: float = keys[k + 1][0] if k < 3 else 1.0
	var s := (t - (keys[k][0] as float)) / (next - (keys[k][0] as float))
	var out := []
	for n in 5:
		out.append(cubic_interpolate(keys[k][1][n], keys[(k + 1) % 4][1][n], keys[(k + 3) % 4][1][n], keys[(k + 2) % 4][1][n], s))
	return out
