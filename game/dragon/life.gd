extends RefCounted
# What makes the dragon a living thing: it breathes, blinks, looks where something is, shifts its weight, and does small things of its own (ACTS),
# others when it rests, is met, is ridden, flies or sleeps. It never moves a bone: it only says what it wants (v), and walk.gd and fly.gd lay that over their movement.
# Every wish comes softly and goes softly, so one thing may break off another at any time.
const SOFT := {  # how quickly each wish comes, per second
	"low": 2.6,  # 0 neck as in the sculpture, 1 the head at the ground, less than 0 stretched up
	"nod": 6.0,  # head up, radians
	"turn": 4.0,  # head to its left
	"tilt": 4.0,  # head laid to the side
	"jaw": 11.0,  # open, radians
	"lids": 14.0,  # 1 closed
	"wink": 9.0,  # opens one eye of a sleeper
	"dip": 3.0,  # body down, metres
	"front": 3.0,  # shoulders lower than the hips, radians
	"along": 3.0,  # body back, metres
	"side": 1.6,  # weight on its left legs, metres
	"roll": 2.0,
	"twist": 2.0,
	"wings": 2.6,  # opened on the ground
	"raise": 4.0,  # wings held a little higher
	"tuck": 3.0,  # wings drawn in, in the air
	"lash": 4.0,  # the tail beats
	"tail_up": 2.5,
	"lying": 1.1,
	"shake": 9.0,
	"rustle": 9.0,
	"depth": 1.6,  # of a breath
	"paw": 9.0
}
const LONG := {  # seconds
	"yawn": 4.4,
	"roar": 5.2,
	"shake": 2.0,
	"stretch": 6.4,
	"sniff": 6.0,
	"paw": 3.5,
	"wings": 5.0,
	"groom": 6.5,
	"sky": 4.5,
	"snort": 1.1,
	"greets": 4.5,
	"lash": 3.0,
	"startle": 1.3,
	"alert": 1.7,
	"lie": 50.0
}
const RESTS := ["yawn", "shake", "stretch", "sniff", "sniff", "paw", "wings", "groom", "groom", "sky", "snort", "lash", "lie", "roar"]  # what it may do of its own when nobody is near
const MET := ["snort", "shake", "lash", "yawn", "paw", "wings"]  # and with somebody beside it
const RIDDEN := ["snort", "shake", "yawn", "sniff", "sky", "lash"]  # and under a rider who stands still
var v := {}  # the wishes as they are now
var _mid := {}
var want := {}
var act := ""
var t := 0.0  # seconds in it
var side := 1.0  # to which side it does it
var bored := 6.0  # seconds until the next
var breath := 0.0  # -1 out, 1 in
var _air := 0.0
var effort := 0.0  # 0 rested, 1 out of breath
var blink := 0.0  # seconds of a blink left
var _next_blink := 3.0
var held := Vector2.ZERO  # where the head is meant to point
var gaze := Vector2.ZERO  # where the eyes look, against the head
var _glance := Vector2.ZERO
var _glance_for := 0.0
var _cocks := 0.0
var _cocks_for := 0.0
var friend := false  # he has found the smell on them (scent.gd)
var knows := 0.0  # seconds somebody has been near
var alone := 99.0
var fright := Vector3.INF  # it still looks there
var _fright_for := 0.0
var _calm := 0.0  # seconds it can not be frightened again
var _was := ""  # what it did in the last frame, to notice a change
var asleep := false
var luck := RandomNumberGenerator.new()


func _init() -> void:
	luck.randomize()
	for k: String in SOFT:
		v[k] = 0.0
		_mid[k] = 0.0
	v.depth = 1.0
	_mid.depth = 1.0


func play(n: String) -> void:
	act = n
	t = 0.0
	side = 1.0 if luck.randf() < 0.5 else -1.0


func stop() -> void:
	if act != "startle":
		act = ""
	asleep = false


func busy() -> float:  # seconds it wants to stand still for this
	if v.lying > 0.04 or v.dip > 0.35:
		return 1.0
	return LONG[act] - t + 0.4 if act != "" else 0.0


func ready() -> bool:  # stands on its feet and may go
	return v.lying < 0.12 and v.dip < 0.5


func hears(at: Vector3, from: Vector3, loud: float) -> void:  # something bursts there
	if _calm > 0.0 or at.distance_to(from) > loud:
		return
	fright = at
	_fright_for = 4.0
	_calm = 7.0
	asleep = false
	play("startle")


# who: nobody, somebody near, a rider. All that it notices comes in here
func tick(dt: float, w: RefCounted, who := Vector3.INF, runs := 0.0, night := false, rider := 0, mounts := 0) -> void:
	for k: String in SOFT:
		want[k] = 0.0
	want.depth = 1.0
	t += dt
	_calm -= dt
	_fright_for -= dt
	var stands: bool = w.going < 0.05 and not w.flies() and w.spread < 0.05
	var near := INF
	if who != Vector3.INF:
		near = Vector2(who.x - w.place.x, who.z - w.place.z).length()
	_breathes(dt, w)
	_blinks(dt)
	_stands(w)
	if w.flies():
		_in_flight(w)
	else:
		_on_foot(w)
	if rider == 0:
		_meets(dt, w, who, near, runs, stands)
	if mounts != 0:  # it makes itself small for whoever climbs up or down
		stop()
		want.dip = 0.85
		want.roll = 0.05 * mounts
		want.low = 0.2
	# what it does of its own
	if act != "" and t >= (LONG[act] as float) and not (act == "lie" and (night or asleep and near < 9.0)):
		if act == "lie":
			asleep = false
			bored = 1.2  # it stretches after a sleep
			_was = "lay"
		act = ""
	if act != "" and act not in ["startle", "alert", "snort", "shake"] and not stands and not (act == "roar" and w.flies()):
		stop()
	if _was == "flew" and stands:  # down again: it shakes the wind off
		_was = ""
		play("shake")
	if act == "" and stands and mounts == 0:
		bored -= dt
		if bored < 0.0:
			bored = luck.randf_range(3.0, 8.0) if rider == 0 else luck.randf_range(9.0, 18.0)
			var from: Array = RIDDEN if rider != 0 else MET if near < 13.0 else RESTS
			var n: String = from[luck.randi() % from.size()]
			if _was == "lay":
				n = "stretch"
				_was = ""
			elif night and rider == 0 and near > 6.0:
				n = "lie"
			play(n)
	if act != "":
		_acts(near, who)
	for k: String in SOFT:
		var q := 1.0 - exp(-dt * (SOFT[k] as float) * 1.7)
		_mid[k] = lerpf(_mid[k], want[k], q)
		v[k] = lerpf(v[k], _mid[k], q)


func _breathes(dt: float, w: RefCounted) -> void:
	var works := 0.0
	if w.flies():
		works = 0.75 * (1.0 - w.glides) + 0.5 * clampf(w.climb * 0.15, 0.0, 1.0)
	elif w.speed > 4.0:
		works = 1.0
	effort = move_toward(effort, minf(works, 1.0), dt * (0.09 if works > effort else 0.06))
	var pace := lerpf(1.25, 4.6, effort) * (0.62 if asleep else 1.0)
	_air = fposmod(_air + dt * pace, TAU)
	breath = sin(_air + 0.35 * sin(_air))  # in more quickly than out
	want.depth = 1.0 + effort * 1.1 + (0.7 if asleep else 0.0)
	want.jaw = effort * effort * (0.13 + 0.05 * breath)  # it pants


func _blinks(dt: float) -> void:
	blink = maxf(blink - dt, 0.0)
	_next_blink -= dt
	if _next_blink < 0.0:
		blink = 0.24
		_next_blink = 0.32 if luck.randf() < 0.2 else luck.randf_range(2.0, 6.5)


func shut(left: bool) -> float:  # how far closed is this eye
	var b := sin(PI * clampf(blink / 0.24, 0.0, 1.0)) ** 0.7
	var open: float = v.wink if left == (side > 0.0) else v.wink * 0.35
	return clampf(maxf(b, v.lids * (1.0 - open)), 0.0, 1.0)


func _stands(w: RefCounted) -> void:  # nobody stands on four legs like a table
	var still: float = (1.0 - w.going) * (1.0 - w.lifted) * (1.0 - v.lying)
	var a: float = sin(w.time * 0.23) + 0.7 * sin(w.time * 0.41 + 1.7)
	want.side = still * 0.085 * a
	want.roll = still * 0.022 * a
	want.twist = still * 0.035 * sin(w.time * 0.19 + 0.8)
	want.front = still * 0.018 * sin(w.time * 0.31)


func _on_foot(w: RefCounted) -> void:
	var hurry := clampf((w.speed - 3.4) / 1.4, 0.0, 1.0)
	want.low += 0.24 * hurry + clampf(absf(w._slope.x) * 0.9, 0.0, 0.22) * w.going  # it leans into the climb, and looks where it treads
	want.raise += 0.10 * hurry
	want.tail_up += 0.10 * hurry
	want.turn += clampf(w.wants_turn * 0.55, -0.4, 0.4)  # the head goes first
	want.roll += clampf(-w.turning * w.speed * 0.022, -0.05, 0.05)


func _in_flight(w: RefCounted) -> void:
	want.turn += clampf(w.wants_turn * 0.75, -0.6, 0.6)
	want.nod += clampf(w.climb * 0.03, -0.3, 0.2)
	want.tuck = clampf((-w.climb - 2.5) / 3.0, 0.0, 1.0) * clampf((w.speed - 8.0) / 6.0, 0.0, 1.0)  # it falls like a falcon
	want.nod += 0.22 * w.climbs  # looks where it climbs to
	if w.mode == w.LANDS or w.climb < -1.0 and w.high() < 14.0:
		want.nod -= 0.55  # looks where it will stand
	if w.mode == w.LEAPS:
		want.jaw = 0.22
		want.nod += 0.12
	elif w.climb > 2.0:
		want.jaw += 0.05 + 0.07 * maxf(sin(w.beat * TAU), 0.0)  # breathes out with every beat
	_was = "flew"


func _meets(dt: float, w: RefCounted, who: Vector3, near: float, runs: float, stands: bool) -> void:
	if near > 24.0:
		alone += dt
		knows = 0.0
		return
	if knows == 0.0 and alone > 12.0 and act != "lie" and not w.flies():
		play("alert")
	alone = 0.0
	knows += dt
	if asleep or not stands:
		return
	if near < 9.0 and runs > 5.5 and _calm <= 0.0:
		hears(who, w.place, 99.0)
	if near < 15.0 and act == "":
		_cocks_for -= dt
		if _cocks_for < 0.0:
			_cocks = [0.0, 0.0, 0.30, -0.30, 0.18, -0.18][luck.randi() % 6]
			_cocks_for = luck.randf_range(1.6, 4.5)
		want.tilt += _cocks * smoothstep(15.0, 7.0, near)
		# it bends down to whoever stands before it, but never into them
		var neck: Vector3 = w.place + Basis(Vector3.UP, w.yaw) * Vector3(-1.9, 0, 0)
		var room := Vector2(who.x - neck.x, who.z - neck.z).length()
		want.low += 0.92 * smoothstep(3.8, 6.4, room) * smoothstep(15.0, 9.5, near)
		want.dip += 0.30 * smoothstep(10.0, 7.0, near)
		var draws := fposmod(knows, 6.5)  # it takes in the smell
		if draws > 4.6 and near < 10.0:
			want.nod += 0.035 * sin(knows * 21.0)
			want.jaw += 0.035
			want.depth += 0.4
		if not friend and knows > 7.0:  # nothing: they are not the one he looks for
			want.low *= 0.15
			want.dip = 0.0
			want.turn += 0.55 * (1.0 if fposmod(knows, 26.0) < 13.0 else -0.55)
			want.raise += 0.08
		elif friend and knows > 6.0 and runs < 0.3 and near < 8.0 and fposmod(knows, 9.0) < 1.0:  # a slow blink: it trusts them
			want.lids = 1.0


func _b(from: float, to: float, soft := 0.5) -> float:  # 1 between these seconds of an act
	return smoothstep(from, from + soft, t) * (1.0 - smoothstep(to - soft, to, t))


func _acts(near: float, who: Vector3) -> void:
	match act:
		"yawn":
			var e := _b(0.5, 3.5, 0.9)
			want.jaw = 0.62 * e + 0.09 * _b(3.6, 4.2, 0.2)
			want.lids = 0.9 * _b(0.8, 3.7, 0.7)
			want.nod += 0.34 * e
			want.low -= 0.22 * e
			want.tilt += 0.14 * side * e
			want.depth += 1.3 * e
			want.tail_up += 0.12 * e
		"roar":  # draws in air, then lets the whole valley hear it
			var draws := _b(0.0, 0.9, 0.4)
			var e := _b(0.75, 4.4, 0.35)
			want.low = -0.25 * draws + 0.12 * e
			want.depth += 1.5 * draws
			want.jaw = (0.56 + 0.05 * sin(t * 27.0)) * e
			want.nod += 0.10 * draws + 0.30 * e + 0.02 * sin(t * 31.0) * e
			want.front -= 0.07 * e
			want.wings = 0.70 * e if _was != "flew" else 0.0  # in the air they have work to do
			want.tail_up += 0.22 * e
			want.lids = 0.25 * e
		"shake":
			var e := _b(0.0, 1.7, 0.35)
			want.shake = e
			want.rustle = e
			want.lids = 0.8 * e
			want.dip += 0.14 * e
			want.low += 0.18 * e
		"stretch":  # down in front, the rump high, then long to the back
			var e := _b(0.0, 3.8, 1.0)
			var f := _b(3.4, 5.8, 0.9)
			want.front += 0.23 * e - 0.07 * f
			want.dip += 0.42 * e
			want.along += 0.38 * e - 0.30 * f
			want.low += 0.30 * e + 0.32 * f
			want.nod += 0.42 * e
			want.tail_up += 0.32 * e
			want.wings = 0.62 * _b(0.9, 3.9, 0.9)
			want.jaw = 0.40 * _b(1.4, 3.3, 0.6)
			want.lids = 0.85 * _b(1.2, 3.4, 0.5)
			want.rustle = 0.7 * _b(4.6, 5.8, 0.3)
		"sniff":
			var e := _b(0.0, 5.6, 1.0)
			want.low = 1.22 * e
			want.dip += 0.42 * e
			want.front += 0.10 * e
			want.turn += 0.42 * sin(t * 1.15 * side) * e
			want.nod += (-0.62 + 0.05 * sin(t * 20.0) * float(fposmod(t, 1.5) > 0.7)) * e
			want.jaw = 0.04 * e
		"paw":
			var e := _b(0.2, 3.3, 0.4)
			want.paw = e
			want.low += 0.62 * e
			want.nod -= 0.40 * e
			want.turn += 0.22 * side * e
			want.side -= 0.16 * side * e
			want.roll -= 0.03 * side * e
		"wings":  # opens them, feels the wind, and lays them on again
			var e := _b(0.2, 4.0, 0.9)
			want.wings = e
			want.low -= 0.18 * e
			want.nod += 0.10 * e
			want.front -= 0.05 * e
			want.depth += 0.8 * e
			want.rustle = 0.8 * _b(4.0, 4.9, 0.25)
		"groom":  # nibbles at its flank
			var e := _b(0.0, 6.0, 1.1)
			want.turn = 1.95 * side * e
			want.low += 0.30 * e
			want.nod -= 0.38 * e
			want.tilt += 0.24 * side * e
			want.twist += 0.10 * side * e
			want.jaw = (0.10 + 0.08 * sin(t * 13.0)) * float(fposmod(t, 1.9) < 1.1) * _b(1.4, 5.2, 0.4)
			want.lids = 0.45 * e
			want.raise += 0.10 * e
		"sky":
			var e := _b(0.0, 4.2, 1.0)
			want.nod += 0.52 * e
			want.low -= 0.15 * e
			want.turn += 0.5 * side * sin(t * 0.9) * e
		"snort":
			want.nod += 0.12 * _b(0.0, 0.4, 0.2) - 0.24 * _b(0.3, 0.8, 0.15)
			want.jaw = 0.13 * _b(0.3, 0.8, 0.12)
			want.depth += 1.2
		"greets":  # he knows this smell: the head goes down to them, the eyes close, a long breath
			var e := _b(0.0, 4.4, 0.9)
			want.low += 0.30 * e
			want.dip += 0.42 * e
			want.lids = _b(0.7, 3.6, 0.8)
			want.depth += 1.4 * e
			want.tail_up += 0.15 * e
		"lash":
			want.lash = _b(0.0, 2.8, 0.5)
		"alert":  # who is that?
			var e := _b(0.0, 1.6, 0.3)
			want.low = -0.30 * e
			want.nod += 0.06 * e
			want.raise += 0.12 * e
			want.depth = 0.3
			want.tail_up += 0.15 * e
		"startle":
			var e := _b(0.0, 1.2, 0.12)
			want.low = -0.42 * e
			want.along += 0.45 * e
			want.dip += 0.30 * e
			want.front -= 0.06 * e
			want.wings = 0.45 * e
			want.jaw = 0.20 * e
			want.lash = 0.8 * e
			want.lids = 0.0
			blink = 0.0
		"lie":
			want.lying = 1.0
			want.low = 0.42
			want.raise = -0.16
			want.side = 0.0
			want.turn = 0.35 * side
			if v.lying > 0.93 and t > 8.0:
				asleep = true
			if asleep:
				want.low = 1.12
				want.nod = 0.02
				want.raise = -0.30
				want.turn = 0.75 * side
				want.lids = 1.0
				want.tilt = 0.10 * side
				want.wink = 0.6 if near < 9.0 else 0.0  # sleeps, but one eye sees who comes
				want.lash = 0.12 if fposmod(t, 14.0) > 12.5 else 0.0
			elif t > 4.5:
				want.lids = 0.35 + 0.3 * smoothstep(5.0, 8.0, t)


func aims(w: RefCounted, dt: float) -> Vector2:  # where the head points: to its left, up
	var to := Vector2(clampf(w.turning * 0.8, -0.5, 0.5), 0.0)
	var at: Vector3 = w.looks_at
	if _fright_for > 0.0 and act != "startle" or act == "startle" and t < 1.2:
		at = fright if _fright_for > 0.0 else at
	var free: bool = act in ["", "alert", "startle", "snort", "lash", "paw", "wings"]
	if asleep or not free or act == "lie":
		at = Vector3.INF
	if at != Vector3.INF:
		var eye: Vector3 = w.skeleton.transform.affine_inverse() * at - (w.at[w.id.head] + Vector3(-0.8, 0.1, 0))
		var aside := atan2(eye.z, -eye.x)
		if absf(aside) < 2.6:
			to = Vector2(clampf(aside, -1.55, 1.55), clampf(atan2(eye.y, Vector2(eye.x, eye.z).length()), -1.0, 0.55))
	elif free:
		_glance_for -= dt
		if _glance_for < 0.0:  # something else catches its eye
			var far: float = lerpf(0.85, 0.30, w.going) * (1.0 - 0.5 * w.lifted)
			_glance = Vector2(luck.randf_range(-far, far), luck.randf_range(-0.22, 0.16)) if luck.randf() < 0.75 else Vector2.ZERO
			_glance_for = luck.randf_range(1.2, 4.8)
		to += _glance
	to += Vector2(v.turn, v.nod)
	if held.distance_to(to) > 0.06:  # small things only the eyes follow
		if absf(held.x - to.x) > 0.6 and blink <= 0.0:
			blink = 0.24  # whoever turns the head far, blinks
		held = to
	return held


func looks(head: Vector2) -> void:  # the eyes are there before the head
	gaze = Vector2(clampf(held.x - head.x, -0.38, 0.38), clampf(held.y - head.y, -0.25, 0.25))
