extends Node3D
# "taki", it will break: "tak" with the ending -i, still to come (kirren/README.md). The patient word of Wrath. Its seal: one hand laid flat upon the other, something hidden between them.
# Hold: the word burns under the palm, a mark shows where. Let go: the palm presses it into the ground. There it waits, a faint word with hairlines that breathe, for LASTS seconds; a player has MANY at most, the oldest one goes out.
# Whoever else comes near sets it off, and so does the blow of any word. The light in it goes out for HUSH seconds: the silence before the shout, and just enough to run. Then the ending breaks off,
# "taki" is "tak", the word shoots up out of the ground, slabs heave up round it, and whoever is there is thrown. The slabs stand a while as cover, then they sink.
# Told are the planting and the moment it is set off (net/session.gd, WAKE): each computer asks only for the feet of its own player. words.gd has the wheel, the seal and the charge. The hands count from Gestures.LATER.
enum { PLANTS = 10, SPRINGS }
const Cast := preload("cast.gd")
const Gestures := preload("../figure/gestures.gd")
const Rift := preload("rift.gd")
const FROM := 2.5  # metres
const TO := 14.0
const MANY := 3
const LASTS := 90.0
const FALLS := 0.30  # seconds from the palm into the ground
const ARMS := 1.2  # after so long it is awake
const NEAR := 1.5  # metres
const HUSH := 0.45
const HARMS := 30.0  # health in the middle of it (life/life.gd)
const HURTS := 3.0  # metres
const SLABS := 6
const RISE := 0.24
const STANDS := 7.0
const SINKS := 2.2
const HEARD := 9.0  # metres from the ear to the ground: about 6 m to walk
var main: Node3D
var held := {}  # player: the word in their hands
var traps: Array[Trap] = []
var bursts: Array[Burst] = []
var body := StaticBody3D.new()
var count := 0  # the number of the next own one


class Trap:
	var id := 0  # whose; 0 is this player
	var index := 0
	var at := Vector3.ZERO
	var out := Vector3.UP
	var turn := 0.0
	var born := 0.0
	var sprung := -1.0
	var broke := false
	var mark := MeshInstance3D.new()
	var says := AudioStreamPlayer3D.new()  # one after the other: it goes into the ground, breathes, and the breath is caught
	var falls: Cast
	var from := Transform3D.IDENTITY


class Burst:  # the slabs of one, made ready beforehand
	var began := -1.0
	var slabs: Array[MeshInstance3D] = []
	var shapes: Array[CollisionShape3D] = []
	var places: Array[Transform3D] = []
	var small: Array[float] = []
	var look := ShaderMaterial.new()
	var says := AudioStreamPlayer3D.new()


func _init(m: Node3D) -> void:
	main = m
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	if Rift.kinds.is_empty():
		Rift._load()
	body.collision_layer = main.ROCK
	add_child(body)
	var r := RandomNumberGenerator.new()
	r.seed = 61
	for i in 3:
		var b := Burst.new()
		b.look.shader = load("res://words/slab.gdshader")
		b.look.set_shader_parameter("glow_color", Cast.look("scar", 1).get_shader_parameter("glow_color"))
		for k in SLABS:
			var kind: Array = Rift.kinds[(k * 2 + i) % Rift.kinds.size()]
			var small := r.randf_range(0.44, 0.74)
			var n := MeshInstance3D.new()
			n.mesh = kind[0]
			n.material_override = b.look
			n.top_level = true
			n.visible = false
			add_child(n)
			var hull := ConvexPolygonShape3D.new()
			var corners: PackedVector3Array = kind[1].duplicate()
			for j in corners.size():
				corners[j] *= small  # physics does not like a body that is scaled
			hull.points = corners
			var shape := CollisionShape3D.new()
			shape.shape = hull
			shape.disabled = true
			body.add_child(shape)
			b.slabs.append(n)
			b.shapes.append(shape)
			b.small.append(small)
			b.places.append(Transform3D.IDENTITY)
		b.says.unit_size = 9.0
		b.says.max_distance = 220.0
		b.says.max_db = 0.0
		b.says.bus = &"Sounds" if AudioServer.get_bus_index(&"Sounds") >= 0 else &"Master"
		add_child(b.says)
		bursts.append(b)
	main.net.waked.connect(heard)
	get_parent().struck.connect(_struck)


func reach(charge: float) -> float:
	return lerpf(FROM, TO, charge)


func place(charge: float) -> Array:  # where it goes into the ground: goal, normal. Nothing where there is none, or water, or a wall
	var to: Array = main.words.aim(Vector2.ZERO, reach(charge))
	if to.size() > 3:  # somebody stands there: before their feet
		to = [to[3], main.words._even(to[3], Vector3.UP), true]
	if not to[2] or to[1].y < 0.6 or main.depth_at(to[0].x, to[0].z) > 0.05:
		return []
	return to


func throws(charge: float) -> void:  # the own one
	var to := place(charge)
	if to.is_empty():
		return
	count += 1
	var v := [PLANTS, count, to[0], to[1], main.walker.turn, main.time]
	_plant(0, v)
	main.net.wake(v)


func heard(id: int, v: Array) -> void:
	if v[0] == PLANTS:
		_plant(id, v)
	elif v[0] == SPRINGS:
		for t in traps:
			if t.id == (0 if v[1] == main.net.me else v[1]) and t.index == v[2] and t.sprung < 0.0:
				t.sprung = v[3]


func _plant(id: int, v: Array) -> void:
	var t := Trap.new()
	t.id = id
	t.index = v[1]
	t.at = v[2]
	t.out = v[3]
	t.turn = v[4]
	t.born = v[5]
	t.mark.mesh = Cast.box
	t.mark.material_override = _look()
	t.mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.mark.top_level = true
	t.mark.visible = false
	add_child(t.mark)
	t.mark.global_transform = Cast.laid(t.at, t.out, Vector3(-sin(t.turn), 0, -cos(t.turn)), 1.0)
	t.mark.set_instance_shader_parameter(&"kind", 4.0)
	t.mark.set_instance_shader_parameter(&"size", 0.78)
	t.mark.set_instance_shader_parameter(&"luck", fposmod(t.at.x * 7.13 + t.at.z * 3.71, 50.0))
	if held.has(id):  # out of their hands
		t.falls = held[id]
		t.from = t.falls.from
		held.erase(id)
		t.falls.hums.stop()
	t.says.top_level = true
	t.says.max_db = 0.0
	t.says.bus = bursts[0].says.bus
	t.mark.add_child(t.says)  # and goes with it
	if is_processing() and main.time - t.born < FALLS:
		_says(t, "taki_planted", 4.0, 45.0, main.time - t.born)
	traps.append(t)
	var theirs := traps.filter(func(q: Trap) -> bool: return q.id == id and q.sprung < 0.0 and main.time - q.born < LASTS)
	if theirs.size() > MANY:
		theirs[0].born = main.time - LASTS


static var _scar: ShaderMaterial


static func _look() -> ShaderMaterial:
	if _scar == null:
		_scar = Cast.look("scar", 1)
		_scar.set_shader_parameter(&"word_map", Cast.pictures.taki)
	return _scar


func _says(t: Trap, file: String, size: float, far: float, since: float) -> void:
	t.says.stream = Cast.sounds[file]
	t.says.unit_size = size
	t.says.max_distance = far
	t.says.volume_db = 0.0
	t.says.position = t.at
	t.says.play(maxf(since, 0.0))


# Whoever is within a few steps hears it breathe, in time with its light (kind 4 in scar.gdshader), and hears the breath stop
func _breathes(t: Trap, age: float, s: float, far: float) -> void:
	if s >= 0.0:
		if t.says.stream != Cast.sounds.taki_hush and s < HUSH:
			_says(t, "taki_hush", 6.0, 60.0, s)
		return
	if t.falls:
		t.says.position = t.falls.words[0].global_position
	if age < FALLS + 0.9:
		return
	if t.says.stream != Cast.sounds.taki_waits:
		t.says.stop()
	if far > HEARD + 0.5:
		t.says.stop()
	elif far < HEARD:
		var long: float = Cast.sounds.taki_waits.get_length()
		var should := fposmod(age - FALLS, long)
		var off := absf(wrapf(should - t.says.get_playback_position(), -long * 0.5, long * 0.5))
		if not t.says.playing or off > 0.12 and cos((age - FALLS) * 1.7) > 0.97:  # put right between two breaths, where nothing is heard
			_says(t, "taki_waits", 3.5, HEARD, should)
	t.says.volume_db = linear_to_db(maxf(smoothstep(FALLS + 0.9, FALLS + 1.6, age) * (1.0 - smoothstep(LASTS - 3.0, LASTS, age)), 0.0001))


# Somebody's feet: this player's own, and those of the partner of the developer tool. Nobody sets off their own
func steps(victim: int, feet: Vector3) -> void:
	for t in traps:
		if t.id == victim or t.sprung >= 0.0 or main.time - t.born < ARMS or main.time - t.born > LASTS:
			continue
		var off := feet - t.at
		if Vector2(off.x, off.z).length() < NEAR and absf(off.y) < 1.7:
			_spring(t)


func _spring(t: Trap) -> void:
	t.sprung = main.time
	main.net.wake([SPRINGS, main.net.me if t.id == 0 else t.id, t.index, t.sprung])


func _struck(foot: Vector3, reaches: float, _least: float, _most: float, _up: float, by: int, only: int, _harm: float) -> void:
	if by != 0 or only >= 0:  # whoever threw that word says so for everybody
		return
	for t in traps:
		if t.sprung < 0.0 and main.time - t.born > ARMS and foot.distance_to(t.at) < reaches + 0.5:
			_spring(t)


# ---- in the hands. palms: hollow of the left and the right hand
func shows(id: int, now: float, shaky: float, palms: Array[Vector3], eye: Vector3, dt: float) -> Array:
	var x := now - Gestures.LATER
	var middle := (palms[0] + palms[1]) * 0.5 + Vector3.UP * 0.035
	var c: Cast = held.get(id)
	if c == null:
		if x < 0.0 and now != Gestures.READY or x >= 2.4:
			return [middle, 0.0]
		c = main.words._free()
		c.take(id == 0, "taki")
		c.burns(true)
		held[id] = c
	if x < 1.0:  # the seal, or ready, or put away
		if x < 0.0 and now != Gestures.READY:
			c.keep(0.0, 0.0, middle, eye, dt)
			if c.gone_out():
				held.erase(id)
		else:
			c.wait(Gestures.READY if x < 0.0 else Gestures.GATHERS + x, middle, dt)
		return [middle, c.shines()]
	var under := palms[1] + Vector3.DOWN * 0.075 * c._zoom()
	if x >= 2.4:  # let go where there is no ground for it
		c.keep(0.0, 0.0, under, eye, dt)
		if c.gone_out():
			held.erase(id)
		return [under, c.shines()]
	c.small = 0.85 if id == 0 else clampf(0.21 * main.walker.cam.global_position.distance_to(under), 1.0, 2.6)
	c.keep(clampf(x - 1.0, 0.01, 1.0), shaky, under, eye, dt)
	return [under, c.shines()]


# ---- in the ground
func _process(_dt: float) -> void:
	if main.walker and not main.walker.held:
		steps(0, main.walker.position)
	for t: Trap in traps.duplicate():
		_shows(t)
	for b in bursts:
		if b.began >= 0.0:
			_heave(b)


func _shows(t: Trap) -> void:
	var age: float = main.time - t.born
	var eye: Vector3 = main.walker.cam.global_position
	if t.falls:
		var u := clampf(age / FALLS, 0.0, 1.0)
		var k := u * u
		var flat := Cast.laid(t.at + t.out * 0.10, t.out, Vector3(-sin(t.turn), 0, -cos(t.turn)), 1.0).basis
		var tall := Cast.LARGE * 0.78
		var last := Basis(flat.x, -flat.z, flat.y)
		var turned := t.from.basis.orthonormalized().get_rotation_quaternion().slerp(
			last.orthonormalized().get_rotation_quaternion(), smoothstep(0.0, 0.8, u)
		)
		var big := t.from.basis.get_scale().lerp(Vector3(tall * 140.0 / 240.0, tall, 1.0), k)
		var gone := smoothstep(FALLS, FALLS + 0.25, age)
		var at := t.from.origin.lerp(t.at + t.out * 0.10, k)
		t.falls._shows(0, Transform3D(Basis(turned) * Basis.from_scale(Vector3(big.x, big.y, 1.0)), at), 1.0, 1.0 - gone)
		t.falls._lights(at, 0.6 + 0.9 * k, (0.5 + 1.1 * exp(-absf(age - FALLS) / 0.08)) * (1.0 - gone), 0.0, 0.2)
		if gone >= 1.0:
			t.falls.stop()
			t.falls = null
	var s: float = main.time - t.sprung if t.sprung >= 0.0 else -1.0
	_breathes(t, age, s, eye.distance_to(t.at))
	var lives := smoothstep(FALLS - 0.05, FALLS + 0.10, age) * (1.0 - smoothstep(LASTS - 3.0, LASTS, age))
	var far := eye.distance_to(t.at)
	if t.id != 0:  # one that is not theirs is only found by whoever looks where they walk
		lives *= lerpf(0.60, 0.12, smoothstep(4.0, 18.0, far))
	lives *= 1.0 - smoothstep(0.0, 0.07, s)
	t.mark.visible = lives > 0.004 and far < 60.0
	t.mark.set_instance_shader_parameter(&"age", maxf(age - FALLS, 0.0))
	t.mark.set_instance_shader_parameter(&"strength", lives)
	if s >= HUSH and not t.broke:
		t.broke = true
		if s < HUSH + 1.0:
			_breaks(t)
	if t.broke or age > LASTS:
		if t.falls:
			t.falls.stop()
		t.mark.queue_free()
		traps.erase(t)


func _breaks(t: Trap) -> void:
	var c: Cast = main.words._free()
	c.take(false)
	c.burns(true)
	c.quiet = true  # what it does stands below
	c.dims = 0.7
	c.small = 1.45
	c.from = Transform3D(Basis.from_scale(Vector3(0.35, 0.6, 1.0)), t.at - t.out * 0.9)
	c.fly(t.at, t.out, 1.0)
	c.long = 0.10
	var b := bursts[0]
	for one in bursts:
		if one.began < b.began:
			b = one
	b.began = t.sprung + HUSH
	var red: float = main.share_at(t.at.x, t.at.z)
	Rift.like_land(main, b.look, red)
	_plain(b.look, red)
	var line := PackedVector4Array()
	line.resize(64)
	line.fill(Vector4(t.at.x, t.at.y + 0.5, t.at.z, 1.0))
	b.look.set_shader_parameter("line", line)
	b.look.set_shader_parameter("ends", 0.0)
	var r := RandomNumberGenerator.new()
	r.seed = t.index * 131 + int(t.at.x * 10.0)
	var first := r.randf() * TAU
	for i in SLABS:
		var side := Vector3.RIGHT.rotated(Vector3.UP, first + (i + r.randf_range(-0.25, 0.25)) * TAU / SLABS)
		var ahead := Vector3.UP.cross(side)
		var foot := t.at + side * r.randf_range(0.95, 1.40)
		foot.y = main.ground_at(foot.x, foot.z) if absf(main.ground_at(foot.x, foot.z) - t.at.y) < 1.5 else t.at.y
		var turned := Basis(Vector3.UP.cross(-side), Vector3.UP, -side).rotated(ahead, r.randf_range(0.16, 0.52))
		b.places[i] = Transform3D(turned.rotated(Vector3.UP, r.randf_range(-0.3, 0.3)), foot)
	b.says.stream = Cast.sounds["taki_breaks_%d" % (1 + t.index % 4)]
	b.says.position = t.at
	b.says.volume_db = -9.0 * bursts.filter(func(q: Burst) -> bool: return q != b and q.began >= 0.0 and b.began - q.began < 0.25).size()  # one blow can set off all three
	b.says.max_db = b.says.volume_db  # near the ear only this limit counts
	b.says.play(Cast.LEAD - 0.02)
	main.words.knocks(t.at, HURTS, 4.0, 7.5, 8.0, t.index, t.id, -1, HARMS)


func _plain(m: ShaderMaterial, red: float) -> void:  # small slabs among the grey stones of the meadow: as grey as they are, and hardly any crumbs
	var pale: Color = m.get_shader_parameter("pale")
	var dark: Color = m.get_shader_parameter("dark")
	var grey := pale.lerp(dark, 0.42)
	var even := grey.get_luminance()
	if red <= 0.5:  # 0.72: measured beside a stone in the same sun
		m.set_shader_parameter("pale", grey.lerp(Color(even, even, even), 0.5) * 0.72)
	m.set_shader_parameter("clods", 0.6 if red > 0.5 else 0.22)


func _heave(b: Burst) -> void:
	var s: float = main.time - b.began
	b.look.set_shader_parameter("strength", 1.6 * exp(-maxf(s, 0.0) / 1.6))
	if s >= STANDS and b.says.stream != Cast.sounds.taki_sinks:
		b.says.stream = Cast.sounds.taki_sinks
		b.says.volume_db = 0.0
		b.says.play(minf(s - STANDS, 2.0))
	for i in SLABS:
		var x := s - i * 0.018
		var u := clampf(x / RISE, 0.0, 1.0)
		var up := 1.0 - pow(1.0 - u, 3.0) + 0.10 * sin(clampf(x / (RISE + 0.25), 0.0, 1.0) * PI) * u
		var sinks := clampf((s - STANDS - i * 0.13) / SINKS, 0.0, 1.0)
		up *= 1.0 - sinks * sinks * (3.0 - 2.0 * sinks)
		var t := b.places[i]
		t.origin -= t.basis.y * (3.6 * b.small[i] + 0.4) * (1.0 - up)
		if sinks > 0.0 and sinks < 1.0:
			t.origin += Vector3(sin(s * 67.0 + i), 0, sin(s * 59.0 + i * 2.0)) * 0.006
		b.slabs[i].visible = up > 0.01 and s >= 0.0
		b.slabs[i].global_transform = t.scaled_local(Vector3.ONE * b.small[i])
		b.shapes[i].global_transform = t
		var solid := up > 0.4 and x > 0.12
		if b.shapes[i].disabled == solid:
			b.shapes[i].disabled = not solid
			if solid:
				_lifts(b, i)
	if s > STANDS + SINKS + 1.0 or s < -1.0:
		_ends(b)


func _lifts(b: Burst, i: int) -> void:  # whoever is where a slab comes up is not shut in: it takes them along
	var w: CharacterBody3D = main.walker
	var at := b.places[i].affine_inverse() * (w.position + Vector3.UP * 0.8) / b.small[i]
	if w.position.distance_to(b.places[i].origin) < 3.5 and b.slabs[i].mesh.get_aabb().grow(0.5).has_point(at):
		w.position.y = maxf(w.position.y, b.places[i].origin.y + 3.6 * b.small[i] * 0.8)
		w.velocity.y = maxf(w.velocity.y, 4.0)


func _ends(b: Burst) -> void:
	b.began = -1.0
	b.says.stop()
	for i in SLABS:
		b.slabs[i].visible = false
		b.shapes[i].disabled = true


func shakes() -> Vector3:
	var out := Vector3.ZERO
	for b in bursts:
		var s: float = main.time - b.began
		if b.began >= 0.0 and s >= 0.0 and s < 1.0:
			var much := 0.06 * exp(-s / 0.14) * exp(-main.walker.cam.global_position.distance_to(b.places[0].origin) / 9.0)
			out += Vector3(sin(s * 83.0), sin(s * 97.0 + 1.0), 0.6 * sin(s * 71.0)) * much
	return out


func forget() -> void:
	for t in traps:
		if t.falls:
			t.falls.stop()
		t.mark.queue_free()
	traps.clear()
	for b in bursts:
		_ends(b)
	for id: int in held.keys():
		held[id].stop()
	held.clear()


func drop(id: int) -> void:  # they have left, and what they hid goes out
	if held.has(id):
		held[id].stop()
		held.erase(id)
	for t in traps:
		if t.id == id and t.sprung < 0.0:
			t.born = minf(t.born, main.time - LASTS + 1.0)


func warm() -> void:
	var cam: Camera3D = main.walker.cam
	var at: Vector3 = cam.global_position - cam.global_basis.z * 5.0
	set_process(false)
	_plant(0, [PLANTS, 0, at, Vector3.UP, 0.0, main.time - 1.0])
	var t := traps[0]
	t.mark.visible = true
	t.mark.set_instance_shader_parameter(&"strength", 1.0)
	var b := bursts[0]
	Rift.like_land(main, b.look, main.share_at(at.x, at.z))
	b.slabs[0].global_transform = Transform3D(Basis(), at)
	b.slabs[0].visible = true
	for i in 3:
		await RenderingServer.frame_post_draw
	forget()
	set_process(true)
