extends Node3D
# "ren", speak! The light word of Wrath against everybody round the player: a voice, and no more. Its seal: both hands are cupped to an open mouth.
# Hold the left mouse button: the hands lift the word, a breath gets deeper and deeper, and a line on the ground runs outward: so far they will be heard.
# Let go: everything falls silent for a blink, then both palms strike the word into the ground, and there it burns (MARK). A ring of bent air rolls over the land on all sides (voice_ring.gdshader), and the word rides on it, burning, WORDS times.
# Grass and heather are pressed down where it passes (shouted() in shaders/place.gdshaderinc), dust rises, and whoever it reaches is thrown back, the nearer the harder; what they were charging goes out.
# The answers: be further away, stand behind a rock, or hold "taku" toward the voice. It sets off "taki" too.
# Told is only where, how far and when (net/session.gd, WAKE): everything follows from that, and each computer asks only for the feet of its own player.
const Cast := preload("cast.gd")
const Gestures := preload("../figure/gestures.gd")
const SPEAKS := 18  # the message
const FROM := 6.0  # metres: a word that is let go at once
const TO := 14.0
const GASP := 0.22  # seconds of silence after letting go. The shout in ren_shout.wav begins there
const ROLLS := 0.80  # seconds until the ring has come to its end
const LASTS := 2.6  # and until nothing is left to see
const POOL := 5
const WORDS := 12
const HIGH := 2.4  # metres, the ring
const LEAST := 4.5  # metres a second, at the end of its way
const MARK := 1.35  # metres: the word in the ground
const AHEAD := 0.86  # metres before the feet its middle lies: the palms (PALMS in figure/casts.gd) strike its foot, and the body does not hide it
const STOOPS := 1.0  # metres the own eyes go down with the blow, before walker.gd makes it less
const HARMS := 5.0  # health in the middle of it (life/life.gd)
const MOST := 10.0
static var band: ArrayMesh
var main: Node3D
var held := {}  # player: the word in their hands
var all: Array[Shout] = []
var palms_at := {}  # player: the middle between their hands, now
var line := MeshInstance3D.new()  # so far it will be heard


class Shout:
	var id := 0
	var born := -1.0  # when they let go; below 0: none
	var at := Vector3.ZERO  # their feet
	var turn := 0.0  # which way they look: there a word stands in the middle
	var full := 0.0  # metres
	var falls: Cast  # the word that was in their hands, drawn in
	var hit := {}  # who has been reached
	var spoken := false
	var heard := false
	var tall := PackedFloat32Array()  # luck of each word
	var words: Array[MeshInstance3D] = []
	var ring: MeshInstance3D
	var veil: MeshInstance3D
	var dust: MeshInstance3D
	var mark: MeshInstance3D  # the word where it was struck into the ground
	var says := AudioStreamPlayer3D.new()
	var passes := AudioStreamPlayer3D.new()
	var strikes := AudioStreamPlayer3D.new()  # the word meets the ground, as "tak" does

	func when(d: float) -> float:  # seconds after the shout at which it is so far out
		return ROLLS * (1.0 - sqrt(maxf(1.0 - d / full, 0.0)))

	func radius(s: float) -> float:
		var u := 1.0 - clampf(s / ROLLS, 0.0, 1.0)
		return full * (1.0 - u * u)


func _init(m: Node3D) -> void:
	main = m


func _ready() -> void:
	if band == null:
		band = _band()
	for i in POOL:
		all.append(_shout())
	line.mesh = BoxMesh.new()
	line.material_override = Cast.look("ward_veil", 0)
	line.scale = Vector3.ONE * 44.0
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	line.top_level = true
	line.visible = false
	add_child(line)
	main.net.waked.connect(heard)


static func _band() -> ArrayMesh:  # vertex: x once round, y from the ground to the top
	var v := PackedVector3Array()
	var n := PackedInt32Array()
	for i in 121:
		for j in 9:
			v.append(Vector3(i / 120.0, j / 8.0, 0.0))
	for i in 120:
		for j in 8:
			var a := i * 9 + j
			n.append_array([a, a + 9, a + 1, a + 1, a + 9, a + 10])
	var s := []
	s.resize(Mesh.ARRAY_MAX)
	s[Mesh.ARRAY_VERTEX] = v
	s[Mesh.ARRAY_INDEX] = n
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s)
	return m


func _shout() -> Shout:
	var q := Shout.new()
	var paint := Cast.look("ward_word", 3)
	paint.set_shader_parameter(&"word_map", Cast.pictures.ren)
	var square := QuadMesh.new()
	for i in WORDS:
		q.words.append(_part(square, paint))
		q.tall.append(1.0 + 0.22 * sin(i * 2.4 + 0.5))
	q.mark = _part(square, paint)
	q.ring = _part(band, Cast.look("voice_ring", 2))
	q.ring.custom_aabb = AABB(Vector3(-17, -14, -17), Vector3(34, 30, 34))
	q.veil = _part(BoxMesh.new(), Cast.look("ward_veil", 0))
	q.veil.scale = Vector3.ONE * 44.0
	q.dust = _part(Cast.chips, Cast.look("chips", 3))
	q.dust.custom_aabb = AABB(Vector3.ONE * -12.0, Vector3.ONE * 24.0)
	for p: AudioStreamPlayer3D in [q.says, q.passes, q.strikes]:
		p.top_level = true
		p.max_db = 0.0
		p.attenuation_filter_db = -8.0
		p.panning_strength = 0.6
		p.bus = &"Sounds" if AudioServer.get_bus_index(&"Sounds") >= 0 else &"Master"
		add_child(p)
	q.says.unit_size = 9.0
	q.says.max_distance = 260.0
	q.strikes.unit_size = 7.0
	q.strikes.max_distance = 90.0
	q.strikes.volume_db = -7.0
	q.strikes.pitch_scale = 0.82
	q.passes.unit_size = 6.0
	q.passes.max_distance = 40.0
	return q


func _part(mesh: Mesh, paint: ShaderMaterial) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = paint
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.top_level = true
	n.visible = false
	add_child(n)
	return n


func reach(charge: float) -> float:
	return lerpf(FROM, TO, charge)


func tells(on: bool, charge: float, much: float) -> void:
	line.visible = on
	if on:
		line.global_position = main.walker.position
		line.set_instance_shader_parameter(&"told", reach(charge))
		line.set_instance_shader_parameter(&"tells", much)


# ---- it begins
func throws(charge: float) -> void:  # the own one
	var v := [SPEAKS, main.walker.position, main.walker.turn, reach(charge), main.time]
	_begin(0, v)
	main.net.wake(v)


func heard(id: int, v: Array) -> void:
	if v[0] == SPEAKS:
		_begin(id, v)


func _begin(id: int, v: Array) -> void:
	var q := all[0]
	for one in all:
		if one.born < q.born:
			q = one
	_ends(q)
	q.id = id
	q.born = v[4] if id == 0 else maxf(v[4], main.time - 0.1)
	q.at = v[1]
	q.turn = v[2]
	q.full = v[3]
	q.hit = {}
	q.spoken = false
	q.heard = false
	if held.has(id):
		q.falls = held[id]
		held.erase(id)
		q.falls.hums.stop()
		q.falls.quiet = true
	_says(q.says, "ren_shout", q.at + Vector3.UP * 1.4, main.time - q.born)


func _says(p: AudioStreamPlayer3D, file: String, at: Vector3, from: float) -> void:
	p.stream = Cast.sounds[file]
	p.position = at
	p.play(maxf(from, 0.0))


# ---- in the hands. palms: hollow of the left and the right hand
func shows(id: int, now: float, shaky: float, palms: Array[Vector3], eye: Vector3, dt: float) -> Array:
	var x := now - Gestures.VOICES
	var middle := (palms[0] + palms[1]) * 0.5 + Vector3.UP * 0.035
	palms_at[id] = middle
	var c: Cast = held.get(id)
	if c == null:
		if x < 0.0 and now != Gestures.READY or x >= 2.4:
			return [middle, 0.0]
		c = main.words._free()
		c.take(id == 0, "ren")
		c.burns(true)
		held[id] = c
	if x < 1.0 and (x >= 0.0 or now == Gestures.READY):  # the seal, or ready
		c.wait(Gestures.READY if x < 0.0 else Gestures.GATHERS + x, middle, dt)
	elif x < 0.0 or x >= 2.4:  # put away. A friend's palms are seen a little before the message comes
		c.keep(0.0, 0.0, middle, eye, dt)
		if c.gone_out():
			held.erase(id)
	else:
		c.small = 0.9 if id == 0 else clampf(0.21 * main.walker.cam.global_position.distance_to(middle), 1.0, 2.6)
		c.keep(clampf(x - 1.0, 0.01, 1.0), shaky, middle, eye, dt)
		c.words[0].set_instance_shader_parameter(&"flare", 0.45 * c.charge * (0.6 + 0.4 * sin(c.age * 5.0)))
	return [middle, c.shines()]


# ---- over the land
func _process(_dt: float) -> void:
	var press: Array[Vector4] = []
	for q in all:
		if q.born < 0.0:
			continue
		var s: float = main.time - q.born - GASP
		if s > LASTS or main.space_at(main.walker.position) != main.space_at(q.at):
			_ends(q)
			continue
		if s < 0.0:
			_draws_in(q, s + GASP)
			continue
		press.append(Vector4(q.at.x, q.at.z, s, q.full))
		_rolls(q, s)
		if main.walker and not main.walker.held:
			reaches(q, s, 0, main.walker.position)
		if q.id == 0:
			_wakes(q, s)
	press.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.z < b.z)
	while press.size() < 4:
		press.append(Vector4.ZERO)
	RenderingServer.global_shader_parameter_set("shouts", Projection(press[0], press[1], press[2], press[3]))


func _draws_in(q: Shout, t: float) -> void:  # the last gasp: the word grows white and goes down with the hands
	var c := q.falls
	if c == null:
		return
	var u := clampf(t / GASP, 0.0, 1.0)
	c.age += get_process_delta_time()
	var to := c.from
	if palms_at.has(q.id):
		to.origin = palms_at[q.id]
	to.basis = to.basis.scaled(Vector3.ONE * lerpf(1.0, 0.7, u * u))
	c._shows(0, to, 1.0, 1.3 + 0.8 * u)
	c.words[0].set_instance_shader_parameter(&"flare", 0.5 + 1.0 * u)
	c._lights(to.origin, 0.30 * c._zoom(), 1.0 + 0.4 * u, 0.0)


func _rolls(q: Shout, s: float) -> void:
	var eye: Vector3 = main.walker.cam.global_position
	if q.falls:
		q.falls.stop()
		q.falls = null
	if not q.spoken:
		q.spoken = true
		q.dust.global_position = q.at
		q.dust.set_instance_shader_parameter(&"size", 1.1)
		q.dust.set_instance_shader_parameter(&"red", main.share_at(q.at.x, q.at.z))
		q.ring.global_position = q.at
		q.ring.set_instance_shader_parameter(&"red", main.share_at(q.at.x, q.at.z))
		q.veil.global_position = q.at + Vector3.UP * 0.25
		_strikes(q)
		if s < 0.3 and is_processing():
			_says(q.strikes, "tak_breaks", q.at, 0.0)
	var u := clampf(s / ROLLS, 0.0, 1.0)
	var r := q.radius(s)
	var fades := 1.0 - smoothstep(0.55, 1.0, u)
	q.dust.visible = q.id != 0  # nobody wants stones in their own eyes
	q.dust.set_instance_shader_parameter(&"age", s)
	q.ring.visible = s < ROLLS + 1.3
	q.ring.set_instance_shader_parameter(&"radius", r)
	q.ring.set_instance_shader_parameter(&"age", s)
	q.ring.set_instance_shader_parameter(&"strength", smoothstep(0.0, 0.05, s) * (1.0 - smoothstep(0.65, 1.0, u)))
	q.ring.set_instance_shader_parameter(&"settles", smoothstep(0.0, 1.3, s - ROLLS * 0.7))
	q.veil.visible = u < 1.0
	q.veil.set_instance_shader_parameter(&"wave", maxf(r, 0.01))
	q.veil.set_instance_shader_parameter(&"force", 0.42 * fades)
	for i in WORDS:
		var n := q.words[i]
		n.visible = fades > 0.0 and r > 0.7
		if not n.visible:
			continue
		var a := i * TAU / WORDS
		var out := Vector3(-sin(q.turn + a), 0, -cos(q.turn + a))
		var tall := (0.55 + 1.35 * smoothstep(0.0, 9.0, r)) * q.tall[i]
		var p := q.at + out * r
		p.y = lerpf(q.at.y + 0.1 + tall * 0.5, main.ground_at(p.x, p.z) + 0.25 + tall * 0.5, smoothstep(0.5, 4.0, r))
		var face := out if (eye - p).dot(out) > 0.0 else -out  # one can read it from both sides
		var side := Vector3.UP.cross(face)
		var wide := tall * 140.0 / 240.0 * (1.0 + 0.35 * u)  # the ring pulls it apart
		n.global_transform = Transform3D(Basis(side * wide, Vector3.UP * tall, face), p)
		n.set_instance_shader_parameter(&"written", 1.0)
		n.set_instance_shader_parameter(&"strength", 1.35 * fades * smoothstep(0.7, 1.6, r) * smoothstep(1.0, 3.2, eye.distance_to(p)))
		n.set_instance_shader_parameter(&"moment", s + i * 0.37)
		n.set_instance_shader_parameter(&"flare", 0.5 + 0.8 * exp(-s / 0.15))
		n.set_instance_shader_parameter(&"melts", 0.75 * smoothstep(0.35, 1.0, u))
	q.mark.visible = s < LASTS - 0.2
	q.mark.set_instance_shader_parameter(&"strength", 1.5 * smoothstep(0.0, 0.03, s) * (1.0 - smoothstep(1.2, LASTS - 0.3, s)))
	q.mark.set_instance_shader_parameter(&"moment", s)
	q.mark.set_instance_shader_parameter(&"flare", 1.3 * exp(-s / 0.22))
	q.mark.set_instance_shader_parameter(&"melts", smoothstep(0.5, LASTS - 0.4, s))
	var d := ((eye - q.at) * Vector3(1, 0, 1)).length()
	if not q.heard and d < q.full and s >= q.when(d) - Cast.LEAD:
		q.heard = true
		if q.id != 0 and s < q.when(d) + 0.3:  # it goes over the own ears
			q.passes.volume_db = lerpf(0.0, -8.0, d / q.full)
			_says(q.passes, "ren_passes_%d" % (1 + int(q.born * 3.0) % 3), eye + (q.at - eye).normalized(), 0.0)


func _strikes(q: Shout) -> void:  # the word lies on the ground as the ground lies there, readable for whoever struck it
	var ahead := Vector3(-sin(q.turn), 0, -cos(q.turn))
	var p := q.at + ahead * AHEAD
	var on := func(v: Vector3) -> Vector3:
		var h: float = main.craft._floor(v.x, v.z, q.at.y) if main.craft else main.ground_at(v.x, v.z)  # in a house the floor
		return Vector3(v.x, h if absf(h - q.at.y) < 0.5 else q.at.y, v.z)
	var side := ahead.cross(Vector3.UP)
	var up: Vector3 = (on.call(p + ahead * 0.5) - on.call(p - ahead * 0.5)).normalized()
	var right: Vector3 = (on.call(p + side * 0.5) - on.call(p - side * 0.5)).normalized()
	var out := right.cross(up).normalized()
	p = on.call(p)
	q.mark.global_transform = Transform3D(Basis(up.cross(out) * MARK * 140.0 / 240.0, up * MARK, out), p + out * 0.05)
	q.mark.set_instance_shader_parameter(&"written", 1.0)


# Whether the ring has come to these feet: this player's own, and those of the partner of the developer tool
func reaches(q: Shout, s: float, victim: int, feet: Vector3) -> void:
	if victim == q.id or q.hit.has(victim) or q.born < 0.0 or s < 0.0:
		return
	var off := feet - q.at
	var d := (off * Vector3(1, 0, 1)).length()
	if d >= q.full or s < q.when(d):
		return
	q.hit[victim] = true
	if s > q.when(d) + 0.35 or absf(off.y) > 1.5 + d * 0.8 or main.space_at(feet) != main.space_at(q.at) or _shut(q.at, feet):
		return
	var foot := q.at + Vector3.UP * 0.9
	if main.words.guard.catches(victim, foot, q.id, MOST) or main.words.ward.catches(victim, foot, q.id):
		return
	if victim == 0:
		main.words.knocks(foot, q.full + 2.0, LEAST, MOST, 3.4, int(q.born * 7.0), q.id, 0, HARMS)
	else:
		main.words.struck.emit(foot, q.full + 2.0, LEAST, MOST, 3.4, q.id, victim, HARMS)


func _shut(from: Vector3, to: Vector3) -> bool:  # a rock or a wall stands between them, as high as the chest
	var ray := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 1.3, to + Vector3.UP * 1.3, 1 | main.ROCK, [main.walker.get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _wakes(q: Shout, s: float) -> void:  # whoever has shouted says so for everybody
	for trap: RefCounted in main.words.later.traps:
		if trap.sprung < 0.0 and main.time - trap.born > main.words.later.ARMS:
			var d: float = ((trap.at - q.at) * Vector3(1, 0, 1)).length()
			if d < q.full and s >= q.when(d):
				main.words.later._spring(trap)


func hushes() -> float:  # dB: the world grows quiet under a deep breath, and stops for a blink before the shout
	var out: float = -7.0 * main.words.charge if main.words.made == "ren" and main.words.since < 0.0 else 0.0
	for q in all:
		var t: float = main.time - q.born
		if q.born >= 0.0 and t >= 0.0 and t < GASP + 0.05:
			out = minf(out, -26.0 * (1.0 - smoothstep(20.0, 45.0, main.walker.position.distance_to(q.at))))
	return out


func shakes() -> Vector3:
	var out := Vector3.ZERO
	for q in all:
		var d: float = main.walker.position.distance_to(q.at)
		if q.id == 0 and q.born >= 0.0:  # the own body goes down with the blow, and comes up again
			var t: float = main.time - q.born
			out.y -= (
				STOOPS * (0.3 if main.menu.wants("calm") else 1.0) * smoothstep(0.06, GASP, t) * (1.0 - smoothstep(GASP + 0.12, 0.85, t))
			)
		var s: float = main.time - q.born - GASP
		if q.born < 0.0 or s < 0.0 or d > q.full + 6.0:
			continue
		s -= q.when(minf(d, q.full))
		if s > 0.0 and s < 0.8:
			var much := (0.030 if q.id == 0 else 0.022) * exp(-s / 0.18)
			out += Vector3(sin(s * 83.0), sin(s * 97.0 + 1.0), 0.6 * sin(s * 71.0)) * much
	return out


# ---- the end
func _ends(q: Shout) -> void:
	q.born = -1.0
	for n: MeshInstance3D in q.words + ([q.ring, q.veil, q.dust, q.mark] as Array[MeshInstance3D]):
		n.visible = false
	if q.falls:
		q.falls.stop()
		q.falls = null


func forget() -> void:
	for q in all:
		_ends(q)
		q.says.stop()
		q.passes.stop()
		q.strikes.stop()
	line.visible = false
	for id: int in held.keys():
		held[id].stop()
	held.clear()
	palms_at.clear()


func drop(id: int) -> void:
	palms_at.erase(id)
	if held.has(id):
		held[id].stop()
		held.erase(id)


func warm() -> void:  # behind the loading picture, or the first shout would stop the game for a moment
	set_process(false)
	var q := all[0]
	var cam: Camera3D = main.walker.cam
	q.at = cam.global_position - cam.global_basis.z * 4.0 + Vector3.DOWN
	q.full = 8.0
	q.heard = true
	for i in 3:
		_rolls(q, 0.12 + i * 0.02)
		tells(true, 0.3, 0.5)
		await RenderingServer.frame_post_draw
	forget()
	q.spoken = false
	set_process(true)
