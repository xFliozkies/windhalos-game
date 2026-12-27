extends Node3D
# "gar", burn! A wall of fire that they lead with their eyes (director: like the one of Phoenix in Valorant). Its seal: the hand strikes something small across the back of the other hand, like a match.
# Hold: the word burns between the hands, and a thin line on the ground shows where the fire will run and how far, up to TO metres. Let go: the arm throws the word low over the land, and stays stretched out.
# While the word flies, its way bends to where they look (TURNS). Its strokes come apart and turn into fire, and behind it stands a closed wall, higher than a man: nobody sees through it.
# It follows the land and ends at water, at walls and at edges that are too high. It burns BURNS seconds. Whoever touches it catches fire and burns ALIGHT seconds (director: it burns, it does not push).
# The answers: walk round it, wait, or go through it behind "taku"; water puts the fire out. What it costs: BURNS in life/life.gd.
# A player has MANY at most: the oldest one goes out. Hidden "taki" that it reaches are set off.
# Told is the beginning, then the way, piece by piece, as it is led, and who has caught fire (net/session.gd, WAKE): each computer asks only for the feet of its own player. The hands count from Gestures.FIRES.
enum { BURN = 15, LEADS, CATCHES }
const Cast := preload("cast.gd")
const Gestures := preload("../figure/gestures.gd")
const FROM := 7.0  # metres
const TO := 18.0
const AHEAD := 2.0  # metres from their feet to its beginning
const HITS := 0.22  # seconds from letting go until the word is there and the fire begins
const FAST := 12.0  # metres a second, as in fire_line.gdshaderinc
const TURNS := 2.8  # radians a second: so quickly it can be bent
const GOES := 0.8
const BURNS := 7.0
const HEALS := 15.0  # as in seam.gdshader
const MANY := 2
const POOL := 6
const WIDE := 0.70  # metres from the middle of the wall to the middle of a body
const OVER := 2.3  # metres: so high one is over it
const AGAIN := 0.5  # seconds until it can set fire to the same one again
const THROUGH := 0.8  # who has caught it has so much longer to come out on the other side
const ALIGHT := 3.0
const MOST := 6.5  # so strong a blow is it for "taku" and "rag mulu"
const LATE := 0.2  # seconds by which one sees the walls of others later: until then the next piece of their way is there
const POINTS := 20
var main: Node3D
var held := {}  # player: the word in their hands
var all: Array[Blaze] = []
var shown: Blaze  # the line that shows where it will burn
var fire := MeshInstance3D.new()  # all walls together
var look: ShaderMaterial
var alight := {}  # player: Torch, those who burn
static var wall: ArrayMesh
static var sparks: ArrayMesh


class Blaze:
	var id := 0  # whose; 0 is this player
	var number := 0
	var born := -1.0  # when they let go; below 0: free
	var dies := BURNS  # seconds after it began to run
	var points := PackedVector3Array()  # its way on the ground, one every metre
	var full := 0.0  # so long it may become
	var ends := 0.0  # and is by now
	var led := false  # its way still grows
	var turn := 0.0  # where it runs now
	var told := 0  # so many points the others know
	var falls: Cast
	var from := Transform3D.IDENTITY
	var hit := {}  # player: when it last struck them
	var touched := Vector2.ZERO
	var sang := 0  # which sounds have begun
	var ground := MeshInstance3D.new()
	var spray := MeshInstance3D.new()
	var looks: Array[ShaderMaterial] = []  # of both
	var says := AudioStreamPlayer3D.new()  # the word, and at the end how it goes out
	var runs := AudioStreamPlayer3D.new()  # along its way
	var burns := AudioStreamPlayer3D.new()

	func at(u: float) -> Vector3:
		if points.size() < 2:
			return points[0]
		var x := clampf(u, 0.0, ends)
		var i := mini(int(x), points.size() - 2)
		return points[i] + (points[i + 1] - points[i]) * (x - i)

	func nearest(p: Vector3) -> Array:  # metres along, metres beside it, to which side
		var best := [0.0, INF, Vector3.RIGHT]
		for i in points.size() - 1:
			if i >= ends:
				break
			var a := points[i]
			var way := (points[i + 1] - a) * Vector3(1, 0, 1)
			var off := (p - a) * Vector3(1, 0, 1)
			var x := clampf(off.dot(way) / maxf(way.length_squared(), 0.0001), 0.0, minf(ends - i, 1.0))
			var beside := off - way * x
			if beside.length() < best[1]:
				var side := way.cross(Vector3.UP).normalized()
				best = [i + x, beside.length(), side if beside.dot(side) > 0.0 else -side]
		return best


class Torch:  # a player who burns
	var since := 0.0  # when they caught fire
	var until := 0.0
	var by := -1  # whose fire
	var sheets: Array[MeshInstance3D] = []
	var says := AudioStreamPlayer3D.new()  # how it catches
	var hums := AudioStreamPlayer3D.new()


func _init(m: Node3D) -> void:
	main = m
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	_meshes()
	look = Cast.look("fire", 2)
	fire.mesh = wall
	fire.material_override = look
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.top_level = true
	fire.visible = false
	fire.sorting_use_aabb_center = false  # it lies where the nearest fire is
	fire.custom_aabb = AABB(Vector3.ONE * -400.0, Vector3.ONE * 800.0)
	add_child(fire)
	for i in POOL:
		all.append(_blaze())
	shown = _blaze()
	main.net.waked.connect(heard)


static func _meshes() -> void:  # see the tops of fire.gdshader and fire_sparks.gdshader
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var k := PackedFloat32Array()
	var put := func(slab: int, end: float, corners: Array) -> void:  # corners: along, side, height; turned so that they face outward
		for j: int in [0, 2, 1, 0, 3, 2]:
			var q: Vector3 = corners[j]
			v.append(q)
			c.append(Color(0, q.x, q.y, q.z))
			k.append_array([end, float(slab)])
	for i in POINTS * POOL:
		put.call(i, 0.0, [Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 1, 1), Vector3(0, 1, 1)])
		put.call(i, 0.0, [Vector3(1, 0, 0), Vector3(0, 0, 0), Vector3(0, 0, 1), Vector3(1, 0, 1)])
		put.call(i, 0.0, [Vector3(0, 1, 1), Vector3(1, 1, 1), Vector3(1, 0, 1), Vector3(0, 0, 1)])
		put.call(i, 1.0, [Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(0, 1, 1), Vector3(0, 0, 1)])
		put.call(i, 2.0, [Vector3(1, 1, 0), Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(1, 1, 1)])
	var s := []
	s.resize(Mesh.ARRAY_MAX)
	s[Mesh.ARRAY_VERTEX] = v
	s[Mesh.ARRAY_COLOR] = c
	s[Mesh.ARRAY_CUSTOM0] = k
	wall = ArrayMesh.new()
	wall.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s, [], {}, Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var r := RandomNumberGenerator.new()
	r.seed = 72
	v = PackedVector3Array()
	c = PackedColorArray()
	for i in 90:
		var tone := Color(r.randf(), r.randf(), r.randf())
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			v.append(Vector3(q.x, q.y, 0))
			c.append(tone)
	s = []
	s.resize(Mesh.ARRAY_MAX)
	s[Mesh.ARRAY_VERTEX] = v
	s[Mesh.ARRAY_COLOR] = c
	sparks = ArrayMesh.new()
	sparks.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s)


func _blaze() -> Blaze:
	var b := Blaze.new()
	b.looks = [Cast.look("seam", 1), Cast.look("fire_sparks", 3)]
	b.ground.mesh = BoxMesh.new()
	b.spray.mesh = sparks
	var parts: Array[MeshInstance3D] = [b.ground, b.spray]
	for i in 2:
		parts[i].material_override = b.looks[i]
		parts[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parts[i].top_level = true
		parts[i].visible = false
		add_child(parts[i])
	for p: AudioStreamPlayer3D in [b.says, b.runs, b.burns]:
		p.top_level = true
		p.unit_size = 5.0
		p.max_db = 0.0
		p.max_distance = 140.0
		p.panning_strength = 0.7
		p.bus = &"Sounds" if AudioServer.get_bus_index(&"Sounds") >= 0 else &"Master"
		add_child(p)
	b.burns.stream = Cast.sounds.gar_burns
	b.burns.max_distance = 60.0
	return b


# ---- its way
func reach(charge: float) -> float:
	return lerpf(FROM, TO, charge)


func _next(last: Vector3, way: Vector3) -> Variant:  # the ground one step further, or nothing where fire cannot go
	var to := last + way
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(
		last + Vector3.UP * 0.8, Vector3(to.x, last.y + 0.8, to.z), 1 | main.ROCK, [main.walker.get_rid()]
	)
	var hit := space.intersect_ray(ray)
	if hit and hit.normal.y < 0.5:
		return null
	ray.from = Vector3(to.x, last.y + 1.3, to.z)
	ray.to = Vector3(to.x, last.y - 1.9, to.z)
	hit = space.intersect_ray(ray)
	if not hit or hit.normal.y < 0.4 or main.depth_at(to.x, to.z) > 0.05:
		return null
	return hit.position


static func _way(turn: float) -> Vector3:
	return Vector3(-sin(turn), 0, -cos(turn))


func line(far: float) -> PackedVector3Array:  # straight ahead: where it would run if they did not bend it. Empty where there is no room for it
	var out := PackedVector3Array()
	var way := _way(main.walker.turn)
	var p: Variant = _next(main.walker.position, way * AHEAD)
	while p != null and out.size() < ceili(far) + 1:
		out.append(p)
		p = _next(p, way)
	return out if out.size() > 2 else PackedVector3Array()


func tells(on: bool, charge: float, much: float) -> void:
	shown.points = line(reach(charge)) if on else PackedVector3Array()
	shown.ground.visible = not shown.points.is_empty()
	if shown.ground.visible:
		shown.ends = minf(reach(charge), shown.points.size() - 1.0)
		_lies(shown)
		shown.looks[0].set_shader_parameter(&"told", much)


func _lies(b: Blaze) -> void:
	var box := AABB(b.points[0], Vector3.ZERO)
	var full := b.points.duplicate()
	for p in b.points:
		box = box.expand(p)
	while full.size() < POINTS:
		full.append(full[-1] + (full[-1] - full[-2] if full.size() > 1 else Vector3.ZERO))
	box = box.grow(3.0)
	b.ground.global_transform = Transform3D(Basis.from_scale(box.size), box.get_center())
	b.spray.global_position = b.points[0]
	b.spray.custom_aabb = AABB(box.position - b.points[0], box.size + Vector3.UP * 3.0)
	for m in b.looks:
		m.set_shader_parameter(&"points", full)
		m.set_shader_parameter(&"ends", b.ends)


# ---- it begins
func throws(charge: float) -> void:  # the own one
	var way := line(reach(charge))
	if way.is_empty():
		return
	var v := [BURN, way[0], main.walker.turn, reach(charge), main.time]
	_begin(0, v)
	main.net.wake(v)


func heard(id: int, v: Array) -> void:
	if v[0] == BURN:
		_begin(id, v)
	elif v[0] == LEADS:
		var b := _newest(id)
		if b and b.led and v[1] == b.points.size():
			b.points.append_array(v[2])
			if v[3] >= 0.0:
				b.led = false
				b.full = minf(v[3], b.points.size() - 1.0)
	elif v[0] == CATCHES:
		_catches_fire(id)


func burns_now(id: int) -> bool:  # 0 is this player. It costs health (life/life.gd)
	return alight.has(id) and main.time < alight[id].until


func _newest(id: int) -> Blaze:
	var out: Blaze = null
	for b in all:
		if b.born >= 0.0 and b.id == id and (out == null or b.number > out.number):
			out = b
	return out


func steers() -> bool:  # the hand of this player still leads one
	var b := _newest(0)
	return b != null and b.led


func _begin(id: int, v: Array) -> void:
	var b := all[0]
	var number := 1
	for one in all:
		number = maxi(number, one.number + 1)
		if one.born < b.born:
			b = one
	_ends(b)
	b.id = id
	b.number = number
	b.born = v[4] if id == 0 else maxf(v[4], main.time) + LATE
	b.dies = BURNS
	b.points = PackedVector3Array([v[1]])
	b.turn = v[2]
	b.full = v[3]
	b.ends = 0.0
	b.led = true
	b.told = 1
	b.hit = {}
	b.touched = Vector2.ZERO
	b.sang = 0
	if held.has(id):  # out of their hands
		b.falls = held[id]
		b.from = b.falls.from
		held.erase(id)
		b.falls.hums.stop()
		b.falls.quiet = true
	var theirs := all.filter(func(q: Blaze) -> bool: return q.born >= 0.0 and q.id == id and q.born + HITS + q.dies > b.born)
	theirs.sort_custom(func(p: Blaze, q: Blaze) -> bool: return p.number < q.number)
	while theirs.size() > MANY:
		var old: Blaze = theirs.pop_front()
		old.dies = maxf(b.born - old.born - HITS, 0.0)


func _leads(b: Blaze, s: float, dt: float) -> void:  # the own one: it turns to where they look, and grows
	if b == _newest(0):
		b.turn += clampf(wrapf(main.walker.turn - b.turn, -PI, PI) * 7.0, -TURNS, TURNS) * dt
	var to := minf(s * FAST, b.full)
	var stops := to >= b.full
	if b.points.size() < 2 or b.ends >= b.points.size() - 1.0:
		b.points.append(b.points[-1])
	while true:  # the last point runs ahead of the fire: always one whole metre after the one before it
		var last := b.points.size() - 1
		if to <= last - 1.0 + 0.001 and last > 1:
			break
		var p: Variant = _next(b.points[last - 1], _way(b.turn))
		if p == null:
			b.points.remove_at(last)
			to = last - 1.0
			stops = true
			break
		b.points[last] = p
		if to <= last or last + 1 >= POINTS:
			break
		b.points.append(p)
	b.ends = clampf(to, 0.0, b.points.size() - 1.0)
	var fixed := b.points.size() - (0 if stops else 1)  # the last one still moves
	if stops or fixed - b.told >= 2:
		main.net.wake([LEADS, b.told, b.points.slice(b.told, fixed), b.ends if stops else -1.0])
		b.told = fixed
	if stops:
		b.led = false
		b.full = b.ends


# ---- in the hands. palms: hollow of the left and the right hand
func shows(id: int, now: float, shaky: float, palms: Array[Vector3], eye: Vector3, dt: float) -> Array:
	var x := now - Gestures.FIRES
	var middle := (palms[0] + palms[1]) * 0.5 + Vector3.UP * 0.035
	var c: Cast = held.get(id)
	if c == null:
		if x < 0.0 and now != Gestures.READY or x >= 2.4:
			return [middle, 0.0]
		c = main.words._free()
		c.take(id == 0, "gar")
		c.burns(true)
		held[id] = c
	if x < 1.0 and (x >= 0.0 or now == Gestures.READY):  # the seal, or ready
		c.wait(Gestures.READY if x < 0.0 else Gestures.GATHERS + x, middle, dt)
	elif x < 0.0 or x >= 2.4:  # put away, or let go where there is no room for it
		c.keep(0.0, 0.0, middle, eye, dt)
		if c.gone_out():
			held.erase(id)
	else:
		c.small = 0.9 if id == 0 else clampf(0.21 * main.walker.cam.global_position.distance_to(middle), 1.0, 2.6)
		c.keep(clampf(x - 1.0, 0.01, 1.0), shaky, middle, eye, dt)
		c.words[0].set_instance_shader_parameter(&"flare", 0.5 * c.charge + 0.25 * maxf(sin(c.age * 11.0), 0.0) * c.charge)
	return [middle, c.shines()]


# ---- over the land
func _process(dt: float) -> void:
	for b in all:
		if b.born >= 0.0:
			_shows(b, dt)
	_draws()
	if main.walker and not main.walker.held:
		steps(0, main.walker.position)
	for id: int in alight.keys():
		_burns(id)


func _shows(b: Blaze, dt: float) -> void:
	var t: float = main.time - b.born
	var s := t - HITS
	var ear: Vector3 = main.walker.cam.global_position
	if t < -3.0 or s > b.dies + GOES + HEALS or main.space_at(b.points[0]) != main.space_at(main.walker.position):
		_ends(b)
		return
	if s >= 0.0 and b.led and b.id == 0:
		_leads(b, s, dt)
	elif s >= 0.0 and b.id != 0:
		b.ends = clampf(s * FAST, 0.0, minf(b.full, b.points.size() - 1.0))
		if b.led and s > TO / FAST + 2.0:  # the rest of its way was never told
			b.led = false
			b.full = b.ends
	if b.falls:
		_flies(b, t)
	b.touched.y *= exp(-dt / 0.25)
	b.ground.visible = s >= 0.0 and b.ends > 0.0 and ear.distance_to(b.points[0]) < 260.0
	b.spray.visible = b.ground.visible and s < b.dies + GOES + 0.6
	if b.ground.visible and s < b.full / FAST + 1.0:
		_lies(b)
	for m in b.looks:
		m.set_shader_parameter(&"age", s)
		m.set_shader_parameter(&"dies", b.dies)
	var near: float = b.nearest(ear)[0]
	_sounds(b, t, s, near)
	if b.id == 0 and s >= 0.0 and s < b.full / FAST + 0.3:  # whoever threw it says for everybody which hidden words it reaches
		for trap: RefCounted in main.words.later.traps:
			if trap.sprung < 0.0 and main.time - trap.born > main.words.later.ARMS:
				var to := b.nearest(trap.at)
				if to[1] < 1.1 and absf(trap.at.y - b.at(to[0]).y) < 1.5:
					main.words.later._spring(trap)


func _draws() -> void:  # every wall in one mesh, metre by metre, the farthest from the eye first: only so the nearer one covers the farther one, also where two of them cross
	var eye: Vector3 = main.walker.cam.global_position
	var places := PackedVector3Array()
	var walls: Array[Vector4] = []
	var touches: Array[Vector4] = []
	var row: Array[Vector2] = []  # how far, which
	var near := INF
	for k in POOL:
		var b := all[k]
		walls.append(Vector4(b.ends, main.time - b.born - HITS if b.spray.visible else -1.0, b.dies, 0.0))
		touches.append(Vector4(b.touched.x, b.touched.y, 0.0, 0.0))
		for i in POINTS:
			places.append(b.points[i] if i < b.points.size() else (b.points[-1] if b.points else Vector3.ZERO))
		if not b.spray.visible:
			continue
		for i in ceili(b.ends):
			var middle := b.at(minf(i + 0.5, b.ends))
			var far := (middle - eye).length_squared()
			row.append(Vector2(-far, k * POINTS + i))
			if far < near:
				near = far
				fire.global_position = middle
	fire.visible = not row.is_empty()
	if row.is_empty():
		return
	row.sort()
	var order := PackedFloat32Array()
	order.resize(POOL * POINTS)
	order.fill(-1.0)
	for i in row.size():
		order[i] = row[i].y
	look.set_shader_parameter(&"all_points", places)
	look.set_shader_parameter(&"walls", walls)
	look.set_shader_parameter(&"touches", touches)
	look.set_shader_parameter(&"order", order)


func _flies(b: Blaze, t: float) -> void:  # out of the hands, low over the land, and on the way it becomes fire
	var c := b.falls
	var s := t - HITS
	var goes := clampf(s / maxf(b.full / FAST, 0.1), 0.0, 1.0)  # how much of its way it has behind it
	var stopped := 0.0 if b.led or s * FAST < b.ends else smoothstep(0.0, 0.25, s - b.ends / FAST)
	if stopped >= 1.0:
		c.stop()
		b.falls = null
		return
	var eye: Vector3 = main.walker.cam.global_position
	var melts := clampf(0.10 + 0.85 * smoothstep(0.0, 1.0, goes) + stopped, 0.0, 1.0) if s > 0.0 else 0.0
	c.age = 0.5 + maxf(t, 0.0)
	for i in 4:  # and three weaker pictures of it behind it, already more fire than word
		var back := s - i * 0.035
		var there := clampf(t / HITS - i * 0.12, 0.0, 1.0)
		var over := b.at(maxf(back, 0.0) * FAST)
		var goal := over + _way(b.turn) * 0.35 + Vector3.UP * (1.15 + 0.10 * sin(back * 19.0))
		var at := b.from.origin.lerp(goal, there * there)
		var away := ((eye - at) * Vector3(1, 0, 1)).normalized()
		var tall := lerpf(b.from.basis.get_scale().y, 1.55, there * there)
		var side := Vector3.UP.cross(away).normalized()
		var last := Basis(side, Vector3.UP, away).rotated(away, 0.10 * sin(back * 13.0))
		var turned := b.from.basis.orthonormalized().get_rotation_quaternion().slerp(last.get_rotation_quaternion(), there)
		c._shows(
			i,
			Transform3D(Basis(turned) * Basis.from_scale(Vector3(tall * 140.0 / 240.0, tall, 1.0)), at),
			1.0,
			[1.35, 0.7, 0.45, 0.25][i] * (1.0 - stopped) * (1.0 if i == 0 or s > 0.0 else 0.4)
		)
		c.words[i].set_instance_shader_parameter(&"melts", clampf(melts + 0.16 * i, 0.0, 1.0))
		c.words[i].set_instance_shader_parameter(&"flare", 0.8 + 0.6 * melts)
	c._lights(c.words[0].global_position, 0.4 + 1.5 * clampf(t / HITS, 0.0, 1.0), 0.85 * (1.0 - stopped), 0.0, 0.3)


func _sounds(b: Blaze, t: float, s: float, near: float) -> void:
	if b.sang < 1 and t >= 0.0:
		b.sang = 1
		if t < 0.5:
			_says(b.says, "gar_lashed", b.at(0.0) + Vector3.UP * 0.8, Cast.LEAD + t)
	if b.sang < 2 and s >= 0.0:
		b.sang = 2
		if s < 0.5:
			_says(b.runs, "gar_runs", b.at(0.0), s)
	if b.sang == 2 and b.runs.stream == Cast.sounds.gar_runs:
		b.runs.position = b.at(b.ends) + Vector3.UP
		if not b.led:  # it stops running where its way ends
			b.runs.volume_db = maxf(-maxf(s - b.ends / FAST, 0.0) * 120.0, -60.0)
	if s > 0.05 and s < b.dies + GOES:  # the wall is heard where it is nearest to the ear and still burns
		var first := clampf((s - b.dies) / GOES, 0.0, 1.0) * b.ends
		b.burns.position = b.at(maxf(near, first)) + Vector3.UP
		b.burns.volume_db = linear_to_db(maxf(smoothstep(0.05, 0.6, s) * (1.0 - smoothstep(b.dies, b.dies + GOES, s)), 0.0001))
		if not b.burns.playing:
			b.burns.play(fposmod(b.points[0].x + b.points[0].z, 10.0))
	elif b.burns.playing:
		b.burns.stop()
	if b.sang < 3 and s >= b.dies:
		b.sang = 3
		if s < b.dies + 0.5:
			_says(b.says, "gar_dies", b.at(near * 0.5), s - b.dies)
	if b.sang == 3 and s < b.dies + GOES:
		b.says.position = b.at((s - b.dies) / GOES * b.ends)


func _says(p: AudioStreamPlayer3D, file: String, at: Vector3, from: float) -> void:
	p.stream = Cast.sounds[file]
	p.position = at
	p.volume_db = 0.0
	p.play(maxf(from, 0.0))


# Somebody's feet: this player's own, and those of the partner of the developer tool
func steps(victim: int, feet: Vector3) -> void:
	for b in all:
		var s: float = main.time - b.born - HITS
		if b.born < 0.0 or s < 0.0 or s > b.dies + GOES or main.time - b.hit.get(victim, -9.0) < AGAIN:
			continue
		if feet.distance_squared_to(b.points[0]) > 484.0:
			continue
		var to := b.nearest(feet)
		var u: float = to[0]
		var ground := b.at(u)
		if to[1] > WIDE or s < u / FAST + 0.10 or s > b.dies + GOES * u / maxf(b.ends, 1.0):
			continue
		if feet.y - ground.y > OVER or feet.y - ground.y < -1.2:
			continue
		b.hit[victim] = main.time
		b.touched = Vector2(u, 1.2)
		var foot: Vector3 = ground - to[2] * 0.35 + Vector3.UP * 0.6
		if to[1] < 0.35:  # in the middle of it there is no side any more: it comes from where they go
			var walks: Vector3 = main.words.ward.looks(victim)
			foot = feet + walks * 0.7 + Vector3.UP * 0.6
		if main.words.guard.catches(victim, foot, b.id if b.id != victim else -1, MOST) or main.words.ward.catches(victim, foot, b.id):  # their own fire burns them too, so their own guard helps
			b.hit[victim] = main.time + THROUGH
			continue
		if victim == 0:
			main.net.wake([CATCHES])
		_catches_fire(victim, b.id)


func _catches_fire(id: int, by := -1) -> void:
	var t: Torch = alight.get(id)
	if t == null:
		t = Torch.new()
		t.since = main.time
		alight[id] = t
		var square := QuadMesh.new()
		square.size = Vector2(2, 2)
		for i in 1 if id == 0 else 2:
			var n := MeshInstance3D.new()
			n.mesh = square
			n.material_override = _flames()
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.top_level = true
			n.custom_aabb = AABB(Vector3.ONE * -3.0, Vector3.ONE * 6.0)
			n.extra_cull_margin = 100.0 if id == 0 else 0.0
			add_child(n)
			n.set_instance_shader_parameter(&"kind", 1.0 if id == 0 else 0.0)
			n.set_instance_shader_parameter(&"luck", fposmod(id * 0.37 + i * 0.5, 1.0))
			n.set_instance_shader_parameter(&"before", 0.0 if id == 0 else [-0.30, 0.32][i])
			t.sheets.append(n)
		for p: AudioStreamPlayer3D in [t.says, t.hums]:
			p.top_level = true
			p.unit_size = 4.0
			p.max_db = 0.0
			p.max_distance = 50.0
			p.bus = all[0].says.bus
			add_child(p)
		t.says.position = _where(id) + Vector3.UP
		t.says.stream = Cast.sounds["gar_touches_%d" % (1 + int(main.time * 3.0) % 3)]
		t.says.play(Cast.LEAD - 0.02)
		t.hums.stream = Cast.sounds.gar_burning
	t.until = main.time + ALIGHT
	t.by = by


static var _flame: ShaderMaterial


static func _flames() -> ShaderMaterial:
	if _flame == null:
		_flame = Cast.look("aflame", 4)
	return _flame


func _where(id: int) -> Vector3:
	return main.words.ward.where(id)


func _burns(id: int) -> void:
	var t: Torch = alight[id]
	var at := _where(id)
	var left: float = t.until - main.time
	if id == 0 and left > 0.3 and main.depth_at(at.x, at.z) > 0.35:
		t.until = main.time + 0.3  # water
	if left <= 0.0 or at.y < -800.0:
		_out(id)
		return
	var much := smoothstep(0.0, 0.22, main.time - t.since) * smoothstep(0.0, 0.9, left) * (1.0 + 0.35 * exp(-(main.time - t.since) / 0.25))
	for n in t.sheets:
		n.global_position = main.walker.cam.global_position if id == 0 else at
		n.visible = id == 0 or main.friends.all[id].node.visible
		n.set_instance_shader_parameter(&"strength", much)
		n.set_instance_shader_parameter(&"moment", main.time - t.since)
	for p: AudioStreamPlayer3D in [t.says, t.hums]:
		p.position = at + Vector3.UP * 1.1
	t.hums.volume_db = linear_to_db(maxf(minf(much, 1.0), 0.0001))
	if not t.hums.playing:
		t.hums.play()


func puts_out(id: int) -> void:
	_out(id)


func _out(id: int) -> void:
	var t: Torch = alight.get(id)
	if t == null:
		return
	for n: Node in t.sheets + ([t.says, t.hums] as Array[Node]):
		n.queue_free()
	alight.erase(id)


func _ends(b: Blaze) -> void:
	b.born = -1.0
	b.led = false
	for n: MeshInstance3D in [b.ground, b.spray]:
		n.visible = false
	for p: AudioStreamPlayer3D in [b.says, b.runs, b.burns]:
		p.stop()
	if b.falls:
		b.falls.stop()
		b.falls = null


func shakes() -> Vector3:
	var out := Vector3.ZERO
	for b in all:
		var s: float = main.time - b.born - HITS
		if b.born >= 0.0 and s >= 0.0 and s < 0.9:
			var much := 0.020 * exp(-s / 0.25) * exp(-main.walker.cam.global_position.distance_to(b.points[0]) / 7.0)
			out += Vector3(sin(s * 83.0), sin(s * 97.0 + 1.0), 0.6 * sin(s * 71.0)) * much
	return out


func forget() -> void:
	for b in all:
		_ends(b)
	for id: int in alight.keys():
		_out(id)
	fire.visible = false
	shown.ground.visible = false
	for id: int in held.keys():
		held[id].stop()
	held.clear()


func drop(id: int) -> void:  # they have left: what burns burns down
	_out(id)
	if held.has(id):
		held[id].stop()
		held.erase(id)


func warm() -> void:
	var cam: Camera3D = main.walker.cam
	var at: Vector3 = cam.global_position - cam.global_basis.z * 4.0 + Vector3.DOWN
	var b := all[0]
	set_process(false)
	for i in 4:
		b.points.append(at + _way(main.walker.turn) * i)
	b.ends = 3.0
	_lies(b)
	for m in b.looks:
		m.set_shader_parameter(&"age", 1.0)
	b.born = main.time - HITS - 1.0
	b.ground.visible = true
	b.spray.visible = true
	_draws()
	_catches_fire(0)
	alight[0].says.stop()
	var body := MeshInstance3D.new()  # and as one sees it on others
	body.mesh = alight[0].sheets[0].mesh
	body.material_override = _flames()
	add_child(body)
	body.global_position = at
	for n: MeshInstance3D in [body, alight[0].sheets[0]]:
		n.global_position = at
		n.set_instance_shader_parameter(&"strength", 0.05)
	for i in 3:
		await RenderingServer.frame_post_draw
	body.queue_free()
	forget()
	set_process(true)
