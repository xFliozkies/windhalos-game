extends "res://remembrance/quest.gd".Part
# What lies beneath the sand, a space of its own (SANCTUARY in main.gd): one room behind the other, towards -z. Everything counts from the middle of the space.
# This part has the first room, the vestibule (x -4 to 4, z -4 to 4), with the way out at its south side, and what all rooms share: class Room.
# hall.gd, echo.gd and trial.gd are the rooms behind it. gift.gd is the scene in the last of them, and how all rooms look after it.
# A room is drawn while one stands in it or next to it. No sky and no sun: candles, reckoned in the shaders; each room wears its own look of the kit, so a light never jumps when one goes on.
# Everything that stands there is made of the pieces of the kit, some of them larger than in a house.
const Desert := preload("desert.gd")
const HIGH := 3.0
const LINES := [-4.2, -28.0, -58.0]  # z where one room ends and the next begins: vestibule, hall, echo, trial
const LEAF := 1.45  # radians, an open door
const FLAMES := [
	Vector3(-3.3, 0, -3.2),
	Vector3(3.3, 0, -3.2),
	Vector3(-3.3, 0, 0.6),
	Vector3(3.3, 0, 0.6),
	Vector3(-1.75, 0, 3.4),
	Vector3(1.75, 0, 3.4)
]


static func room_at(z: float) -> int:  # 0 the vestibule, 1 the hall, 2 the echo chamber, 3 the trial
	return LINES.filter(func(line: float) -> bool: return z < line).size()


class Room:
	extends "res://remembrance/quest.gd".Part
	var number := 1  # see room_at()
	var name_ := ""  # its look, and its name in quest.json
	var high := 7.5
	var snap := {}
	var flames: Array[Vector3] = []  # where a candle burns. At most twelve, the shaders know no more
	var posts: Array[Vector3] = []  # columns the water mirrors: x, radius, z
	var water: ShaderMaterial
	var rings: Array[Dictionary] = []  # on the water: at, t, strong
	var doors: Array[Dictionary] = []
	var veils := []
	var sings: Node  # the sound of still water, while one is in here
	var inside := false
	var known := "?"  # the run whose state stands here; another one is shown at once, without a scene

	func _init() -> void:
		space = 3
		shell = Node3D.new()
		shell.visible = false

	func _ready() -> void:
		position = main.SANCTUARY
		look = name_
		add_child(shell)

	# ---- for each room
	func spot(n: String) -> Vector3:  # a place of quest.json, from the middle of the space
		return quest.place(n) - main.SANCTUARY

	func turned(n: String) -> float:  # degrees
		return quest.State.quest.places[n].get("turn", 0.0)

	func me() -> Vector3:
		return main.walker.position - main.SANCTUARY

	func here() -> int:  # in which room one stands. Far off in x lies the kingdom
		return preload("sanctuary.gd").room_at(me().z) if absf(me().x) < 60.0 else -9

	func behind() -> bool:  # is the way to this room open for the own run? Whoever carries the shard and has no run may look at everything
		return snap.get("id", "") == "" and snap.get("mine", {}).get("rewarded", false)

	func later(thing: String, at: Vector3, turn := 0.0, solid := true, size := 1.0) -> void:
		jobs.append(func() -> void: put(thing, at, turn, solid, 1.0, 0.0, size))

	func lay(thing: String, at: Transform3D) -> void:  # only to be seen; what one bumps into is a block()
		jobs.append(
			func() -> void:
				var m: Node3D = quest.kit.make(thing, look)
				if m:
					m.transform = at
					shell.add_child(m)
		)

	func block(a: Vector3, b: Vector3) -> void:  # nobody gets through here; from corner to corner
		jobs.append(func() -> void: _wall_off(a, b))

	func _wall_off(a: Vector3, b: Vector3) -> CollisionShape3D:
		var body := StaticBody3D.new()
		body.collision_layer = main.ROCK
		var s := BoxShape3D.new()
		s.size = (b - a).abs()
		shape(body, s, Transform3D(Basis(), (a + b) * 0.5))
		add_child(body)
		return body.get_child(0)

	func post(at: Vector3, r: float, tall: float) -> void:
		var body := StaticBody3D.new()
		body.collision_layer = main.ROCK
		var s := CylinderShape3D.new()
		s.radius = r
		s.height = tall
		shape(body, s, Transform3D(Basis(), at + Vector3.UP * tall * 0.5))
		add_child(body)

	func column(at: Vector3, size: float, mirrored := true) -> void:
		lay("Sanctuary_Column", Transform3D(Basis(Vector3.UP, at.x * 3.0 + at.z).scaled(Vector3.ONE * size), at))
		post(at, 0.60 * size, 4.0 * size)
		if mirrored:
			posts.append(Vector3(at.x, 0.55 * size, at.z))

	# pieces of a wall from a to b; the face looks to the right hand of whoever goes that way
	func wall(a: Vector3, b: Vector3, tall: float) -> void:
		var many := maxi(roundi(a.distance_to(b) / 2.5), 1)
		var on := (b - a) / many
		var x := on.normalized()
		var face := Basis(x * on.length() * 0.5, Vector3.UP * tall / 3.0, x.cross(Vector3.UP))
		for i in many:
			lay("Plaster_Wall_2m", Transform3D(face, a + on * (i + 0.5)))

	func walls(a: Vector3, b: Vector3, tall: float, times: int) -> void:  # one row over the other
		for i in times:
			wall(a + Vector3.UP * tall * i, b + Vector3.UP * tall * i, tall)

	func slabs(area: Rect2, y: float, piece: float, thing := "Flagstone_2m", skip := Callable()) -> void:  # a floor, or seen from below a roof
		var nx := maxi(roundi(area.size.x / piece), 1)
		var nz := maxi(roundi(area.size.y / piece), 1)
		var one := Vector2(area.size.x / nx, area.size.y / nz)
		for i in nx:
			for k in nz:
				var at := Vector3(area.position.x + (i + 0.5) * one.x, y, area.position.y + (k + 0.5) * one.y)
				if skip.is_valid() and skip.call(at):
					continue
				var half := PI * ((i * 5 + k * 3) % 2)  # not the same stone everywhere
				lay(thing, Transform3D(Basis(Vector3.UP, half) * Basis.from_scale(Vector3(one.x * 0.5, 1.0, one.y * 0.5)), at))

	func stone(top: Vector3, size: Vector3, solid := true) -> void:  # hewn slabs, one on the other; "top" is the middle of the upper side
		var many := maxi(roundi(size.y / 0.16), 1)
		for i in many:
			var less := 0.05 if i % 2 else 0.0  # every second one stands back a little
			var on := (
				Basis(Vector3.UP, PI * (i % 2))
				* Basis.from_scale(Vector3((size.x - less) * 0.5, size.y / many / 0.13, (size.z - less) * 0.5))
			)
			lay("Flagstone_2m", Transform3D(on, top - Vector3.UP * size.y * i / many))
		if solid:
			var a := top - Vector3(size.x * 0.5, size.y, size.z * 0.5)
			block(a, a + size)

	func rim(middle: Vector3, inner: float, outer: float) -> void:  # a flat ring of stones, where a round roof meets a square one
		var many := ceili(TAU * outer / 2.4)
		for i in many:
			var on := Basis(Vector3.UP, i * TAU / many)
			var piece := on * Basis.from_scale(Vector3(TAU * outer / many * 0.51, 1.0, (outer - inner) * 0.5))
			lay(
				"Flagstone_2m",
				Transform3D(piece, middle + on * Vector3(0, 0, (inner + outer) * 0.5) + Vector3.UP * (0.10 + 0.006 * (i % 2)))
			)

	func dome(middle: Vector3, r: float, rise: float, piece: float, hole := 0.0) -> void:  # rings of slabs, leaning in more and more. hole: radius left open at the top
		var ball := (r * r + rise * rise) / (2.0 * rise)
		var all := asin(minf(r / ball, 1.0))
		var rows := roundi(ball * all / piece)
		for k in rows:
			var a := all * (k + 0.5) / rows
			var out := ball * sin(a)
			if out < maxf(hole, 0.1):
				continue
			var many := maxi(ceili(TAU * ball * sin(all * (k + 1.0) / rows) / piece), 3)
			for i in many:
				var on := Basis(Vector3.UP, (i + 0.5 * (k % 2)) * TAU / many)
				var leans := on * Basis(Vector3.RIGHT, a) * Basis.from_scale(Vector3(piece * 0.52, 1.0, ball * all / rows * 0.52))
				lay(
					"Flagstone_2m", Transform3D(leans, middle + on * Vector3(0, 0, out) + Vector3.UP * (ball * cos(a) - ball + rise + 0.13))
				)

	func burn(thing: String, at: Vector3, turn := 0.0, size := 1.0) -> void:  # a candle or lantern, and its light
		later(thing, at, turn, false, size)
		flames.append(at + Vector3.UP * (0.30 if thing == "Beeswax_Candles" else 0.36) * size)

	func door(at: Vector3, size: float) -> void:  # the leaf turns away from whoever comes from the vestibule
		var d := {"open": false, "at": at}
		doors.append(d)
		jobs.append(
			func() -> void:
				d.door = put("Sun_Door", at, 0.0, true, 1.0, 0.0, size)
				d.leaf = d.door.get_node("Swing") if d.door else null
				var shut := _wall_off(at + Vector3(-0.65 * size, 0, -0.1), at + Vector3(0.65 * size, 2.25 * size, 0.2))
				shut.disabled = d.open
				d.shut = shut
		)

	func open_(d: Dictionary, now: bool, at_once: bool) -> void:
		d.open = now
		if d.has("shut"):
			d.shut.set_deferred("disabled", now)  # while it turns one walks through it, so that nobody is ever pushed or caught
		if at_once and d.get("leaf"):
			d.leaf.rotation.y = preload("sanctuary.gd").LEAF if now else 0.0

	func veil(at: Vector3, size: Vector2, side: int) -> void:  # black in a doorway while the room behind it is not drawn. side: 1 the way on, -1 the way back
		jobs.append(func() -> void: veils.append([night(at, size), side]))

	func pool(area: Rect2, y: float, round_ := Vector3.ZERO) -> void:  # the water. round_: x, radius, z of a round one
		jobs.append(
			func() -> void:
				water = ShaderMaterial.new()
				water.shader = load("res://shaders/remembrance_water.gdshader")
				var q := PlaneMesh.new()
				q.size = area.size
				var e := MeshInstance3D.new()
				e.mesh = q
				e.material_override = water
				e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				e.position = Vector3(area.get_center().x, y, area.get_center().y)
				shell.add_child(e)
				var s: Vector3 = main.SANCTUARY
				water.set_shader_parameter("round_", Vector4(round_.x + s.x, round_.z + s.z, round_.y, 0))
		)

	func lit(values: Dictionary, more: Array[Vector4] = []) -> void:  # the last job of a room: its lamps, for the things and for the water. more: what shines but is no flame, not seen in the water
		var r: Dictionary = quest.State.quest.rooms[name_]
		var s: Vector3 = main.SANCTUARY
		var burning := PackedVector4Array()
		for i in flames.size():
			burning.append(Vector4(flames[i].x + s.x, flames[i].y + s.y, flames[i].z + s.z, fposmod(i * 0.381 + 0.13, 0.98) + 0.01))
		var all := burning.duplicate()
		all.append_array(PackedVector4Array(more))
		burning.resize(12)
		all.resize(12)
		var now := {"lamps": all, "hall_box": Vector4(r.x[0] + s.x, r.z[0] + s.z, r.x[1] + s.x, r.z[1] + s.z), "hall_high": high}
		now.merge(values)
		quest.kit.light(look, now)
		known = "?"
		follow.call_deferred(quest.snap)  # what was told before the room stood
		if water:
			var round_ := PackedVector4Array()
			for p in posts:
				round_.append(Vector4(p.x + s.x, p.z + s.z, p.y, 0))
			round_.resize(12)
			water.set_shader_parameter("flames", burning)
			water.set_shader_parameter("columns", round_)
			water.set_shader_parameter("box", now.hall_box)
			water.set_shader_parameter("high", high)
			for k: String in ["hall_up", "hall_down", "hall_air", "candle", "candle_strong"]:
				if values.has(k):
					water.set_shader_parameter(k, values[k])

	func beam(a: Vector3, b: Vector3, wide: Vector2, strong: float, color: Color) -> void:  # light one sees in the air, see remembrance_beam.gdshader
		jobs.append(
			func() -> void:
				var q := PlaneMesh.new()
				q.orientation = PlaneMesh.FACE_Z
				q.size = Vector2(2, 1)
				q.center_offset = Vector3(0, 0.5, 0)
				q.subdivide_depth = 11
				var e := MeshInstance3D.new()
				e.mesh = q
				var m := ShaderMaterial.new()
				m.shader = load("res://shaders/remembrance_beam.gdshader")
				var s: Vector3 = main.SANCTUARY
				m.set_shader_parameter("begin", Vector4(a.x + s.x, a.y, a.z + s.z, wide.x))
				m.set_shader_parameter("end", Vector4(b.x + s.x, b.y, b.z + s.z, wide.y))
				m.set_shader_parameter("color", color)
				m.set_shader_parameter("strong", strong)
				m.set_shader_parameter("fades", 1.0)
				e.material_override = m
				e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				e.custom_aabb = AABB(a, Vector3.ZERO).expand(b).grow(2.0)
				shell.add_child(e)
		)

	func ring(at: Vector3, strong := 1.0) -> void:  # goes out over the water
		if rings.size() >= 8:
			rings.pop_front()
		rings.append({"at": at, "t": 0.0, "strong": strong})

	func sun_over(at: Vector3, text: String, reach: float, use: Callable, when := Callable(), more := {}) -> Dictionary:  # an offer
		var o := {"at": at + main.SANCTUARY, "text": text, "reach": reach, "use": use}
		if when.is_valid():
			o.when = when
		o.merge(more)
		offers.append(o)
		return o

	func ripples(dt: float) -> void:
		if water == null:
			return
		var still: bool = quest.calm()
		var out := PackedVector4Array()
		var s: Vector3 = main.SANCTUARY
		for r in rings:
			r.t += dt
			# little motion: the rings stand there and fade
			var far: float = 3.2 if still else 0.7 + r.t * 2.6
			var much: float = (smoothstep(0.0, 0.5, r.t) if still else 1.0) * (1.0 - smoothstep(1.2, 3.4, r.t)) * r.strong
			out.append(Vector4(r.at.x + s.x, r.at.z + s.z, far, much))
		out.resize(8)
		rings = rings.filter(func(r: Dictionary) -> bool: return r.t < 3.5)
		water.set_shader_parameter("rings", out)
		water.set_shader_parameter("still", 1.0 if still else 0.0)

	func shown() -> bool:
		return quest.warming or absi(here() - number) <= 1

	func room(_dt: float) -> void:  # each frame while it can be seen
		pass

	func comes(_in: bool) -> void:  # one has come in, or has left
		pass

	func follow(s: Dictionary) -> void:
		snap = s

	func tick(dt: float) -> void:
		shell.visible = shown()
		if shell.visible:
			for v: Array in veils:
				v[0].visible = not quest.warming and signi(number - here()) == v[1]
			room(dt)
			ripples(dt)
			for d in doors:
				if d.get("leaf"):
					var to: float = preload("sanctuary.gd").LEAF if d.open else 0.0
					d.leaf.rotation.y = to if quest.calm() else lerpf(d.leaf.rotation.y, to, 1.0 - exp(-dt * 2.6))
		_step_in(here() == number and not quest.warming)

	func leave() -> void:
		shell.visible = false
		_step_in(false)

	func _step_in(now: bool) -> void:
		if now == inside:
			return
		inside = now
		if inside:
			sings = quest.play("water", null, false)
		elif is_instance_valid(sings):
			sings.queue_free()
		comes(inside)


var curtain: Node3D


func _init() -> void:
	space = 3
	look = "vestibule"
	shell = Node3D.new()


func _ready() -> void:
	position = main.SANCTUARY
	add_child(shell)
	# the floor of all rooms, there before anything can be seen: nobody ever falls
	var body := StaticBody3D.new()
	var floor_ := BoxShape3D.new()
	floor_.size = Vector3(400, 2, 260)
	shape(body, floor_, Transform3D(Basis(), Vector3(90, -1, -30)))
	add_child(body)


func plan() -> void:
	for x: float in [-3.0, -1.0, 1.0, 3.0]:
		for z: float in [-3.0, -1.0, 1.0, 3.0]:
			var tiles := "Mosaic_2m" if absf(x) < 2.0 and absf(z) < 2.0 else "Flagstone_2m"
			jobs.append(put.bind(tiles, Vector3(x, 0, z), 0.0, false))
			jobs.append(put.bind("Flagstone_2m", Vector3(x, HIGH + 0.12, z)))
		if absf(x) > 2.0:  # between them the arch into the hall, see hall.gd
			jobs.append(put.bind("Plaster_Wall_2m", Vector3(x, 0, -4.06)))
		for s: float in [-1.0, 1.0]:
			jobs.append(put.bind("Plaster_Wall_2m", Vector3(s * 4.06, 0, x), -90.0 * s))
	# the way out: a low dark door, as wide and as high as the one at the foot of the stair
	for s: float in [-1.0, 1.0]:
		jobs.append(put.bind("Plaster_Wall_2m", Vector3(s * 2.0, 0, 4.06), 180.0))
		jobs.append(put.bind("Plaster_Wall_2m", Vector3(s * 3.2, 0, 4.07), 180.0))
		jobs.append(put.bind("Plaster_Wall_2m", Vector3(s * (Desert.HALF + 0.12), 0, 5.06), -90.0 * s))
	jobs.append(put.bind("Plaster_Wall_2m", Vector3(0, 1.98, 4.06), 180.0))
	jobs.append(put.bind("Plaster_Wall_2m", Vector3(0, 0, 6.2), 180.0))
	jobs.append(night.bind(Vector3(0, 0, Desert.INNER + Desert.STEP + 0.15), Vector2(2.2, 2.1)))
	jobs.append(put.bind("Flagstone_2m", Vector3(0, 0, 5.0), 0.0, false))
	jobs.append(put.bind("Flagstone_2m", Vector3(0, 2.1, 5.2)))
	for i in FLAMES.size():
		jobs.append(put.bind("Beeswax_Candles" if i < 2 else "Pierced_Lantern", FLAMES[i], i * 50.0, false))
	jobs.append(light)


func light() -> void:
	var lamps := PackedVector4Array()
	lamps.resize(12)
	for i in FLAMES.size():
		var p: Vector3 = FLAMES[i] + main.SANCTUARY + Vector3.UP * 0.36
		lamps[i] = Vector4(p.x, p.y, p.z, fposmod(i * 0.381 + 0.13, 1.0))
	quest.kit.light(look, {"lamps": lamps})


func tick(_dt: float) -> void:
	var p: Vector3 = main.walker.position - main.SANCTUARY
	shell.visible = quest.warming or room_at(p.z) <= 1 and absf(p.x) < 60.0
	dark = 1.0 - smoothstep(0.08, 1.2, Desert.INNER + Desert.STEP - p.z) if absf(p.x) < Desert.HALF else 0.0


func follow(s: Dictionary) -> void:  # whoever stands behind a door that is shut for the own run stands outside again: the run was left, or it is another one
	if quest.warming or main.space_at(main.walker.position) != 3 or s.get("id", "") == "":
		return
	var p: Vector3 = main.walker.position - main.SANCTUARY
	var may := 3 if s.get("echo_solved", false) else 2 if s.get("hall_open", false) else 1
	if absf(p.x) < 60.0 and room_at(p.z) > may and p.z < LINES[may] - 0.8:
		quest.outside()
