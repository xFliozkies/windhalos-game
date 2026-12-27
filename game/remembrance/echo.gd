extends "res://remembrance/sanctuary.gd".Room
# The Echo Chamber, stage 7: a round water with four plates, and a balcony over the door from where one sees and hears the order they want.
# Who stands on a plate is reckoned here from the own feet; what counts is said by the rules (state.gd), and everything one sees follows from the snapshot.
# E on a plate leaves an echo of oneself there, E on it again lets it go. The bronze bowl stills everything. Whoever leaves the room takes their echoes along.
const WIDE := 14.0
const FROM := -30.0
const TO := -58.0
const ROOF := 7.6
const MIDDLE := Vector3(0, 0, -44)
const POND := 9.2  # radius of the water
const DOOR := 1.3
const WAY := 1.05  # half the width of the passages
const DECK := 2.6  # height of the balcony, see "balcony" in quest.json
const LONG := 6.0  # half its length
const DEEP := 3.0
const RUN := 4.8  # of a stair, on the ground
const STAIR := 2.0  # how wide
const SIZE := 1.5  # of the plates
const ON := 0.95  # metres from its middle: now one stands on it
const OFF := 1.2  # and now no longer
const REST := 0.16  # seconds between two wishes: a host hears ten a second
const GOLD := Color(1.0, 0.72, 0.30)
var plates := {}  # name -> {node, trigger, sign, body, down, glow, lit, held}
var chimes: Array[Node3D] = []
var swings := PackedFloat32Array()  # one for each bell of a row
var beat := 0.0
var stands := ""  # the plate under the own feet
var sent := ""  # and the one the rules were told of
var rest := 0.0
var showing := -1.0  # seconds since the order began to be shown
var shown_ := false  # once by itself in each visit
var turns := {}  # plate -> how one stood when one left the echo
var call_: Dictionary  # the offer on a plate


func _init() -> void:
	super()
	number = 2
	name_ = "echo"
	high = ROOF
	swings.resize(8)


func plan() -> void:
	slabs(Rect2(-WIDE, TO, WIDE * 2.0, FROM - TO), 0.0, 2.8)
	var outside := func(at: Vector3) -> bool: return (Vector2(absf(at.x), absf(at.z - MIDDLE.z)) + Vector2.ONE).length() > POND - 0.2
	slabs(Rect2(-9, MIDDLE.z - 9, 18, 18), 0.012, 2.0, "Mosaic_2m", outside)
	walls(Vector3(WIDE, 0, TO), Vector3(WIDE, 0, FROM), ROOF * 0.5, 2)
	walls(Vector3(-WIDE, 0, FROM), Vector3(-WIDE, 0, TO), ROOF * 0.5, 2)
	walls(Vector3(WIDE, 0, FROM), Vector3(WAY, 0, FROM), ROOF * 0.5, 2)
	walls(Vector3(-WAY, 0, FROM), Vector3(-WIDE, 0, FROM), ROOF * 0.5, 2)
	wall(Vector3(WAY, 2.45, FROM), Vector3(-WAY, 2.45, FROM), ROOF - 2.45)
	for s: Array in [[-WIDE, -DOOR], [DOOR, WIDE]]:
		walls(Vector3(s[0], 0, TO), Vector3(s[1], 0, TO), ROOF * 0.5, 2)
	wall(Vector3(-DOOR, 3.0 * DOOR, TO), Vector3(DOOR, 3.0 * DOOR, TO), ROOF - 3.0 * DOOR)
	block(Vector3(WIDE - 0.15, 0, TO), Vector3(WIDE + 1, 8, FROM))
	block(Vector3(-WIDE - 1, 0, TO), Vector3(-WIDE + 0.15, 8, FROM))
	for s: float in [-1.0, 1.0]:
		block(Vector3(s * (WAY - 0.1), 0, -28.25), Vector3(s * (WIDE + 1), DECK - 0.15, FROM - 0.12))
		block(Vector3(s * (WIDE + 1), DECK - 0.15, -29.0), Vector3(0, 8, FROM - 0.12))
		block(Vector3(s * DOOR * 0.97, 0, TO - 0.2), Vector3(s * (WIDE + 1), 8, TO + 0.15))
	passage(-28.2, FROM)
	roof()
	balcony()
	for s: float in [-1.0, 1.0]:
		stair(s)
		column(Vector3(s * 11.6, 0, -36.0), 1.9)
		column(Vector3(s * 11.6, 0, -52.0), 1.9)
	var ring_ := 40
	for i in ring_:  # the rim of the water
		var a := i * TAU / ring_
		var on := Basis(Vector3.UP, a) * Basis.from_scale(Vector3(TAU * POND / ring_ * 0.52, 0.8, 0.2))
		lay("Flagstone_2m", Transform3D(on, MIDDLE + Vector3(sin(a), 0, cos(a)) * POND + Vector3.UP * 0.10))
	pool(Rect2(-POND, MIDDLE.z - POND, POND * 2.0, POND * 2.0), 0.06, Vector3(0, POND - 0.1, MIDDLE.z))
	for p: String in quest.State.quest.plates:
		jobs.append(plate.bind(p))
		jobs.append(mark.bind(p))
		jobs.append(func() -> void: plates[p].body = quest.people.body(0.95, false))
	for s: float in [-1.0, 1.0]:
		jobs.append(func() -> void: chimes.append(put("Chimes", spot("chimes") + Vector3(s * 5.2, 0, 0), 0.0, true, 1.0, 0.0, 1.5)))
	# the bowl that stills the water
	var bowl := spot("echo_reset")
	stone(bowl + Vector3.UP * 0.8, Vector3(0.9, 0.8, 0.9))
	later("Serving_Dish", bowl + Vector3.UP * 0.8, 0.0, false, 2.6)
	sun_over(
		bowl + Vector3.UP * 1.1, "DO_RESET", 3.0, func() -> void: quest.do("reset_echo"), func() -> bool: return live(), {"thick": 0.9}
	)
	# the bell on the balcony
	lay("Vaulted_Arch", Transform3D(Basis.from_scale(Vector3(0.42, 0.62, 0.5)), Vector3(-2.9, DECK + 1.0, FROM - DEEP + 0.1)))
	later("Hanging_Bell", Vector3(-2.9, DECK + 1.28, FROM - DEEP + 0.1), 0.0, false, 1.25)
	sun_over(
		Vector3(-2.9, DECK + 1.5, FROM - DEEP + 0.1),
		"DO_SHOW_AGAIN",
		2.8,
		begin_show,
		func() -> bool: return live() and up(),
		{"thick": 0.8}
	)
	call_ = sun_over(Vector3.ZERO, "DO_LEAVE_ECHO", 2.0, press, func() -> bool: return stands != "" and live() and call_.free)
	call_.free = true
	for s: float in [-1.0, 1.0]:
		candle(Vector3(s * 12.6, 0.8, -40.5))
		candle(Vector3(s * 12.6, 0.8, -47.5))
		candle(Vector3(s * 2.6, 0.8, TO + 0.8))
		candle(Vector3(s * 9.2, 0.8, TO + 0.9))
		candle(Vector3(s * 3.4, 0.6, FROM - 0.7))
	door(Vector3(0, 0, TO), DOOR)
	veil(Vector3(0, 0, TO - 0.5), Vector2(2.6, 3.4), 1)
	veil(Vector3(0, 0, FROM + 1.2), Vector2(2.2, 3.0), -1)
	jobs.append(
		func() -> void:
			var s: Vector3 = main.SANCTUARY
			lit(
				{
					"candle_strong": 4.6,
					"hall_up": Color(0.19, 0.24, 0.27),
					"hall_down": Color(0.25, 0.19, 0.14),
					"shafts": PackedVector4Array([Vector4(0, 0, s.z + MIDDLE.z, 2.0), Vector4(), Vector4(), Vector4()]),
					"shaft_from": Vector4(0.12, 0.99, 0.08, 0.0),
					"shaft_strong": 1.6
				}
			)
	)


func passage(a: float, b: float) -> void:  # from door to room, z to z
	for s: float in [-1.0, 1.0]:
		wall(Vector3(s * WAY, 0, b if s > 0 else a), Vector3(s * WAY, 0, a if s > 0 else b), 3.0)
	slabs(Rect2(-WAY, b, WAY * 2.0, a - b), 0.0, 2.0)
	slabs(Rect2(-WAY, b, WAY * 2.0, a - b), 3.08, 2.0)


func roof() -> void:
	var r := 9.6
	slabs(
		Rect2(-WIDE, TO, WIDE * 2.0, FROM - TO),
		ROOF + 0.13,
		1.75,
		"Flagstone_2m",
		func(at: Vector3) -> bool: return Vector2(at.x, at.z - MIDDLE.z).length() < r + 0.9
	)
	rim(MIDDLE + Vector3.UP * ROOF, r - 0.25, r + 2.4)
	dome(MIDDLE + Vector3.UP * ROOF, r, 4.2, 2.0, 1.3)
	beam(MIDDLE + Vector3(1.5, ROOF + 4.6, 1.0), MIDDLE + Vector3.UP * 0.05, Vector2(1.1, 1.6), 0.15, Color(1.0, 0.88, 0.68))


func balcony() -> void:
	slabs(Rect2(-LONG, FROM - DEEP, LONG * 2.0, DEEP), DECK, 2.0)
	slabs(Rect2(-LONG, FROM - DEEP, LONG * 2.0, DEEP), DECK - 0.02, 2.0)
	block(Vector3(-LONG, DECK - 0.14, FROM - DEEP), Vector3(LONG, DECK, FROM))
	for x: float in [-5.6, -2.0, 2.0, 5.6]:
		column(Vector3(x, 0, FROM - DEEP + 0.45), 0.615, false)
	for i in 6:  # the parapet: small arches
		var on := Basis.from_scale(Vector3(LONG / 6.0 / 2.06, 0.5, 0.35))
		lay("Vaulted_Arch", Transform3D(on, Vector3(-LONG + (i + 0.5) * LONG / 3.0, DECK, FROM - DEEP + 0.1)))
	block(Vector3(-LONG, DECK, FROM - DEEP), Vector3(LONG, DECK + 1.0, FROM - DEEP + 0.26))
	for s: float in [-1.0, 1.0]:  # its ends, as far as no stair goes down there
		lay(
			"Vaulted_Arch",
			Transform3D(
				Basis(Vector3.UP, PI / 2.0) * Basis.from_scale(Vector3(0.24, 0.5, 0.35)), Vector3(s * (LONG - 0.1), DECK, FROM - DEEP + 0.5)
			)
		)
		block(Vector3(s * (LONG - 0.24), DECK, FROM - DEEP), Vector3(s * LONG, DECK + 1.0, FROM - STAIR))
		wall(Vector3(s * LONG, 0, FROM if s < 0 else FROM - STAIR), Vector3(s * LONG, 0, FROM - STAIR if s < 0 else FROM), DECK - 0.13)


func stair(s: float) -> void:  # along the wall, down to the outer side
	var many := 10
	for i in many:
		var y := DECK * (many - i - 1.0) / many
		var x := s * (LONG + (i + 0.5) * RUN / many)
		if y < 0.05:
			continue
		stone(Vector3(x, y, FROM - STAIR * 0.5), Vector3(RUN / many, 0.27, STAIR), false)
		var a := Vector3(x + 0.5 * RUN / many, 0, FROM - STAIR + 0.02)
		wall(a, a - Vector3(RUN / many, 0, 0), y - 0.02)
	var upper := Vector3(s * LONG, DECK, FROM - STAIR * 0.5)
	var lower := Vector3(s * (LONG + RUN), 0.0, FROM - STAIR * 0.5)
	var lies := Basis.looking_at(upper - lower)
	var ramp := BoxShape3D.new()
	ramp.size = Vector3(STAIR + 0.1, 0.3, lower.distance_to(upper) + 0.1)
	var body := StaticBody3D.new()
	body.collision_layer = main.ROCK
	shape(body, ramp, Transform3D(lies, (lower + upper) * 0.5 - lies.y * 0.15))
	add_child(body)
	# the parapet goes down with it; below it nobody gets under the steps
	for i in 3:
		var from := upper.lerp(lower, i / 3.0)
		var to := upper.lerp(lower, (i + 1) / 3.0)
		var on := Basis((to - from) / 4.12 * s, Vector3.UP * 0.5, Vector3(0, 0, 0.35))
		lay("Vaulted_Arch", Transform3D(on, (from + to) * 0.5 + Vector3(0, 0, -STAIR * 0.5 + 0.1)))
	for i in 8:
		var from := upper.lerp(lower, i / 8.0)
		var to := upper.lerp(lower, (i + 1) / 8.0)
		block(Vector3(from.x, 0, FROM - STAIR), Vector3(to.x, from.y + 0.95, FROM - STAIR + 0.24))


func candle(at: Vector3) -> void:
	stone(at, Vector3(0.44, at.y, 0.44))
	burn("Beeswax_Candles", at, at.z * 40.0, 1.6)


func plate(p: String) -> void:
	var e: Node3D = put("Plate_" + p.capitalize(), spot("plate_" + p), 0.0, true, 1.0, 0.0, SIZE)
	plates[p] = {
		"node": e,
		"trigger": e.get_node("Trigger") if e else null,
		"sign": null,
		"body": null,
		"down": 0.0,
		"glow": 0.0,
		"lit": 0.0,
		"held": false,
		"told": -1.0,
		"live": 0,
		"seen": 0.0
	}
	plates[p].rests = plates[p].trigger.position if e else Vector3.ZERO


func mark(p: String) -> void:  # the sign of the plate, upright over it: gold alone, without its blue ground
	var from: MeshInstance3D = plates[p].trigger
	if from == null:
		return
	var e := MeshInstance3D.new()
	e.mesh = from.mesh
	var holder := Node3D.new()
	holder.position = spot("plate_" + p) + Vector3.UP * 2.3
	holder.rotation.y = atan2(-holder.position.x, -31.0 - holder.position.z)  # towards the balcony
	e.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0).scaled(Vector3.ONE * 1.5), Vector3.ZERO)
	holder.add_child(e)
	holder.visible = false
	shell.add_child(holder)
	quest.kit.wear(holder, look)
	quest.kit.without(e, "Blue", true, look)
	plates[p].sign = holder


# ---- what counts
func live() -> bool:
	return snap.get("stage", "") == "echo" and not snap.get("echo_solved", false)


func up() -> bool:  # on the balcony
	return inside and me().y > DECK - 0.4 and me().z > FROM - DEEP


func own(p: String) -> bool:
	return snap.get("plates", {}).get(p, {}).get("echo", 0) == main.net.me


func press() -> void:
	if own(stands):
		quest.do("dismiss_echo", {"plate": stands})
	else:
		turns[stands] = main.walker.turn + PI
		quest.do("leave_echo", {"plate": stands})


func feet(dt: float) -> void:  # which plate one stands on, and tells the rules of it
	rest -= dt
	var p := me()
	if stands != "" and (p - spot("plate_" + stands)).slide(Vector3.UP).length() > OFF or p.y > 1.0 or not live():
		stands = ""
	if live() and p.y < 0.5:
		for n: String in plates:
			if n != stands and (p - spot("plate_" + n)).slide(Vector3.UP).length() < ON:
				stands = n
	if sent != stands and rest <= 0.0:
		rest = REST
		quest.do("step_plate", {"plate": stands if stands != "" else sent, "occupied": stands != ""})
		sent = stands


func begin_show() -> void:
	showing = 0.0
	shown_ = true


func follow(s: Dictionary) -> void:
	super(s)
	var id: String = s.get("id", "")
	var fresh: bool = id != known or quest.warming
	known = id
	var open: bool = s.get("echo_solved", false) or behind()
	if not doors.is_empty() and doors[0].open != open:
		open_(doors[0], open, fresh or not open)
	var all: Dictionary = s.get("plates", {})
	for n: String in plates:
		var q: Dictionary = plates[n]
		var one: Dictionary = all.get(n, {"live": [], "echo": 0})
		if one.live.size() > q.live and not fresh:
			q.rings = true
		q.live = one.live.size()
		q.held = q.live > 0 or one.echo != 0
		q.echo = one.echo


func event(e: Dictionary) -> void:
	match e.what:
		"wrong_plate":
			if plates.has(e.get("plate")):
				plates[e.plate].wrong = true
		"plate":
			if e.get("step") == 1 and e.who == main.net.me:
				quest.voice("VOICE_REHEARSE", ["REHEARSE_1", "REHEARSE_2", "REHEARSE_3"])
		"echo":
			if here() == number and plates.has(e.get("plate")):
				quest.play("shard", spot("plate_" + e.plate) + main.SANCTUARY, false)
				if e.who != main.net.me:
					turns.erase(e.plate)
		"echo_reset":
			if here() == number:
				quest.play("wrong", spot("echo_reset") + main.SANCTUARY, false)
				ring(MIDDLE, 0.6)
		"echo_solved":
			if here() == number:
				for n: String in plates:
					quest.play("note_" + n, spot("plate_" + n) + main.SANCTUARY, false)
					ring(spot("plate_" + n))
				swings.fill(1.0)
				quest.play("door", spot("chimes") + main.SANCTUARY, false)


func answer(action: String, code: String) -> void:
	if action == "step_plate" and not code in quest.State.ACCEPTED:  # the host has not yet seen us there
		sent = ""
		rest = 0.3


func comes(in_: bool) -> void:
	stands = ""
	sent = ""
	showing = -1.0
	shown_ = false
	if not in_:
		turns.clear()


func leave() -> void:
	super()
	for n: String in plates:
		if plates[n].body:
			quest.people.show_(plates[n].body, 0.0)


func sound_of(n: String) -> void:
	var q: Dictionary = plates[n]
	var at := spot("plate_" + n)
	if q.get("wrong", false):
		quest.play("wrong", at + main.SANCTUARY, false)
		ring(at, 0.35)
	else:
		note(n)
	q.erase("rings")
	q.erase("wrong")


func note(n: String) -> void:
	var i := plates.keys().find(n)
	quest.play("note_" + n, spot("plate_" + n) + main.SANCTUARY, false)
	ring(spot("plate_" + n))
	plates[n].lit = 1.0
	swings[i * 2] = 1.0
	swings[i * 2 + 1] = 0.8


func room(dt: float) -> void:
	var calm: bool = quest.calm()
	if inside:
		feet(dt)
		if stands != "":
			var cam: Camera3D = main.walker.cam
			call_.at = cam.global_position - cam.global_basis.z * 0.5
			var echo: int = plates[stands].get("echo", 0)
			call_.free = (echo == 0 or own(stands)) and main.net.me in snap.plates[stands].live
			call_.text = "DO_DISMISS_ECHO" if own(stands) else "DO_LEAVE_ECHO"
		if up() and live() and not shown_:
			begin_show()
	show_order(dt, calm)
	beat += dt
	for n: String in plates:
		var q: Dictionary = plates[n]
		if q.get("rings", false) and inside:
			sound_of(n)
		var k: int = quest.State.quest.plates.find(n)
		var done: bool = snap.get("echo_solved", false) or live() and k < snap.get("echo_step", 0)
		q.down = move_toward(q.down, 1.0 if q.held else 0.0, dt * 5.0)
		q.lit = maxf(q.lit - dt * 0.8, 0.0)
		q.glow = move_toward(q.glow, maxf(q.lit, 1.0 if q.held and done else 0.45 if done else 0.0), dt * 3.0)
		if q.trigger:
			q.trigger.position = q.rests - Vector3.UP * 0.055 * q.down
			if absf(q.told - q.glow) > 0.01:
				q.told = q.glow
				quest.kit.tell(q.node, &"woken", Color(GOLD, q.glow * 0.42))
		body(n, q, dt)
	for i in 8:
		swings[i] = maxf(swings[i] - dt * 0.35, 0.0)
		for c in chimes:
			var b: Node3D = c.get_node_or_null("Bell_%d" % (i + 1)) if c else null
			if b:
				b.rotation.x = 0.0 if calm else 0.22 * swings[i] * swings[i] * sin(beat * (5.0 + i * 0.35))
				quest.kit.tell(b, &"woken", Color(GOLD, swings[i] * 0.5))


func body(n: String, q: Dictionary, dt: float) -> void:
	if q.body == null:
		return
	var there: bool = q.get("echo", 0) != 0
	q.seen = move_toward(q.seen, 1.0 if there else 0.0, dt * 2.0)
	quest.people.show_(q.body, q.seen)
	if q.seen <= 0.0:
		return
	var at := spot("plate_" + n)
	q.body.global_position = at + Vector3.UP * 0.15 * SIZE + main.SANCTUARY
	q.body.rotation.y = turns.get(n, atan2(MIDDLE.x - at.x, MIDDLE.z - at.z)) if own(n) else atan2(MIDDLE.x - at.x, MIDDLE.z - at.z)
	if q.body.has_method("move"):
		q.body.move(Vector3.ZERO, false, dt)


func show_order(dt: float, calm: bool) -> void:  # one sign after the other: light, shape and note
	var each: float = quest.State.quest.seconds.symbol
	var names: Array = quest.State.quest.plates
	if showing >= 0.0:
		var was := showing
		showing += dt
		for i in names.size():
			var t := 0.6 + i * each
			if was < t and showing >= t and inside:
				note(names[i])
		if showing > 0.6 + names.size() * each + 0.6 or not live() and not quest.warming:
			showing = -1.0
	for i in names.size():
		var s: Node3D = plates[names[i]].sign if plates.has(names[i]) else null
		if s == null:
			continue
		var t := showing - 0.6 - i * each
		var k := smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(each - 0.2, each + 0.25, t)) if showing >= 0.0 else 0.0
		s.visible = k > 0.01 or quest.warming
		if s.visible:
			s.scale = Vector3.ONE * (1.0 if calm else 0.6 + 0.4 * k)
			quest.kit.tell(s, &"woken", Color(GOLD, 1.4 * k))


func warm(on: bool) -> void:
	for n: String in plates:
		if plates[n].body:
			plates[n].body.global_position = spot("plate_" + n) + main.SANCTUARY
			quest.people.show_(plates[n].body, 0.6 if on else 0.0)
