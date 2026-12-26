extends "grave.gd"
# "rag mulu", Wrath does not sleep!  The third of the gravest words of Wrath, carved into the gate of the red island: it answers blows.
# The first thrust goes against their own chest, and "rag" sinks into it. Their own God Shard comes out between the hands, and the hands crush it into nine splinters.
# The second thrust opens the arms: "mulu" stands before them, and the splinters wheel round them, a hand below the eyes. For twenty seconds a blow does not touch whoever stands near:
# a splinter darts between, holds it, and brings it back to whoever sent it. Nine splinters, nine blows. An answer is never answered, and it can be dodged at the very end.
# When the time is over, or all nine are spent, they fly back from wherever they struck, and are one again. Then the hands are stone.
# Several players can carry it at the same time: each has a Shell of their own. Told are the beginning, breaking off, and every blow that was caught (net/session.gd, WAKE); whoever is hit says so.
const Pieces := preload("../ritual/pieces.gd")
const RitualLight := preload("../ritual/ritual_light.gd")
enum { BEGIN = 6, BREAK, CATCH }
const MANY := 9
const SECOND := 2.6
const DONE := 3.7
const OPEN := SECOND + 0.25  # from here a blow is caught
const LAST := 23.0
const JOINS := 1.35  # seconds until they are one again
const GUARDS := 8.0  # metres round whoever carries it
const HOLDS := 0.28  # seconds the splinter holds the blow
const LOCKS := 0.30  # before it strikes its goal stands still: whoever runs or jumps then is not hit fully
const HITS := 2.4
# tools/word_sounds.py. A blow comes Cast.LEAD after the beginning of its file
const FILES := ["ward_sinks", "ward_crushed", "ward_opens", "ward_hums", "ward_flies", "ward_joins"]
const TAKES := ["ward_catch", "ward_strikes"]  # three of each
const PRESSES := 0.90  # seconds from the beginning of "ward_crushed" until the shard gives way
const FLIES := 1.60  # in "ward_flies" the splinter strikes at this second: a shorter way begins later in it
static var sounds := {}
static var shapes: Array[ArrayMesh] = []
static var glasses: Array[ShaderMaterial] = []
static var middles: Array[Vector3] = []  # where each lies in the shard
static var sizes: Array[float] = []  # each is stretched to the length of a whole shard, so that the glass of the shard fits it (ritual/crystal.gdshader)
static var rings: ArrayMesh
static var tails: ArrayMesh
var shells := {}  # player: Shell


class Shell:
	extends Node3D
	const UPRIGHT := 0.3456  # so far the shard leans in its own space
	const WIDE := 2.3  # metres from the middle of the body
	const IN_HAND := 0.055  # metres for one of the shard's own
	const AROUND := 0.20
	const RITE_OUT := 1.5
	const CRUSH := 1.98
	var ward: Node3D
	var main: Node3D
	var id := 0
	var began := 0.0
	var ends := LAST
	var broken := -1.0
	var spent := {}  # splinter: {at, long, by, from, holds, goal, told, hit}
	var splinters: Array[MeshInstance3D] = []
	var ring := MeshInstance3D.new()
	var tail: Array[MeshInstance3D] = []
	var glow: Array[MeshInstance3D] = []  # one for the hands and the body, three for blows
	var burst: Array[MeshInstance3D] = []
	var says: Array[AudioStreamPlayer3D] = []  # 0: the body; then three each for the blow that is caught, its flight, and where it strikes
	var hums := AudioStreamPlayer3D.new()
	var rite: Node3D
	var word: Cast  # "mulu"
	var sinks: Cast  # "rag"
	var from := Vector3.ZERO  # where that was let go
	var palms: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var eye := Vector3.ZERO
	var seen := false  # their hands are known
	var played := {}

	func _init(w: Node3D, who: int, when: float) -> void:
		ward = w
		main = w.main
		id = who
		began = when
		top_level = true
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	func _ready() -> void:
		for i in MANY:
			splinters.append(_part(ward.shapes[i], ward.glasses[i]))
		ring = _part(ward.rings, Cast.look("ward_ring", 2))
		for i in 3:
			tail.append(_part(ward.tails, Cast.look("ward_tail", 2)))
			burst.append(_part(Cast.chips, Cast.look("chips", 3)))
		for i in 4:
			var q := QuadMesh.new()
			q.size = Vector2(2, 2)
			glow.append(_part(q, Cast.look("glow", 2)))
		for n: MeshInstance3D in tail + burst + glow + ([ring] as Array[MeshInstance3D]):
			n.custom_aabb = AABB(Vector3.ONE * -70.0, Vector3.ONE * 140.0)
		for i in 10:
			says.append(AudioStreamPlayer3D.new())
		for p: AudioStreamPlayer3D in says + ([hums] as Array[AudioStreamPlayer3D]):
			p.top_level = true
			p.max_distance = 200.0
			p.bus = BUS
			add_child(p)
		hums.unit_size = 4.0
		hums.stream = ward.sounds.ward_hums
		rite = main.ritual.Rite.new(func(_x: float, _z: float) -> float: return -1e6, true)
		add_child(rite)
		if id == 0:
			rite.light.camera = main.walker.cam

	func _part(mesh: Mesh, look: Material) -> MeshInstance3D:
		var n := MeshInstance3D.new()
		n.mesh = mesh
		n.material_override = look
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.top_level = true
		n.visible = false
		add_child(n)
		return n

	func since() -> float:
		return main.time - began

	func there() -> bool:  # whoever carries it is still in the game
		return id == 0 or main.friends.all.has(id)

	func open() -> bool:
		return since() > OPEN and since() < ends and broken < 0.0 and spent.size() < MANY

	func over() -> bool:
		return since() > ends + JOINS + 0.5 or broken >= 0.0 and since() > broken + 0.9

	func sound(i: int, file: String, at: Vector3, db: float, from_ := 0.0, near := 5.0) -> void:  # near: so many metres around it is as loud as db says
		says[i].stream = ward.sounds[file]
		says[i].position = at
		says[i].volume_db = db
		says[i].max_db = db
		says[i].unit_size = near
		says[i].play(maxf(from_, 0.0))

	func _hum(at: Vector3, much: float) -> void:  # the glass that wheels, and the heart. It runs with the clock of the picture, so the heart is heard when the cracks in the skin glow
		if much < 0.004 or not ward.is_processing():
			hums.stop()
			return
		hums.position = at
		hums.volume_db = (-16.0 if id == 0 else -8.0) + linear_to_db(much) - 3.0 * spent.size() / MANY
		hums.max_db = hums.volume_db
		if not hums.playing:
			hums.play(fposmod(main.time, hums.stream.get_length()))

	func once(what: String, now: bool) -> bool:
		if not now or played.has(what):
			return false
		played[what] = true
		return true

	# ---- where they are
	func wheels(i: int, s: float) -> Transform3D:  # in their round
		var a := TAU * i / MANY + s * 1.15
		var at := Vector3(cos(a) * WIDE, high(a, s), sin(a) * WIDE)
		var b := (
			Basis(Vector3(cos(a), 0, sin(a)), 0.62)
			* Basis(Vector3.UP, -a + s * 0.5 * (1.0 if i % 2 else -1.0))
			* Basis(Vector3.BACK, UPRIGHT)
		)
		return Transform3D(b, ward.where(id) + at)

	static func high(a: float, s: float) -> float:  # the same in ward_ring.gdshader
		return 0.92 + 0.13 * sin(a * 2.0 + s * 0.6)

	func joined(i: int, seat: Vector3, turned: Basis, size: float) -> Vector3:  # as they lie in the whole shard
		return seat + turned * (ward.middles[i] - RitualLight.MIDDLE) * size

	func put(i: int, at: Vector3, b: Basis, size: float) -> void:
		var n := splinters[i]
		n.visible = size > 0.0001
		var own := b.orthonormalized().scaled(Vector3.ONE * size / ward.sizes[i])
		n.global_transform = Transform3D(own, at - own * RitualLight.MIDDLE)

	func shine(k: int, at: Vector3, radius: float, strength: float, star := 0.0, before := 0.0) -> void:
		var n := glow[k]
		n.visible = strength > 0.003
		n.global_position = at
		var m: ShaderMaterial = n.material_override
		m.set_shader_parameter(&"radius", radius)
		m.set_shader_parameter(&"strength", strength)
		m.set_shader_parameter(&"star", star)
		m.set_shader_parameter(&"before", before)

	# ---- a blow
	func nearest(to: Vector3) -> int:
		var best := -1
		var far := INF
		for i in MANY:
			var d := wheels(i, since()).origin.distance_to(to)
			if not spent.has(i) and d < far:
				far = d
				best = i
		return best

	func catch(i: int, by: int, holds: Vector3) -> void:
		if spent.has(i):  # two were hit at the same moment, and both computers chose this one
			i = nearest(holds)
		if i < 0:
			return
		var goal: Vector3 = ward.where(by) + Vector3.UP * 0.9
		spent[i] = {
			"at": since(),
			"by": by,
			"from": wheels(i, since()),
			"holds": holds,
			"goal": goal,
			"long": clampf(holds.distance_to(goal) / 42.0, 0.35, 1.6),
			"hit": false,
			"k": spent.size() % 3
		}
		if spent.size() == MANY:
			ends = 0.0
			for q: Dictionary in spent.values():
				ends = maxf(ends, q.at + HOLDS + q.long + 0.7)
			ends = minf(ends, LAST)
			ward.costs(self)
		sound(1 + spent[i].k, "ward_catch_%d" % (1 + spent[i].k), holds, 1.0, 0.0, 8.0)

	func answers(i: int, s: float) -> void:
		var q: Dictionary = spent[i]
		var x: float = s - q.at
		var k: int = q.k
		var way: Vector3 = (q.goal - q.holds).normalized()
		var aim := Basis(Quaternion(RitualLight.AXIS, way))
		if x < HOLDS:  # it darts between, and holds the blow
			var u := smoothstep(0.0, 0.09, x)
			put(
				i,
				q.from.origin.lerp(q.holds, u) + Vector3(sin(x * 190.0), sin(x * 230.0), 0) * 0.012 * u,
				q.from.basis.slerp(aim, u),
				AROUND * 1.25
			)
			shine(
				1 + k,
				splinters_at(i),
				1.3,
				2.2 * u * exp(-maxf(x - 0.09, 0.0) / 0.12) + 0.5,
				0.9 * u * exp(-maxf(x - 0.09, 0.0) / 0.09),
				0.4
			)
			tail[k].visible = false
			burst[k].visible = false
			return
		var u: float = (x - HOLDS) / q.long
		if u < 1.0:
			if (1.0 - u) * q.long > LOCKS:
				q.goal = ward.where(q.by) + Vector3.UP * 0.9
			var top: Vector3 = (q.holds + q.goal) * 0.5 + Vector3.UP * (0.4 + 0.10 * q.holds.distance_to(q.goal))
			var v := u * (0.45 + 0.55 * u)
			var at: Vector3 = q.holds.bezier_interpolate(top, top, q.goal, v)
			var ahead: Vector3 = q.holds.bezier_interpolate(top, top, q.goal, v + 0.02)
			put(i, at, Basis(Quaternion(RitualLight.AXIS, (ahead - at).normalized())), AROUND * 1.4)
			if not q.has("flies"):
				q.flies = true
				sound(4 + k, "ward_flies", at, 0.0, FLIES - q.long + x - HOLDS, 14.0)
			says[4 + k].position = at
			if (1.0 - u) * q.long < Cast.LEAD:
				_struck(q)
			shine(1 + k, at, 1.1, 1.3, 0.12)
			var m: ShaderMaterial = tail[k].material_override
			tail[k].visible = true
			tail[k].global_position = at
			m.set_shader_parameter(&"from", q.holds)
			m.set_shader_parameter(&"top", top)
			m.set_shader_parameter(&"to", q.goal)
			m.set_shader_parameter(&"head", v)
			m.set_shader_parameter(&"left", 1.0)
			return
		var after: float = x - HOLDS - q.long
		put(i, q.goal, aim, 0.0)
		if not q.hit:
			q.hit = true
			if after < 0.5:
				main.words.knocks(q.goal - Vector3.UP * 0.9, HITS, 5.0, 10.0, 4.6, i, id, q.by)
				_struck(q)
			burst[k].global_transform = Transform3D(Basis(Vector3.UP, i * 1.7), q.goal - Vector3.UP * 0.3)
			burst[k].set_instance_shader_parameter(&"size", 0.95)
			burst[k].set_instance_shader_parameter(&"red", main.share_at(q.goal.x, q.goal.z))
		if after < 2.4 and not taken(k, i):  # the next blow needs its light and dust
			shine(1 + k, q.goal, 2.6, 2.4 * exp(-after / 0.13), 0.6 * exp(-after / 0.07), 0.5)
			burst[k].visible = true
			burst[k].set_instance_shader_parameter(&"age", after)
			var m: ShaderMaterial = tail[k].material_override
			m.set_shader_parameter(&"head", 1.0)
			m.set_shader_parameter(&"left", exp(-after / 0.16))
			tail[k].visible = after < 0.7
		elif not taken(k, i):
			burst[k].visible = false

	func _struck(q: Dictionary) -> void:
		if not q.has("sounded"):
			q.sounded = true
			sound(7 + q.k, "ward_strikes_%d" % (1 + q.k), q.goal, 0.0, maxf(since() - q.at - HOLDS - q.long + Cast.LEAD, 0.0), 7.0)

	func taken(k: int, i: int) -> bool:  # by a later blow
		for j: int in spent:
			if j != i and spent[j].k == k and spent[j].at > spent[i].at:
				return true
		return false

	func splinters_at(i: int) -> Vector3:
		return splinters[i].global_transform * RitualLight.MIDDLE

	# ---- every frame
	func step(dt: float) -> void:
		var s := since()
		if id != 0 and there():
			visible = main.friends.all[id].node.visible
		var foot: Vector3 = ward.where(id)
		if not seen or id == 0:
			eye = main.walker.cam.global_position if id == 0 else foot + Vector3.UP * 1.5
		var ahead: Vector3 = ward.looks(id)
		if not seen:  # nobody has told where their hands are: they are far away
			palms = [foot + Vector3.UP * 1.25 + ahead * 0.35, foot + Vector3.UP * 1.25 + ahead * 0.35]
		var seat := RitualLight.seat_of(palms[0], palms[1])
		var chest := foot + Vector3.UP * 1.22 + ahead * 0.1
		var zoom: float = rite.light._zoom_now() if id == 0 else 1.0
		var hand := IN_HAND * zoom
		var turned := Basis(Vector3.UP, atan2(-ahead.x, -ahead.z) - 0.2) * Basis(Vector3.BACK, 0.245)
		_rag(s, chest)
		says[0].position = chest
		if once("rag", s < 0.3):
			sound(0, "ward_sinks", chest, 0.0, s)
		# their own God Shard, as in the ritual
		var out: float = RitualLight.OWN * smoothstep(0.25, RITE_OUT, s) if s < CRUSH else 0.0
		if broken >= 0.0:
			out = RitualLight.OWN * smoothstep(0.25, RITE_OUT, broken) * (1.0 - smoothstep(0.0, 0.8, s - broken))
		rite.follow(dt, main.time, Vector3(0.0, out, 1.0), main.storm.shard, eye, palms)
		if broken >= 0.0:
			if once("breaks off", true):
				says[0].stop()
				hums.stop()
			for n: MeshInstance3D in splinters + glow + ([ring] as Array[MeshInstance3D]):
				n.visible = false
			return
		if once("crush", s > CRUSH - PRESSES and s < CRUSH + 0.3):
			sound(0, "ward_crushed", seat, 0.0, s - CRUSH + PRESSES)
		if s < CRUSH:
			return
		var beat := 0.5 + 0.5 * sin(main.time * 2.6)
		var bang := exp(-(s - CRUSH) / 0.16)
		var opened := smoothstep(SECOND, SECOND + 0.75, s)
		var home := smoothstep(ends, ends + JOINS, s)
		var meets := foot + Vector3.UP * 1.44 + ahead * 0.62  # here they come together: whoever carries it sees it too
		_hum(chest, opened * (1.0 - home))
		if once("one", s > ends):
			sound(0, "ward_joins", chest, 0.0, s - ends)
		if s > ends + JOINS:  # it is one, and sinks into them
			for n: MeshInstance3D in tail + burst + ([ring, glow[1], glow[2], glow[3]] as Array[MeshInstance3D]):
				n.visible = false
			var x: float = s - ends - JOINS
			var u := smoothstep(0.12, 0.48, x)
			var mid := meets.lerp(chest, u)
			for i in MANY:
				put(i, joined(i, mid, turned, IN_HAND * 1.3), turned, IN_HAND * 1.3 * (1.0 - 0.8 * u) * float(u < 1.0))
			shine(0, mid, 0.7, 1.7 * exp(-x / 0.16) + 0.4 * (1.0 - u), 0.4 * exp(-x / 0.08))
			return
		for i in MANY:
			if spent.has(i) and s < ends:
				answers(i, s)
				continue
			var a := TAU * i / MANY + s * 7.0
			var small := lerpf(0.0, 0.10, smoothstep(CRUSH, SECOND - 0.1, s)) * zoom  # they whirl between the hands
			var near := joined(i, seat, turned, hand) + Vector3(cos(a), 0.6 * sin(a * 1.3), sin(a)) * small
			var there_ := wheels(i, s)
			var at := near.lerp(there_.origin, opened)
			var b := (turned * Basis(Vector3(cos(i * 2.1), sin(i * 1.3), 0.3).normalized(), small * 9.0)).orthonormalized().slerp(
				there_.basis, opened
			)
			var size := lerpf(hand, AROUND, opened)
			if s >= ends:  # home, also those that lie where they struck
				var begin_: Vector3 = spent[i].goal if spent.has(i) else there_.origin
				var lift := Vector3.UP * 1.6 * sin(home * PI) * float(spent.has(i))
				at = begin_.lerp(joined(i, meets, turned, IN_HAND * 1.3), home) + lift
				b = there_.basis.slerp(turned, home)
				size = lerpf(AROUND, IN_HAND * 1.3, home)
			put(i, at, b, size)
		if s >= ends:
			for n: MeshInstance3D in tail + burst + ([glow[1], glow[2], glow[3]] as Array[MeshInstance3D]):
				n.visible = false
		var alive := 0
		for i in MANY:
			alive |= int(not spent.has(i)) << i
		ring.visible = opened > 0.0 and home < 1.0
		ring.global_position = foot
		ring.set_instance_shader_parameter(&"round_", s)
		ring.set_instance_shader_parameter(&"wide", WIDE)
		ring.set_instance_shader_parameter(&"much", opened * (1.0 - smoothstep(0.0, 0.5, home)))
		ring.set_instance_shader_parameter(&"alive", float(alive))
		if s < SECOND + 1.0:
			shine(
				0,
				seat.lerp(chest, opened),
				lerpf(0.35 * zoom, 2.2, opened),
				(1.8 * bang + 0.55 + 1.6 * _bump(s - SECOND, 0.12, 0.12)) * (1.0 - smoothstep(SECOND + 0.2, SECOND + 1.0, s)),
				0.5 * bang
			)
		else:
			shine(0, chest, 0.9, 0.05 + 0.05 * beat if id != 0 else 0.0)
		_mulu(s, seat, ahead)
		if once("opens", s > SECOND + 0.08 - Cast.LEAD and s < SECOND + 0.3):
			sound(0, "ward_opens", chest, 0.0, s - SECOND - 0.08 + Cast.LEAD)

	static func _bump(x: float, middle: float, wide: float) -> float:
		return exp(-pow((x - middle) / wide, 2.0))

	func _rag(s: float, chest: Vector3) -> void:  # the first word sinks into them
		if sinks == null:
			return
		var u := clampf(s / 0.24, 0.0, 1.0)
		if u >= 1.0:
			sinks.stop()
			sinks = null
			shine(0, chest, 0.8, 0.0)
			return
		var t := sinks.from
		t.origin = from.lerp(chest, u * u)
		t.basis = t.basis.scaled(Vector3.ONE * (1.0 - 0.6 * u))
		sinks._shows(0, t, 1.0, 1.6)
		sinks._lights(t.origin, 0.4, 1.2, 0.0)

	func _mulu(s: float, seat: Vector3, ahead: Vector3) -> void:  # the second word stands before them, large, and goes out
		var x := s - SECOND
		if x < 0.0 or x > 1.15:
			if word:
				word.stop()
				word = null
			return
		if word == null:
			word = main.words._free()
			word.take(false, "mulu")
			word.quiet = true
		var u := 1.0 - pow(1.0 - clampf(x / 0.35, 0.0, 1.0), 3.0)
		var look: Vector3 = main.walker.cam.global_position
		var at := seat + (ahead * 2.5 + Vector3.UP * 0.35) * u
		var face := (look - at) * Vector3(1, 0, 1)
		face = face.normalized() if face.length() > 0.05 else -ahead
		var tall := lerpf(0.2, maxf(1.35, look.distance_to(at) * 0.09), u)
		var left := 1.0 - smoothstep(0.55, 1.1, x)
		word._shows(0, Transform3D(Basis(Vector3.UP.cross(face) * tall * 140.0 / 240.0, Vector3.UP * tall, face), at), 1.0, 1.7 * left)
		word._lights(at, 1.7, 0.9 * left, 0.0)

	func gone() -> void:
		for c: Cast in [word, sinks]:
			if c:
				c.stop()
		for p in says:  # the last tone may ring out
			if p.playing:
				p.reparent(ward)
				p.finished.connect(p.queue_free)
		queue_free()


func _init(m: Node3D) -> void:
	super(m)
	title = "rag mulu"
	base = Gestures.WARDS
	series = Gestures.CALL_SERIES
	first = "rag"
	second = SECOND
	done = DONE


func _ready() -> void:
	if shapes.is_empty():
		_cut()
		_hears()
	main.net.waked.connect(heard)


static func _hears() -> void:
	var all: Array = FILES.duplicate()
	for n: String in TAKES:
		for i in 3:
			all.append("%s_%d" % [n, i + 1])
	for n: String in all:
		sounds[n] = AudioStreamWAV.load_from_file("res://sound/words/%s.wav" % n)
	var loop: AudioStreamWAV = sounds.ward_hums
	var raw := loop.data
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	@warning_ignore("integer_division")
	loop.loop_end = raw.size() / 2
	raw.append_array(raw.slice(0, 64))  # the engine reads a little past the end when a loop turns
	loop.data = raw


static func _cut() -> void:  # their own God Shard, cut into nine. Joined, they are the shard itself (ritual/pieces.gd). 297 is a throw of the dice with nine pieces of like size
	var sides := RitualLight._sides()
	var faces := RitualLight._faces(sides)
	var body := []
	for k in sides.size():
		body.append([sides[k], faces[k]])
	for one: Array in Pieces.cut(body, RitualLight.AXIS, 6, 297):
		var by: float = 3.0 / Pieces.extent(one[0], RitualLight.AXIS)
		var v := PackedVector3Array()
		var normals := PackedVector3Array()
		var planes := PackedVector4Array()
		for f: Array in one[0]:
			var n: Vector3 = f[0].normal
			var g := PackedVector3Array()
			for p: Vector3 in f[1]:
				g.append((p - one[1]) * by + RitualLight.MIDDLE)
			planes.append(Vector4(n.x, n.y, n.z, n.dot(g[0])))
			for i in range(2, g.size()):
				var back := (g[i - 1] - g[0]).cross(g[i] - g[0]).dot(n) > 0.0  # Godot wants the front clockwise
				v.append_array([g[0], g[i], g[i - 1]] if back else [g[0], g[i - 1], g[i]])
				normals.append_array([n, n, n])
		while planes.size() < 16:
			planes.append(Vector4(0, 1, 0, 99.0))
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = normals
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		shapes.append(m)
		middles.append(one[1])
		sizes.append(by)
		var look := ShaderMaterial.new()
		look.shader = load("res://ritual/crystal.gdshader")
		look.render_priority = 2
		for k: String in preload("../ritual/ritual.gd").WRATH:
			look.set_shader_parameter(k, preload("../ritual/ritual.gd").WRATH[k])
		look.set_shader_parameter(&"sides", planes)
		look.set_shader_parameter(&"veil_map", Cast.veil)
		look.set_shader_parameter(&"heart", 1.35)
		look.set_shader_parameter(&"whole", 0.0)  # as bright as the finished shard: the wave of light has passed everywhere
		look.set_shader_parameter(&"wave", 9.0)
		glasses.append(look)
	rings = _strips([[MANY, 14, 1.0], [1, 120, 0.0]])
	tails = _strips([[1, 24, 1.0]])


static func _strips(all: Array) -> ArrayMesh:  # x: side, y: 0 at the head, 1 at the end, z: number; -1: the whole round
	var v := PackedVector3Array()
	for q: Array in all:
		for i: int in q[0]:
			var n := float(i) if q[2] > 0.0 else -1.0
			for k: int in q[1]:
				var a: float = float(k) / q[1]
				var b: float = float(k + 1) / q[1]
				v.append_array(
					[Vector3(-1, a, n), Vector3(1, a, n), Vector3(1, b, n), Vector3(-1, a, n), Vector3(1, b, n), Vector3(-1, b, n)]
				)
	var s := []
	s.resize(Mesh.ARRAY_MAX)
	s[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s)
	return m


# ---- who
func where(id: int) -> Vector3:  # their feet
	if id == 0:
		return main.walker.position
	return main.friends.all[id].node.position if main.friends.all.has(id) else Vector3(0, -900, 0)


func looks(id: int) -> Vector3:
	var turn: float = main.walker.turn if id == 0 or not main.friends.all.has(id) else main.friends.all[id].node.rotation.y
	return Vector3(-sin(turn), 0, -cos(turn))


func idle() -> bool:
	return not shells.has(0)


# ---- beginning and end
func _thrust() -> void:
	began = main.time
	begin(0, began)
	main.net.wake([BEGIN, began])


func begin(id: int, when: float) -> void:
	end(id)
	var s := Shell.new(self, id, when)
	shells[id] = s
	add_child(s)
	costs(s)


func costs(s: Shell) -> void:  # the hands are stone when it is over, but never sooner than after another of the gravest words
	var from: float = s.began + s.ends + JOINS + 0.3
	var wake: Node3D = main.words.wake
	var before: float = wake.tired.get(s.id, -1.0)
	if before < from or before == s.get_meta("price", -2.0):
		wake.tires(s.id, from)
		s.set_meta("price", from)


func end(id: int) -> void:
	if shells.has(id):
		shells[id].gone()
		shells.erase(id)


func _turned_away() -> void:
	main.net.wake([BREAK])
	_breaks(0)


func _breaks(id: int) -> void:
	if not shells.has(id) or shells[id].since() > SECOND + 0.5:
		return
	shells[id].broken = shells[id].since()
	if main.words.wake.tired.get(id, -1.0) == shells[id].get_meta("price", -2.0):  # no price
		main.words.wake.tired.erase(id)


func heard(id: int, v: Array) -> void:
	match v[0]:
		BEGIN:
			if main.words.wake.stone_of(id) > 0.0 or shells.has(id) and not shells[id].over():
				return
			begin(id, v[1])
		BREAK:
			_breaks(id)
		CATCH:
			var who := 0 if v[1] == main.net.me else int(v[1])
			if shells.has(who):
				shells[who].catch(v[2], 0 if v[3] == main.net.me else int(v[3]), v[4])


func clear() -> void:
	super()
	for id: int in shells.keys():
		end(id)


# A blow is about to hit somebody. -> a splinter has caught it
func catches(victim: int, foot: Vector3, by: int) -> bool:
	if by < 0 or by == victim:
		return false
	var at := where(victim)
	var best: Shell = null
	for id: int in shells:
		var s: Shell = shells[id]
		if id == by or not s.open() or not s.there() or where(id).distance_to(at) > GUARDS or main.within(where(id)) != main.within(at):
			continue
		if best == null or id == victim:
			best = s
	if best == null:
		return false
	var from := (foot - at) * Vector3(1, 0, 1)
	if from.length() < 0.3:
		from = (where(by) - at) * Vector3(1, 0, 1)
	var holds := at + Vector3.UP * 1.05 + from.normalized() * 1.1
	var i := best.nearest(holds)
	best.catch(i, by, holds)
	if victim == 0:
		main.net.wake([CATCH, main.net.me if best.id == 0 else best.id, i, main.net.me if by == 0 else by, holds])
	return true


# ---- in the hands
func leaves(id: int, c: Cast) -> void:
	c.quiet = true
	c.hums.stop()
	if not shells.has(id):
		c.stop()
		return
	shells[id].sinks = c
	shells[id].from = c.from.origin


func shows(id: int, now: float, palms: Array[Vector3], eye: Vector3, dt: float) -> Array:
	if shells.has(id):
		shells[id].palms = palms
		shells[id].eye = eye
		shells[id].seen = true
	return super(id, now, palms, eye, dt)


func light(s: float) -> float:
	return 0.55 * smoothstep(0.1, 1.4, s) * (1.0 - smoothstep(SECOND, DONE, s)) + 0.8 * exp(-absf(s - Shell.CRUSH) / 0.10)


func shakes() -> Vector3:
	if not shells.has(0):
		return Vector3.ZERO
	var s: float = shells[0].since()
	var much := (
		0.020 * exp(-absf(s - 0.24) / 0.09) + 0.028 * exp(-absf(s - Shell.CRUSH) / 0.09) + 0.045 * exp(-absf(s - SECOND - 0.08) / 0.12)
	)
	for q: Dictionary in shells[0].spent.values():
		much += 0.030 * exp(-absf(s - q.at - 0.08) / 0.09)
	return Vector3(sin(s * 73.0), sin(s * 91.0 + 1.0), 0.5 * sin(s * 61.0)) * much


func burns(s: Shell) -> float:  # how strongly the cracks in their hands glow: it beats like a heart
	var x := s.since()
	if s.broken >= 0.0:
		return 0.0
	var beat := 0.72 + 0.28 * sin(main.time * 2.6)
	return smoothstep(Shell.CRUSH, SECOND + 0.3, x) * (1.0 - smoothstep(s.ends, s.ends + JOINS, x)) * beat


func _process(dt: float) -> void:
	for id: int in shells.keys():
		var s: Shell = shells[id]
		if s.over() or s.since() < -2.0 or not s.there():
			_burn(id, 0.0)
			end(id)
			continue
		s.step(dt)
		_burn(id, burns(s))


func _burn(id: int, much: float) -> void:
	if id == 0:
		main.me.burn(much)
	elif main.friends.all.has(id):
		main.friends.all[id].figure.burn(much)


func drop(id: int) -> void:
	super(id)
	end(id)


func warm() -> void:
	var cam: Camera3D = main.walker.cam
	var at := cam.global_position - cam.global_basis.z * 4.0
	begin(0, main.time - SECOND - 2.0)
	var s: Shell = shells[0]
	set_process(false)
	s.step(0.02)
	for n: MeshInstance3D in s.splinters + s.glow + s.burst + s.tail + ([s.ring] as Array[MeshInstance3D]):
		n.visible = true
		if n != s.ring:
			n.global_position = at
	for i in 3:
		s.burst[i].set_instance_shader_parameter(&"age", 0.3)
	for i in 3:
		await RenderingServer.frame_post_draw
	clear()
	main.words.wake.tired.erase(0)
	set_process(true)
