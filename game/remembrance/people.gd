extends Node3D
# The echoes one meets in the desert: two children with a hoop, who still play in Veyrath, and the one who goes ahead over the dunes.
# STAND-INS: all of them are the game's own figure (figure/figure.gd) in the look of a memory (shaders/kit_glass.gdshader), the children smaller and without the hat. There are no models of villagers yet.
# They only come and go softly, never towards the player, and nobody can bump into them.
#     play([a, b, c])    the children run along these places and are gone at the end
#     lead(a, b, true)    somebody walks from a to b; gone(metres) says how far. false: the wrong one, who fades after a few steps
const SMALL := 0.60  # a child against a grown figure
const RUNS := 2.9  # metres a second
const WALKS := 2.4
const HOOP := 0.34  # its radius
const SHY := 4.5  # nearer than that they fade
var quest: Node3D
var main: Node3D
var looks := {}  # kind of cloth -> material
var children: Array[Node3D] = []
var hoop: Node3D
var walkers := []  # two: {body, from, to, s, true_, seen, busy}
var path: Curve3D
var s := 0.0  # how far the children are
var seen := 0.0
var goes := false  # they fade
var turn := 0.0


func _init(q: Node3D) -> void:
	quest = q
	main = q.main


func jobs() -> Array[Callable]:  # each a small piece of work
	var out: Array[Callable] = []
	for i in 2:
		out.append(func() -> void: children.append(body(SMALL * (1.0 - 0.1 * i), true)))
		out.append(
			func() -> void:
				walkers.append(
					{
						"body": body(0.95, false),
						"from": Vector3.ZERO,
						"to": Vector3.ZERO,
						"s": 0.0,
						"seen": 0.0,
						"busy": false,
						"true_": i == 0
					}
				)
		)
	out.append(
		func() -> void:
			hoop = quest.kit.make("Memory_Hoop", "memory")
			if hoop:
				hoop.visible = false
				add_child(hoop)
	)
	return out


func body(tall: float, child: bool) -> Node3D:
	var b: Node3D = main.pattern.copy() if main.pattern else Node3D.new()
	b.scale = Vector3.ONE * tall
	b.visible = false
	b.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(b)
	for e: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
		var kind: String = e.get_meta("kind", "")
		if child and kind in ["stole", "hat"]:
			e.visible = false
		if not looks.has(kind):
			looks[kind] = glass(e.material_override)
		e.material_override = looks[kind]
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return b


func glass(from: Material) -> ShaderMaterial:  # like _surface() in kit.gd
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/kit_glass.gdshader")
	if from is ShaderMaterial and from.get_shader_parameter("base"):
		m.set_shader_parameter("base", from.get_shader_parameter("base"))
	m.next_pass = m.duplicate()
	m.next_pass.set_shader_parameter("only_depth", 1.0)
	m.render_priority = 1
	return m


func show_(b: Node3D, much: float) -> void:
	b.visible = much > 0.004
	b.process_mode = Node.PROCESS_MODE_INHERIT if b.visible else Node.PROCESS_MODE_DISABLED
	if b.visible:
		quest.kit.tell(b, &"seen", much)


# ---- the children
func play(places: Array) -> void:
	path = Curve3D.new()
	for i in places.size():
		var by: Vector3 = (places[mini(i + 1, places.size() - 1)] - places[maxi(i - 1, 0)]) * 0.2
		path.add_point(places[i], -by, by)
	s = 0.0
	seen = 0.0
	goes = false
	quest.play("hoop", places[0] + main.DESERT)


func playing() -> bool:
	return path != null


func ground(p: Vector3) -> Vector3:  # from the middle of the desert
	return Vector3(p.x, main.ground_at(p.x + main.DESERT.x, p.z + main.DESERT.z), p.z)


func run(dt: float) -> void:
	var long := path.get_baked_length()
	var calm: bool = quest.calm()
	if not calm:
		s += RUNS * dt
	else:
		s = maxf(s, long * 0.45)  # they only stand there and look at the hoop
		turn += dt
	var eye: Vector3 = main.walker.position - main.DESERT
	var middle := path.sample_baked(minf(s, long))
	if not goes and (s > long - 2.4 or middle.distance_to(eye) < SHY or calm and turn > 5.0):
		goes = true
		quest.play("laughter_fades", middle + main.DESERT)
	seen = move_toward(seen, 0.0 if goes else 1.0, dt * (0.65 if goes else 0.9))
	for i in children.size():
		var at := clampf(s - 1.0 - i * 1.25, 0.0, long)
		var side := (0.35 if i == 0 else -0.45) + 0.12 * sin(s * 1.1 + i * 2.0)
		var a := path.sample_baked(at)
		var ahead := path.sample_baked(minf(at + 0.3, long)) - path.sample_baked(maxf(at - 0.3, 0.0))
		var b := children[i]
		b.position = ground(a + Vector3(-ahead.z, 0, ahead.x).normalized() * side)
		b.rotation.y = atan2(ahead.x, ahead.z)
		if b.has_method("move"):
			b.move(Vector3.ZERO if calm else Vector3(0, 0, RUNS / b.scale.x), false, dt)
		show_(b, seen * (0.0 if s - 1.0 - i * 1.25 < 0.0 else 1.0))
	if hoop:
		var p := path.sample_baked(minf(s, long))
		var on := path.sample_baked(minf(s + 0.3, long)) - path.sample_baked(maxf(s - 0.3, 0.0))
		var stands := Basis(Vector3.UP, atan2(on.x, on.z)) * Basis(Vector3.RIGHT, s / HOOP) * Basis(Vector3(0, 0, 1), PI / 2.0)
		hoop.transform = Transform3D(stands.scaled(Vector3.ONE * HOOP / 0.25), ground(p) + Vector3.UP * HOOP)
		show_(hoop, seen)
	if goes and seen <= 0.0:
		path = null
		turn = 0.0


# ---- the one who goes ahead
func lead(from: Vector3, to: Vector3, true_: bool) -> void:
	if walkers.size() < 2:
		return
	var w: Dictionary = walkers[0 if true_ else 1]
	w.from = from
	w.to = to
	w.s = 0.0
	w.seen = 0.0
	w.busy = true


func gone() -> float:  # metres the true one has made; over a kilometre: nobody walks
	return walkers[0].s if walkers.size() > 0 and walkers[0].busy else 1e4


func go(w: Dictionary, dt: float) -> void:
	var long: float = w.from.distance_to(w.to)
	var on: Vector3 = (w.to - w.from).normalized()
	var calm: bool = quest.calm()
	w.s += WALKS * dt
	var end := long if w.true_ else 7.5
	var at: float = minf(w.s, long)
	if calm:  # stands at the end of its way, and is gone again
		at = end - 1.0
	w.seen = smoothstep(0.0, 1.4, w.s) * (1.0 - smoothstep(end - 3.0, end, w.s)) * (1.0 if w.true_ else 0.75)
	var b: Node3D = w.body
	b.position = ground(w.from + on * at)
	b.rotation.y = atan2(on.x, on.z)
	if b.has_method("move"):
		b.move(Vector3.ZERO if calm else Vector3(0, 0, WALKS / b.scale.x), false, dt)
	show_(b, w.seen)
	if w.s >= end:
		w.busy = false
		show_(b, 0.0)


func tick(dt: float) -> void:
	if path:
		run(dt)
	for w: Dictionary in walkers:
		if w.busy:
			go(w, dt)


func away() -> void:
	path = null
	for b in children:
		show_(b, 0.0)
	if hoop:
		show_(hoop, 0.0)
	for w: Dictionary in walkers:
		w.busy = false
		show_(w.body, 0.0)
