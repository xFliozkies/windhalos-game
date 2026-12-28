extends "res://remembrance/quest.gd".Part
# The Kingdom Remembered, stage 10: the city as it was, on one golden afternoon that never ends. One comes in by enter() and goes out by back(), or on foot through the arch.
#     x 125 to 137    the terrace of the arch, and the stair down
#     x 137 to 161    the market, with the children at its south end
#     x 161 to 171    the waterway between its quays, and the bridge
#     x 171 to 211    the gardens, and in them the terrace with the turquoise dome
# All round it are the city: houses, the aqueduct in the north, the wall in the west, a parapet in the east with the lower city behind it. height() knows the ground.
# It has a sky and a sun of its own: golden_at() in main.gd, REMEMBERED in day.gd. The rooms under the sand stay as they are.
# STAND-INS, built here in the surfaces of the kit, because there are no models yet: all of STANDS_IN (quest.json, script_made, says what they are made of),
# cypresses, hedges and climbing flowers, and the people: the game's own figure in the look of a memory, like everybody in people.gd.
# Mason cuts the stones on a thread. The main thread only hangs up what is ready.
signal entered  # one has just come in
signal left_  # one has just gone out into the present
const Threads := preload("threads.gd")
const STANDS_IN := [
	"kingdom_houses",
	"kingdom_dome",
	"kingdom_tower",
	"kingdom_aqueduct",
	"kingdom_wall",
	"kingdom_ground",
	"kingdom_bridge",
	"kingdom_basin",
	"kingdom_awning"
]
const HIGH := 3.0  # the terrace of the arch
const LOW := 1.2  # market and gardens
const DOME := 2.4
const WATER := 0.55
const STEP := 0.3
const MIDDLE := Vector3(195, DOME, 0)  # of the dome
const WIDE := Vector2(11.8, 13.5)  # half of its terrace
const EDGE := 26.0  # z of the quays' ends, and about where the houses begin
const FACING := -PI / 2.0  # into the city
const BANK := Vector3(-19.5, 0, -4)  # from the middle of the oasis: here one stands again, before the small stone
const LIGHT := {"up": 0.7, "stay": 0.25, "down": 1.3}  # seconds, the fade
const NEAR := 4.0  # so near the children stop and look
var ready_to := false  # everything hangs
var mason: Mason
var work := -1
var grown: Resource
var stones: Resource
var own := {}  # name of a surface -> material: those of the kit, and other tints of them
var wet: Array[ShaderMaterial] = []  # what stands still for who wants little motion
var children: Array[Node3D] = []
var hoop: Node3D
var ran := 0.0  # metres the children have run
var met := 0.0  # 1: they stand and look at somebody
var citizens: Array[Dictionary] = []  # body, path (places), s, pace, turn
var sings := {}  # name -> player of a loop
var inside := false
var from_oasis := false
var goes := ""  # "in", "out": a fade is on its way
var t := 0.0
var moved_ := false
var said := {}
var sheet: ColorRect
var asked := 0.0  # until then the arch does not ask again


func _init() -> void:
	space = 3
	shell = Node3D.new()
	shell.visible = false
	shell.process_mode = Node.PROCESS_MODE_DISABLED


func _ready() -> void:
	position = main.SANCTUARY
	mason = Mason.new()
	work = WorkerThreadPool.add_task(cut)  # at once: it cuts while everything else is read and built, so that nobody waits for it
	add_child(shell)
	var over := CanvasLayer.new()
	over.layer = 41  # below the words of the quest
	sheet = ColorRect.new()
	sheet.color = Color(1.0, 0.95, 0.84, 0.0)
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.visible = false
	over.add_child(sheet)
	add_child(over)
	var back_ := func() -> void: quest.do("return_present")
	offers.append({"at": quest.place("return_arch") + Vector3(0.6, 1.5, 0), "text": "DO_RETURN", "reach": 5.5, "use": back_, "thick": 1.4})


func _exit_tree() -> void:
	Threads.over = true
	if work >= 0:
		Threads.finish(work)
		work = -1


# ---- in and out
func enter() -> void:  # brings the own player to kingdom_entry, by a fade to light. Asks the rules nothing: who calls it has done so
	if inside or goes != "" and not moved_:  # while the light goes down again one may turn back at once
		return
	from_oasis = main.space_at(main.walker.position) == 2
	begin_("in")


func back() -> void:  # brings the own player out again: beside the stone of the oasis for who came from there, else before the kingdom gate in the trial
	if inside and (goes == "" or moved_):
		begin_("out")


func begin_(way: String) -> void:
	goes = way
	t = 0.0
	moved_ = false
	sheet.visible = true


func _process(dt: float) -> void:
	if goes == "":
		return
	var w: CharacterBody3D = main.walker
	if not moved_:
		w.rooted = true  # said anew each frame, like in quest.gd
		t += dt
		sheet.color.a = smoothstep(0.0, LIGHT.up, t)
		if t >= LIGHT.up + LIGHT.stay and (ready_to or goes == "out"):
			moved_ = true
			t = 0.0
			w.rooted = false
			step_over()
		return
	t += dt
	sheet.color.a = 1.0 - smoothstep(0.0, LIGHT.down, t)
	if t >= LIGHT.down:
		sheet.visible = false
		goes = ""


func step_over() -> void:  # while nothing but light is to be seen
	var p := place_(quest.place("kingdom_entry"))
	var turn := FACING
	if goes == "out":
		if from_oasis:  # the stone lies two metres further in, towards the water
			p = place_(quest.place("oasis") + BANK)
		else:
			p = quest.place("kingdom_gate") + Vector3(0, 0.05, 1.5)
			turn = PI
	var w: CharacterBody3D = main.walker
	w.position = p
	w.velocity = Vector3.ZERO
	w.step_y = p.y
	w.turn = turn
	w.tilt = 0.0
	w.reset_physics_interpolation()
	shell.visible = goes == "in"
	if goes == "in":
		inside = true
		entered.emit()
	else:
		inside = false
		from_oasis = false
		left_.emit()


func place_(p: Vector3) -> Vector3:
	return Vector3(p.x, main.ground_at(p.x, p.z) + 0.05, p.z)


func answer(action: String, code: String) -> void:
	if action == "return_present" and code == "ok":
		back()


func begins(stage: String) -> Vector3:
	return quest.place("kingdom_entry") if stage == "kingdom" else Vector3.INF


func views() -> Array:
	var s: Vector3 = main.SANCTUARY
	return [
		[s + Vector3(131, HIGH + 0.05, 0), FACING],
		[s + Vector3(166, 2.5, 0), 0.0],
		[s + Vector3(189, DOME + 0.05, 0), FACING],
		[s + Vector3(152, LOW + 0.05, 4), PI],
		[s + Vector3(134.5, HIGH + 0.05, 0), -FACING]
	]


# ---- its ground
static func height(x: float, z: float) -> float:  # from the middle of the space. The bridge is not known to it: one may also walk below
	if x < 133.5 and absf(z) < 8.0:
		return HIGH
	if x < 137.1 and absf(z) < 8.0:
		return HIGH - STEP * ceilf((x - 133.5) / 0.6 + 0.001)
	if absf(x - 166.0) < 5.0:
		return maxf(0.0, LOW - STEP * ceilf((5.0 - absf(x - 166.0)) / 0.5))
	var out := maxf(absf(x - MIDDLE.x) - WIDE.x, absf(z) - WIDE.y)
	return clampf(DOME - STEP * ceilf(out / 0.4), LOW, DOME) if out > 0.0 else DOME


static func deck(x: float) -> float:  # the back of the bridge
	return LOW + 1.25 * (0.5 + 0.5 * cos(PI * clampf((x - 166.0) / 7.5, -1.0, 1.0)))


# ---- each frame while one is in the space of the sanctuary
func tick(dt: float) -> void:
	var here: bool = main.golden_at(main.walker.position)
	shell.visible = here or quest.warming
	if here != inside and not quest.warming:  # set down here by --quest, or taken away by the quest
		inside = here
		if here and me().distance_to(quest.place("kingdom_entry") - main.SANCTUARY) < 1.0:
			main.walker.turn = FACING
	hear(here and not quest.warming)
	if not shell.visible or not ready_to:
		return
	var calm: bool = quest.calm()
	for m in wet:
		m.set_shader_parameter("still", 1.0 if calm else 0.0)
	play_(dt, calm)
	for c in citizens:
		walks(c, dt, calm)
	if not here or quest.warming or goes != "" and not moved_:
		return
	var p := me()
	asked = maxf(asked - dt, 0.0)
	if p.x < 126.9 and absf(p.z) < 1.9 and asked <= 0.0:  # on foot into the light of the arch
		asked = 2.0
		quest.do("return_present")
	once("KINGDOM_NAME", true, ["KINGDOM_AWAKE", "KINGDOM_STAY"])
	once("KINGDOM_CHILDREN", met > 0.9)
	once("KINGDOM_DOME", Vector2(p.x - MIDDLE.x, p.z).length() < 6.0)


func once(key: String, now: bool, lines := []) -> void:  # each line one time in each visit
	if now and not said.has(key):
		said[key] = true
		quest.voice(key, [key] + lines)


func leave() -> void:
	shell.visible = false
	inside = false
	hear(false)


func me() -> Vector3:
	return main.walker.position - main.SANCTUARY


func hear(on: bool) -> void:
	# Before the question below: it slept through the end of the warming, when nothing had sounded, and thirteen people walked on unseen wherever one was (about 2 ms in every frame)
	shell.process_mode = Node.PROCESS_MODE_INHERIT if on or quest.warming else Node.PROCESS_MODE_DISABLED
	if on == (not sings.is_empty()):
		return
	for p: Node in sings.values():
		if is_instance_valid(p):
			p.queue_free()
	sings.clear()
	if not on:
		quest.hush(said.keys())
		said.clear()
		return
	var s: Vector3 = main.SANCTUARY
	sings.market = quest.play("market", s + Vector3(149, 2.6, 0), false)
	sings.water = quest.play("water", s + Vector3(166, 1.0, -4), false)
	sings.fall = quest.play("water", s + Vector3(166, 2.0, -24), false)
	sings.basin = quest.play("water", s + MIDDLE + Vector3.UP, false)
	for n: String in ["fall", "basin"]:
		if sings[n]:
			sings[n].pitch_scale = 1.3 if n == "basin" else 0.7


# ---- the people. Nobody bumps into them
func ring(s: float) -> Vector3:  # the round of the children
	var m: Vector3 = quest.place("hoop_children") - main.SANCTUARY
	var a := s / 3.6
	return Vector3(m.x + cos(a) * 3.6, LOW, m.z + sin(a) * 4.4)


func play_(dt: float, calm: bool) -> void:
	if children.size() < 2:
		return
	var eye := me()
	var near := minf(children[0].position.distance_to(eye), children[1].position.distance_to(eye))
	var was := met
	met = move_toward(met, 1.0 if near < NEAR or met > 0.5 and near < NEAR + 2.0 else 0.0, dt * 1.6)
	if was <= 0.5 and met > 0.5 and not quest.warming and inside:
		quest.play("laughter_fades", children[0].global_position, false)
	var pace := 0.0 if calm else 2.6 * (1.0 - smoothstep(0.2, 0.9, met))
	if ran > 0.0 and int(ran / 30.0) != int((ran + pace * dt) / 30.0) and inside and not quest.warming:
		quest.play("hoop", main.SANCTUARY + ring(ran), false)
	ran += pace * dt
	for i in 2:
		var at := ran - 1.1 - i * 1.3
		var on := (ring(at + 0.2) - ring(at - 0.2)).normalized()
		var b := children[i]
		b.position = ring(at) + Vector3(-on.z, 0, on.x) * (0.4 if i == 0 else -0.45)
		var turn := atan2(on.x, on.z)
		if not calm:
			turn = lerp_angle(turn, atan2(eye.x - b.position.x, eye.z - b.position.z), smoothstep(0.3, 1.0, met))
		b.rotation.y = turn
		if b.has_method("move"):
			b.move(Vector3(0, 0, pace / b.scale.x), false, dt)
	if hoop:
		var on := (ring(ran + 0.2) - ring(ran - 0.2)).normalized()
		var r: float = quest.people.HOOP
		var stands := Basis(Vector3.UP, atan2(on.x, on.z)) * Basis(Vector3.RIGHT, ran / r) * Basis(Vector3(0, 0, 1), PI / 2.0)
		hoop.transform = Transform3D(stands.scaled(Vector3.ONE * r / 0.25), ring(ran) + Vector3.UP * r)


func walks(c: Dictionary, dt: float, calm: bool) -> void:
	var b: Node3D = c.body
	var pace: float = 0.0
	if c.path.size() > 1 and not calm:
		pace = c.pace
		# they wait for whoever stands in their way
		var ahead: Vector3 = main.walker.position - main.SANCTUARY - b.position
		if ahead.length() < 1.7 and Vector2(ahead.x, ahead.z).dot(Vector2(sin(b.rotation.y), cos(b.rotation.y))) > 0.2:
			pace = 0.0
		var to: Vector3 = c.path[c.next] - b.position
		to.y = 0.0
		if to.length() < 0.25:
			c.next = (c.next + 1) % c.path.size()
		else:
			b.position += to.normalized() * minf(pace * dt, to.length())
			b.rotation.y = lerp_angle(b.rotation.y, atan2(to.x, to.z), 1.0 - exp(-dt * 5.0))
	if b.has_method("move"):
		b.move(Vector3(0, 0, pace / b.scale.x), false, dt)


func body(tall: float, child: bool) -> Node3D:  # the copy is the longest thing to build here: it moves in only with the next picture
	var b: Node3D = quest.people.body(tall, child)
	jobs.push_front(
		func() -> void:
			b.get_parent().remove_child(b)
			shell.add_child(b)
			quest.people.show_(b, 1.0)
	)
	return b


func citizen(path: Array, turn := 0.0, tall := 0.96) -> void:
	var b := body(tall, false)
	b.position = Vector3(path[0][0], height(path[0][0], path[0][1]), path[0][1])
	b.rotation.y = deg_to_rad(turn)
	var places := path.map(func(q: Array) -> Vector3: return Vector3(q[0], height(q[0], q[1]), q[1]))
	citizens.append({"body": b, "path": places, "next": 1 % places.size(), "pace": 1.05 + 0.08 * (citizens.size() % 3)})


# ---- how it is built
func plan() -> void:
	jobs.append(surfaces)
	grounds()
	furnish()
	jobs.append(wait_)


func cut() -> void:  # on the thread
	mason.build()
	if Threads.over:
		return
	if main.dune and main.dune.mats.has("plant"):  # the palms of the desert grew here before
		grown = main.dune.file("plants.res")
		stones = main.dune.file("rocks.res")


func wait_() -> void:  # the thread is not ready: look again, for the rest of this picture's time
	if not WorkerThreadPool.is_task_completed(work):
		jobs.append(wait_)
		return
	WorkerThreadPool.wait_for_task_completion(work)
	work = -1
	for part: Dictionary in mason.done:
		jobs.append(hang.bind(part))
	jobs.append(plants)
	waters()
	folk()
	jobs.append(func() -> void: ready_to = true)


func surfaces() -> void:
	own = quest.kit.mats.get(look, {}).duplicate()
	for q: Array in Mason.TINTS:
		if own.has(q[1]):
			own[q[0]] = own[q[1]].duplicate()
			own[q[0]].set_shader_parameter("tint", q[2])
	for q: Array in [["leaves", 2], ["dunes", 3], ["veil", 4], ["fall", 1]]:
		own[q[0]] = matter(q[1], {})


func matter(kind: int, values: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/remembrance_kingdom.gdshader")
	m.set_shader_parameter("kind", kind)
	for k: String in values:
		m.set_shader_parameter(k, values[k])
	if kind != 3:
		wet.append(m)
	return m


func hang(part: Dictionary) -> void:
	var e := MeshInstance3D.new()
	e.name = part.name
	e.mesh = part.mesh
	for i in part.made.size():
		e.set_surface_override_material(i, own.get(part.made[i]))
	if part.name.begins_with("far") or part.name in ["dunes", "falls", "veil"]:
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if part.name == "hall":
		e.set_instance_shader_parameter(&"open", 0.55)
	shell.add_child(e)


func block(a: Vector3, b: Vector3, turn := 0.0) -> void:  # nobody gets through here, corner to corner
	jobs.append(
		func() -> void:
			var s := BoxShape3D.new()
			s.size = (b - a).abs()
			solid_(s, Transform3D(Basis(Vector3.UP, turn), (a + b) * 0.5))
	)


func post(x: float, z: float, r: float, tall: float) -> void:
	jobs.append(
		func() -> void:
			var s := CylinderShape3D.new()
			s.radius = r
			s.height = tall
			solid_(s, Transform3D(Basis(), Vector3(x, height(x, z) + tall * 0.5, z)))
	)


func solid_(s: Shape3D, at: Transform3D) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = main.ROCK
	shape(b, s, at)
	add_child(b)


func grounds() -> void:  # what one stands on and what ends the way. The same numbers as in Mason
	block(Vector3(125, 0, -8), Vector3(133.5, HIGH, 8))
	for i in 6:
		block(Vector3(133.5 + i * 0.6, 0, -8), Vector3(134.1 + i * 0.6, HIGH - STEP * (i + 1), 8))
	for s: float in [-1.0, 1.0]:
		block(Vector3(125, HIGH, s * 8.2), Vector3(133.6, HIGH + 0.75, s * 7.8))
	block(Vector3(125, 0, -EDGE), Vector3(161, LOW, EDGE))
	block(Vector3(171, 0, -EDGE), Vector3(213, LOW, EDGE))
	for i in 3:
		var y := LOW - STEP * (i + 1)
		block(Vector3(161 + i * 0.5, 0, -EDGE), Vector3(161.5 + i * 0.5, y, EDGE))
		block(Vector3(171 - i * 0.5, 0, -EDGE), Vector3(170.5 - i * 0.5, y, EDGE))
	for i in 4:
		var g := 0.4 * (3 - i)
		block(Vector3(195 - WIDE.x - g, 0, -WIDE.y - g), Vector3(195 + WIDE.x + g, LOW + STEP * (i + 1), WIDE.y + g))
	# the bridge: planks along its back, and its two walls
	for i in 12:
		jobs.append(
			func() -> void:
				var a := Vector3(158.5 + i * 1.25, deck(158.5 + i * 1.25), 0)
				var b := Vector3(a.x + 1.25, deck(a.x + 1.25), 0)
				var on := Basis(Vector3(0, 0, 1), atan2(b.y - a.y, b.x - a.x))
				var plank := BoxShape3D.new()
				plank.size = Vector3(a.distance_to(b) + 0.02, 0.26, 4.8)
				solid_(plank, Transform3D(on, (a + b) * 0.5 - on.y * 0.13))
				if i in range(1, 11):
					for s: float in [-1.0, 1.0]:
						var side := BoxShape3D.new()
						side.size = Vector3(1.27, 1.2, 0.35)
						solid_(side, Transform3D(on, (a + b) * 0.5 + Vector3(0, 0.3, s * 2.32)))
		)
	# the edges
	block(Vector3(121, 0, -32), Vector3(125, 9, 32))
	block(Vector3(211.0, 0, -32), Vector3(212.0, LOW + 1.55, 32))
	for h: Array in Mason.FRONTS:  # houses
		var s := signf(h[1])
		block(Vector3(h[0] - h[2] * 0.5, 0, h[1]), Vector3(h[0] + h[2] * 0.5, 9, h[1] + s * 9.0))
	for s: float in [-1.0, 1.0]:
		block(Vector3(122, 0, s * EDGE), Vector3(161, 9, s * 31))
		block(Vector3(171, 0, s * 25.2), Vector3(214, 4.4, s * 31))
	block(Vector3(160, 0, -EDGE), Vector3(172, 2.8, -28))
	block(Vector3(160, 0, EDGE), Vector3(172, 7, 28))
	# the dome: eight piers, and a window in each second side
	for i in 8:
		var on := Basis(Vector3.UP, i * PI / 4.0)
		var half := 1.6 if i % 2 == 0 else 0.0
		for s: float in [-1.0, 1.0]:
			var at := MIDDLE + on * Vector3(s * (half + 3.4) * 0.5, 3.0, 7.6)
			var size := Vector3(3.4 - half, 6.0, 0.7)
			jobs.append(
				func() -> void:
					var b := BoxShape3D.new()
					b.size = size
					solid_(b, Transform3D(on, at))
			)
	post(195, 0, 1.75, 0.5)
	for s: float in [-1.0, 1.0]:
		post(204.6, s * 11.4, 1.45, 9.0)
		block(Vector3(125, 0, s * 9.0 - 2.3), Vector3(129, 12, s * 9.0 + 2.3))


func later(thing: String, x: float, z: float, turn := 0.0, y := -1.0, solid := true, size := 1.0) -> void:
	jobs.append(func() -> void: put(thing, Vector3(x, height(x, z) if y < 0.0 else y, z), turn, solid, 1.0, 0.0, size))


func furnish() -> void:  # things of the kit
	later("Vaulted_Arch", 126.6, 0, 90, -1.0, true, 1.75)
	for s: float in [-1.0, 1.0]:
		later("Sanctuary_Column", 132.6, s * 5.6, 0, -1.0, true, 0.9)
		later("Teal_Amphora", 131.2, s * 6.6, s * 40, -1.0, true, 1.3)
		later("Pierced_Lantern", 160.2, s * 2.32, 0, 2.55, false, 1.2)
		later("Pierced_Lantern", 171.8, s * 2.32, 0, 2.55, false, 1.2)
		later("Sun_Banner", 125.35, s * 4.6, 90, HIGH + 1.6, false, 1.5)
		later("Village_Bench", 175.0, s * 7.0, 90)
		later("Village_Bench", 187.0, s * 22.6, 90 + s * 90)
		later("Clay_Cistern", 173.0, s * 3.4, 0)
		for k: float in [-1.0, 1.0]:
			later("Sanctuary_Column", 195 + k * 8.9, s * 2.9, 0, -1.0, true, 1.2)  # a porch before each door
			later("Sanctuary_Column", 195 + k * 2.9, s * 8.9, 0, -1.0, true, 1.2)
		later("Indigo_Carpet", 186.6, s * 6.6, 0, -1.0, false)
	for i in 4:  # the windows between the arches
		var on := Basis(Vector3.UP, PI / 4.0 + i * PI / 2.0)
		var p := MIDDLE + on * Vector3(0, 0, 7.6)
		later("Lattice_Window", p.x, p.z, 45 + i * 90, DOME, false)
	later("Wind_Marker", 141.0, 8.8, 20)
	later("Sun_Dial", 175.6, 13.0, 0)
	later("Supply_Crate", 145.4, 9.6, 15)
	later("Supply_Crate", 146.7, 10.2, 50)
	later("Clay_Cistern", 139.0, -9.4)
	later("Clay_Cistern", 140.1, -9.9, 60, -1.0, true, 0.8)
	later("Courtyard_Table", 143.5, 15.4)
	later("Round_Stool", 142.2, 14.9)
	later("Round_Stool", 144.6, 16.2)
	later("Woven_Basket", 153.8, -9.7, 30)
	for q: Array in Mason.STALLS:
		stall(q)


func stall(q: Array) -> void:  # x, z, turn, color, stripes, what is sold
	var on := Transform3D(Basis(Vector3.UP, deg_to_rad(q[2])), Vector3(q[0], LOW, q[1]))
	var set_ := func(thing: String, x: float, z: float, y: float, turn := 0.0, size := 1.0, solid := false) -> void:
		var p := on * Vector3(x, y, z)
		later(thing, p.x, p.z, q[2] + turn, p.y, solid, size)
	set_.call("Merchant_Counter", 0, 0.75, 0, 0, 1.0, true)
	set_.call("Indigo_Carpet", 0, -0.5, 0.01)
	var goods: Array = [
		["Dates_Tray", "Serving_Dish", "Dates_Tray", "Woven_Basket", "Woven_Basket"],
		["Teal_Amphora", "Ink_Vase", "Ink_Vase", "Clay_Cistern", "Teal_Amphora"],
		["Pierced_Lantern", "Serving_Dish", "Pierced_Lantern", "Supply_Crate", "Woven_Basket"]
	][q[5]]
	for i in 3:
		set_.call(goods[i], -0.68 + i * 0.66, 0.72, 0.93, i * 70.0, 0.8 if goods[i] == "Teal_Amphora" else 1.0)
	set_.call(goods[3], -1.35, -0.55, 0, 30.0, 1.0, true)
	set_.call(goods[4], 1.35, -0.35, 0, 80.0, 1.0, true)
	var corners := []
	for c: Vector3 in Mason.POLES:
		var p := on * c
		corners.append([p.x, p.y, p.z])
		post(p.x, p.z, 0.07, 2.2)
	jobs.append(
		func() -> void:
			if main.dune == null or not main.dune.mats.has("cloth"):
				return
			var e := MeshInstance3D.new()
			e.mesh = main.dune.awning({"corners": corners, "color": q[3], "stripes": q[4]})
			e.material_override = main.dune.mats.cloth
			shell.add_child(e)
	)


func waters() -> void:
	var s: Vector3 = main.SANCTUARY
	var plane := func(at: Vector3, size: Vector2, values: Dictionary) -> void:
		var q := PlaneMesh.new()
		q.size = size
		var e := MeshInstance3D.new()
		e.mesh = q
		e.position = at
		e.material_override = matter(0, values)
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shell.add_child(e)
	jobs.append(
		plane.bind(
			Vector3(166, WATER, 1),
			Vector2(8.02, 54),
			{"runs": Vector2(0, 0.45), "banks": Vector4(s.x + 161.5, s.x + 170.5, LOW, s.z - 25.6)}
		)
	)
	jobs.append(
		plane.bind(
			Vector3(166, 2.86, -28.6), Vector2(9.4, 4.6), {"runs": Vector2(0, 0.8), "banks": Vector4(s.x + 161, s.x + 171, 0, s.z - 30.4)}
		)
	)
	jobs.append(
		func() -> void:
			var disc := CylinderMesh.new()
			disc.top_radius = 1.46
			disc.bottom_radius = 1.46
			disc.height = 0.02
			disc.radial_segments = 40
			disc.rings = 1
			var e := MeshInstance3D.new()
			e.mesh = disc
			e.position = MIDDLE + Vector3.UP * 0.36
			e.material_override = matter(0, {"deep": Color(0.03, 0.22, 0.30), "bed": Color(0.10, 0.30, 0.42)})
			e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			shell.add_child(e)
	)


func plants() -> void:
	for q: Array in mason.GREEN:  # leaf work of the mason: mesh, x, z, y, size, stretch
		var m: ArrayMesh = mason.leafy[q[0]]
		jobs.append(
			func() -> void:
				var e := MeshInstance3D.new()
				e.mesh = m
				e.material_override = own.leaves
				e.transform = Transform3D(
					Basis(Vector3.UP, (0.0 if q[2] < 0.0 else PI) if q[0] == "vine" else q[1] * 1.7 + q[2]).scaled(
						Vector3(q[4], q[4] * q[5], q[4])
					),
					Vector3(q[1], height(q[1], q[2]) if q[3] < 0.0 else q[3], q[2])
				)
				shell.add_child(e)
				if q[0].begins_with("cypress") and absf(q[2]) < EDGE:
					post(q[1], q[2], 0.35, 3.0)
		)
	if grown == null:  # a test without pictures
		for q: Array in Mason.PALMS:
			post(q[1], q[2], 0.24, 7.0)
		return
	var pieces: Dictionary = grown.get_meta("pieces")
	var fades := {}
	for steps: Array in [main.dune.TREES, main.dune.BUSHES]:
		for level: Array in steps:
			fades[level] = main.dune.melts(main.dune.mats.plant, level)
	for q: Array in Mason.PALMS + Mason.HERBS:
		var tall: bool = q[0].begins_with("palm")
		if tall and q[2] < 30.0 and q[2] > -30.0:
			post(q[1], q[2], 0.24, 7.0)
		var steps: Array = main.dune.TREES if tall else main.dune.BUSHES
		var y: float = height(q[1], q[2]) if q.size() < 5 else q[4]
		var at := Transform3D(Basis(Vector3.UP, q[1] * 2.3 + q[2]).scaled(Vector3.ONE * q[3]), Vector3(q[1], y, q[2]))
		jobs.append(
			func() -> void:
				for l in 3:
					var e := MeshInstance3D.new()
					e.mesh = pieces[q[0]].levels[l]
					e.material_override = fades[steps[l]]
					e.transform = at
					e.visibility_range_begin = maxf(steps[l][0] - 1.0, 0.0)
					e.visibility_range_end = steps[l][3] + 1.0
					e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					shell.add_child(e)
				if tall:
					var e := MeshInstance3D.new()
					e.mesh = pieces[q[0]].levels[1]
					e.material_override = main.dune.mats.plant
					e.transform = at
					e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
					shell.add_child(e)
		)
	var e := MeshInstance3D.new()  # and one of the great rocks of the desert, over the dunes
	e.mesh = stones.get_meta("pieces")[stones.get_meta("names").find("arch")]
	e.material_override = main.dune.mats.rock
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e.transform = Transform3D(Basis(Vector3.UP, 2.5).scaled(Vector3.ONE * 2.6), Vector3(520, -8, -150))
	shell.add_child(e)


func folk() -> void:
	for i in 2:
		jobs.append(func() -> void: children.append(body(0.60 * (1.0 - 0.1 * i), true)))
	jobs.append(
		func() -> void:
			hoop = quest.kit.make("Memory_Hoop", "memory")
			if hoop:
				shell.add_child(hoop)
	)
	jobs.append(citizen.bind([[142, -7.6]], 0.0))
	jobs.append(citizen.bind([[148.5, -7.5]], 0.0, 0.92))
	jobs.append(citizen.bind([[143.5, 7.8]], 180.0, 1.0))
	jobs.append(citizen.bind([[139, 1.8], [156, 1.9], [157, -2.6], [156, -3.2], [140, -2.2]], 90.0))
	jobs.append(citizen.bind([[155.5, -14], [141, -13], [140.5, -16.5], [155, -17]], -90.0, 0.93))
	jobs.append(citizen.bind([[176, 4], [176, 19.5], [188, 19.5], [203, 19.5], [188, 19.5], [176, 19.5]], 0.0, 0.98))
	jobs.append(citizen.bind([[153.4, -8.0]], 20.0, 0.99))
	jobs.append(citizen.bind([[148.0, 3.4], [148.2, 3.5]], 200.0, 0.9))
	jobs.append(citizen.bind([[141.6, 13.4], [144.0, 11.0], [157.4, 3.4], [144.0, 11.0]], 0.0, 0.94))
	jobs.append(citizen.bind([[173.2, -8.6]], -90.0, 0.95))
	jobs.append(citizen.bind([[189.0, -4.2]], 60.0, 0.97))


# ==== Mason: everything of stone, wood and tile, cut on a thread. All faces count from the middle of the space
class Mason:
	const TINTS := [  # above 1: paler than the picture of the kit
		["Rose", "Limestone", Color(1.12, 1.02, 0.99)],  # lime wash over the grain of the stone: in the plaster of the kit time has left its marks, and here no time has passed
		["Cream", "Limestone", Color(1.15, 1.25, 1.36)],
		["Ochre", "Limestone", Color(1.12, 1.11, 1.02)],
		["White", "Limestone", Color(1.18, 1.34, 1.54)],
		["Pave", "Flagstone", Color("#e6e2dc")],
		["Path", "Flagstone", Color("#e4cdb4")],
		["Earth", "Terracotta", Color("#a98a60")],
		["Shade", "Cedar", Color("#3a2c24")]
	]
	const METRES := {  # one picture is so wide
		"Plaster": 2.0,
		"Rose": 2.7,
		"Cream": 2.7,
		"Ochre": 2.7,
		"White": 2.7,
		"Pave": 2.0,
		"Path": 2.0,
		"Flagstone": 2.0,
		"Limestone": 1.5,
		"Lapis": 0.8,
		"Turquoise": 0.8,
		"Cedar": 1.2,
		"Shade": 1.2,
		"Bronze": 0.65,
		"Terracotta": 1.0,
		"Gold": 1.0,
		"Earth": 1.6,
		"dunes": 1.0,
		"fall": 1.0,
		"veil": 1.0
	}
	# the houses round the market: x, z of the front, width, height, tone, roof, seed. The south ones look north
	const FRONTS := [
		[129.9, -21.0, 9.9, 6.4, "Cream", "room", 1],
		[139.2, -22.6, 8.4, 7.6, "Rose", "dome", 2],
		[147.4, -21.6, 7.8, 5.6, "White", "room", 3],
		[155.9, -22.8, 9.0, 8.0, "Cream", "gold", 4],
		[129.8, 21.4, 9.9, 7.2, "Ochre", "dome", 5],
		[139.0, 22.8, 8.2, 5.8, "Cream", "room", 6],
		[147.4, 22.0, 8.4, 8.2, "Rose", "room", 7],
		[156.0, 23.0, 8.8, 6.2, "White", "dome", 8]
	]
	const STALLS := [
		[142.0, -6.2, 0.0, "#2f3f86", 2.0, 0],
		[148.5, -6.2, 0.0, "#c0643a", 1.0, 1],
		[154.6, -6.2, 0.0, "#d9c7a0", 0.0, 2],
		[143.5, 6.2, 180.0, "#2a6f78", 1.0, 1],
		[149.6, 6.2, 180.0, "#2f3f86", 0.0, 0]
	]
	const POLES := [Vector3(-1.75, 2.75, -1.35), Vector3(1.75, 2.75, -1.35), Vector3(1.75, 2.25, 1.45), Vector3(-1.75, 2.25, 1.45)]
	const PALMS := [
		["palm_a", 139.0, -11.6, 0.85],
		["palm_b", 151.6, -14.6, 0.9],
		["palm_c", 150.4, 17.6, 0.8],
		["palm_b", 138.6, 11.4, 0.9],
		["palm_a", 173.4, -5.6, 0.75],
		["palm_b", 173.4, 5.6, 0.85],
		["palm_c", 180.0, -8.4, 0.75],
		["palm_a", 180.0, 8.4, 0.8],
		["palm_b", 172.8, -15.0, 0.9],
		["palm_c", 172.8, 16.0, 0.8],
		["palm_a", 184.0, 23.2, 0.85],
		["palm_b", 184.0, -23.4, 0.9],
		["palm_c", 200.0, -23.0, 0.8],
		["palm_a", 200.0, 23.2, 0.8],
		["palm_b", 209.2, -17.0, 0.9],
		["palm_c", 209.2, 17.0, 0.75],
		["palm_a", 226.0, -14.0, 0.9, -4.0],
		["palm_b", 232.0, 9.0, 1.0, -4.5],
		["palm_c", 224.0, 26.0, 0.9, -4.0],
		["palm_a", 146.0, -42.0, 0.9, 5.0],
		["palm_c", 182.0, -40.0, 0.8, 5.0],
		["palm_b", 204.0, -48.0, 0.9, 8.0],
		["palm_c", 143.0, 40.0, 0.8, 4.0],
		["palm_a", 188.0, 38.0, 0.8, 4.0]
	]
	const HERBS := [
		["herb", 174.2, -11.2, 1.1],
		["herb", 178.8, -12.8, 1.2],
		["grass1", 173.6, -8.0, 1.2],
		["grass1", 179.4, -15.6, 1.3],
		["herb", 174.0, 9.6, 1.1],
		["grass1", 178.6, 12.0, 1.2],
		["herb", 179.2, 16.0, 1.2],
		["grass2", 173.4, 12.2, 1.4],
		["sedge", 171.6, -19.0, 1.2],
		["sedge", 171.7, 9.0, 1.2],
		["reed", 171.8, -22.0, 1.1],
		["reed", 160.4, -22.0, 1.1],
		["reed", 160.3, 21.0, 1.0],
		["herb", 192.0, -22.4, 1.2],
		["grass1", 196.0, -22.0, 1.3],
		["herb", 192.0, 22.4, 1.2],
		["grass1", 196.0, 22.2, 1.3],
		["pear1", 205.0, -22.8, 1.0],
		["barrel", 206.4, 22.6, 0.9]
	]
	var GREEN := []
	var chunks := {}  # name of a part -> surface -> Cut
	var chunk := ""
	var done: Array[Dictionary] = []
	var leafy := {}
	var r := RandomNumberGenerator.new()

	class Cut:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var t := PackedFloat32Array()
		var u := PackedVector2Array()
		var w := PackedVector2Array()
		var x := PackedInt32Array()

	func build() -> void:
		r.seed = 1447
		for part: Callable in [ground, gate, fronts, waterway, bridge, gardens, dome, aqueduct, beyond, dunes, foliage]:
			if Threads.over:  # whoever closes the game does not wait for a whole city
				return
			part.call()
		for name_: String in chunks:
			if Threads.over:
				return
			var mesh := ArrayMesh.new()
			var made := []
			for surface: String in chunks[name_]:
				var k: Cut = chunks[name_][surface]
				var a := []
				a.resize(Mesh.ARRAY_MAX)
				a[Mesh.ARRAY_VERTEX] = k.v
				a[Mesh.ARRAY_NORMAL] = k.n
				a[Mesh.ARRAY_TANGENT] = k.t
				a[Mesh.ARRAY_TEX_UV] = k.u
				a[Mesh.ARRAY_TEX_UV2] = k.w
				a[Mesh.ARRAY_INDEX] = k.x
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
				made.append(surface)
			done.append({"name": name_, "mesh": mesh, "made": made})
		chunks.clear()

	# ---- the tools
	func skin(surface: String) -> Cut:
		if not chunks.has(chunk):
			chunks[chunk] = {}
		if not chunks[chunk].has(surface):
			chunks[chunk][surface] = Cut.new()
		return chunks[chunk][surface]

	func face(surface: String, p: Array, out: Vector3) -> void:  # a flat piece with corners in a row, seen from "out"
		var n: Vector3 = (p[1] - p[0]).cross(p[2] - p[0]).normalized()
		if n.dot(out) < 0.0:
			p = p.duplicate()
			p.reverse()
			n = -n
		var side := Vector3.RIGHT if absf(n.y) > 0.9 else Vector3.UP.cross(n).normalized()
		side = (side - n * n.dot(side)).normalized()
		var up := n.cross(side)
		var k := skin(surface)
		var m: float = METRES[surface]
		var o := k.v.size()
		for q: Vector3 in p:
			k.v.append(q)
			k.n.append(n)
			k.t.append_array([side.x, side.y, side.z, 1.0])
			k.u.append(Vector2(q.dot(side), -q.dot(up)) / m)
			k.w.append(Vector2.ZERO)
		for i in range(1, p.size() - 1):
			k.x.append_array([o, o + i + 1, o + i])

	func box(surface: String, on: Transform3D, size: Vector3, c := 0.03) -> void:  # on: the middle of its foot. Its edges are worn off by c
		var h := size * 0.5
		var mid := on * Transform3D(Basis(), Vector3(0, h.y, 0))
		var at := func(axis: int, s: Vector3) -> Vector3:
			var q := s * (h - Vector3.ONE * c)
			q[axis] = s[axis] * h[axis]
			return mid * q
		for i in 3:
			var j := (i + 1) % 3
			var k := (i + 2) % 3
			for a: float in [-1.0, 1.0]:
				if i == 1 and a < 0.0:
					continue
				var ring_ := []
				for b: Array in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
					var s := Vector3.ZERO
					s[i] = a
					s[j] = b[0]
					s[k] = b[1]
					ring_.append(at.call(i, s))
				var out := Vector3.ZERO
				out[i] = a
				face(surface, ring_, on.basis * out)
				if c <= 0.0:
					continue
				for b: float in [-1.0, 1.0]:  # the edge between two sides
					if i == 1 and a < 0.0 or j == 1 and b < 0.0:
						continue
					var s := Vector3.ZERO
					s[i] = a
					s[j] = b
					var e := []
					for q: Array in [[i, -1], [i, 1], [j, 1], [j, -1]]:
						s[k] = q[1]
						e.append(at.call(q[0], s))
					var o2 := Vector3.ZERO
					o2[i] = a
					o2[j] = b
					face(surface, e, on.basis * o2)

	func slab(surface: String, a: Vector3, b: Vector3, c := 0.03) -> void:  # a box from corner to corner
		var lo := a.min(b)
		var hi := a.max(b)
		box(surface, Transform3D(Basis(), Vector3((lo.x + hi.x) * 0.5, lo.y, (lo.z + hi.z) * 0.5)), hi - lo, c)

	func curve(half: float, spring: float, point: float) -> Array:  # the head of an opening, from left to right
		var out := []
		for i in 13:
			var a := PI - i * PI / 12.0
			out.append(Vector2(cos(a) * half, spring + sin(a) * half * (1.0 + point * (1.0 - absf(cos(a))))))
		return out

	# a piece of a wall with an opening in it. on: the middle of its foot, the front looks to +z and lies at z 0
	func bay(
		surface: String,
		on: Transform3D,
		w: float,
		h: float,
		deep: float,
		half: float,
		sill: float,
		spring: float,
		inner := "",
		behind := false
	) -> void:
		var out := on.basis.z
		var top := curve(half, spring, 0.18)
		var p := func(x: float, y: float, z := 0.0) -> Vector3: return on * Vector3(x, y, z)
		for z: float in [0.0, -deep] if behind else [0.0]:
			var to := out if z == 0.0 else -out
			face(surface, [p.call(-w / 2, 0, z), p.call(-half, 0, z), p.call(-half, h, z), p.call(-w / 2, h, z)], to)
			face(surface, [p.call(half, 0, z), p.call(w / 2, 0, z), p.call(w / 2, h, z), p.call(half, h, z)], to)
			if sill > 0.0:
				face(surface, [p.call(-half, 0, z), p.call(half, 0, z), p.call(half, sill, z), p.call(-half, sill, z)], to)
			for i in 12:
				var a: Vector2 = top[i]
				var b: Vector2 = top[i + 1]
				face(surface, [p.call(a.x, a.y, z), p.call(b.x, b.y, z), p.call(b.x, h, z), p.call(a.x, h, z)], to)
		var lining := surface if inner == "" else inner
		for s: float in [-1.0, 1.0]:
			face(
				lining,
				[p.call(s * half, sill), p.call(s * half, spring), p.call(s * half, spring, -deep), p.call(s * half, sill, -deep)],
				-s * on.basis.x
			)
		if sill > 0.0:
			face(lining, [p.call(-half, sill), p.call(half, sill), p.call(half, sill, -deep), p.call(-half, sill, -deep)], Vector3.UP)
		for i in 12:
			var a: Vector2 = top[i]
			var b: Vector2 = top[i + 1]
			var down := on.basis * Vector3(-(a.x + b.x), 2.0 * spring - a.y - b.y - 0.01, 0)
			face(lining, [p.call(a.x, a.y), p.call(b.x, b.y), p.call(b.x, b.y, -deep), p.call(a.x, a.y, -deep)], down)

	func trim(surface: String, on: Transform3D, half: float, spring: float, wide: float, foot: float, out := 0.03) -> void:  # a band round an opening
		var a := curve(half, spring, 0.18)
		var b := curve(half + wide, spring, 0.18)
		a.push_front(Vector2(-half, foot))
		a.append(Vector2(half, foot))
		b.push_front(Vector2(-half - wide, foot))
		b.append(Vector2(half + wide, foot))
		for i in a.size() - 1:
			var q := [a[i], a[i + 1], b[i + 1], b[i]].map(func(v: Vector2) -> Vector3: return on * Vector3(v.x, v.y, out))
			face(surface, q, on.basis.z)
			face(
				surface,
				[q[2], q[3], q[3] - on.basis.z * out, q[2] - on.basis.z * out],
				on.basis * Vector3(b[i].x + b[i + 1].x, maxf(b[i].y + b[i + 1].y - 2.0 * spring, 0.0), 0)
			)

	# turned like a pot: radius and height from the foot up; where the line goes down one sees the inside
	func turned(surface: String, at: Vector3, line: Array, sides: int, tall := 1.0) -> void:
		var k := skin(surface)
		var m: float = METRES[surface]
		var most := 0.0
		for q: Vector2 in line:
			most = maxf(most, q.x)
		var round_ := maxf(roundf(TAU * most / m), 1.0)
		var o := k.v.size()
		var long := 0.0
		for i in line.size():
			var before: Vector2 = line[maxi(i - 1, 0)]
			var after: Vector2 = line[mini(i + 1, line.size() - 1)]
			var way := (after - before).normalized()
			if i > 0:
				long += (line[i] as Vector2).distance_to(before)
			for j in sides + 1:
				var a := j * TAU / sides
				var out := Vector3(sin(a), 0, cos(a))
				k.v.append(at + out * line[i].x + Vector3.UP * line[i].y * tall)
				k.n.append((out * way.y - Vector3.UP * way.x).normalized())
				k.t.append_array([cos(a), 0.0, -sin(a), 1.0])
				k.u.append(Vector2(float(j) / sides * round_, -long / m))
				k.w.append(Vector2.ZERO)
		for i in line.size() - 1:
			for j in sides:
				var a := o + i * (sides + 1) + j
				var d := a + sides + 1
				k.x.append_array([a, d + 1, a + 1, a, d, d + 1])

	func ring_of(surface: String, at: Vector3, radius: float, y: float, high: float, out: float, sides := 32) -> void:  # a band round something round
		turned(surface, at + Vector3.UP * y, [Vector2(radius - 0.05, 0), Vector2(radius + out, 0)], sides)
		turned(surface, at + Vector3.UP * y, [Vector2(radius + out, 0), Vector2(radius + out, high)], sides)
		turned(surface, at + Vector3.UP * y, [Vector2(radius + out, high), Vector2(radius - 0.05, high)], sides)

	func cap(surface: String, at: Vector3, radius: float, rise: float, sides := 40, ribs := 0) -> void:  # a dome with a point, as the painters of the kingdom draw it: a little wider than its foot
		var line := []
		for i in 21:
			var a := i / 20.0
			line.append(
				Vector2(
					radius * (cos(a * PI / 2.0) * (1.0 + 0.16 * sin(a * PI)) if i < 20 else 0.0),
					rise * (0.80 * sin(a * PI / 2.0) + 0.20 * a * a * a)
				)
			)
		turned(surface, at, line, sides)
		ring_of("Gold", at, radius, -0.02, radius * 0.07, radius * 0.045, sides)
		for i in ribs:
			var out := Vector3(sin(i * TAU / ribs), 0, cos(i * TAU / ribs))
			var wide := Vector3(out.z, 0, -out.x)
			for j in 19:
				var a: Vector2 = line[j]
				var b: Vector2 = line[j + 1]
				var over := radius * 0.012
				var wa := wide * radius * 0.016 * (0.3 + a.x / radius)
				var wb := wide * radius * 0.016 * (0.3 + b.x / radius)
				var pa := at + out * (a.x + over) + Vector3.UP * (a.y + over)
				var pb := at + out * (b.x + over) + Vector3.UP * (b.y + over)
				face("Gold", [pa - wa, pa + wa, pb + wb, pb - wb], out + Vector3.UP * 0.2)
		var f := radius * 0.09
		turned(
			"Gold",
			at + Vector3.UP * (rise - f * 0.4),
			[
				Vector2(f * 0.5, 0),
				Vector2(f * 0.3, f),
				Vector2(f, f * 2.0),
				Vector2(f, f * 2.6),
				Vector2(f * 0.25, f * 3.6),
				Vector2(f * 0.5, f * 4.2),
				Vector2(f * 0.12, f * 5.2),
				Vector2(0, f * 8.0)
			],
			10
		)

	func plain(x: float, y: float, z: float, turn := 0.0) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z))

	# ---- what lies under the feet
	func ground() -> void:
		chunk = "ground"
		face("Pave", [Vector3(125, LOW, -26), Vector3(161, LOW, -26), Vector3(161, LOW, 26), Vector3(125, LOW, 26)], Vector3.UP)
		for z: float in [-3.4, 3.4]:  # the lane through the market
			slab("Limestone", Vector3(137.1, LOW, z - 0.2), Vector3(158.4, LOW + 0.03, z + 0.2), 0.01)
		var lies := LOW + 0.02
		for q: Array in [[4.0, "Limestone"], [3.6, "Lapis"], [3.3, "Pave"], [2.2, "Turquoise"], [1.9, "Pave"]]:  # a star in the middle
			var star := []
			for i in 16:
				var a := i * TAU / 16.0
				star.append(Vector2(sin(a), cos(a)) * q[0] * (1.0 if i % 2 == 0 else 0.76))
			for i in 16:
				var a: Vector2 = star[i]
				var b: Vector2 = star[(i + 1) % 16]
				face(q[1], [Vector3(152, lies, 0), Vector3(152 + a.x, lies, a.y), Vector3(152 + b.x, lies, b.y)], Vector3.UP)
			lies += 0.004
		for i in 6:  # the stair
			slab("Limestone", Vector3(133.5 + i * 0.6, 0, -8), Vector3(134.1 + i * 0.6, HIGH - STEP * (i + 1), 8), 0.035)
		slab("Limestone", Vector3(125, 0, -8), Vector3(133.5, HIGH - 0.02, 8), 0.0)
		slab("Pave", Vector3(125, HIGH - 0.3, -7.7), Vector3(133.52, HIGH, 7.7), 0.03)
		for z: float in [-8.0, 8.0]:
			slab("Cream", Vector3(125, LOW, z - 0.2), Vector3(133.6, HIGH + 0.65, z + 0.2))
			slab("Limestone", Vector3(125, HIGH + 0.65, z - 0.27), Vector3(133.7, HIGH + 0.77, z + 0.27))
			slab("Limestone", Vector3(133.4, LOW, z - 0.4), Vector3(134.2, HIGH + 1.0, z + 0.4))
			slab("Lapis", Vector3(133.36, HIGH + 0.5, z - 0.42), Vector3(134.24, HIGH + 0.66, z + 0.42), 0.0)

	func gate() -> void:  # the wall in the west, before it the arch
		chunk = "gate"
		slab("Ochre", Vector3(122, 0, -32), Vector3(125, 8.6, 32), 0.05)
		slab("Limestone", Vector3(121.9, 0, -32), Vector3(125.12, LOW + 0.5, 32))
		slab("Lapis", Vector3(124.9, 7.4, -32), Vector3(125.05, 7.75, 32), 0.0)
		slab("Limestone", Vector3(121.8, 8.6, -32), Vector3(125.2, 8.85, 32))
		for i in 32:
			var z := -31.0 + i * 2.0
			slab("Ochre", Vector3(124.2, 8.85, z - 0.55), Vector3(125.1, 9.9, z + 0.55), 0.06)
		slab("Cream", Vector3(124.9, HIGH, -4.0), Vector3(125.7, HIGH + 5.0, 4.0), 0.06)  # the arch stands before a field of its own
		slab("Limestone", Vector3(124.9, HIGH + 5.0, -4.2), Vector3(125.85, HIGH + 5.3, 4.2))
		slab("Turquoise", Vector3(125.6, HIGH + 4.1, -3.7), Vector3(125.74, HIGH + 4.7, 3.7), 0.0)
		for z: float in [-9.0, 9.0]:
			var at := Vector3(126.9, LOW, z)
			turned("Cream", at, [Vector2(2.35, -0.4), Vector2(2.2, 1.0), Vector2(2.0, 6.0), Vector2(1.9, 10.0)], 28)
			for y: float in [5.4, 9.2]:
				ring_of("Lapis", at, 2.0, y, 0.3, 0.04, 28)
			ring_of("Limestone", at, 1.9, 10.0, 0.3, 0.25, 28)
			turned("Cream", at + Vector3.UP * 10.3, [Vector2(1.7, 0), Vector2(1.7, 1.2)], 28)
			ring_of("Limestone", at, 1.7, 11.5, 0.18, 0.14, 28)
			cap("Turquoise", at + Vector3.UP * 11.68, 1.7, 3.4, 28)
			for i in 6:
				var on := Transform3D(Basis(Vector3.UP, i * TAU / 6.0), at) * Transform3D(Basis(), Vector3(0, 7.0, 1.97))
				box("Shade", on, Vector3(0.42, 1.1, 0.12), 0.0)
		chunk = "veil"
		var k := skin("veil")  # the light in the arch: a fan behind its opening
		var o := k.v.size()
		var rim := curve(2.35, 1.0, 0.0)
		rim.push_front(Vector2(-2.35, 0))
		rim.append(Vector2(2.35, 0))
		rim.append(Vector2(-2.35, 0))
		rim.push_front(Vector2(0, 1.2))
		for i in rim.size():
			var q: Vector2 = rim[i]
			k.v.append(Vector3(126.45, HIGH + q.y, -q.x))
			k.n.append(Vector3.RIGHT)
			k.t.append_array([0.0, 0.0, -1.0, 1.0])
			k.u.append(q)
			k.w.append(Vector2(0.0 if i == 0 else 1.0, 0))
		for i in range(1, rim.size() - 1):
			k.x.append_array([o, o + i, o + i + 1])

	# ---- houses
	func window(on: Transform3D, w: float, h: float, tone: String, kind: int) -> void:  # one bay of a front; kind 0 bare, 1 window, 2 door, 3 a wide one with a shop behind it
		if kind == 0:
			face(
				tone,
				[on * Vector3(-w / 2, 0, 0), on * Vector3(w / 2, 0, 0), on * Vector3(w / 2, h, 0), on * Vector3(-w / 2, h, 0)],
				on.basis.z
			)
			return
		var half: float = [0.0, 0.42, 0.62, minf(w * 0.36, 1.0)][kind]
		var sill := 1.05 if kind == 1 else 0.0
		var spring: float = [0.0, h * 0.62, 1.85, 1.75][kind]
		bay(tone, on, w, h, 0.42, half, sill, spring)
		trim("Limestone" if kind != 2 else "Turquoise", on, half, spring, 0.14, sill)
		var back := on * Transform3D(Basis(), Vector3(0, 0, -0.40))
		face(
			"Shade",
			[
				back * Vector3(-half, sill, 0),
				back * Vector3(half, sill, 0),
				back * Vector3(half, spring + half * 1.3, 0),
				back * Vector3(-half, spring + half * 1.3, 0)
			],
			on.basis.z
		)
		if kind == 1:
			slab_on("Limestone", on, Vector3(-half - 0.2, sill - 0.12, -0.05), Vector3(half + 0.2, sill, 0.14))
			for i in 4:
				var x := -half + (i + 0.5) * half * 0.5
				slab_on("Cedar", on, Vector3(x - 0.02, sill, -0.24), Vector3(x + 0.02, spring + half * 1.0, -0.20), 0.0)
			for i in 5:
				var y := sill + (i + 0.5) * (spring + half - sill) / 5.0
				slab_on("Cedar", on, Vector3(-half, y - 0.02, -0.23), Vector3(half, y + 0.02, -0.19), 0.0)
		elif kind == 2:
			for i in 5:
				var x := -half + i * half * 0.4
				slab_on("Cedar", on, Vector3(x + 0.01, 0.02, -0.38), Vector3(x + half * 0.4 - 0.01, spring + half * 0.95, -0.30), 0.012)
			for y: float in [0.5, 1.6]:
				slab_on("Bronze", on, Vector3(-half, y, -0.30), Vector3(half, y + 0.07, -0.27), 0.0)
			slab_on("Limestone", on, Vector3(-half - 0.25, 0, -0.3), Vector3(half + 0.25, 0.10, 0.35))

	func slab_on(surface: String, on: Transform3D, a: Vector3, b: Vector3, c := 0.02) -> void:
		var lo := a.min(b)
		var hi := a.max(b)
		box(surface, on * Transform3D(Basis(), Vector3((lo.x + hi.x) * 0.5, lo.y, (lo.z + hi.z) * 0.5)), hi - lo, c)

	func fronts() -> void:
		for q: Array in FRONTS:
			chunk = "houses_north" if q[1] < 0.0 else "houses_south"
			r.seed = 100 + q[6]
			house(plain(q[0], LOW, q[1], 0.0 if q[1] < 0.0 else PI), q[2], q[3], 8.4, q[4], q[5])
		r.seed = 1447

	func house(on: Transform3D, w: float, h: float, d: float, tone: String, roof: String) -> void:
		var floors := maxi(roundi(h / 3.2), 1)
		var high := h / floors
		var many := maxi(roundi(w / 2.3), 2)
		var one := w / many
		var door := r.randi_range(0, many - 1)
		var shop := (door + 1 + r.randi_range(0, many - 2)) % many
		slab_on(tone, on, Vector3(-w / 2, 0, -d), Vector3(w / 2, h, -0.42), 0.05)
		for f in floors:
			for i in many:
				var kind := 1 if r.randf() < 0.72 else 0
				if f == 0:
					kind = 2 if i == door else 3 if i == shop else (1 if r.randf() < 0.5 else 0)
				var at := on * Transform3D(Basis(), Vector3(-w / 2 + (i + 0.5) * one, f * high, 0))
				window(at, one, high, tone, kind)
				if f == 0 and kind < 2:
					slab_on("Limestone", at, Vector3(-one / 2, 0, -0.05), Vector3(one / 2, 0.42, 0.07))
			if f > 0:  # a string of tiles between two floors
				slab_on("Limestone", on, Vector3(-w / 2 - 0.03, f * high - 0.10, -0.1), Vector3(w / 2 + 0.03, f * high + 0.06, 0.09))
		for s: float in [-1.0, 1.0]:  # its sides, where it stands out before the neighbour
			face(
				tone,
				[
					on * Vector3(s * w / 2, 0, 0),
					on * Vector3(s * w / 2, 0, -0.5),
					on * Vector3(s * w / 2, h, -0.5),
					on * Vector3(s * w / 2, h, 0)
				],
				on.basis.x * s
			)
		if r.randf() < 0.6:
			slab_on("Lapis" if r.randf() < 0.5 else "Turquoise", on, Vector3(-w / 2, h - 0.62, -0.02), Vector3(w / 2, h - 0.30, 0.03), 0.0)
		else:
			for i in int(w / 0.85):
				var x := -w / 2 + 0.5 + i * 0.85
				slab_on("Cedar", on, Vector3(x - 0.07, h - 0.55, -0.1), Vector3(x + 0.07, h - 0.40, r.randf_range(0.34, 0.5)))
		slab_on("Limestone", on, Vector3(-w / 2 - 0.10, h - 0.05, -d - 0.1), Vector3(w / 2 + 0.10, h + 0.12, 0.16))
		slab_on(tone, on, Vector3(-w / 2, h + 0.12, -0.35), Vector3(w / 2, h + 0.75, -0.02), 0.05)
		for s: float in [-1.0, 1.0]:
			slab_on(tone, on, Vector3(s * w / 2, h + 0.12, -d), Vector3(s * (w / 2 - 0.3), h + 0.75, -0.3), 0.05)
		var side := r.randf_range(-0.18, 0.18) * w
		if roof == "room":
			var s := -1.0 if side < 0.0 else 1.0
			var a := s * w * 0.46
			var up := on * Transform3D(Basis(), Vector3(a - s * w * 0.24, h + 0.12, -2.4))
			slab_on(tone, up, Vector3(-w * 0.24, 0, -5.0), Vector3(w * 0.24, 2.7, -0.42), 0.05)
			for i in 2:
				window(up * Transform3D(Basis(), Vector3((i - 0.5) * w * 0.24, 0, 0)), w * 0.24, 2.7, tone, 1)
			slab_on("Limestone", up, Vector3(-w * 0.24 - 0.12, 2.65, -5.1), Vector3(w * 0.24 + 0.12, 2.85, 0.18))
		else:
			var at := on * Vector3(side, h + 0.1, -4.2)
			turned(tone, at, [Vector2(2.3, 0), Vector2(2.3, 1.2)], 28)
			ring_of("Lapis", at, 2.3, 0.75, 0.26, 0.03, 28)
			ring_of("Limestone", at, 2.3, 1.2, 0.14, 0.12, 28)
			cap("Turquoise" if roof == "dome" else "Gold", at + Vector3.UP * 1.34, 2.25, 2.7, 32)

	# ---- the water
	func waterway() -> void:
		chunk = "waterway"
		face("Limestone", [Vector3(162, 0, -26), Vector3(170, 0, -26), Vector3(170, 0, 28), Vector3(162, 0, 28)], Vector3.UP)
		for i in 3:
			var y := LOW - STEP * (i + 1)
			slab("Limestone", Vector3(161 + i * 0.5 - 0.02, 0, -26), Vector3(161.5 + i * 0.5, y, 28), 0.03)
			slab("Limestone", Vector3(171 - i * 0.5 + 0.02, 0, -26), Vector3(170.5 - i * 0.5, y, 28), 0.03)
		for x: float in [160.55, 171.45]:  # the edge of the quay
			for s: float in [-1.0, 1.0]:
				slab("Limestone", Vector3(x - 0.45, 0, s * 2.6), Vector3(x + 0.45, LOW + 0.025, s * 26.0), 0.02)
				slab("Lapis", Vector3(x - 0.12, 0, s * 2.6), Vector3(x + 0.12, LOW + 0.032, s * 26.0), 0.0)
		# where it comes from
		slab("Limestone", Vector3(161, 0, -26.7), Vector3(171, 2.8, -26.0), 0.05)
		for s: float in [-1.0, 1.0]:
			slab("Limestone", Vector3(166 + s * 4.0, 0, -31), Vector3(166 + s * 6.2, 3.6, -25.6), 0.05)
			slab("Lapis", Vector3(166 + s * 3.97, 3.05, -31.0), Vector3(166 + s * 6.22, 3.3, -25.57), 0.0)
			turned(
				"Turquoise",
				Vector3(166 + s * 5.1, 3.6, -26.3),
				[Vector2(0.34, 0), Vector2(0.5, 0.35), Vector2(0.42, 0.7), Vector2(0.24, 0.95), Vector2(0.34, 1.08), Vector2(0.0, 1.08)],
				20
			)
		# and where it goes: under the houses
		var south := plain(166, 0, 26, PI)
		bay("Cream", south, 12.4, 7.6, 1.6, 3.2, 0.0, 1.5, "Limestone")
		trim("Limestone", south, 3.2, 1.5, 0.35, 0.0, 0.08)
		face("Shade", [Vector3(162, 0, 27.6), Vector3(170, 0, 27.6), Vector3(170, 6, 27.6), Vector3(162, 6, 27.6)], Vector3.FORWARD)
		for i in 9:
			turned("Bronze", Vector3(162.9 + i * 0.775, 0, 26.7), [Vector2(0.04, 0), Vector2(0.04, 5.2)], 6)
		for y: float in [1.3, 2.6]:
			slab("Bronze", Vector3(162.8, y, 26.66), Vector3(169.2, y + 0.07, 26.74), 0.0)
		slab("Lapis", Vector3(159.9, 6.3, 25.95), Vector3(172.1, 6.7, 26.1), 0.0)
		slab("Limestone", Vector3(159.7, 7.5, 25.8), Vector3(172.3, 7.8, 28), 0.04)
		for q: Array in [[-3.6, 0.0], [0.0, 1.0], [3.6, 0.0]]:  # a loggia over it
			var on := plain(166 - q[0], 7.8, 27.0, PI)
			bay("Cream", on, 3.6, 3.2, 0.5, 1.2, 0.0, 1.5, "", true)
			trim("Turquoise", on, 1.2, 1.5, 0.16, 0.0)
		slab("Limestone", Vector3(160.4, 11.0, 26.7), Vector3(171.6, 11.25, 31.0), 0.04)
		slab("Rose", Vector3(160.6, 7.8, 30.4), Vector3(171.4, 11.0, 31.0), 0.0)
		cap("Turquoise", Vector3(166, 11.25, 29), 2.1, 2.6, 32)
		chunk = "falls"
		sheet_(
			"fall",
			166,
			1.75,
			[
				Vector2(-30.95, 10.75),
				Vector2(-30.6, 10.7),
				Vector2(-30.25, 9.9),
				Vector2(-30.0, 7.8),
				Vector2(-29.85, 5.2),
				Vector2(-29.8, 2.8)
			]
		)
		sheet_(
			"fall", 166, 3.95, [Vector2(-26.4, 2.87), Vector2(-26.0, 2.87), Vector2(-25.78, 2.6), Vector2(-25.66, 1.8), Vector2(-25.6, 0.5)]
		)
		for x: float in [118.0, 190.0, 208.0]:
			sheet_(
				"fall",
				x,
				1.3,
				[Vector2(-31.0, 10.75), Vector2(-30.7, 10.7), Vector2(-30.3, 9.7), Vector2(-30.05, 7.0), Vector2(-29.95, 1.0)]
			)

	func sheet_(surface: String, x: float, half: float, line: Array) -> void:  # falling water: z and y from above
		var k := skin(surface)
		var o := k.v.size()
		var long := 0.0
		for i in line.size():
			var q: Vector2 = line[i]
			if i:
				long += q.distance_to(line[i - 1])
			var way: Vector2 = line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]
			for j in 7:
				var s := (j - 3) / 3.0
				k.v.append(Vector3(x + s * half, q.y, q.x))
				k.n.append(Vector3(0, way.x, -way.y).normalized())
				k.t.append_array([1.0, 0.0, 0.0, 1.0])
				k.u.append(Vector2(s * half + x * 0.37, long))
				k.w.append(Vector2(s, 0))
		for i in line.size() - 1:
			for j in 6:
				var a := o + i * 7 + j
				k.x.append_array([a, a + 1, a + 8, a, a + 8, a + 7])

	func bridge() -> void:
		chunk = "bridge"
		var many := 20
		var under := func(x: float) -> float:
			var a := (x - 166.0) / 4.7
			return 2.08 * sqrt(maxf(1.0 - a * a, 0.0)) if absf(a) < 1.0 else -0.05
		for i in many:
			var a := 158.5 + i * 15.0 / many
			var b := a + 15.0 / many
			var ya := deck_(a)
			var yb := deck_(b)
			face("Pave", [Vector3(a, ya, -2.2), Vector3(b, yb, -2.2), Vector3(b, yb, 2.2), Vector3(a, ya, 2.2)], Vector3.UP)
			for s: float in [-1.0, 1.0]:
				var z := s * 2.5
				for e in 3:  # finer along the arch
					var c := lerpf(a, b, e / 3.0)
					var d := lerpf(a, b, (e + 1) / 3.0)
					face(
						"Limestone",
						[
							Vector3(c, under.call(c), z),
							Vector3(d, under.call(d), z),
							Vector3(d, deck_(d) + 0.78, z),
							Vector3(c, deck_(c) + 0.78, z)
						],
						Vector3(0, 0, s)
					)
				if absf((a + b) * 0.5 - 166.0) < 6.4:
					var wall := s * 2.15
					face(
						"Limestone",
						[Vector3(a, ya, wall), Vector3(b, yb, wall), Vector3(b, yb + 0.78, wall), Vector3(a, ya + 0.78, wall)],
						Vector3(0, 0, -s)
					)
					var on := Transform3D(
						Basis(Vector3(0, 0, 1), atan2(yb - ya, b - a)), Vector3((a + b) * 0.5, (ya + yb) * 0.5 + 0.78, s * 2.32)
					)
					box("Limestone", on, Vector3(15.0 / many + 0.02, 0.13, 0.5), 0.02)
					slab_on("Lapis", on, Vector3(-0.38, -0.28, s * 0.17), Vector3(0.38, -0.12, s * 0.20), 0.0)
			for e in 3:
				var c := lerpf(a, b, e / 3.0)
				var d := lerpf(a, b, (e + 1) / 3.0)
				if under.call((c + d) * 0.5) > 0.0:
					face(
						"Limestone",
						[
							Vector3(c, under.call(c), -2.5),
							Vector3(d, under.call(d), -2.5),
							Vector3(d, under.call(d), 2.5),
							Vector3(c, under.call(c), 2.5)
						],
						Vector3((166.0 - c) * 0.3, -1, 0)
					)
		for x: float in [159.9, 172.1]:
			for s: float in [-1.0, 1.0]:
				slab("Limestone", Vector3(x - 0.32, LOW - 0.2, s * 2.32 - 0.32), Vector3(x + 0.32, 2.45, s * 2.32 + 0.32), 0.04)
				slab("Limestone", Vector3(x - 0.38, 2.43, s * 2.32 - 0.38), Vector3(x + 0.38, 2.55, s * 2.32 + 0.38), 0.03)

	func deck_(x: float) -> float:
		return LOW + 1.25 * (0.5 + 0.5 * cos(PI * clampf((x - 166.0) / 7.5, -1.0, 1.0)))

	# ---- the gardens
	func gardens() -> void:
		chunk = "garden"
		face(
			"dunes",
			[Vector3(171, LOW - 0.005, -26), Vector3(212, LOW - 0.005, -26), Vector3(212, LOW - 0.005, 26), Vector3(171, LOW - 0.005, 26)],
			Vector3.UP
		)
		var path := func(a: Vector2, b: Vector2) -> void:
			slab("Path", Vector3(a.x, LOW - 0.1, a.y), Vector3(b.x, LOW + 0.02, b.y), 0.015)
			slab("Limestone", Vector3(a.x - 0.14, LOW - 0.1, a.y - 0.14), Vector3(b.x + 0.14, LOW + 0.012, b.y + 0.14), 0.01)
		path.call(Vector2(171.9, -2.2), Vector2(182.2, 2.2))
		for s: float in [-1.0, 1.0]:
			path.call(Vector2(174.8, minf(s * 2.2, s * 18.4)), Vector2(177.2, maxf(s * 2.2, s * 18.4)))
			path.call(Vector2(174.8, minf(s * 18.4, s * 20.8)), Vector2(209.4, maxf(s * 18.4, s * 20.8)))
			path.call(Vector2(193.8, minf(s * 14.7, s * 18.4)), Vector2(196.2, maxf(s * 14.7, s * 18.4)))
			for i in 8:  # the wall behind them, with blind arches
				var on := plain(173.6 + i * 5.25, LOW, s * 25.2, 0.0 if s < 0.0 else PI)
				bay("Cream" if i % 2 else "Rose", on, 5.25, 3.0, 0.3, 1.5, 0.0, 1.3)
				trim("Turquoise" if i % 2 else "Limestone", on, 1.5, 1.3, 0.16, 0.0)
				face(
					"Ochre",
					[on * Vector3(-1.5, 0, -0.29), on * Vector3(1.5, 0, -0.29), on * Vector3(1.5, 3, -0.29), on * Vector3(-1.5, 3, -0.29)],
					on.basis.z
				)
				slab_on("Limestone", on, Vector3(-2.625, 3.0, -0.6), Vector3(2.625, 3.2, 0.14))
				slab_on("Limestone", on, Vector3(-2.9, 0, -0.1), Vector3(-2.35, 3.35, 0.2))
		for i in 13:  # the parapet in the east
			var z := -26.0 + i * 4.0
			slab("Cream", Vector3(211.1, 0, z), Vector3(211.9, LOW + 1.4, z + 4.0), 0.02)
			slab("Limestone", Vector3(210.9, LOW, z - 0.35), Vector3(212.1, LOW + 1.85, z + 0.35))
			slab("Turquoise", Vector3(211.05, LOW + 0.75, z + 0.7), Vector3(211.12, LOW + 1.1, z + 3.3), 0.0)
			turned(
				"Terracotta",
				Vector3(211.5, LOW + 1.85, z),
				[Vector2(0.2, 0), Vector2(0.34, 0.3), Vector2(0.3, 0.5), Vector2(0.36, 0.56), Vector2(0.25, 0.5), Vector2(0.0, 0.45)],
				14
			)
		slab("Limestone", Vector3(210.95, LOW + 1.4, -26), Vector3(212.05, LOW + 1.55, 26), 0.03)

	# ---- the hall with the turquoise dome
	func dome() -> void:
		chunk = "dome"
		var m := MIDDLE
		for i in 4:
			var g := 0.4 * (3 - i)
			var surface := "Pave" if i == 3 else "Limestone"
			slab(
				surface,
				Vector3(195 - WIDE.x - g, LOW - 0.3, -WIDE.y - g),
				Vector3(195 + WIDE.x + g, LOW + STEP * (i + 1), WIDE.y + g),
				0.035
			)
		var near := 7.95  # from the middle to the front of a side
		var wide := 2.0 * near * tan(PI / 8.0)
		var tall := 6.2
		for i in 8:
			var on := Transform3D(Basis(Vector3.UP, i * PI / 4.0), m) * Transform3D(Basis(), Vector3(0, 0, near))
			var door := i % 2 == 0
			var half := 1.6 if door else 1.0
			var spring := 2.9 if door else 2.75
			chunk = "dome"
			bay("Cream", on, wide, tall, 0.35, half, 0.0, spring, "Limestone")
			trim("Turquoise", on, half, spring, 0.30, 0.0, 0.05)
			trim("Gold", on, half + 0.30, spring, 0.07, 0.0, 0.07)
			slab_on("Limestone", on, Vector3(-wide / 2 - 0.05, 0, -0.1), Vector3(-half - 0.38, 0.7, 0.12))
			slab_on("Limestone", on, Vector3(half + 0.38, 0, -0.1), Vector3(wide / 2 + 0.05, 0.7, 0.12))
			slab_on("Lapis", on, Vector3(-wide / 2, tall - 0.95, 0.0), Vector3(wide / 2, tall - 0.35, 0.05), 0.0)
			slab_on("Gold", on, Vector3(-wide / 2, tall - 1.03, 0.0), Vector3(wide / 2, tall - 0.95, 0.07), 0.0)
			slab_on("Limestone", on, Vector3(-wide / 2 - 0.15, tall - 0.12, -0.8), Vector3(wide / 2 + 0.15, tall + 0.25, 0.36), 0.05)
			for k in 5:
				slab_on(
					"Cream",
					on,
					Vector3(-wide / 2 + (k + 0.25) * wide / 5, tall + 0.25, -0.35),
					Vector3(-wide / 2 + (k + 0.75) * wide / 5, tall + 0.85, -0.02),
					0.05
				)
			for s: float in [-1.0, 1.0]:  # corners
				slab_on("Limestone", on, Vector3(s * wide / 2 - 0.22, 0, -0.4), Vector3(s * wide / 2 + 0.22, tall, 0.10), 0.06)
			if door:  # a porch on the four columns before it
				slab_on("Limestone", on, Vector3(-3.6, 4.78, 0.0), Vector3(3.6, 5.05, 1.75), 0.04)
				slab_on("Lapis", on, Vector3(-3.55, 5.05, 0.0), Vector3(3.55, 5.22, 1.70), 0.0)
				slab_on("Limestone", on, Vector3(-3.7, 5.22, 0.0), Vector3(3.7, 5.34, 1.85), 0.03)
			chunk = "hall"
			var in_ := Transform3D(on.basis, on.origin) * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -0.70))
			bay("Cream", in_, wide * 0.92, tall, 0.35, half, 0.0, spring, "Limestone")
			trim("Lapis", in_, half, spring, 0.22, 0.0, 0.03)
			slab_on("Lapis", in_, Vector3(-wide * 0.46, tall - 1.1, 0), Vector3(wide * 0.46, tall - 0.6, 0.04), 0.0)
			slab_on("Gold", in_, Vector3(-wide * 0.46, tall - 0.6, 0), Vector3(wide * 0.46, tall - 0.5, 0.06), 0.0)
		chunk = "hall"
		turned("Limestone", m + Vector3.UP * (tall - 0.02), [Vector2(8.6, 0), Vector2(6.2, 0)], 48)
		turned("Cream", m, [Vector2(6.2, 8.3), Vector2(6.2, tall - 0.02)], 48)
		var sky := []
		for i in 15:
			var a := i / 14.0 * PI / 2.0
			sky.append(Vector2(6.2 * sin(a), 8.3 + 5.4 * cos(a)))
		turned("Lapis", m, sky, 48)
		for i in 16:  # ribs of gold under it, and stars between them
			var out := Vector3(sin(i * TAU / 16.0), 0, cos(i * TAU / 16.0))
			var side := Vector3(out.z, 0, -out.x) * 0.05
			for j in 13:
				var a: Vector2 = sky[j + 1]
				var b: Vector2 = sky[j + 2] if j < 12 else sky[14]
				var pa := m + out * (a.x - 0.05) + Vector3.UP * (a.y - 0.05)
				var pb := m + out * (b.x - 0.05) + Vector3.UP * (b.y - 0.05)
				face("Gold", [pa - side, pa + side, pb + side, pb - side], -out - Vector3.UP)
		ring_of("Gold", m, 6.0, 8.2, 0.16, 0.0, 48)
		for q: Array in [[7.5, "Limestone"], [6.9, "Lapis"], [6.5, "Pave"], [3.6, "Turquoise"], [3.2, "Pave"], [2.3, "Lapis"]]:  # the floor
			var y: float = 0.004 + (7.6 - q[0]) * 0.003
			turned(q[1], m + Vector3.UP * y, [Vector2(q[0], 0), Vector2(q[0] * 0.5, 0), Vector2(0, 0)], 48)
		turned(
			"Limestone",
			m,
			[Vector2(1.72, 0), Vector2(1.78, 0.12), Vector2(1.66, 0.40), Vector2(1.74, 0.48), Vector2(1.46, 0.48), Vector2(1.42, 0.1)],
			40
		)
		ring_of("Turquoise", m, 1.68, 0.18, 0.14, 0.05, 40)
		turned("Limestone", m, [Vector2(0.22, 0.1), Vector2(0.14, 0.7), Vector2(0.55, 0.95), Vector2(0.5, 0.98), Vector2(0.0, 0.88)], 24)
		chunk = "dome"
		var drum := m + Vector3.UP * (tall + 0.2)
		turned("Cream", drum, [Vector2(6.95, 0), Vector2(6.85, 2.1)], 48)
		for i in 16:
			var on := Transform3D(Basis(Vector3.UP, (i + 0.5) * TAU / 16.0), drum) * Transform3D(Basis(), Vector3(0, 0.45, 6.88))
			box("Shade", on, Vector3(0.62, 0.95, 0.10), 0.0)
			trim("Turquoise", on * Transform3D(Basis(), Vector3(0, 0, 0.03)), 0.31, 0.92, 0.12, 0.0, 0.05)
		ring_of("Lapis", drum, 6.86, 1.72, 0.34, 0.06, 48)
		ring_of("Limestone", drum, 6.85, 2.1, 0.22, 0.28, 48)
		cap("Turquoise", drum + Vector3.UP * 2.32, 6.75, 7.6, 64, 16)
		for z: float in [-11.4, 11.4]:  # two slender towers
			var at := Vector3(204.6, DOME, z)
			slab("Limestone", at + Vector3(-1.4, -0.1, -1.4), at + Vector3(1.4, 0.9, 1.4), 0.06)
			turned("Cream", at, [Vector2(1.18, 0.8), Vector2(1.0, 8.0), Vector2(0.88, 14.0)], 24)
			for y: float in [3.6, 8.0, 12.6]:
				ring_of("Lapis", at, 1.0 if y > 4.0 else 1.1, y, 0.26, 0.05, 24)
			turned("Limestone", at + Vector3.UP * 14.0, [Vector2(0.88, 0), Vector2(1.5, 0.5), Vector2(1.5, 0.75), Vector2(0.7, 0.75)], 24)
			for i in 10:
				var a := i * TAU / 10.0
				turned("Limestone", at + Vector3(sin(a) * 1.36, 14.7, cos(a) * 1.36), [Vector2(0.06, 0), Vector2(0.06, 0.7)], 6)
			ring_of("Limestone", at, 1.36, 15.4, 0.09, 0.07, 24)
			turned("Cream", at + Vector3.UP * 14.7, [Vector2(0.72, 0), Vector2(0.72, 2.3)], 20)
			ring_of("Lapis", at, 0.72, 16.6, 0.22, 0.03, 20)
			cap("Turquoise", at + Vector3.UP * 17.0, 0.86, 2.1, 24)

	# ---- round about
	func aqueduct() -> void:
		chunk = "aqueduct"
		for i in 23:
			var on := plain(106.0 + i * 6.0, 0, -31.2)
			bay("Limestone", on, 6.0, 10.2, 1.6, 2.15, 0.0, 6.9, "", false)
			slab_on("Limestone", on, Vector3(-3.35, 0, -1.8), Vector3(-2.65, 9.4, 0.22), 0.05)
			slab_on("Limestone", on, Vector3(-3.45, 6.6, -1.85), Vector3(-2.55, 6.9, 0.30), 0.03)
		slab("Limestone", Vector3(103, 10.0, -33.0), Vector3(241, 10.3, -30.95), 0.05)
		slab("Limestone", Vector3(103, 10.3, -31.4), Vector3(164.2, 11.0, -31.1), 0.04)
		slab("Limestone", Vector3(167.8, 10.3, -31.4), Vector3(241, 11.0, -31.1), 0.04)
		slab("Lapis", Vector3(103, 9.55, -31.3), Vector3(241, 9.85, -31.15), 0.0)

	func far_house(x: float, y: float, z: float, w: float, h: float, d: float, tone: String, roof: String, look_: float) -> void:  # look_: turn of its front
		var on := plain(x, y, z, look_)
		slab_on(tone, on, Vector3(-w / 2, -3.0, -d), Vector3(w / 2, h, 0), 0.08)
		slab_on("Limestone", on, Vector3(-w / 2 - 0.12, h - 0.1, -d - 0.12), Vector3(w / 2 + 0.12, h + 0.12, 0.12), 0.0)
		slab_on(tone, on, Vector3(-w / 2, h + 0.12, -0.35), Vector3(w / 2, h + 0.7, -0.02), 0.0)
		var many := maxi(roundi(w / 2.2), 2)
		for f in maxi(roundi(h / 3.1), 1):
			for i in many:
				if r.randf() < 0.28:
					continue
				var at := on * Transform3D(Basis(), Vector3(-w / 2 + (i + 0.5) * w / many, f * 3.1 + 0.9, 0.0))
				var top := curve(0.40, 1.15, 0.18)
				top.push_front(Vector2(-0.40, 0))
				top.append(Vector2(0.40, 0))
				face("Shade", top.map(func(v: Vector2) -> Vector3: return at * Vector3(v.x, v.y, 0.02)), on.basis.z)
				slab_on("Limestone", at, Vector3(-0.55, -0.12, 0), Vector3(0.55, 0.0, 0.14), 0.0)
		if roof == "":
			return
		var c := on * Vector3(0, h, -d * 0.5)
		var b := minf(w, d) * 0.36
		turned(tone, c, [Vector2(b, 0), Vector2(b, b * 0.55)], 20)
		ring_of("Lapis", c, b, b * 0.3, b * 0.12, 0.03, 20)
		cap("Turquoise" if roof == "dome" else "Gold", c + Vector3.UP * b * 0.55, b, b * 1.2, 24)

	func beyond() -> void:  # the city goes on: hills of houses in the north and the south, in the east it lies lower
		var tones := ["Cream", "Rose", "White", "Ochre", "Cream"]
		for s: float in [-1.0, 1.0]:
			chunk = "far_north" if s < 0.0 else "far_south"
			for k in 5:
				var z := s * ((41.0 if s < 0.0 else 34.0) + k * 9.0)
				var y := (4.0 if s < 0.0 else 3.0) + k * (3.6 if s < 0.0 else 2.6)
				slab("Ochre", Vector3(100, -6, z), Vector3(236 - k * 7, y, z + s * 9.3), 0.1)
				slab("Limestone", Vector3(100, y, z - s * 0.1), Vector3(236 - k * 7, y + 0.8, z + s * 0.35), 0.05)
				var x := 104.0 + r.randf() * 5.0
				while x < 228.0 - k * 7:
					var w := r.randf_range(5.2, 8.6)
					if r.randf() < 0.84:
						var roof: String = ["", "", "dome", "", "dome", "gold"][r.randi_range(0, 5)]
						far_house(
							x + w / 2,
							y,
							z + s * r.randf_range(1.2, 2.4),
							w,
							r.randf_range(3.4, 7.2),
							5.6,
							tones[r.randi_range(0, 4)],
							roof,
							0.0 if s < 0.0 else PI
						)
					x += w + r.randf_range(0.4, 2.6)
			for q: Array in [[128.0, 3.0, 13.0], [178.0, 3.6, 17.0], [214.0, 2.6, 12.0]]:  # towers over the roofs
				var at := Vector3(q[0] + s * 6.0, 6.0, s * (62.0 if q[1] > 3.2 else 55.0))
				turned("Cream", at, [Vector2(1.7, 0), Vector2(1.3, q[2])], 18)
				ring_of("Lapis", at, 1.35, q[2] - 1.4, 0.5, 0.05, 18)
				ring_of("Limestone", at, 1.3, q[2], 0.3, 0.3, 18)
				cap("Turquoise", at + Vector3.UP * (q[2] + 0.3), 1.45, 3.4, 20)
		chunk = "far_north"  # a second great dome on the hill, as in the painting
		var hill := Vector3(150, 18.0, -82)
		slab("Limestone", hill + Vector3(-16, -14, -12), hill + Vector3(16, 0, 12), 0.1)
		slab("Cream", hill + Vector3(-11, 0, -8), hill + Vector3(11, 7, 8), 0.1)
		for i in 7:
			var on := Transform3D(Basis(), hill + Vector3(-9 + i * 3.0, 0, 8.05))
			var top := curve(0.9, 3.6, 0.18)
			top.push_front(Vector2(-0.9, 0))
			top.append(Vector2(0.9, 0))
			face("Shade", top.map(func(v: Vector2) -> Vector3: return on * Vector3(v.x, v.y, 0.0)), Vector3.BACK)
		slab("Lapis", hill + Vector3(-11.1, 6.0, -8.1), hill + Vector3(11.1, 6.7, 8.1), 0.0)
		turned("Cream", hill + Vector3.UP * 7, [Vector2(7, 0), Vector2(7, 2.4)], 32)
		cap("Turquoise", hill + Vector3.UP * 9.4, 7.0, 8.4, 40, 12)
		chunk = "far_east"
		for k in 4:
			var x := 216.0 + k * 10.0
			var y := -4.5 - k * 1.1
			slab("Ochre", Vector3(x - 4.5, -14, -70), Vector3(x + 5.6, y, 70), 0.0)
			var z := -66.0 + r.randf() * 4.0
			while z < 64.0:
				var w := r.randf_range(5.0, 8.0)
				if absf(z + w / 2) > 5.0 + k and r.randf() < 0.8:
					var roof: String = ["", "", "", "dome", "gold"][r.randi_range(0, 4)]
					far_house(x + 3.0, y, z + w / 2, w, r.randf_range(3.0, 4.6), 5.2, tones[r.randi_range(0, 4)], roof, -PI / 2.0)
				z += w + r.randf_range(0.5, 2.6)

	func dunes() -> void:  # the desert round the city, as it lay then: soft, with long crests
		chunk = "dunes"
		var k := skin("dunes")
		var o := k.v.size()
		var rings := 40
		var sides := 160
		var noise := FastNoiseLite.new()
		noise.seed = 77
		noise.frequency = 0.0042
		var high := func(p: Vector2) -> float:
			var d := p.length()
			var bent := noise.get_noise_2d(p.x, p.y) * 60.0
			var a := fposmod((p.x * 0.82 + p.y * 0.57 + bent) / 118.0, 1.0)
			var crest := a / 0.72 if a < 0.72 else (1.0 - a) / 0.28  # a long back, a steep face
			crest = crest * crest * (3.0 - 2.0 * crest)
			var much := smoothstep(110.0, 420.0, d)
			return (
				-9.0
				+ (
					much
					* (crest * 20.0 * (0.55 + 0.6 * noise.get_noise_2d(p.y * 0.7, p.x * 0.7 + 900.0)) + 16.0 * smoothstep(300.0, 1300.0, d))
				)
			)
		for i in rings:
			var far := 70.0 * pow(1650.0 / 70.0, float(i) / (rings - 1))
			for j in sides + 1:
				var a := j * TAU / sides
				var p := Vector2(sin(a), cos(a)) * far
				var e := 3.0
				var h: float = high.call(p)
				k.v.append(Vector3(166 + p.x, h, p.y))
				k.n.append(Vector3(h - high.call(p + Vector2(e, 0)), e, h - high.call(p + Vector2(0, e))).normalized())
				k.t.append_array([1.0, 0.0, 0.0, 1.0])
				k.u.append(p)
				k.w.append(Vector2.ZERO)
		for i in rings - 1:
			for j in sides:
				var a := o + i * (sides + 1) + j
				var d := a + sides + 1
				k.x.append_array([a, a + 1, d + 1, a, d + 1, d])

	# ---- leaves
	func foliage() -> void:
		leafy.cypress = tuft(2400, true, 0.0)
		leafy.bush = tuft(1000, false, 0.0)
		leafy.bloom = tuft(1100, false, 0.5)
		leafy.vine = vine()
		for s: float in [-1.0, 1.0]:
			for i in 9:
				GREEN.append(["cypress", 176.2 + i * 4.2, s * 23.9, -1.0, 0.78 + 0.1 * (i * 7 % 3), 1.0])
			for i in 5:
				GREEN.append(["bush" if i % 2 else "bloom", 178.6 + i * 0.1, s * (4.0 + i * 3.2), -1.0, 0.62, 0.9])
				GREEN.append(["bloom" if i % 2 else "bush", 173.5 - i * 0.06, s * (10.6 + i * 1.9), -1.0, 0.6, 0.85])
			for i in 12:
				GREEN.append(["bloom" if i % 3 == 0 else "bush", 180.4 + i * 2.4, s * 22.0, -1.0, 0.7, 0.9])
			for x: float in [181.0, 209.0]:
				for z: float in [15.8, 17.0]:
					GREEN.append(["bloom", x, s * z, -1.0, 0.75, 0.9])
			for i in 8:  # climbing over the garden wall
				if i % 3 != 1:
					GREEN.append(["vine", 176.2 + i * 5.25, s * 25.02, LOW + 3.3, 0.85 + 0.12 * (i % 3), 0.75 + 0.1 * (i % 2)])
			for k: float in [-1.0, 1.0]:
				GREEN.append(["bush", 195 + k * 13.6, s * 8.2, LOW, 0.8, 0.9])
		# and round the market
		for q: Array in [
			[133.6, -20.96, 7.4, 1.0, 1.1],
			[132.4, -20.96, 7.35, 0.7, 0.8],
			[142.4, -21.56, 6.8, 1.0, 1.25],
			[144.2, -21.56, 6.8, 0.75, 0.8],
			[152.0, -22.76, 9.2, 1.1, 1.2],
			[159.6, -22.76, 9.2, 0.9, 1.35],
			[134.0, 21.36, 8.4, 1.1, 1.3],
			[142.4, 22.76, 7.0, 0.9, 1.0],
			[144.0, 21.96, 9.4, 1.0, 1.3],
			[151.2, 21.96, 9.4, 0.8, 0.9],
			[155.0, 22.96, 7.4, 0.9, 0.7],
			[162.0, 25.9, 7.7, 1.0, 0.8],
			[170.2, 25.9, 7.7, 1.1, 1.0]
		]:
			GREEN.append(["vine", q[0], q[1], q[2], q[3], q[4]])
		for q: Array in [[136.4, -19.4], [145.2, -20.0], [158.8, -20.8], [136.2, 19.8], [146.0, 20.4], [158.6, 21.2]]:
			GREEN.append(["bush", q[0], q[1], -1.0, 0.6, 1.0])
		for i in 26:  # dark green on the hills
			GREEN.append(
				[
					"cypress",
					112.0 + r.randf() * 104.0,
					(-40.4 if i % 2 else 33.4) + 0.0,
					4.0 if i % 2 else 3.0,
					r.randf_range(0.8, 1.15),
					1.0
				]
			)

	func tuft(many: int, tall: bool, blossoms: float) -> ArrayMesh:  # small leaves round a dark heart; about a metre wide, the cypress six metres high
		r.seed = many
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var w := PackedVector2Array()
		var x := PackedInt32Array()
		var lumps := []
		for i in 9:
			lumps.append(Vector3(r.randf_range(-1, 1), r.randf_range(-0.2, 1), r.randf_range(-1, 1)).normalized())
		var skin_at := func(dir: Vector3) -> Vector3:  # the outside of it, in that direction
			if tall:
				var h := dir.y * 0.5 + 0.5
				var wide := 0.78 * pow(sin(clampf(h * 0.93 + 0.07, 0.0, 1.0) * PI), 0.62) * (1.0 - 0.5 * h)
				var flat_ := Vector2(dir.x, dir.z).normalized()
				return Vector3(flat_.x * wide, h * 6.4, flat_.y * wide)
			var out := 0.0
			for l: Vector3 in lumps:
				out = maxf(out, smoothstep(0.35, 0.95, dir.dot(l)))
			var p := dir * (0.56 + 0.46 * out)
			return Vector3(p.x, p.y * 0.85 + 0.55, p.z)
		var leaf := func(p: Vector3, out: Vector3, size: float, color: Color, hang: float) -> void:
			var side := out.cross(Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1))).normalized()
			var up := (out.cross(side) + out * r.randf_range(-0.2, 0.7)).normalized()
			var o := v.size()
			for q: Vector2 in [Vector2(0, -1), Vector2(0.55, 0.05), Vector2(0, 1), Vector2(-0.55, 0.05)]:
				v.append(p + (side * q.x + up * q.y) * size)
				n.append(out)
				c.append(color)
				w.append(Vector2(hang, 0))
			x.append_array([o, o + 2, o + 1, o, o + 3, o + 2])
		for i in many:
			var y := 1.0 - 2.0 * (i + 0.5) / many
			var a := i * 2.399963
			var flat_ := sqrt(1.0 - y * y)
			var dir := Vector3(cos(a) * flat_, y, sin(a) * flat_)
			var p: Vector3 = skin_at.call(dir)
			var out := (Vector3(p.x, 0.25, p.z) if tall else dir).normalized()
			var deep := r.randf()
			p -= out * 0.16 * deep
			var light_ := 1.0 - 0.55 * deep
			if blossoms > 0.0 and deep < 0.75 and noise_(p) < blossoms:
				var pink := Color("#d8457c").lerp(Color("#f08ab0"), r.randf())
				leaf.call(p + out * 0.03, out, r.randf_range(0.055, 0.085), Color(pink.r, pink.g, pink.b, light_), 1.0)
			else:
				var green := Color("#2f4a26").lerp(Color("#5f7a35") if not tall else Color("#3f5c30"), r.randf())
				leaf.call(
					p,
					out,
					r.randf_range(0.07, 0.12) if tall else r.randf_range(0.05, 0.085),
					Color(green.r, green.g, green.b, light_),
					0.35 if tall else 0.8
				)
		# the heart
		var o := v.size()
		for i in 9:
			for j in 13:
				var b := -PI / 2.0 + i * PI / 8.0
				var a := j * TAU / 12.0
				var dir := Vector3(sin(a) * cos(b), sin(b), cos(a) * cos(b))
				var p: Vector3 = skin_at.call(dir if absf(dir.y) < 0.999 else Vector3(0.01, dir.y, 0))
				v.append(Vector3(p.x * 0.84, p.y * 0.96 + 0.04, p.z * 0.84))
				n.append(dir)
				c.append(Color(0.17, 0.24, 0.12, 0.7))
				w.append(Vector2.ZERO)
		for i in 8:
			for j in 12:
				var a := o + i * 13 + j
				x.append_array([a, a + 14, a + 1, a, a + 13, a + 14])
		var all := []
		all.resize(Mesh.ARRAY_MAX)
		all[Mesh.ARRAY_VERTEX] = v
		all[Mesh.ARRAY_NORMAL] = n
		all[Mesh.ARRAY_COLOR] = c
		all[Mesh.ARRAY_TEX_UV2] = w
		all[Mesh.ARRAY_INDEX] = x
		var from := ImporterMesh.new()  # it makes the coarser levels
		from.add_surface(Mesh.PRIMITIVE_TRIANGLES, all)
		return from.get_mesh()

	func vine() -> ArrayMesh:  # hangs down a wall from its upper edge, in strands of uneven length; two metres wide
		r.seed = 31
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var w := PackedVector2Array()
		var x := PackedInt32Array()
		for i in 46:
			var at := r.randf_range(-1.0, 1.0)
			var long := (0.5 + 1.9 * pow(r.randf(), 1.4)) * (1.0 - 0.55 * at * at)
			var bent := r.randf_range(-0.25, 0.25)
			var out := r.randf_range(0.05, 0.30)
			var many := int(long / 0.055)
			for k in many:
				var way := float(k) / many
				var p := Vector3(
					at + bent * way + r.randf_range(-0.09, 0.09),
					0.16 * (1.0 - at * at) - way * long,
					out * (1.0 - 0.6 * way) + r.randf_range(-0.04, 0.05)
				)
				var o := v.size()
				var face_ := Vector3(r.randf_range(-0.6, 0.6), r.randf_range(-0.1, 0.9), 1.0).normalized()
				var side := face_.cross(Vector3(r.randf_range(-1, 1), 1, 0)).normalized()
				var up := side.cross(face_)
				var size := r.randf_range(0.045, 0.08)
				var pink := noise_(p * 0.8 + Vector3(at, 0, i % 3)) < 0.56 and r.randf() < 0.85
				var color := (
					Color("#cf3f78").lerp(Color("#f291b6"), r.randf()) if pink else Color("#38552a").lerp(Color("#6c8a3c"), r.randf())
				)
				color.a = 0.6 + 0.4 * r.randf()
				for q: Vector2 in [Vector2(0, -1), Vector2(0.62, 0.05), Vector2(0, 1), Vector2(-0.62, 0.05)]:
					v.append(p + (side * q.x + up * q.y) * size)
					n.append(face_)
					c.append(color)
					w.append(Vector2(0.3 + way, 0))
				x.append_array([o, o + 2, o + 1, o, o + 3, o + 2])
		var all := []
		all.resize(Mesh.ARRAY_MAX)
		all[Mesh.ARRAY_VERTEX] = v
		all[Mesh.ARRAY_NORMAL] = n
		all[Mesh.ARRAY_COLOR] = c
		all[Mesh.ARRAY_TEX_UV2] = w
		all[Mesh.ARRAY_INDEX] = x
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
		return mesh

	func noise_(p: Vector3) -> float:  # blossoms stand together
		return 0.5 + 0.5 * sin(p.x * 5.1 + 1.0) * sin(p.y * 4.3 + 2.0) * cos(p.z * 4.7)
