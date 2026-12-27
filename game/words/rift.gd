extends "grave.gd"
# "tak mor", break the land!  The second of the gravest words of Wrath: one blow tears a way open, sixty metres long.
# The first thrust goes down, "tak" burns into the ground before them, and it grows still; pebbles rise. The hands dig in and pull apart, and a glowing hairline shows where it will tear: until the second thrust it follows their eyes.
# The second thrust: "mor" runs along the ground, the land breaks open behind it, and slabs heave up on both sides. Whoever stands on the line is thrown aside and up.
# The slabs stand as cover and as steps, one can climb them; then they sink back. The gap is only seen: the land itself has one height at each place, and under the picture of it one walks on.
# Told are the beginning, and once the line (net/session.gd, WAKE). All else follows from the time: every computer builds the same slabs out of the same number.
enum { BEGIN = 3, TEAR, BREAK }
const HUSH := 0.35
const DIGS := 0.95  # the hands grip
const LOCKS := 1.65  # from here the line stands still: so much warning has whoever stands on it
const SECOND := 2.0
const DONE := 3.5
const FROM := 3.4  # metres before the caller begins the gap
const LONG := 60.0
const FAST := 26.0  # metres a second runs the word
const EVERY := 2.3  # metres between two slabs of one side
const RISE := 0.42  # seconds
const STANDS := 20.0  # then they sink
const SINKS := 5.0
const GONE := 30.0
const HARMS := 45.0  # health in the middle of it (life/life.gd)
const HURTS := 3.0  # metres beside the line
const PUFFS := 14
const FILES := [
	"rift_tak", "rift_strains", "rift_runs", "rift_slab_1", "rift_slab_2", "rift_slab_3", "rift_slab_4", "rift_sinks_1", "rift_sinks_2"
]  # tools/word_sounds.py. A blow comes Cast.LEAD after the beginning of its file
static var sounds := {}
static var kinds := []  # [mesh, hull]
var way := Vector3.FORWARD
var torn := false  # the line is known
var points := PackedVector3Array()  # of the line, one every metre, on the ground
var slabs: Array[Dictionary] = []  # {node, shape, at, where: metres along, tall}
var body := StaticBody3D.new()
var scars: Array[MeshInstance3D] = []  # the gap, in pieces of six metres
var gap := ShaderMaterial.new()
var shine := ShaderMaterial.new()  # the slabs
var puffs: Array[MeshInstance3D] = []
var pebbles := MeshInstance3D.new()
var runner: Cast
var heaves: Array[AudioStreamPlayer3D] = []  # the slabs
var heaved := 0
var take := 0
var deep := AudioStreamPlayer3D.new()  # what the land itself does: "tak" goes in, it strains, it sinks back
var also := AudioStreamPlayer3D.new()  # and at a second place
var runs := AudioStreamPlayer3D.new()  # the tear, where it is
var hit := false


func _init(m: Node3D) -> void:
	super(m)
	title = "tak mor"
	base = Gestures.RIFTS
	series = Gestures.CALL_SERIES
	second = SECOND
	done = DONE


func _ready() -> void:
	if kinds.is_empty():
		_load()
		for n: String in FILES:
			sounds[n] = AudioStreamWAV.load_from_file("res://sound/words/%s.wav" % n)
	body.collision_layer = main.ROCK
	add_child(body)
	gap = Cast.look("rift", 1)
	shine.shader = load("res://words/slab.gdshader")
	shine.set_shader_parameter("glow_color", gap.get_shader_parameter("glow_color"))
	for i in 11:
		var n := MeshInstance3D.new()
		n.mesh = BoxMesh.new()
		(n.mesh as BoxMesh).size = Vector3(7.0, 5.0, 6.4)
		n.material_override = gap
		_hidden(n)
		scars.append(n)
	for i in PUFFS:
		var n := MeshInstance3D.new()
		n.mesh = Cast.chips
		n.material_override = Cast.look("chips", 3)
		n.custom_aabb = AABB(Vector3.ONE * -16.0, Vector3.ONE * 32.0)
		_hidden(n)
		puffs.append(n)
	pebbles.mesh = Cast.chips
	pebbles.material_override = Cast.look("pebbles", 1)
	pebbles.custom_aabb = AABB(Vector3.ONE * -9.0, Vector3.ONE * 18.0)
	_hidden(pebbles)
	for i in 9:
		heaves.append(AudioStreamPlayer3D.new())
	for p: AudioStreamPlayer3D in heaves + ([deep, also, runs] as Array[AudioStreamPlayer3D]):
		p.max_distance = 220.0
		p.bus = BUS
		add_child(p)
	main.net.waked.connect(heard)


func _hidden(n: MeshInstance3D) -> void:
	n.top_level = true
	n.visible = false
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)


static func _load() -> void:  # tools/rift/slabs.py
	var f := FileAccess.open("res://assets/wrath/slabs.bin", FileAccess.READ)
	for i in f.get_32():
		var many := f.get_32()
		var corners := f.get_32() * 3
		var outer := f.get_32()
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(many * 12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(many * 12).to_vector3_array()
		a[Mesh.ARRAY_TEX_UV] = f.get_buffer(many * 8).to_vector2_array()
		var turf := f.get_buffer(many * 4).to_float32_array()
		var color := PackedColorArray()
		for t in turf:
			color.append(Color(t, 0, 0))
		a[Mesh.ARRAY_COLOR] = color
		var hull := f.get_buffer(outer * 12).to_vector3_array()
		a[Mesh.ARRAY_INDEX] = f.get_buffer(corners * 4).to_int32_array()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		kinds.append([m, hull])


# ---- beginning and end
func idle() -> bool:
	return began < 0.0 or since() > GONE


func _thrust() -> void:
	var w: CharacterBody3D = main.walker
	var v := [BEGIN, w.position, _looks(), randi() & 0x7fffffff, main.time]
	begin(0, v[1], v[2], v[3], v[4])
	main.net.wake(v)


func _looks() -> float:
	return main.walker.turn


func begin(who: int, at: Vector3, turn: float, seed_of: int, when: float) -> void:
	clear()
	caller = who
	place = at
	seed_ = seed_of
	began = when
	_line(turn)


func _turned_away() -> void:
	main.net.wake([BREAK])
	clear()


func heard(id: int, v: Array) -> void:
	match v[0]:
		BEGIN:
			if main.words.wake.stone_of(id) > 0.0 or not idle() and began <= v[4]:
				return
			begin(id, v[1], v[2], v[3], v[4])
		TEAR:
			if caller == id and began >= 0.0 and not torn:
				tear(v[1])
		BREAK:
			if caller == id and not torn:
				clear()


func clear() -> void:
	super()
	torn = false
	hit = false
	for q in slabs:
		q.node.queue_free()
		q.shape.queue_free()
	slabs.clear()
	for n: MeshInstance3D in scars + puffs + ([pebbles] as Array[MeshInstance3D]):
		n.visible = false
	if runner:
		runner.stop()
		runner = null
	for p: AudioStreamPlayer3D in heaves + ([deep, also, runs] as Array[AudioStreamPlayer3D]):
		p.stop()


func _line(turn: float) -> void:  # where the land will tear: along the way they look, bent a little, on the ground. It ends at a cliff, in water and at the edge of the island
	way = Vector3(-sin(turn), 0, -cos(turn))
	var side := Vector3(way.z, 0, -way.x)
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var a := r.randf() * TAU
	var b := r.randf() * TAU
	points.clear()
	for i in int(LONG) + 1:
		var u := i / LONG
		var off := (sin(i * 0.21 + a) - sin(a)) * 0.9 * smoothstep(0.0, 0.2, u) + (sin(i * 0.63 + b) - sin(b)) * 0.22
		var p := place + way * (FROM + i) + side * off
		p.y = main.ground_at(p.x, p.z)
		if p.y < -300.0 or main.depth_at(p.x, p.z) > 0.15 or main.space_at(p) != main.space_at(place):
			break
		if points and absf(p.y - points[-1].y) > 1.6 or not points and absf(p.y - place.y) > 4.0:
			break
		points.append(p)
	for i in scars.size():  # each piece has its place on the line; the shader knows the whole way from the points
		var n := scars[i]
		var k := i * 6
		n.set_meta("lies", k + 1 < points.size())
		n.set_instance_shader_parameter(&"from", k)
		if k + 1 >= points.size():
			continue
		var from := points[k]
		var to := points[mini(k + 6, points.size() - 1)]
		var along := (to - from).normalized()
		var out := along.cross(Vector3.UP).cross(along).normalized()
		n.global_transform = Transform3D(Basis(along.cross(out), out, -along), (from + to) * 0.5)
	var row := PackedVector4Array()
	for i in 64:
		var p := points[mini(i, points.size() - 1)] if points else place
		row.append(Vector4(p.x, p.y, p.z, 1.0 if i < points.size() else 0.0))
	gap.set_shader_parameter("line", row)
	gap.set_shader_parameter("ends", float(maxi(points.size() - 1, 1)))


func tear(turn: float) -> void:  # the line is told: now the slabs are made ready under the ground
	_line(turn)
	torn = true
	if points.size() < 4:
		return
	var red: float = main.share_at(place.x, place.z)
	for m: ShaderMaterial in [shine, gap]:
		like_land(main, m, red)
	shine.set_shader_parameter("line", gap.get_shader_parameter("line"))
	shine.set_shader_parameter("ends", gap.get_shader_parameter("ends"))
	var r := RandomNumberGenerator.new()
	r.seed = seed_ + 1
	var last := points.size() - 1.0
	for s: float in [-1.0, 1.0]:
		var where := 1.2 + r.randf() * 0.8
		var before := -1
		while where < last - 0.6:
			var k := r.randi() % kinds.size()
			if k == before:
				k = (k + 1) % kinds.size()
			before = k
			var i := int(where)
			var at := points[i].lerp(points[mini(i + 1, points.size() - 1)], where - i)
			var ahead := (points[mini(i + 2, points.size() - 1)] - points[maxi(i - 2, 0)]).normalized()
			var side := ahead.cross(Vector3.UP).normalized() * s
			var small := lerpf(1.0, 0.62, smoothstep(0.55, 1.0, where / last)) * r.randf_range(0.80, 1.12)
			var foot := at + side * (0.95 + r.randf() * 0.35) * lerpf(1.0, 0.75, where / last)
			foot.y = main.ground_at(foot.x, foot.z)
			# z of the slab looks at the gap; it leans away from it, and a little along
			var b := Basis(Vector3.UP.cross(-side), Vector3.UP, -side)
			b = b.rotated(ahead, s * r.randf_range(0.20, 0.52)).rotated(Vector3.UP, r.randf_range(-0.32, 0.32)).rotated(
				side, r.randf_range(-0.22, 0.22)
			)
			var node := MeshInstance3D.new()
			node.mesh = kinds[k][0]
			node.material_override = shine
			node.top_level = true
			node.visible = false
			add_child(node)
			var shape := CollisionShape3D.new()
			var hull := ConvexPolygonShape3D.new()
			var corners: PackedVector3Array = kinds[k][1].duplicate()  # the array itself is shared by all
			for j in corners.size():
				corners[j] *= small  # physics does not like a body that is scaled
			hull.points = corners
			shape.shape = hull
			shape.disabled = true
			body.add_child(shape)
			slabs.append(
				{
					"node": node,
					"shape": shape,
					"at": Transform3D(b, foot),
					"small": small,
					"where": where,
					"tall": 3.6 * small,
					"late": r.randf_range(0.0, 0.16),
					"still": false
				}
			)
			where += EVERY * r.randf_range(0.8, 1.25) * lerpf(1.0, 0.8, where / last)


static func like_land(main_: Node3D, m: ShaderMaterial, red: float) -> void:  # it is the stone of this land
	var like: ShaderMaterial = main_.mats.crag_wall if red > 0.5 else main_.mats.cliff
	m.set_shader_parameter("broken", main_.mats.cliff.get_shader_parameter("close_rock"))
	m.set_shader_parameter("grain", main_.mats.cliff.get_shader_parameter("grain"))
	m.set_shader_parameter("pale", like.get_shader_parameter("pale"))
	m.set_shader_parameter("pale_stone", like.get_shader_parameter("pale"))
	m.set_shader_parameter("dark", like.get_shader_parameter("dark"))
	m.set_shader_parameter("dark_stone", like.get_shader_parameter("dark"))
	m.set_shader_parameter("rust", like.get_shader_parameter("rust"))
	m.set_shader_parameter("soil", like.get_shader_parameter("dirt" if red > 0.5 else "soil"))
	m.set_shader_parameter("green", like.get_shader_parameter("dirt" if red > 0.5 else "green"))
	m.set_shader_parameter("gold", like.get_shader_parameter("dirt" if red > 0.5 else "gold"))


func leaves(id: int, c: Cast) -> void:  # "tak" goes into the ground before their feet
	if began < 0.0:
		c.stop()
		return
	c.quiet = true  # it pushes nobody
	c.dims = 0.14
	var at := place + way * 2.3
	at.y = main.ground_at(at.x, at.z)
	c.fly(at, main.words._even(at, Vector3.UP), 0.75)
	c.long = 0.12


func light(s: float) -> float:
	return 0.7 * smoothstep(DIGS, SECOND, s) * (1.0 - smoothstep(SECOND + 0.1, DONE, s))


func hushes() -> float:  # the world holds its breath, but not as deeply as before the storm
	var s := since()
	return -20.0 * _near() if s > HUSH and s < SECOND else 0.0


func _near() -> float:
	var eye: Vector3 = main.walker.cam.global_position
	return (1.0 - smoothstep(60.0, 200.0, eye.distance_to(place))) * float(main.space_at(eye) == main.space_at(place))


func arrives(where: float) -> float:  # when the tear comes to a place on the line
	return SECOND + 0.08 + where / FAST


func shakes() -> Vector3:
	var s := since()
	if s < 0.0 or s > 12.0:
		return Vector3.ZERO
	var eye: Vector3 = main.walker.cam.global_position
	var much := 0.05 * exp(-maxf(s - 0.12, 0.0) / 0.10) * float(s > 0.12) * exp(-eye.distance_to(place) / 12.0)
	if s > DIGS and s < SECOND:
		much += 0.007 * smoothstep(DIGS, SECOND, s) * exp(-eye.distance_to(place) / 15.0)
	if torn and s > SECOND and points:
		var at := clampf((s - SECOND) * FAST, 0.0, points.size() - 1.0)
		var over := maxf(s - arrives(points.size() - 1.0) - 0.3, 0.0)
		much += 0.075 * exp(-over / 0.25) * exp(-eye.distance_to(points[int(at)]) / 16.0)
	return Vector3(sin(s * 71.0) + 0.5 * sin(s * 113.0), sin(s * 89.0 + 1.0) + 0.5 * sin(s * 137.0), 0.6 * sin(s * 61.0)) * much


func _process(_dt: float) -> void:
	if began < 0.0:
		return
	var s := since()
	if s > GONE or s < -2.0:
		clear()
		return
	if not torn:
		if caller != 0 and main.friends.all.has(caller):
			_line(main.friends.all[caller].node.rotation.y)
		elif caller == 0 and s < LOCKS:
			_line(_looks())  # it follows their eyes
		elif caller == 0:
			var turn := _looks()
			tear(turn)
			main.words.wake.tires(0, began + DONE + 1.0)
			main.net.wake([TEAR, turn])
		if not torn and s > SECOND + 1.5:  # its caller is gone
			clear()
			return
	if torn and caller != 0:
		main.words.wake.tires(caller, began + DONE + 1.0)
	var last := points.size() - 1.0
	pebbles.visible = s > 0.12 and s < SECOND + 0.7
	pebbles.global_transform = Transform3D(Basis(), Vector3(place.x, main.ground_at(place.x, place.z), place.z) + way * 1.6)
	pebbles.set_instance_shader_parameter(&"age", s)
	pebbles.set_instance_shader_parameter(&"falls", maxf(s - SECOND, 0.0))
	pebbles.set_instance_shader_parameter(&"red", main.share_at(place.x, place.z))
	var there := (s - SECOND - 0.08) * FAST if torn else -1.0
	gap.set_shader_parameter("told", smoothstep(DIGS, LOCKS, s) if s < SECOND + 0.1 else 0.0)
	gap.set_shader_parameter("so_far", there)
	gap.set_shader_parameter("age", s - SECOND)
	var closes := smoothstep(STANDS, STANDS + SINKS, s)
	gap.set_shader_parameter("closes", closes)
	gap.set_shader_parameter("fades", 1.0 - smoothstep(GONE - 3.0, GONE, s))
	shine.set_shader_parameter("strength", exp(-maxf(s - SECOND, 0.0) / 9.0) * (1.0 - closes))
	for n in scars:
		n.visible = n.get_meta("lies", false) and s > DIGS
	_runs(s, there, last)
	_rise(s)
	for i in PUFFS:  # dust and splinters where the land breaks
		var where := (i + 0.6) * last / PUFFS
		var x := s - arrives(where)
		var n := puffs[i]
		n.visible = torn and points.size() > 3 and x > 0.0 and x < 2.6
		if n.visible:
			n.global_transform = Transform3D(Basis(Vector3.UP, i * 2.4), points[int(where)])
			n.set_instance_shader_parameter(&"age", x)
			n.set_instance_shader_parameter(&"size", 2.9 - 1.1 * where / LONG)
			n.set_instance_shader_parameter(&"red", main.share_at(points[int(where)].x, points[int(where)].z))
	_sounds(s, last)
	_hits(s)


func _runs(s: float, there: float, last: float) -> void:  # "mor" stands upright and runs over the ground, the land breaks behind it
	if not torn or there < 0.0 or there > last or points.size() < 4:
		if runner:
			runner.stop()
			runner = null
		return
	if runner == null:
		runner = main.words._free()
		runner.take(false, "mor")
		runner.phase = Cast.HELD  # moved from here
		runner.hums.stop()
	var eye: Vector3 = main.walker.cam.global_position
	for i in 4:
		var u := clampf(there - i * 0.55, 0.0, last)
		var k := int(u)
		var at := points[k].lerp(points[mini(k + 1, points.size() - 1)], u - k)
		var tall := maxf(1.9, eye.distance_to(at) * 0.075) * smoothstep(0.0, 3.0, there + 1.0)
		var face := (eye - at) * Vector3(1, 0, 1)
		face = face.normalized() if face.length() > 0.1 else -way
		runner._shows(
			i,
			Transform3D(Basis(Vector3.UP.cross(face) * tall * 140.0 / 240.0, Vector3.UP * tall, face), at + Vector3.UP * tall * 0.55),
			1.0,
			[1.6, 0.6, 0.3, 0.15][i]
		)
	runner._lights(runner.words[0].global_position, 3.0, 1.6, 0.5, 0.4)


func _rise(s: float) -> void:
	for q in slabs:
		var x: float = s - arrives(q.where) - q.late
		var node: MeshInstance3D = q.node
		if x < 0.0:
			continue
		var up := 1.0
		if x < RISE + 0.5:  # it shoots up, a little too far, and settles
			var u := minf(x / RISE, 1.0)
			up = 1.0 - pow(1.0 - u, 3.0) + 0.07 * sin(minf(x / (RISE + 0.5), 1.0) * PI) * u
			q.still = false
		elif s > STANDS + q.late * 9.0:
			var u := clampf((s - STANDS - q.late * 9.0) / (SINKS - 1.0), 0.0, 1.0)
			up = 1.0 - u * u * (3.0 - 2.0 * u)
			q.still = false
		elif q.still:
			continue
		else:
			q.still = true
		var t: Transform3D = q.at
		t.origin -= t.basis.y * (q.tall + 0.6) * (1.0 - up)
		if x < RISE + 0.5 or s > STANDS:  # it grinds
			t.origin += Vector3(sin(s * 67.0 + q.where), 0, sin(s * 59.0 + q.where * 2.0)) * 0.008 * float(up > 0.02 and up < 0.99)
		node.global_transform = t.scaled_local(Vector3.ONE * q.small)
		node.visible = up > 0.01
		q.shape.global_transform = t
		var solid := up > 0.35
		if q.shape.disabled == solid:
			q.shape.disabled = not solid
			if solid:
				_lifts(q)


func _lifts(q: Dictionary) -> void:  # whoever stands where a slab comes up is not shut in: it takes them along
	var w: CharacterBody3D = main.walker
	var at: Vector3 = q.at.affine_inverse() * (w.position + Vector3.UP * 0.8)
	var size: AABB = q.node.mesh.get_aabb().grow(0.35)
	at /= q.small
	if w.position.distance_to(q.at.origin) < 5.0 and size.has_point(at):
		w.position.y = q.at.origin.y + q.tall * 0.8
		w.velocity.y = maxf(w.velocity.y, 4.0)


func _hits(s: float) -> void:
	if not torn or hit or points.size() < 4 or s < SECOND:
		return
	var w: CharacterBody3D = main.walker
	var best := 0
	for i in points.size():
		if points[i].distance_squared_to(w.position) < points[best].distance_squared_to(w.position):
			best = i
	if s < arrives(best):
		return
	hit = true
	if s < arrives(best) + 0.4:
		main.words.knocks(points[best], HURTS, 6.0, 11.0, 9.0, seed_ + best, caller, -1, HARMS)


func _sounds(s: float, last: float) -> void:
	if once("tak", s > 0.12 - Cast.LEAD and s < 0.5):
		_play(deep, "rift_tak", place + way * 2.3, 0.0, 6.0, s - 0.12 + Cast.LEAD)
	if once("strains", s > DIGS and s < SECOND - 0.1):
		_play(deep, "rift_strains", place, 0.0, 5.0, s - DIGS)
	if s > DIGS and s < SECOND + 0.05 and points:  # whoever stands on the line hears it under their feet
		var eye: Vector3 = main.walker.cam.global_position
		var best := place
		for p in points:
			if p.distance_squared_to(eye) < best.distance_squared_to(eye):
				best = p
		deep.position = best
	if not torn or points.size() < 4 or s < SECOND - 0.1:
		return
	var there := (s - SECOND - 0.08) * FAST
	if once("runs", s > SECOND + 0.08 - Cast.LEAD and s < SECOND + 1.0):
		_play(runs, "rift_runs", points[0], 0.0, 9.0, s - SECOND - 0.08 + Cast.LEAD)
	if s < SECOND + 4.0:
		runs.position = points[int(clampf(there, 0.0, last))]
		runs.volume_db = -maxf(there - last - 4.0, 0.0) * 1.5  # a short tear is over sooner than its sound
		for i in range(0, slabs.size(), 3):  # one of three is enough: more of them are only noise
			var q := slabs[i]
			var x: float = s - arrives(q.where) - q.late + Cast.LEAD
			if x > 0.0 and x < 0.4 and once("slab_%d" % i, true):
				heaved = (heaved + 1) % heaves.size()
				take = (take + 1 + (seed_ + i) % 3) % 4  # never the same twice in a row
				var p := heaves[heaved]
				p.pitch_scale = clampf(1.0 + 0.5 * (0.9 - q.small), 0.88, 1.2)  # the large ones are deeper
				_play(p, "rift_slab_%d" % (take + 1), q.at.origin, -1.0, 6.0, x)
	if once("sinks", s > STANDS and s < STANDS + 1.0):
		_play(deep, "rift_sinks_1", points[int(last * 0.25)], 0.0, 9.0, s - STANDS)
		_play(also, "rift_sinks_2", points[int(last * 0.75)], 0.0, 9.0, s - STANDS)


func _play(p: AudioStreamPlayer3D, file: String, at: Vector3, db: float, near: float, from: float) -> void:  # near: so many metres around it is as loud as db says
	p.stream = sounds[file]
	p.position = at
	p.volume_db = db
	p.max_db = db
	p.unit_size = near
	p.play(maxf(from, 0.0))


func warm() -> void:
	var cam: Camera3D = main.walker.cam
	var at := cam.global_position
	set_process(false)
	begin(0, at, main.walker.turn, 1, main.time)
	tear(main.walker.turn)
	for q in slabs:
		q.node.global_transform = Transform3D(Basis(), at - cam.global_basis.z * 8.0)
		q.node.visible = true
	for n: MeshInstance3D in scars + puffs + ([pebbles] as Array[MeshInstance3D]):
		n.visible = true
		n.global_position = at - cam.global_basis.z * 5.0
		n.set_instance_shader_parameter(&"age", 0.4)
	gap.set_shader_parameter("so_far", 60.0)
	for i in 3:
		await RenderingServer.frame_post_draw
	clear()
	set_process(true)
