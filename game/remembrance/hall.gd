extends "res://remembrance/sanctuary.gd".Room
# The Hall of Memories, stage 6: shallow water, two rows of columns, statues without a name, and four paintings that hang in the wrong order.
# E reads a painting, E again takes it, E before another place exchanges the two. Nothing says which one is wrong; the rules (state.gd) know when all are right.
# Then an echo of the archivist goes to the sun door and opens it without a word. After loading it simply stands open.
# STAND-INS: the four statues are the game's own figure (figure/figure.gd), standing still, in the limestone of the kit. There is no model of a statue yet.
const WIDE := 10.0  # half of it
const FROM := -4.6
const TO := -28.0
const ROOF := 6.8  # over the aisles, and where the vault begins
const RISE := 2.6
const ROW := 6.5  # x of the columns
const BAYS := [-5.5, -10.5, -15.5, -20.5, -25.5]
const PLACES := [-8.0, -13.0, -18.0, -23.0]  # z of the paintings, and of the statues on the other side
const BASE := 0.55  # what a painting stands on
const OUT := 0.45  # so far it is pulled out when somebody takes it
const DOOR := 1.3
const SCENE := {"door": 3.0, "end": 5.6}  # seconds
var boards := {}  # name of a painting -> {node, z, out, glow}
var order := []  # as the rules have it: the painting of each place
var taken := ""
var still: Array[Node3D] = []  # statues that still have to take their stand
var stood := 0
var ghost: Node3D
var scene := -1.0


func _init() -> void:
	super()
	number = 1
	name_ = "hall"
	high = ROOF + RISE


func plan() -> void:
	slabs(Rect2(-WIDE, TO, WIDE - 2.0, FROM - TO), 0.0, 2.4)
	slabs(Rect2(2.0, TO, WIDE - 2.0, FROM - TO), 0.0, 2.4)
	slabs(Rect2(-2.0, TO, 4.0, FROM - TO), 0.0, 2.0, "Mosaic_2m")
	# walls: the way of a wall goes so that its face looks into the hall
	walls(Vector3(WIDE, 0, TO), Vector3(WIDE, 0, FROM), ROOF * 0.5, 2)
	walls(Vector3(-WIDE, 0, FROM), Vector3(-WIDE, 0, TO), ROOF * 0.5, 2)
	for s: Array in [[WIDE, 2.0], [-2.0, -WIDE]]:
		walls(Vector3(s[0], 0, FROM), Vector3(s[1], 0, FROM), ROOF * 0.5, 2)
	wall(Vector3(2.0, 3.0, FROM), Vector3(-2.0, 3.0, FROM), ROOF - 3.0)
	wall(Vector3(ROW, ROOF, FROM), Vector3(-ROW, ROOF, FROM), RISE + 0.2)
	for s: Array in [[-WIDE, -DOOR], [DOOR, WIDE]]:
		walls(Vector3(s[0], 0, TO), Vector3(s[1], 0, TO), ROOF * 0.5, 2)
	wall(Vector3(-DOOR, 3.0 * DOOR, TO), Vector3(DOOR, 3.0 * DOOR, TO), ROOF - 3.0 * DOOR)
	wall(Vector3(-ROW, ROOF, TO), Vector3(ROW, ROOF, TO), RISE + 0.2)
	block(Vector3(WIDE - 0.55, 0, TO), Vector3(WIDE + 1, 5, FROM))
	block(Vector3(-WIDE - 1, 0, TO), Vector3(-WIDE + 0.15, 5, FROM))
	for s: float in [-1.0, 1.0]:
		block(Vector3(s * 1.25, 0, -3.95), Vector3(s * (WIDE + 1), 5, FROM - 0.15))
		block(Vector3(s * DOOR * 0.97, 0, TO - 0.2), Vector3(s * (WIDE + 1), 5, TO + 0.15))
	block(Vector3(-1.3, 2.35, -3.95), Vector3(1.3, 5, FROM - 0.1))
	# from the vestibule one comes through an arch, over a low sill that keeps the water in
	lay("Vaulted_Arch", Transform3D(Basis.from_scale(Vector3(0.98, 1.5, 1.0)), Vector3(0, 0, -4.25)))
	stone(Vector3(0, 0.09, -4.3), Vector3(4.0, 0.2, 0.8), false)
	for s: float in [-1.0, 1.0]:  # what is left of the opening beside and above it
		wall(Vector3(s * 1.75 - 0.35, 0, -4.2), Vector3(s * 1.75 + 0.35, 0, -4.2), 3.0)
		wall(Vector3(s * 1.75 + 0.35, 0, -4.3), Vector3(s * 1.75 - 0.35, 0, -4.3), 3.0)
	wall(Vector3(-1.5, 2.3, -4.2), Vector3(1.5, 2.3, -4.2), 0.75)
	wall(Vector3(1.5, 2.3, -4.3), Vector3(-1.5, 2.3, -4.3), 0.75)
	# the arcades
	for s: float in [-1.0, 1.0]:
		for z: float in BAYS:
			column(Vector3(s * ROW, 0, z), 1.1)
		for i in 4:
			var over := Basis(Vector3.UP, PI / 2.0) * Basis.from_scale(Vector3(5.0 / 4.12, (ROOF - 4.4) / 1.99, 0.9))
			lay("Vaulted_Arch", Transform3D(over, Vector3(s * ROW, 4.4, BAYS[i] - 2.5)))
		for q: Array in [[FROM, BAYS[0]], [BAYS[4], TO]]:  # the short ends, from both sides
			wall(Vector3(s * ROW - 0.3, 4.4, q[1]), Vector3(s * ROW - 0.3, 4.4, q[0]), ROOF - 4.4)
			wall(Vector3(s * ROW + 0.3, 4.4, q[0]), Vector3(s * ROW + 0.3, 4.4, q[1]), ROOF - 4.4)
	slabs(Rect2(-WIDE, TO, WIDE - ROW + 0.5, FROM - TO), ROOF + 0.13, 2.4)
	slabs(Rect2(ROW - 0.5, TO, WIDE - ROW + 0.5, FROM - TO), ROOF + 0.13, 2.4)
	vault()
	beam(Vector3(2.4, ROOF + RISE + 0.4, -12.6), Vector3(-0.7, 0.05, -15.6), Vector2(0.75, 1.0), 0.20, Color(1.0, 0.86, 0.62))
	# the paintings on their rail
	for i in 9:
		stone(Vector3(WIDE - 0.42, BASE, FROM - 1.3 - i * 2.6), Vector3(0.72, BASE, 2.6), false)
	for i in quest.State.quest.murals.size():
		jobs.append(hang.bind(quest.State.quest.murals[i]))
		offers.append(
			{
				"at": Vector3(WIDE - 0.4, 1.9, PLACES[i]) + main.SANCTUARY,
				"text": "DO_LOOK",
				"reach": 3.6,
				"thick": 0.9,
				"use": use.bind(i),
				"when": func() -> bool: return order.size() == 4 and scene < 0.0
			}
		)
	# those without a name
	for i in 4:
		stone(Vector3(-WIDE + 1.0, 0.7, PLACES[i]), Vector3(1.2, 0.7, 1.2))
		jobs.append(statue.bind(Vector3(-WIDE + 1.0, 0.7, PLACES[i]), 1.32 if i % 2 else 1.25))
	# candles
	for s: float in [-1.0, 1.0]:
		for z: float in BAYS.slice(1, 4):
			if s > 0.0:
				burn("Beeswax_Candles", Vector3(WIDE - 0.42, BASE, z), z * 40.0, 1.5)  # on the rail of the paintings
			else:
				candle(Vector3(-WIDE + 0.7, 0.55, z))
		candle(Vector3(s * 3.0, 0.55, FROM - 0.8))
		candle(Vector3(s * 2.5, 0.55, TO + 0.9))
	door(Vector3(0, 0, TO), DOOR)
	pool(Rect2(-WIDE, TO + 0.1, WIDE * 2.0, FROM - TO - 0.2), quest.State.quest.rooms.hall.water)
	veil(Vector3(0, 0, TO - 0.5), Vector2(2.6, 3.4), 1)
	veil(Vector3(0, 0, -3.7), Vector2(3.4, 2.9), -1)
	jobs.append(func() -> void: ghost = quest.people.body(1.0, false))
	jobs.append(
		func() -> void:
			var s: Vector3 = main.SANCTUARY
			lit(
				{
					"candle_strong": 3.7,
					"hall_up": Color(0.20, 0.25, 0.28),
					"hall_down": Color(0.27, 0.20, 0.14),
					"shafts": PackedVector4Array([Vector4(-0.7, 0.05, s.z - 15.6, 1.35), Vector4(), Vector4(), Vector4()]),
					"shaft_from": Vector4(0.31, 0.90, 0.30, 0.0),
					"shaft_strong": 2.0
				}
			)
	)


func vault() -> void:  # slabs along a round arch, with a hole the light comes through
	var ball := (ROW * ROW + RISE * RISE) / (2.0 * RISE)
	var all := asin(ROW / ball)
	for k in 7:
		var a := lerpf(-all, all, (k + 0.5) / 7.0)
		for i in 10:
			if k == 4 and i == 3:
				continue
			var z := lerpf(FROM, TO, (i + 0.5) / 10.0)
			var on := Basis(Vector3(0, 0, 1), -a) * Basis.from_scale(Vector3(ball * all / 7.0 * 1.02, 1.0, (FROM - TO) / 20.0))
			lay("Flagstone_2m", Transform3D(on, Vector3(sin(a) * ball, ROOF + RISE - ball + cos(a) * ball + 0.13, z)))


func candle(at: Vector3) -> void:
	stone(at, Vector3(0.44, at.y, 0.44))
	burn("Beeswax_Candles", at, at.z * 40.0, 1.5)


func hang(n: String) -> void:
	var e: Node3D = put("Mural_" + n.capitalize(), Vector3(WIDE - 0.36, BASE, -13), -90.0, false, 1.0, 0.0, 1.9)
	boards[n] = {"node": e, "z": 0.0, "out": 0.0, "glow": 0.0}
	settle()


func statue(at: Vector3, tall: float) -> void:
	var b: Node3D = main.pattern.copy() if main.pattern else Node3D.new()
	shell.add_child(b)
	b.position = at
	b.rotation.y = PI / 2.0
	b.scale = Vector3.ONE * tall
	for e: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
		e.material_override = quest.kit.mats[look].Limestone
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	still.append(b)


# ---- the paintings
func settle() -> void:  # each at its place, at once
	for n: String in boards:
		if n in order:
			boards[n].z = PLACES[order.find(n)]
			boards[n].out = 0.0


func use(slot: int) -> void:
	var n: String = order[slot]
	if taken == "":
		if quest.hud.card.visible and not snap.get("hall_open", false):
			quest.hud.card.visible = false
			taken = n
			quest.play("slide", spot("mural_%d" % slot) + main.SANCTUARY, false)
		else:
			quest.read("MURAL_TITLE", "", "MURAL_" + n.to_upper(), main.walker.position)
	elif taken == n:
		taken = ""
		quest.play("slide", spot("mural_%d" % slot) + main.SANCTUARY, false)
	else:
		quest.do("swap_murals", {"mural": taken, "slot": slot})
		taken = ""


func words() -> void:  # what E would do before each place
	for i in offers.size():
		var o := offers[i]
		var reads: bool = quest.hud.card.visible
		o.text = "DO_LOOK" if taken == "" else "DO_PUT_BACK" if order[i] == taken else "DO_SWAP"
		o.erase("words")
		if taken == "" and reads:
			o.text = "DO_CLOSE" if snap.get("hall_open", false) else "DO_TAKE"
			o.words = tr(o.text)


func follow(s: Dictionary) -> void:
	super(s)
	var now: Array = s.get("murals", [])
	var open: bool = s.get("hall_open", false) or behind()
	var id: String = s.get("id", "")
	var fresh: bool = id != known or quest.warming
	known = id
	if now.size() == 4 and now != order:
		if not fresh and not order.is_empty() and here() <= 2:
			quest.play("slide", Vector3(WIDE, 1.5, -15.5) + main.SANCTUARY, false)
		order = now.duplicate()
		if quest.calm() and not fresh:  # little motion: they are there at once, and glow for a moment
			for n: String in boards:
				if boards[n].z != PLACES[order.find(n)]:
					boards[n].glow = 1.0
		if fresh or quest.calm():
			settle()
	if open:
		taken = ""
	if not doors.is_empty() and doors[0].open != open and scene < 0.0:
		open_(doors[0], open, fresh or not open)


func event(e: Dictionary) -> void:
	if e.what != "hall_opened":
		return
	quest.hud.card.visible = false
	if here() <= 1 and here() >= 0 and ghost and not doors.is_empty():
		scene = 0.0
		open_(doors[0], false, true)  # not before the echo is there
	quest.play("right", spot("hall_door") + main.SANCTUARY + Vector3.UP * 2.0, false)


func comes(in_: bool) -> void:
	if not in_:
		taken = ""


func leave() -> void:
	super()
	_end()


func _end() -> void:
	if scene < 0.0:
		return
	scene = -1.0
	quest.people.show_(ghost, 0.0)
	open_(doors[0], snap.get("hall_open", false) or behind(), true)


func room(dt: float) -> void:
	if order.size() == 4:
		words()
	if taken != "" and absf(me().z - PLACES[order.find(taken)]) > 17.0:
		taken = ""
	if not still.is_empty():  # some steps of the figure's own movement, and then they never move again
		stood += 1
		for b in still:
			if b.has_method("move") and stood < 40:
				b.move(Vector3.ZERO, false, 0.05)
			if stood == 40:
				b.process_mode = Node.PROCESS_MODE_DISABLED
		if stood == 40:
			still.clear()
	var calm: bool = quest.calm()
	for n: String in boards:
		var b: Dictionary = boards[n]
		if b.node == null or not n in order:
			continue
		var slot := order.find(n)
		var far: float = absf(PLACES[slot] - b.z)
		# on its way it hangs before the others, those that go north further out: so two can pass each other
		var out := OUT if n == taken else 0.0
		if far > 0.05:
			out = 0.25 if PLACES[slot] > b.z else 0.75
		b.out = out if calm else move_toward(b.out, out, dt * 1.4)
		if far > 0.0 and absf(b.out - out) < 0.12 or far <= 0.05:
			b.z = move_toward(b.z, PLACES[slot], dt * clampf(far * 2.2, 0.4, 5.0))
		b.glow = maxf(b.glow - dt * 0.7, 0.0)
		b.node.position = Vector3(WIDE - 0.36 - b.out, BASE, b.z)
		var shine: float = maxf(b.glow, 0.5 if n == taken else 0.0)
		if b.get("told", -1.0) != shine:
			b.told = shine
			quest.kit.tell(b.node, &"woken", Color(1.0, 0.72, 0.36, shine * 0.6))
	if scene >= 0.0:
		_play(dt)


func _play(dt: float) -> void:  # the archivist goes to the door and opens it, and is gone
	var was := scene
	scene += dt
	var a := Vector3(1.9, 0.02, TO + 6.5)
	var b := Vector3(0.75, 0.02, TO + 1.1)
	var k := 1.0 if quest.calm() else smoothstep(0.0, 1.0, scene / SCENE.door)
	ghost.global_position = a.lerp(b, k) + main.SANCTUARY
	ghost.rotation.y = atan2(b.x - a.x, b.z - a.z)
	if ghost.has_method("move"):
		ghost.move(Vector3(0, 0, a.distance_to(b) / SCENE.door) if k < 0.95 else Vector3.ZERO, false, dt)
	quest.people.show_(ghost, smoothstep(0.0, 1.0, scene) * (1.0 - smoothstep(SCENE.door + 0.8, SCENE.end, scene)))
	if was < SCENE.door and scene >= SCENE.door:
		open_(doors[0], true, false)
		quest.play("door", spot("hall_door") + main.SANCTUARY, false)
	if scene >= SCENE.end:
		scene = -1.0
		quest.people.show_(ghost, 0.0)


func warm(on: bool) -> void:
	if ghost:
		ghost.global_position = Vector3(0, 0, TO + 3) + main.SANCTUARY
		quest.people.show_(ghost, 0.6 if on else 0.0)
