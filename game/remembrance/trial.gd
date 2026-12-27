extends "res://remembrance/sanctuary.gd".Room
# The Trial of Mirages, stage 8: seven stones in an arc before the great rings, all the same. Beneath one of them the water answers.
# The seven are equal in everything: model, size, distance, turn towards the middle, light, prompt, sound. The one difference is mirage: ONE thing, set beneath the stone that
# reflect_mask of the snapshot names. The rules send that number only to who stands in this room; nothing here is prepared before, and nothing else depends on it.
# Whoever cannot see it switches on a sign in the journal ("sign" in menu.kept): a star on the water at the same place, and a ringing from there.
# A false one falls to golden sand, shows two children with a hoop for a moment and comes back. The true one: the others fade, it goes before the rings and waits there.
# From stage "guardian" on it stands at REST_AT, and what happens then is in gift.gd: it turns the rings into one plane (aligned) and lets the shard go to whoever takes it (given, to).
const WIDE := 16.0
const FROM := -62.0
const TO := -92.0
const ROOF := 7.6
const WAY := 1.05
const MIDDLE := Vector3(0, 0, -77)
const FOOT := 1.35  # size of the platforms
const STONE := 1.8  # and of the stones
const OVER := 1.0  # metres from the floor to the lower tip
const REST_AT := Vector3(0, 1.35, -82.0)
const FALL := 1.3  # seconds
const RINGS := 1.9
const PLANES := [Vector3(0, 0, 1), Vector3(0.089, -0.593, 0.8), Vector3(0.412, 0.767, 0.492)]  # what the three rings look towards in the kit
const RESTS := 5.0  # seconds after it was touched the true one has come to REST_AT
const GIVEN := 1.4  # seconds until the shard has come to whoever takes it
var stones: Array[Dictionary] = []  # node, sand, t (seconds since it fell, below 0: it stands), slot
var mirage: MeshInstance3D
var sign_: MeshInstance3D
var rings_: Node3D
var children: Array[Node3D] = []
var hoop: Node3D
var goes := -1.0  # seconds since the true one was touched; 1e3: it rests
var from_slot := -1
var aligned := 0.0  # 1: the three rings stand in one plane
var given := -1.0  # seconds since the shard was taken; below 0: it waits
var to := Vector3.ZERO  # where it goes then, from the middle of the space
var spins := [0.0, 0.0, 0.0]
var clock := 0.0
var rung := 0.0
var spoke := false


func _init() -> void:
	super()
	number = 3
	name_ = "trial"
	high = ROOF


func plan() -> void:
	slabs(Rect2(-WIDE, TO, WIDE * 2.0, FROM - TO), 0.0, 2.6)
	walls(Vector3(WIDE, 0, TO), Vector3(WIDE, 0, FROM), ROOF * 0.5, 2)
	walls(Vector3(-WIDE, 0, FROM), Vector3(-WIDE, 0, TO), ROOF * 0.5, 2)
	walls(Vector3(-WIDE, 0, TO), Vector3(WIDE, 0, TO), ROOF * 0.5, 2)
	walls(Vector3(WIDE, 0, FROM), Vector3(WAY, 0, FROM), ROOF * 0.5, 2)
	walls(Vector3(-WAY, 0, FROM), Vector3(-WIDE, 0, FROM), ROOF * 0.5, 2)
	wall(Vector3(WAY, 2.95, FROM), Vector3(-WAY, 2.95, FROM), ROOF - 2.95)
	block(Vector3(WIDE - 0.15, 0, TO), Vector3(WIDE + 1, 8, FROM))
	block(Vector3(-WIDE - 1, 0, TO), Vector3(-WIDE + 0.15, 8, FROM))
	block(Vector3(-WIDE - 1, 0, TO - 1), Vector3(WIDE + 1, 8, TO + 0.15))
	for s: float in [-1.0, 1.0]:
		block(Vector3(s * (WAY - 0.1), 0, -58.25), Vector3(s * (WIDE + 1), 8, FROM - 0.12))
		wall(Vector3(s * WAY, 0, FROM if s > 0 else -58.2), Vector3(s * WAY, 0, -58.2 if s > 0 else FROM), 3.0)
		for z: float in [-66.0, -72.5]:
			column(Vector3(s * 12.6, 0, z), 1.9)
	slabs(Rect2(-WAY, FROM, WAY * 2.0, 3.8), 0.0, 2.0)
	slabs(Rect2(-WAY, FROM, WAY * 2.0, 3.8), 3.08, 2.0)
	stone(Vector3(0, 0.09, FROM + 0.2), Vector3(WAY * 2.0, 0.2, 0.5), false)
	var r := 12.0
	slabs(
		Rect2(-WIDE, TO, WIDE * 2.0, FROM - TO),
		ROOF + 0.13,
		2.0,
		"Flagstone_2m",
		func(at: Vector3) -> bool: return Vector2(at.x, at.z - MIDDLE.z).length() < r + 0.9
	)
	rim(MIDDLE + Vector3.UP * ROOF, r - 0.25, r + 2.6)
	dome(MIDDLE + Vector3.UP * ROOF, r, 5.0, 2.3)
	jobs.append(func() -> void: rings_ = put("Celestial_Rings", Vector3(0, 0, TO + 1.6), 0.0, false, 1.0, 0.0, RINGS))
	block(Vector3(-3.2, 0, TO), Vector3(3.2, 6, TO + 2.0))
	# lamps: each stone has one on either side, all equally far. Two more light the way in
	for i in 8:
		var a := deg_to_rad(-87.5 + 25.0 * i)
		candle(MIDDLE + Vector3(sin(a) * 11.4, 0.6, -cos(a) * 11.4))
	for s: float in [-1.0, 1.0]:
		candle(Vector3(s * 3.0, 0.6, FROM - 0.8))
	pool(Rect2(-WIDE, TO, WIDE * 2.0, FROM - TO), 0.06)
	for i: int in quest.State.quest.shard_slots:
		jobs.append(stand_.bind(i))
	jobs.append(sand)
	jobs.append(answers)
	for i in 2:
		jobs.append(child.bind(0.30 - 0.03 * i))
	jobs.append(
		func() -> void:
			hoop = quest.kit.make("Memory_Hoop", "memory")
			hoop.visible = false
			shell.add_child(hoop)
	)
	# the stone that whispers
	later("Wind_Marker", Vector3(2.0, 0, FROM - 3.0), -35.0)
	sun_over(Vector3(2.0, 1.0, FROM - 3.0), "DO_LISTEN", 3.0, whisper, func() -> bool: return waits())
	veil(Vector3(0, 0, -59.4), Vector2(2.2, 3.1), -1)
	jobs.append(
		func() -> void:
			lit(
				{
					"candle_strong": 3.0,
					"hall_up": Color(0.12, 0.16, 0.20),
					"hall_down": Color(0.14, 0.12, 0.11),
					"hall_air": Vector4(0.012, 0.014, 0.018, 0.012)
				}
			)
	)


func child(tall: float) -> void:
	var b: Node3D = quest.people.body(tall, true)
	quest.kit.tell(b, &"woken", Color(1.0, 0.66, 0.28, 2.6))  # golden, like the sand they come from
	children.append(b)


func candle(at: Vector3) -> void:
	stone(at, Vector3(0.40, at.y, 0.40))
	burn("Beeswax_Candles", at, 0.0, 1.4)


func angle(slot: int) -> float:  # as seen from the middle; 0: straight ahead
	return deg_to_rad((slot - 3) * 25.0)


func home(slot: int) -> Vector3:
	return spot("shard_%d" % slot) + Vector3.UP * OVER


func stand_(slot: int) -> void:
	put("Shard_Platform", spot("shard_%d" % slot), -rad_to_deg(angle(slot)), true, 1.0, 0.0, FOOT)
	var e: Node3D = put("Remembrance_Shard", home(slot), -rad_to_deg(angle(slot)), false, 1.0, 0.0, STONE)
	stones.append({"node": e, "sand": null, "t": -1.0, "slot": slot})
	sun_over(
		home(slot) + Vector3.UP * 0.45,
		"DO_TOUCH",
		3.2,
		func() -> void: quest.do("inspect_shard", {"slot": slot}),
		func() -> bool: return waits() and stones[slot].t < 0.0,
		{"thick": 1.0}
	)


func sand() -> void:  # one for each, or two could not fall at the same time
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	all.mesh = q
	all.instance_count = 1100
	for i in all.instance_count:
		all.set_instance_transform(i, Transform3D())
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/remembrance_sand.gdshader")
	m.render_priority = 2
	for s in stones:
		var e := MultiMeshInstance3D.new()
		e.multimesh = all
		e.material_override = m
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		e.custom_aabb = AABB(Vector3(-0.6, -0.6, -0.6), Vector3(1.2, 1.4, 1.2))
		e.transform = Transform3D(Basis(Vector3.UP, -angle(s.slot)).scaled(Vector3.ONE * STONE), home(s.slot))
		e.visible = false
		shell.add_child(e)
		s.sand = e


func answers() -> void:  # what the water shows, and the sign for whoever cannot see it
	var part: Array = quest.kit.things.get("Remembrance_Shard", [])
	if part.is_empty():
		return
	mirage = _on_water(part[0].mesh, 0.0)
	mirage.extra_cull_margin = 6.0
	var q := PlaneMesh.new()
	q.size = Vector2(6, 6)
	sign_ = _on_water(q, 1.0)


func _on_water(mesh: Mesh, sign_too: float) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/remembrance_mirage.gdshader")
	m.set_shader_parameter("sign_", sign_too)
	m.render_priority = 1
	var e := MeshInstance3D.new()
	e.mesh = mesh
	e.material_override = m
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e.visible = false
	shell.add_child(e)
	return e


# ---- what happens
func waits() -> bool:  # is there still something to find?
	return snap.get("stage", "") == "trial" and not snap.get("mirage_cleared", false)


func slot_of(mask: int) -> int:  # -1: we do not know it
	for i in stones.size():
		if mask == 1 << i:
			return i
	return -1


func whisper() -> void:
	quest.play("whisper", null, false)
	quest.voice("VOICE_WHISPER", ["WHISPER_LIGHT"])


func follow(s: Dictionary) -> void:
	super(s)
	var id: String = s.get("id", "")
	if id != known or quest.warming:
		known = id
		goes = -1.0
		for q in stones:
			q.t = -1.0
	var over: bool = s.get("mirage_cleared", false)
	if over and goes < 0.0:
		goes = 1e3  # until the news says that it has just happened
	elif not over:
		goes = -1.0
	if inside and waits() and not spoke:
		spoke = true
		whisper()


func event(e: Dictionary) -> void:
	var slot: Variant = e.get("slot")
	if not slot is int or slot < 0 or slot >= stones.size() or here() != number:
		return
	var at: Vector3 = home(slot) + main.SANCTUARY
	if e.what == "false_shard" and stones[slot].t < 0.0:
		stones[slot].t = 0.0
		quest.play("sand", at, false)
		quest.play("laughter_fades", at, false)
	elif e.what == "true_shard":
		goes = 0.0
		from_slot = slot
		quest.play("right", at, false)


func comes(in_: bool) -> void:
	spoke = false
	if in_ and waits():
		spoke = true
		whisper()
	if not in_:
		for q in stones:
			q.t = -1.0
		away()


func away() -> void:
	for b in children:
		quest.people.show_(b, 0.0)
	if hoop:
		quest.people.show_(hoop, 0.0)


func room(dt: float) -> void:
	var calm: bool = quest.calm()
	clock += dt
	var bob := 0.0 if calm else sin(clock * 0.9) * 0.05  # all in step
	var open: bool = goes >= 0.0 or behind()
	if goes >= 0.0:
		goes += dt
	var memory := {}
	for s in stones:
		_stone(s, dt, bob, calm)
		if s.t >= 0.0 and (memory.is_empty() or s.t < memory.t):
			memory = s
	_children(memory, dt, calm)
	if rings_:
		for i in 3:
			var o: Node3D = rings_.get_node_or_null("Orbit_%d" % (i + 1))
			if o == null:
				continue
			if not calm:
				spins[i] += dt * [0.05, -0.035, 0.025][i] * (3.0 if open else 1.0) * (1.0 - aligned)
			var even := Quaternion(PLANES[i].normalized(), Vector3.BACK)
			o.quaternion = Quaternion(Vector3.UP, spins[i]).slerp(even, aligned)
	_water(bob, calm, dt)


func _stone(s: Dictionary, dt: float, bob: float, calm: bool) -> void:
	if s.node == null or s.sand == null:
		return
	var there := true
	var fallen := 0.0
	var sand_ := 0.0
	if s.t >= 0.0:
		s.t += dt
		var back: float = FALL + quest.State.quest.seconds.false_memory
		there = false
		if calm:  # nothing flies: it fades, and is there again
			sand_ = 1.0 - smoothstep(0.0, FALL, s.t) + smoothstep(back, back + FALL, s.t)
		else:
			sand_ = 1.0
			fallen = smoothstep(0.0, FALL, s.t) - smoothstep(back, back + FALL, s.t)
		if s.t >= back + FALL:
			s.t = -1.0
			there = true
			sand_ = 0.0
	s.node.position = home(s.slot) + Vector3.UP * bob
	if goes >= 0.0:
		var k := smoothstep(0.0, 1.6, goes)
		var is_it: bool = s.slot == (from_slot if from_slot >= 0 else 3)
		if is_it:  # after loading nobody knows which one it was, and it is of no matter
			var way := smoothstep(1.2, RESTS, goes)
			s.node.position = home(s.slot).lerp(REST_AT, way) + Vector3.UP * (bob + (0.0 if calm else sin(way * PI) * 0.8))
			there = given < GIVEN
			sand_ = 0.0
			s.node.scale = Vector3.ONE * STONE
			if given >= 0.0:
				given += dt
				var gone := smoothstep(0.0, GIVEN, given)
				if calm:  # it fades where it is
					there = given < 0.05
					sand_ = 1.0 - gone
				else:
					s.node.position = s.node.position.lerp(to, gone)
					s.node.scale = Vector3.ONE * STONE * (1.0 - gone * 0.92)
		else:
			there = false
			sand_ = 1.0 - k
			fallen = 0.0 if calm else k * 1.6
	elif behind():
		there = false
		sand_ = 0.0
	s.node.visible = there
	s.sand.visible = sand_ > 0.003 or quest.warming
	if s.sand.visible:
		s.sand.position = s.node.position if given >= 0.0 else home(s.slot) + Vector3.UP * bob
		s.sand.set_instance_shader_parameter(&"fallen", fallen)
		s.sand.set_instance_shader_parameter(&"seen", sand_)


func shard_at() -> Vector3:  # where the true one floats, from the middle of the space; not finite: it is not there
	if goes < RESTS or given >= 0.0:
		return Vector3.INF
	return REST_AT + Vector3.UP * 0.5


func _children(s: Dictionary, dt: float, calm: bool) -> void:  # small as the sand they are made of, round the foot of the stone that was none
	if children.size() < 2 or hoop == null or quest.warming:
		return
	if s.is_empty():
		away()
		return
	var last: float = FALL + quest.State.quest.seconds.false_memory
	var much := smoothstep(0.7, 1.5, s.t) * (1.0 - smoothstep(last - 0.7, last, s.t))
	var middle: Vector3 = spot("shard_%d" % s.slot) + Vector3.UP * 0.31 * FOOT
	for i in 3:
		var a: float = -angle(s.slot) + PI * 0.5 + (0.6 if calm else s.t * 1.1) - i * 0.62
		var out := Vector3(sin(a), 0, cos(a)) * 0.55
		var on := Vector3(cos(a), 0, -sin(a))
		if i == 0:
			var r := 0.11
			hoop.transform = Transform3D(
				(
					(
						Basis(Vector3.UP, atan2(on.x, on.z))
						* Basis(Vector3.RIGHT, 0.0 if calm else s.t * 5.5)
						* Basis(Vector3(0, 0, 1), PI / 2.0)
					)
					. scaled(Vector3.ONE * r / 0.25)
				),
				middle + out + Vector3.UP * r
			)
			quest.people.show_(hoop, much)
			continue
		var b := children[i - 1]
		b.global_position = middle + out + main.SANCTUARY
		b.rotation.y = atan2(on.x, on.z)
		if b.has_method("move"):
			b.move(Vector3.ZERO if calm else Vector3(0, 0, 0.6 / b.scale.x), false, dt)
		quest.people.show_(b, much)


func _water(bob: float, calm: bool, dt: float) -> void:
	if mirage == null:
		return
	var slot := slot_of(snap.get("reflect_mask", 0)) if waits() and inside else -1
	mirage.visible = slot >= 0 or quest.warming
	sign_.visible = quest.warming or slot >= 0 and main.menu.wants("sign")
	if quest.warming:
		slot = 3
	if slot < 0:
		return
	mirage.transform = Transform3D(Basis(Vector3.UP, -angle(slot)).scaled(Vector3.ONE * STONE), home(slot) + Vector3.UP * bob)
	mirage.set_instance_shader_parameter(&"seen", 1.0)
	mirage.material_override.set_shader_parameter("still", 1.0 if calm else 0.0)
	if sign_.visible:
		sign_.position = spot("shard_%d" % slot) + Vector3.UP * 0.075
		sign_.set_instance_shader_parameter(&"seen", 1.0)
		sign_.material_override.set_shader_parameter("still", 1.0 if calm else 0.0)
		rung -= dt
		if rung <= 0.0 and not quest.warming:
			rung = 7.0
			quest.play("answer", sign_.position + main.SANCTUARY, false)
