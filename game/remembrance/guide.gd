extends Node3D
# The Shadow Guide: whoever calls the wind at a marker is led over the dunes to the next one.
# Where it is on its way, how fast, and whether it waits, is decided by the host (state.gd, _go_ahead()) and heard twice a second. Here it only gets a body: it walks on evenly between two messages,
# sets its feet where the prints will lie, stands on the sand one sees, turns to whoever follows, points on, forms out of sand and falls back into it.
# The way itself is built with the land (land/dune/dune_way.py). Nobody can bump into it, and no height is ever changed: its prints are only drawn (dune.gd, tread()).
#     hear(step)    from the bridge: leg, centimetres, centimetres a second, what it does; empty: it is gone
#     call_(leg)    the wind has been called: sand flies, and beside the true one goes a false one, who leaves no prints
const STEP := 0.82  # metres from one foot to the other
const REST := 0.62  # so much of a step before and after it a foot stands still
const WIDE := 0.105  # so far beside the middle it sets them
const MARKS := 48  # as in dune.gdshaderinc
const FALSE_END := 10.9  # so far from the marker the false one gets: up to there its way is free (land/dune/dune_way.py)
const APART := 3.6  # so many metres from the true one it comes out of the sand: nobody takes the two for one
const LATEST := 7.2  # but never further from the marker than this: it would be gone before one has seen it
const ANKLE := 0.19
const HIP := Vector3(0, 0.9, 0)
const ARM := Vector3(0.157, -0.54, 0.118)  # from the shoulder of its left arm to the hand, as it is made
const SILENT := 6.0  # seconds without a word of the host: it is gone
var quest: Node3D
var main: Node3D
var looks := {}  # surface -> material
var true_: Figure
var false_: Figure
var false_goes := 0.0  # metres
var leg := -1
var to := 0.0  # where it is by the last word of the host, carried on since
var pace := 0.0
var state := 0  # 1: it waits, 2: at the end of its leg
var there := false  # there is a guide
var heard := 0.0  # seconds since the last word
var idle := 0.0  # seconds it has stood
var marks := PackedVector4Array()  # x, z in the world, turn, the foot times how deep: the newest last
var next := 0  # the next foot to be set
var left := 0.0  # seconds since it is gone
var said := 0.0
var puff: MultiMeshInstance3D  # low sand
var blows := 99.0  # seconds since the wind was called
var was := ""  # the run


# ---- one body
class Figure:
	extends Node3D
	var guide: Node3D
	var parts := {}
	var line: PackedVector3Array  # from the middle of the desert, a metre from one to the next
	var s := 0.0
	var v := 0.0
	var seen := 0.0
	var face := 0.0  # radians; its front is +z
	var turns := 0.0  # and how fast it turns
	var look := Vector2.ZERO  # the hood: turn and lift
	var arm := 0.0  # 0 to 1: it points
	var hand := 1.0  # with which arm: -1 its right one
	var twist := 0.0
	var walks := 0.0  # 0 stands, 1 walks
	var drag := Vector3.ZERO
	var feet := [{}, {}]  # at, turn: where they are; from, t: a step on the spot
	var time := 0.0

	func _init(g: Node3D) -> void:
		guide = g
		visible = false
		var m: Node3D = g.quest.kit.make("Shadow_Guide")
		if m == null:
			return
		for e: MeshInstance3D in m.get_children():
			m.remove_child(e)
			add_child(e)
			parts[str(e.name)] = e
			e.set_meta("at", e.position)
			var made: PackedStringArray = e.mesh.get_meta("made")
			for i in made.size():
				e.set_surface_override_material(i, g.surface(made[i]))
			e.set_instance_shader_parameter(&"cloth", {"Mantle": 1.0, "Hood": 0.3, "SleeveL": 0.6, "SleeveR": 0.6}.get(str(e.name), 0.0))
		m.free()

	func at(m: float) -> Vector3:
		var i := clampi(floori(m), 0, line.size() - 2)
		return line[i].lerp(line[i + 1], clampf(m - i, 0.0, 1.0))

	func on(m: float) -> Vector3:  # which way it goes there
		var d := at(minf(m + 0.8, line.size() - 1.0)) - at(maxf(m - 0.8, 0.0))
		return Vector3(d.x, 0, d.z).normalized()

	func fall(j: int) -> Transform3D:  # where foot number j stands, level. Even ones are the right foot
		var m := clampf(j * STEP, 0.0, line.size() - 1.0)
		var d := on(m)
		var side := 1.0 if posmod(j, 2) == 0 else -1.0
		var p := at(m) + Vector3(-d.z, 0, d.x) * side * WIDE
		return Transform3D(Basis(Vector3.UP, atan2(d.x, d.z) - side * 0.07), guide.ground(p))

	func begin(way: PackedVector3Array, from: float, turn: float) -> void:
		line = way
		s = from
		v = 0.0
		face = turn
		turns = 0.0
		walks = 0.0
		arm = 0.0
		look = Vector2.ZERO
		for f in 2:
			feet[f] = {"at": beside(f), "turn": face, "t": 1.0, "lift": 0.0, "tip": 0.0}

	func beside(f: int) -> Vector3:  # where a foot belongs while it stands
		var side := 1.0 if f == 0 else -1.0
		return guide.ground(at(s) + Vector3(-cos(face), 0, sin(face)) * side * 0.14 + Vector3(sin(face), 0, cos(face)) * side * 0.03)

	func walking(f: int) -> Dictionary:
		var c := (s / STEP - f + REST) / 2.0
		var r := (c - floorf(c)) * 2.0
		var j := f + 2 * floori(c)
		var a := fall(j)
		if r < REST * 2.0:
			var p := r / (REST * 2.0)
			return {
				"at": a.origin,
				"turn": a.basis.get_euler().y,
				"lift": 0.0,
				"tip": 0.55 * smoothstep(0.62, 1.0, p) - 0.22 * (1.0 - smoothstep(0.0, 0.16, p)),
				"down": true
			}
		var q := (r - REST * 2.0) / (2.0 - REST * 2.0)
		var b := fall(j + 2)
		return {
			"at": guide.ground(a.origin.lerp(b.origin, smoothstep(0.0, 1.0, q))),
			"turn": lerp_angle(a.basis.get_euler().y, b.basis.get_euler().y, q),
			"lift": 0.10 * sin(PI * q),
			"tip": lerpf(0.55, -0.22, smoothstep(0.0, 0.9, q)),
			"down": false
		}

	func step(f: int, dt: float) -> void:
		var foot: Dictionary = feet[f]
		if v > 0.12:
			var w := walking(f)
			var off: Vector3 = foot.get("off", foot.at - w.at if not foot.get("walks", false) else Vector3.ZERO)
			if not foot.get("walks", false):
				off = foot.at - w.at
				foot.turned = wrapf(foot.turn - w.turn, -PI, PI)
			var k := 1.0 if w.down else exp(-dt * 9.0)  # only in the air it finds back to where it belongs
			foot.off = Vector3(off.x, 0, off.z) * k
			foot.turned = foot.get("turned", 0.0) * k
			foot.at = guide.ground(w.at + foot.off)
			foot.turn = w.turn + foot.turned
			foot.lift = w.lift
			foot.tip = w.tip
			foot.walks = true
			foot.t = 1.0
			return
		foot.walks = false
		if foot.t >= 1.0:
			foot.lift = move_toward(foot.lift, 0.0, dt * 0.5)
			foot.tip = move_toward(foot.tip, 0.0, dt * 2.0)
			var goal := beside(f)
			if feet[1 - f].t >= 1.0 and (foot.at.distance_to(goal) > 0.10 or absf(wrapf(foot.turn - face, -PI, PI)) > 0.42):
				foot.from = foot.at
				foot.turned_from = foot.turn
				foot.t = 0.0
			return
		foot.t = minf(foot.t + dt / 0.36, 1.0)
		var k := smoothstep(0.0, 1.0, foot.t)
		foot.at = guide.ground((foot.from as Vector3).lerp(beside(f), k))
		foot.turn = lerp_angle(foot.turned_from, face, k)
		foot.lift = 0.055 * sin(PI * foot.t)
		foot.tip = 0.25 * sin(PI * foot.t)

	# where: what it looks at; far: which way its body wants to look; points: 0 to 1, and to where
	func pose(dt: float, turn: float, where: Vector3, glance: float, points: float, target: Vector3) -> void:
		visible = seen > 0.004
		if not visible or parts.is_empty():
			return
		time += dt
		var calm: bool = guide.quest.calm()
		var p: Vector3 = guide.ground(at(s))
		var off := wrapf(turn - face, -PI, PI)
		turns = lerpf(turns, clampf(off * 3.2, -2.3, 2.3), 1.0 - exp(-dt * 7.0))
		face = wrapf(face + turns * dt, -PI, PI)
		walks = move_toward(walks, smoothstep(0.1, 1.6, v), dt * 3.0)
		arm = move_toward(arm, points, dt * 0.9)
		for f in 2:
			step(f, dt)
		var stand := Transform3D(Basis(Vector3.UP, face), p)
		var back := stand.affine_inverse()
		# the hood follows the eye, the shoulders help it
		var q := back * where - Vector3(0, 1.62, 0)
		var wish := Vector2(clampf(atan2(q.x, q.z), -1.75, 1.75), clampf(atan2(q.y, Vector2(q.x, q.z).length()), -0.35, 0.3)) * glance
		look = look.lerp(wish, 1.0 - exp(-dt * 3.6))
		twist = look.x * 0.38
		var u := s / STEP * PI
		var ahead := on(s)
		var up: float = guide.ground(p + ahead * 0.5).y - guide.ground(p - ahead * 0.5).y
		var lean := walks * (0.055 + clampf(up, -0.15, 0.3) * 0.45)
		var breath := (1.0 - walks) * sin(time * 1.7)
		var hips := Basis.from_euler(Vector3(lean, twist * 0.5 + walks * 0.06 * sin(u), walks * 0.022 * cos(u)))
		var trunk := Transform3D(hips, HIP - hips * HIP + Vector3(walks * -0.022 * cos(u), walks * (0.018 * cos(2.0 * u) - 0.02), 0))
		var chest := trunk * Transform3D(Basis.from_euler(Vector3(0.012 * breath, 0, 0)), Vector3(0, 0.004 * breath, 0))
		put("Mantle", stand * chest, Basis())
		var neck := Basis.from_euler(Vector3(-look.y - lean * 0.5 + 0.03 * walks * sin(2.0 * u), look.x - twist * 0.5, 0.05 * look.x))
		put("Hood", stand * chest, neck)
		var swing := walks * 0.30 * sin(u)
		var there: Vector3 = (stand * chest).affine_inverse() * target
		if arm <= 0.0:  # it points with the arm on that side, and does not change it on the way
			hand = 1.0 if there.x > 0.0 else -1.0
		for side: float in [-1.0, 1.0]:
			var n := "SleeveL" if side < 0.0 else "SleeveR"
			var hangs := Quaternion.from_euler(Vector3(-side * swing - 0.04, 0, -side * 0.02 * breath))
			if side == hand and arm > 0.0:
				var aim: Vector3 = there - parts[n].get_meta("at")
				aim.y = clampf(aim.y, -0.12 * aim.length(), 0.05 * aim.length())
				hangs = hangs.slerp(Quaternion((ARM * Vector3(side, 1, 1)).normalized(), aim.normalized()), smoothstep(0.0, 1.0, arm))
			put(n, stand * chest, Basis(hangs))
		var stood := []
		for f in 2:
			var foot: Dictionary = feet[f]
			var lies := slope(foot.at) * Basis(Vector3.UP, foot.turn)
			var tipped := lies * Basis(Vector3.RIGHT, foot.tip)
			var edge := Vector3(0, -ANKLE, 0.13 if foot.tip > 0.0 else -0.09)  # it rolls over the ball, and comes down with the heel
			var sole: Vector3 = foot.at + lies * Vector3(0, 0, edge.z) + Vector3.UP * foot.lift
			parts["BootL" if f == 0 else "BootR"].transform = Transform3D(tipped, sole - tipped * edge)
			stood.append(sole + main_())
		# the cloth: it hangs after the body, and the legs push it
		var goes := ahead * v if not calm else ahead * v * 0.5
		drag = drag.lerp(goes + Vector3(cos(face), 0, -sin(face)) * turns * -0.3, 1.0 - exp(-dt * 2.6))
		for n: String in parts:
			var e: MeshInstance3D = parts[n]
			e.set_instance_shader_parameter(&"foot_a", stood[0])
			e.set_instance_shader_parameter(&"foot_b", stood[1])
			e.set_instance_shader_parameter(&"root", Vector4(p.x + main_().x, p.y, p.z + main_().z, seen))
			e.set_instance_shader_parameter(&"drag", Vector4(drag.x, 0.35 if calm else 1.0, drag.z, walks))

	func main_() -> Vector3:
		return guide.main.DESERT

	func put(n: String, on_: Transform3D, basis_: Basis) -> void:
		parts[n].transform = on_ * Transform3D(basis_, parts[n].get_meta("at"))

	func slope(p: Vector3) -> Basis:
		var x: float = guide.ground(p + Vector3(0.12, 0, 0)).y - guide.ground(p - Vector3(0.12, 0, 0)).y
		var z: float = guide.ground(p + Vector3(0, 0, 0.12)).y - guide.ground(p - Vector3(0, 0, 0.12)).y
		return Basis(Quaternion(Vector3.UP, Vector3(-x, 0.24, -z).normalized()))


func _init(q: Node3D) -> void:
	quest = q
	main = q.main


func jobs() -> Array[Callable]:
	return [
		func() -> void:
			true_ = Figure.new(self)
			add_child(true_),
		func() -> void:
			false_ = Figure.new(self)
			add_child(false_),
		sand
	]


func surface(n: String) -> ShaderMaterial:  # the pictures of the kit in a shader of its own
	if looks.has(n):
		return looks[n]
	var from: ShaderMaterial = quest.kit.mats.desert[n]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/remembrance_guide.gdshader")
	for k: String in ["base", "relief", "orm", "tint", "rough", "metal"]:
		var v: Variant = from.get_shader_parameter(k)
		if v != null:
			m.set_shader_parameter(k, v)
	m.set_shader_parameter("dark", 1.0 if n == "Jet" else 0.0)
	looks[n] = m
	return m


func sand() -> void:
	var one := PlaneMesh.new()
	one.size = Vector2(2, 2)
	one.subdivide_width = 15
	one.subdivide_depth = 15
	puff = MultiMeshInstance3D.new()  # three sheets over each other; the shader lays them over the ground
	puff.multimesh = MultiMesh.new()
	puff.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	puff.multimesh.mesh = one
	puff.multimesh.instance_count = 3
	puff.material_override = ShaderMaterial.new()
	puff.material_override.shader = load("res://shaders/remembrance_gust.gdshader")
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puff.custom_aabb = AABB(Vector3(-6, -4, -6), Vector3(12, 9, 12))
	puff.visible = false
	add_child(puff)


func ground(p: Vector3) -> Vector3:  # from the middle of the desert
	return Vector3(p.x, main.ground_at(p.x + main.DESERT.x, p.z + main.DESERT.z), p.z)


func way(i: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p: Vector3 in quest.State.way[i]:
		out.append(p - main.DESERT)
	return out


# ---- what the host says
func hear(step: PackedInt32Array) -> void:
	heard = 0.0
	if step.is_empty() or true_ == null:
		there = false
		return
	var s := step[1] / 100.0
	pace = step[2] / 100.0
	state = step[3]
	to = s
	if not there or step[0] != leg or absf(s - true_.s) > 4.0:  # called, called again, or we come to it on its way
		place(step[0], s)
	there = true


func place(i: int, s: float) -> void:
	leg = i
	true_.seen = 0.0
	var line := way(i)
	true_.begin(line, s, 0.0)
	true_.face = turn_to(line[clampi(floori(s), 0, line.size() - 1)], eye())
	true_.begin(line, s, true_.face)
	idle = 0.0
	next = ceili(s / STEP) + (1 if s <= 0.0 else 0)
	if s > STEP:  # what it has left before we came
		marks.clear()
		for j in range(maxi(1, next - MARKS), next):
			mark(j)
		show_marks()


func call_(i: int) -> void:
	blows = 0.0
	if false_ == null or i >= quest.State.false_ways.size() or quest.State.false_ways[i] == null:
		return
	var a: float = quest.State.false_ways[i]
	var from: Vector3 = quest.State.place("marker_%d" % i) - main.DESERT
	var line := PackedVector3Array()
	var way := Vector3(cos(a), 0, sin(a))
	var other: Vector3 = quest.State.on_way(i, 0.0) - main.DESERT - from
	var begins := 1.9
	while begins < LATEST and (way * begins).distance_to(Vector3(other.x, 0, other.z)) < APART:
		begins += 0.1
	false_goes = FALSE_END - begins
	for k in ceili(false_goes) + 1:
		line.append(ground(from + way * (begins + k)))
	false_.begin(line, 0.0, atan2(cos(a), sin(a)))
	false_.seen = 0.004


func turn_to(from: Vector3, p: Vector3) -> float:
	return atan2(p.x - from.x, p.z - from.z)


func eye() -> Vector3:  # of whoever of the run is nearest to it
	var out: Vector3 = main.walker.position
	var middle: Vector3 = true_.position + main.DESERT
	if not true_.line.is_empty():
		middle = true_.at(true_.s) + main.DESERT
	for id: int in quest.snap.get("members", []):
		if main.net.players.has(id) and main.net.players[id].get("at") is Vector3 and id != main.net.me:
			if main.net.players[id].at.distance_to(middle) < out.distance_to(middle):
				out = main.net.players[id].at
	return out - main.DESERT + Vector3.UP * 1.6


# ---- its prints
func mark(j: int) -> void:
	var f := true_.fall(j)
	var side := 1.0 if posmod(j, 2) == 0 else -1.0
	marks.append(Vector4(f.origin.x + main.DESERT.x, f.origin.z + main.DESERT.z, f.basis.get_euler().y + PI, side))
	if marks.size() > MARKS:
		marks = marks.slice(marks.size() - MARKS)


func show_marks(strong := 1.0) -> void:
	var out := marks.duplicate()
	for i in out.size():
		out[i].w *= strong * smoothstep(-1.0, 18.0, float(i + MARKS - out.size()))
	main.dune.tread(out)


# ---- each frame
func tick(dt: float) -> void:
	if true_ == null or puff == null:
		return
	if was != quest.snap.get("id", ""):  # another run has another guide
		was = quest.snap.get("id", "")
		away()
	heard += dt
	if there and heard > SILENT:
		there = false
	blows += dt
	walk(dt)
	if false_.seen > 0.0:
		false_.v = 2.6 * smoothstep(0.0, 0.8, blows - 0.6)
		false_.s = minf(false_.s + false_.v * dt, false_goes)
		false_.seen = clampf(blows / 1.6, 0.005, 1.0) * (1.0 - smoothstep(false_goes * 0.45, false_goes - 0.6, false_.s))
		false_.pose(dt, turn_to(Vector3.ZERO, false_.on(false_.s)), Vector3.ZERO, 0.0, 0.0, Vector3.ZERO)
	drift()
	reach(dt)


func walk(dt: float) -> void:
	var g := true_
	if g.line.is_empty():
		return
	if there:
		if state & 1:  # it is coming to a stop, as with the host
			pace = move_toward(pace, 0.0, dt * quest.State.STOPS)
		to = minf(to + pace * dt, g.line.size() - 1.0)
		var off := to - g.s
		g.v = maxf(pace + clampf(off * 1.6, -1.2, 1.5), 0.0) if pace > 0.0 or absf(off) > 0.06 else 0.0
		g.s = minf(g.s + g.v * dt, g.line.size() - 1.0)
	else:
		g.v = move_toward(g.v, 0.0, dt * 3.0)
		g.s = minf(g.s + g.v * dt, g.line.size() - 1.0)
	g.seen = move_toward(g.seen, 1.0 if there else 0.0, dt / (2.2 if quest.calm() else 1.5))
	if g.seen <= 0.0:
		g.visible = false
	else:
		var stands := g.v < 0.12
		idle = idle + dt if stands else 0.0
		var sees := eye()
		var here := g.at(g.s)
		var goes := turn_to(Vector3.ZERO, g.on(g.s))
		var back := turn_to(here, sees)
		var points := 0.0
		var target := onward()
		var turn := goes
		var glance := 0.0
		if stands:
			# it turns round, and after some seconds says once more where it goes on
			points = 1.0 if idle > 4.5 and fmod(idle, 9.0) > 4.5 and fmod(idle, 9.0) < 7.6 else 0.0
			glance = 1.0
			turn = back
			if points > 0.0 or g.arm > 0.3:  # half to the way, and the eye goes from one to the other
				turn = lerp_angle(back, turn_to(here, target), 0.55)
				if fmod(idle, 9.0) < 6.0:
					sees = target + Vector3.UP * 1.3
		elif fmod(g.s + 14.0, 27.0) < 4.2 and g.s > 6.0:  # now and then, one looks back
			glance = 1.0
		g.pose(dt, turn, sees, glance, points, target + Vector3.UP * 1.25)
	if there and g.v > 0.0 or next * STEP < g.s:
		var new := false
		while next * STEP <= g.s + REST * STEP * 0.8 and next * STEP < g.line.size() - 1.0 and there:
			mark(next)
			next += 1
			new = true
		if new:
			show_marks()
	if there:
		left = 0.0
	elif not marks.is_empty():  # the wind closes them
		var before := floori(left * 4.0)
		left += dt
		if left > 24.0:
			marks.clear()
			main.dune.tread(marks)
		elif floori(left * 4.0) != before:
			show_marks(1.0 - smoothstep(4.0, 24.0, left))


func onward() -> Vector3:  # what it points at: its way, at the end of a leg the next one, at last the water
	var g := true_
	if g.s < g.line.size() - 6.0:
		return g.at(g.s + 9.0)
	if leg + 1 < quest.State.way.size():
		return quest.State.way[leg + 1][10] - main.DESERT
	return quest.State.place("oasis") - main.DESERT


func drift() -> void:  # the sand it comes from, and what trickles from its hem
	var strong := smoothstep(0.0, 0.5, blows) * (1.0 - smoothstep(2.4, 5.0, blows))
	strong = maxf(strong, true_.seen * (1.0 - true_.seen) * 3.2)
	strong = maxf(strong, 0.30 * true_.seen * true_.walks)
	puff.visible = strong > 0.01 and not quest.calm() and not true_.line.is_empty()
	if not puff.visible:
		return
	var p := ground(true_.at(true_.s))
	puff.position = p
	var wide := lerpf(1.3, 3.6, smoothstep(0.3, 1.0, strong))
	puff.material_override.set_shader_parameter("spot", Vector4(p.x + main.DESERT.x, p.z + main.DESERT.z, wide, strong))


func reach(dt: float) -> void:  # somebody of the run has come to the next stone: the host looks for itself
	said -= dt
	if not there or said > 0.0 or quest.snap.get("stage") != "dunes" or leg != quest.snap.get("cairn", -1):
		return
	if main.walker.position.distance_to(quest.State.place(quest.State.cairn(leg + 1))) < quest.State.quest.reach.reach_cairn - 0.6:
		said = 1.0
		quest.do("reach_cairn", {"cairn": leg + 1})


func away() -> void:
	there = false
	leg = -1
	blows = 99.0
	for f: Figure in [true_, false_]:
		if f:
			f.seen = 0.0
			f.visible = false
	if puff:
		puff.visible = false
	if not marks.is_empty():
		marks.clear()
		main.dune.tread(marks)


func warm(on: bool) -> void:  # once behind the loading picture, with everything it has
	if not on:
		away()
		return
	call_(0)
	false_.seen = 1.0
	place(0, 3.0)
	true_.seen = 0.6
	heard = 0.0
	pace = 0.0
	to = 3.0
	there = true
	blows = 1.0
