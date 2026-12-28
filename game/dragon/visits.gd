extends RefCounted
# When the dragon is there. It lives far away: now and then it crosses the sky, and nobody needs to do anything for it.
# These flights follow only the clock of the world, which all its players share: everybody sees the same dragon at the same place, and nothing has to be sent.
# The developer tool can call it (dev/parts.gd, "dragon"): over() now, lands() before the player, goes() away again.
enum { AWAY, OVER, COMES, HERE, GOES }
const EVERY := 600.0  # seconds: once in each such piece of time it crosses the sky
const FIRST := [90.0, 300.0]  # so long after the piece has begun it is over its middle
const LONG := 1800.0  # metres before and behind the middle: farther off it is a speck of a few pixels
const PACE := 21.0  # metres a second
const ROUND := 95.0  # metres, when it circles
const HIGH := [55.0, 95.0]  # metres over the hills
const OVER_THESE: Array[Vector2] = [Vector2(20, -40), Vector2(20, -40), Vector2(330, -150), Vector2(700, -60), Vector2(1500, -120)]  # the start (the first flight always), the town, the way to the red land
const GIVES_UP := 60.0  # seconds: then it lands wherever it can
var main: Node3D
var dragon: Node3D
var walk: RefCounted
var role := AWAY
var course := {}  # middle, way, high, circles, begins, roars
var gone := 0.0  # metres on its course, 0 over the middle
var spot := Vector3.ZERO  # where it is to land
var since := 0.0  # seconds in this role
var roared := false
var asked := -1  # this piece of time has been looked at


func _init(m: Node3D, d: Node3D) -> void:
	main = m
	dragon = d
	walk = d.walk


func becomes(what: int) -> void:
	role = what
	since = 0.0
	dragon.visible = what != AWAY
	for p: Array in dragon.parts:
		p[2].disabled = what == AWAY or what == OVER


func forget() -> void:  # a new world begins
	asked = -1
	dragon.scent.forget()
	becomes(AWAY)


# ---- its own flights
func planned(piece: int) -> Dictionary:  # the same on every computer
	var r := RandomNumberGenerator.new()
	r.seed = hash("dragon %d" % piece)
	var p := OVER_THESE[r.randi() % OVER_THESE.size() if piece > 0 else 0] + Vector2(r.randf_range(-70, 70), r.randf_range(-70, 70))
	var a := r.randf() * TAU
	return {
		"middle": p,
		"way": a,
		"high": r.randf_range(HIGH[0], HIGH[1]),
		"circles": 1.0 if r.randf() < 0.4 else 0.0,
		"begins": piece * EVERY + r.randf_range(FIRST[0], FIRST[1]),
		"roars": r.randf() < 0.6
	}


var next := {}  # its next flight by itself: only read, never changed
var next_piece := 0


func _looks_at_the_clock() -> void:
	var piece := int(main.time / EVERY)
	if next.is_empty() or next_piece != piece:
		next = planned(piece)
		next_piece = piece
	var c := next
	var s: float = (main.time - c.begins) * PACE
	if s < -LONG or s > LONG + _ring(c):
		return
	if asked != piece:  # it sleeps at night
		asked = piece
		if main.day.light >= 0.32:
			_sets_out(c, s)


func _ring(c: Dictionary) -> float:
	return TAU * ROUND * c.circles


func _sets_out(c: Dictionary, s: float) -> void:
	course = c
	gone = s
	roared = s > 0.0
	var at := _on_course(s)
	walk.aloft(Vector3(at.x, _above(at, c.high), at.y), at.z, PACE)
	becomes(OVER)


func _on_course(s: float) -> Vector3:  # x, z, and where it looks. Straight, perhaps once round, and on
	var ring := _ring(course)
	var yaw: float = course.way
	var ahead := Vector2(-cos(yaw), sin(yaw))
	if s > 0.0 and s < ring:
		var a := s / ROUND
		var side := Vector2(ahead.y, -ahead.x)  # its left
		var p: Vector2 = course.middle + side * ROUND * (1.0 - cos(a)) + ahead * ROUND * sin(a)
		return Vector3(p.x, p.y, yaw + a)
	var q: Vector2 = course.middle + ahead * (s if s <= 0.0 else s - ring)
	return Vector3(q.x, q.y, yaw)


func _above(p: Vector3, high: float) -> float:  # over the highest of what comes
	var way := Vector2(-cos(p.z), sin(p.z))
	var top := -INF
	for m: float in [0.0, 60.0, 130.0, 210.0]:
		top = maxf(top, main.ground_at(p.x + way.x * m, maxf(p.y + way.y * m, main.LINE + 20.0)))
	return top + high


# ---- called by the developer tool
func over() -> String:
	if role == HERE or role == COMES:
		return "It is here:  dragon goes"
	if main.space != 0 or main.walker == null:
		return "He does not come here: only the highland and the red land are his"
	var w: CharacterBody3D = main.walker
	var yaw := wrapf(w.turn - PI * 0.5, -PI, PI) + 0.25  # from behind the player, out over the land they look at
	var ahead := Vector2(-sin(w.turn), -cos(w.turn))
	var c := {"way": yaw, "high": 32.0, "circles": 1.0, "roars": true, "middle": Vector2(w.position.x, w.position.z) + ahead * 45.0}
	c.begins = main.time + 260.0 / PACE
	_sets_out(c, -260.0)
	return "The dragon comes from behind"


func lands() -> String:
	if role == HERE:
		return "It is here:  dragon goes"
	if main.space != 0 or main.walker == null:
		return "He does not come here: only the highland and the red land are his"
	if not _finds_room():
		return "No room here: it needs level, open ground"
	var w: CharacterBody3D = main.walker
	if role == AWAY or walk.place.distance_to(w.position) > 400.0:
		var to := Vector2(spot.x - w.position.x, spot.z - w.position.z).normalized()
		var from := Vector2(w.position.x, w.position.z) - to * 190.0
		var yaw := atan2(to.y, -to.x)
		walk.aloft(Vector3(from.x, maxf(_above(Vector3(from.x, from.y, yaw), 22.0), spot.y + 48.0), from.y), yaw, PACE)
	becomes(COMES)
	return "The dragon comes from behind and lands"


func goes() -> String:
	if role == AWAY:
		return "It is not here"
	if dragon.ride and dragon.ride.rides():
		return "Get off first:  E"
	if role == HERE or role == COMES:
		becomes(GOES)
	return "The dragon flies away"


func _finds_room() -> bool:
	var w: CharacterBody3D = main.walker
	for far: float in [24.0, 32.0, 19.0, 42.0, 55.0]:
		for off: float in [0.0, 0.3, -0.3, 0.6, -0.6, 1.0, -1.0, 1.6, -1.6, 2.4, -2.4, PI]:
			var a: float = w.turn + off
			var p := Vector3(w.position.x - sin(a) * far, 0.0, w.position.z - cos(a) * far)
			p.y = main.ground_at(p.x, p.z)
			if absf(p.y - w.position.y) < 9.0 and dragon.fits(p, a - PI * 0.5):
				spot = p
				return true
	return false


# ---- every frame, before its step; true: nobody else tells it where to go
func tick(dt: float) -> bool:
	since += dt
	match role:
		AWAY:
			_looks_at_the_clock()
			return true
		OVER:
			_crosses(dt)
			return true
		COMES:
			if walk.mode == walk.GROUND and since > 1.0:
				becomes(HERE)
				dragon.stays()
				return false
			_comes(dt)
			return false
		GOES:
			_leaves()
	return role != HERE


func _crosses(dt: float) -> void:
	gone = (main.time - course.begins) * PACE
	if gone > LONG + _ring(course) or gone < -LONG - 1.0:
		becomes(AWAY)
		return
	var at := _on_course(gone)
	walk.place.x = at.x
	walk.place.z = at.y
	walk.yaw = lerp_angle(walk.yaw, at.z, 1.0 - exp(-dt * 6.0))
	walk.wants = PACE
	walk.wants_turn = PACE / ROUND if gone > 0.0 and gone < _ring(course) else 0.0
	walk.wants_climb = clampf((_above(at, course.high) - walk.place.y) * 0.4, -5.0, 6.0)
	if course.roars and not roared and gone > -90.0:
		roared = true
		walk.life.play("roar")
	_glances(160.0)


func _glances(far: float) -> void:
	var near: bool = main.walker != null and main.walker.cam.position.distance_to(walk.place) < far
	walk.looks_at = main.walker.cam.position if near else Vector3.INF


func _comes(_dt: float) -> void:
	var to := Vector2(spot.x - walk.place.x, spot.z - walk.place.z)
	var d := to.length()
	if since > GIVES_UP:
		d = 0.0
	walk.wants = clampf((d - 1.0) * 0.55, 0.0, PACE)
	walk.wants_turn = clampf(angle_difference(walk.yaw, atan2(to.y, -to.x)) * 1.4, -0.8, 0.8) if d > 7.0 else 0.0
	walk.wants_climb = clampf((spot.y + maxf(d - 5.0, 0.0) * 0.24 - walk.place.y) * 0.9, -7.0, 5.0) if d > 5.0 else -6.0
	_glances(160.0)


func _leaves() -> void:
	if walk.mode == walk.GROUND:
		walk.wants = 0.0
		walk.wants_turn = 0.0
		walk.life.stop()
		walk.looks_at = Vector3.INF
		if walk.life.ready() and since > 0.4:
			walk.leap()
	elif walk.mode == walk.LANDS:
		walk.stays_up()
	elif walk.mode == walk.AIR:
		walk.wants = PACE if walk.high() > 9.0 else 6.0
		walk.wants_turn = 0.0
		walk.wants_climb = 6.5 if walk.high() < 45.0 else 0.0
		if walk.high() > 45.0 and walk.speed > PACE - 0.5:  # from here on as in its own flights
			course = {
				"middle": Vector2(walk.place.x, walk.place.z),
				"way": walk.yaw,
				"high": 60.0,
				"circles": 0.0,
				"roars": false,
				"begins": main.time
			}
			becomes(OVER)
