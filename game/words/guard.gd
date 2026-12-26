extends Node3D
# "taku", do not break: "tak" with the ending -u, not (kirren/README.md). The guard of Wrath. Its seal: both hands closed, the forearms crossed before the chest.
# Hold: the forearms cross again, and the burning word stands before them like a shield, for HOLDS seconds at most. A blow from the front (FRONT) does not touch them: the word catches it, cracks and burns hotter.
# From behind they are open, and from below: "taki" breaks under it. LIMIT "tak"s are what it bears; a graver word counts for more.
# Let go: the "not" falls off, and what is left is "tak". Every blow that was caught flies off as a burning "tak", where they look. Too many, or held too long: it breaks before them and throws them back.
# Each computer says for its own player what was caught (net/session.gd, WAKE). words.gd has the wheel and the seal. The hands count from Gestures.KEEPS.
enum { CATCH = 12, RETURNS, BREAKS }
const Cast := preload("cast.gd")
const Gestures := preload("../figure/gestures.gd")
const RISES := 0.16  # seconds until it stands and catches
const HOLDS := 4.0
const WARNS := 1.1  # so long before the end it begins to flicker
const RESTS := 1.3  # seconds before it can be raised again
const TIRES := 3.0  # and after it has broken
const FRONT := 0.35  # cosine: 70 degrees to each side
const LIMIT := 3.0
const ONE := 7.0  # metres a second: a blow as strong as a full "tak" counts for 1
const MANY := 4  # so many fly back at most
const REACH := 34.0  # metres
const LEAVES := 0.13  # seconds after they let go the first one flies
const APART := 0.07  # and each next one so much later
const FALLS := 0.42  # seconds until nothing is left of the broken word
const ROUND := 1.3  # metres from the chest to the shield, as in guard_veil.gdshader
const CHEST := 1.2
static var cap: ArrayMesh
static var skin: ShaderMaterial
var main: Node3D
var all := {}  # player: Shield
var held := -1.0  # seconds since this player raised it, below 0: down
var after := -1.0  # seconds since they let go, or since it broke
var broke := false
var rest := 0.0
var veils := {}  # player: [the shield one sees, the last three blows on it: where, when]


class Shield:
	var word: Cast
	var up := false
	var began := 0.0
	var load := 0.0
	var hits := 0
	var hit := -9.0  # when the last blow came
	var from := Vector3.ZERO  # and from where, out of the body
	var ended := -1.0  # when it was let go or broke
	var broke := false
	var at := Transform3D.IDENTITY
	var goals := PackedVector3Array()
	var normals := PackedVector3Array()
	var power := 0.0
	var gone := 0  # so many have flown


func _init(m: Node3D) -> void:
	main = m


func _ready() -> void:
	main.net.waked.connect(heard)
	if cap == null:
		cap = _cap()
		skin = Cast.look("guard_veil", 1)
		skin.set_shader_parameter(&"radius", ROUND)


# ---- this player
func number() -> float:  # what the hands do, from Gestures.KEEPS on; 0: nothing
	if held >= 0.0:
		var s: Shield = all.get(0)
		var x: float = main.time - s.hit if s else 9.0
		return 2.0 + maxf(x, 0.01) if x < 0.38 else 1.0 + clampf(held, 0.01, 0.99)
	if after >= 0.0:
		return (3.5 if broke else 2.5) + clampf(after, 0.01, 0.8)
	return 0.0


func tick(down: bool, dt: float) -> void:  # its seal is made, and nothing else needs the hands
	rest = maxf(rest - dt, 0.0)
	if after >= 0.0:
		after += dt
		if after > 0.62:
			after = -1.0
	elif held >= 0.0:
		held += dt
		if not down and held > RISES + 0.06:
			_lets_go()
		elif held > HOLDS:
			_breaks(Vector3.ZERO)
	elif down and rest == 0.0:
		held = 0.0


func busy() -> bool:
	return held >= 0.0 or after >= 0.0


func lowers() -> void:  # the menu, another word, a blow from behind: it only goes out
	if held >= 0.0:
		held = -1.0
		rest = RESTS
		if all.has(0):
			all[0].load = 0.0
			all[0].hits = 0


func load_of(id: int) -> float:
	return all[id].load if all.has(id) and all[id].up else 0.0


func aims() -> Array:  # where they fly: close beside each other, as many as were caught
	var out := []
	var s: Shield = all.get(0)
	if s == null or s.hits == 0:
		return out
	for i in mini(s.hits, MANY):
		out.append(main.words.aim(_beside(i, mini(s.hits, MANY)), REACH))
	return out


static func _beside(i: int, many: int) -> Vector2:
	return Vector2((i - (many - 1) * 0.5) * 0.045, [0.004, -0.008, 0.010, -0.005][i] * float(many > 1))


func _lets_go() -> void:
	held = -1.0
	after = 0.0
	broke = false
	rest = RESTS
	var goals := PackedVector3Array()
	var normals := PackedVector3Array()
	for to: Array in aims():
		goals.append(to[0])
		normals.append(to[1])
	var power := 0.0
	if goals:
		power = clampf(0.45 + 0.55 * all[0].load / goals.size(), 0.0, 1.0)
	_returns(0, goals, normals, power)
	main.net.wake([RETURNS, goals, normals, power])


func _breaks(from: Vector3) -> void:
	held = -1.0
	after = 0.0
	broke = true
	rest = TIRES
	_broken(0)
	main.net.wake([BREAKS])
	var w: CharacterBody3D = main.walker
	var back := -from if from != Vector3.ZERO else Vector3(sin(w.turn), 0, cos(w.turn))
	w.velocity = back * 6.0 + Vector3.UP * 3.0
	w.thrown = 0.12
	main.words.stun = maxf(main.words.stun, 0.55)


# ---- a blow
# foot, by: as in words.knocks(). -> the word has caught it
func catches(victim: int, foot: Vector3, by: int, most: float) -> bool:
	var s: Shield = all.get(victim)
	if by == victim or s == null or not s.up or main.time - s.began < RISES:
		return false
	var at: Vector3 = main.words.ward.where(victim)
	var from := (foot - at) * Vector3(1, 0, 1)
	if from.length() < 0.6 and foot.y - at.y < 0.5:  # it comes out of the ground under them
		return false
	if from.length() < 0.2:
		if by < 0:
			return false
		from = (main.words.ward.where(by) - at) * Vector3(1, 0, 1)
	from = from.normalized()
	if from.dot(main.words.ward.looks(victim)) < FRONT:
		return false
	var much := clampf(most / ONE, 0.2, 2.5)
	from = (from * ROUND + Vector3.UP * clampf(foot.y - at.y - CHEST, -0.75, 0.55)).normalized()  # where on the shield
	if victim == 0:
		main.net.wake([CATCH, much, from])
	_caught(victim, much, from)
	if victim == 0 and s.load > LIMIT + 0.01:
		_breaks(from)
	return true


func _caught(id: int, much: float, from: Vector3) -> void:
	var s: Shield = all.get(id)
	if s == null:
		return
	s.load += much
	s.hits += 1
	s.hit = main.time
	s.from = from
	_lit(id, from)
	_says(s.word, "taku_catches_%d" % clampi(ceili(s.load - 0.01), 1, 3), s.at.origin, 1.06 - 0.03 * s.hits, Cast.LEAD - 0.01)


func heard(id: int, v: Array) -> void:
	match v[0]:
		CATCH:
			_caught(id, v[1], v[2])
		RETURNS:
			_returns(id, v[1], v[2], v[3])
		BREAKS:
			_broken(id)


func _returns(id: int, goals: PackedVector3Array, normals: PackedVector3Array, power: float) -> void:
	var s: Shield = all.get(id)
	if s == null or s.ended >= 0.0:
		if goals.is_empty():
			return
		s = _raise(id)  # nobody sees their hands from here, but the words strike all the same
		var ahead: Vector3 = main.words.ward.looks(id)
		s.at = Transform3D(Basis.from_scale(Vector3.ONE), main.words.ward.where(id) + Vector3.UP * 1.2 + ahead * 0.85)
	s.up = false
	s.ended = main.time
	s.goals = goals
	s.normals = normals
	s.power = power
	if goals:
		_says(s.word, "taku_opens", s.at.origin, 1.0)


func _broken(id: int) -> void:
	var s: Shield = all.get(id)
	if s == null:
		return
	s.up = false
	s.broke = true
	s.ended = main.time
	var ahead: Vector3 = main.words.ward.looks(id)
	for a: float in [-0.7, 0.0, 0.7]:  # all of it lights up once more
		_lit(id, (ahead.rotated(Vector3.UP, a) + Vector3.UP * 0.2 * cos(a * 4.0)).normalized())
	_says(s.word, "taku_fails", s.at.origin, 1.0, Cast.LEAD - 0.01)


func _says(c: Cast, file: String, at: Vector3, pitch: float, since := 0.0) -> void:
	if c.quiet:
		return
	c.says.stream = Cast.sounds[file]
	c.says.pitch_scale = pitch
	c.says.unit_size = 5.0
	c.says.position = at
	c.says.play(since)


func _warns(c: Cast, at: Vector3, late: float) -> void:  # the last WARNS seconds, beside whatever else it says: let go!
	if late < 0.0 or c.quiet:
		return
	c.breaks.position = at
	if c.breaks.stream != Cast.sounds.taku_warns:
		c.breaks.stream = Cast.sounds.taku_warns
		c.breaks.pitch_scale = 1.0
		c.breaks.volume_db = -8.0  # this voice carries far, for blows
		c.breaks.play(late)


# ---- what one sees
func _raise(id: int) -> Shield:
	var s: Shield = all.get(id)
	if s:
		s.word.says.unit_size = 1.5
		s.word.stop()
	s = Shield.new()
	s.began = main.time
	s.word = main.words._free()
	s.word.take(id == 0, "taku")
	s.word.burns(true)
	all[id] = s
	return s


# The hands of somebody. palms: hollow of the left and the right hand -> the light for the clothes
func shows(id: int, now: float, palms: Array[Vector3], eye: Vector3, dt: float) -> Array:
	var x := now - Gestures.KEEPS
	var seat := (palms[0] + palms[1]) * 0.5 + Vector3.UP * 0.02
	var s: Shield = all.get(id)
	if s and s.ended >= 0.0:  # it is flying, or falls to pieces: _process()
		return [seat, 0.6 * exp(-(main.time - s.ended) / 0.15)]
	if s == null:
		if x < 0.0 and now != Gestures.READY or x >= 2.4:
			return [seat, 0.0]
		s = _raise(id)
	var c := s.word
	if x >= 1.0 and x < 2.4:
		if not s.up:
			s.up = true
			s.began = main.time
			s.load = 0.0
			s.hits = 0
			s.hit = -9.0
			_says(c, "taku_rises", seat, 1.0)
		_stands(id, s, eye, dt)
		return [seat, 0.55 + 0.25 * s.load / LIMIT + 0.5 * exp(-(main.time - s.hit) / 0.12)]
	if s.up:  # put away
		s.up = false
		c.hums.stop()
		c.breaks.stream = Cast.sounds.tak_breaks
	c.words[0].set_instance_shader_parameter(&"flare", 0.0)
	c.burst.visible = false
	if x < 0.0 and now != Gestures.READY:
		c.keep(0.0, 0.0, seat, eye, dt)
		if c.gone_out():
			all.erase(id)
	else:
		c.wait(Gestures.READY if x < 0.0 else Gestures.GATHERS + x, seat, dt)
	return [seat, c.shines()]


func _place(id: int, s: Shield) -> Transform3D:  # before the eyes of whoever holds it; for others before the chest, as tall as a child
	var age: float = main.time - s.began
	var u := 1.0 - pow(1.0 - clampf(age / RISES, 0.0, 1.0), 2.0)
	var x: float = main.time - s.hit
	var jolt := exp(-x / 0.09) * smoothstep(0.0, 0.02, x)
	var near := clampf((age - HOLDS + WARNS) / WARNS, 0.0, 1.0)
	var t: float = main.time
	var shiver := Vector3(sin(t * 83.0), sin(t * 97.0 + 1.0), 0.0) * (0.004 * s.load + 0.012 * near + 0.03 * jolt)
	if id == 0:
		var cam: Camera3D = main.walker.cam
		var b := cam.global_basis.orthonormalized()
		var z: float = s.word._zoom()
		var tall := 0.92 * z * lerpf(0.3, 1.0, u)
		var at := cam.global_position - b.z * (lerpf(0.7, 1.25, u) - 0.16 * jolt) + b * (shiver + Vector3(0.0, -0.05, 0.0) * z)
		return Transform3D(b * Basis.from_scale(Vector3(tall * 140.0 / 240.0, tall, 1.0)), at)
	var ahead: Vector3 = main.words.ward.looks(id)
	var side := Vector3.UP.cross(ahead)
	var tall := 2.2 * lerpf(0.3, 1.0, u)
	var at: Vector3 = (
		main.words.ward.where(id) + Vector3.UP * 1.25 + ahead * (lerpf(0.4, 1.0, u) - 0.2 * jolt) + side * shiver.x + Vector3.UP * shiver.y
	)
	return Transform3D(Basis(side, Vector3.UP, ahead) * Basis.from_scale(Vector3(tall * 140.0 / 240.0, tall, 1.0)), at)


func _stands(id: int, s: Shield, eye: Vector3, dt: float) -> void:
	var c := s.word
	var age: float = main.time - s.began
	var x: float = main.time - s.hit
	var near := clampf((age - HOLDS + WARNS) / WARNS, 0.0, 1.0)
	s.at = _place(id, s)
	c.keep(0.35 + 0.65 * minf(s.load / LIMIT, 1.0), 0.0, s.at.origin, eye, dt)  # it hums
	_warns(c, s.at.origin, age - HOLDS + WARNS)
	var hot := s.load / LIMIT
	var flicker := 1.0 - 0.45 * near * float(sin(main.time * 47.0) * sin(main.time * 31.0) > 0.1)
	c._shows(0, s.at, smoothstep(0.0, RISES, age), (0.62 if id == 0 else 1.25) * (1.0 + 0.35 * hot) * flicker)
	c.words[0].set_instance_shader_parameter(&"broken", 0.10 * minf(s.hits, 4.0) + 0.16 * exp(-x / 0.10) * float(s.hits > 0))
	c.words[0].set_instance_shader_parameter(&"flare", 0.15 + 0.55 * hot + 1.4 * exp(-x / 0.13))
	c._lights(
		s.at.origin, 0.9 if id == 0 else 1.5, 0.12 + 0.20 * hot + (0.9 if id == 0 else 2.2) * exp(-x / 0.10), 0.5 * exp(-x / 0.06), 0.3
	)
	c.burst.visible = x < 1.4
	if c.burst.visible:
		var out := s.from
		var side := Vector3.UP.cross(out).normalized()
		c.burst.global_transform = Transform3D(Basis(side, out, side.cross(out)), _chest(id) + out * ROUND)
		c.burst.set_instance_shader_parameter(&"age", x)
		c.burst.set_instance_shader_parameter(&"size", 0.45)
		c.burst.set_instance_shader_parameter(&"red", 1.0)


func _chest(id: int) -> Vector3:
	return main.words.ward.where(id) + Vector3.UP * CHEST


func _lit(id: int, from: Vector3) -> void:
	if not veils.has(id):
		var n := MeshInstance3D.new()
		n.mesh = cap
		n.material_override = skin
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.top_level = true
		add_child(n)
		veils[id] = [n, []]
	var hits: Array = veils[id][1]
	hits.push_front([from, main.time])
	hits.resize(mini(hits.size(), 3))


func _veil(id: int) -> void:
	var n: MeshInstance3D = veils[id][0]
	var hits: Array = veils[id][1]
	n.visible = not hits.is_empty() and main.time - hits[0][1] < 1.2
	if not n.visible:
		return
	var ahead: Vector3 = main.words.ward.looks(id)
	n.global_transform = Transform3D(Basis(Vector3.UP.cross(ahead), Vector3.UP, ahead) * Basis.from_scale(Vector3.ONE * ROUND), _chest(id))
	for i in hits.size():
		var at: Vector3 = hits[i][0]
		n.set_instance_shader_parameter([&"hit_a", &"hit_b", &"hit_c"][i], Vector4(at.x, at.y, at.z, main.time - hits[i][1]))
	n.set_instance_shader_parameter(&"strength", 0.85 if id == 0 else 1.3)


static func _cap() -> ArrayMesh:  # a part of a sphere of one metre, open behind: z is ahead
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in 32:
		for k in 20:
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var u := Vector2((i + q.x) / 32.0, (k + q.y) / 20.0)
				var side := lerpf(-1.65, 1.65, u.x)
				var up := lerpf(-0.95, 0.95, u.y)
				v.append(Vector3(sin(side) * cos(up), sin(up), cos(side) * cos(up)))
				uv.append(u)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func warm() -> void:  # behind the loading picture, or the first blow would stop the game for a moment
	_lit(0, main.words.ward.looks(0))
	for i in 3:
		veils[0][1][0][1] = main.time - 0.1
		await RenderingServer.frame_post_draw
	_forgets(0)


func _forgets(id: int) -> void:
	if veils.has(id):
		veils[id][0].queue_free()
		veils.erase(id)


func _process(_dt: float) -> void:
	for id: int in veils:
		_veil(id)
	for id: int in all.keys():
		var s: Shield = all[id]
		if s.ended >= 0.0:
			_ends(id, s)


func _ends(id: int, s: Shield) -> void:
	var c := s.word
	var x: float = main.time - s.ended
	c.hums.stop()
	c.breaks.stop()
	c.burst.visible = c.burst.visible and x < 0.8
	if s.broke:  # it breaks in two before them, and the halves fall
		var u := clampf(x / FALLS, 0.0, 1.0)
		var at := s.at
		at.origin += Vector3.DOWN * 0.5 * u * u
		c._shows(0, at, 1.0, (0.9 if id == 0 else 1.5) * (1.0 - smoothstep(0.3, 1.0, u)))
		c.words[0].set_instance_shader_parameter(&"broken", 0.4 + 1.2 * u)
		c.words[0].set_instance_shader_parameter(&"flare", 1.6 * exp(-x / 0.10))
		c._lights(s.at.origin, 1.6, (1.0 if id == 0 else 3.0) * exp(-x / 0.10), 0.8 * exp(-x / 0.06), 0.4)
	elif s.goals.is_empty():
		c._shows(0, s.at, 1.0, 0.6 * (1.0 - smoothstep(0.0, 0.16, x)))
		c._lights(s.at.origin, 0.9, 0.12 * (1.0 - smoothstep(0.0, 0.16, x)), 0.0)
	else:  # the "not" falls off, and it flies apart
		var u := smoothstep(0.0, LEAVES, x)
		c._shows(
			0,
			s.at.scaled_local(Vector3.ONE * (1.0 + 0.25 * u)),
			1.0,
			(0.7 if id == 0 else 1.4) * (1.0 - smoothstep(LEAVES * 0.6, LEAVES + 0.12, x))
		)
		c.words[0].set_instance_shader_parameter(&"broken", 0.4 + 1.1 * u)
		c.words[0].set_instance_shader_parameter(&"flare", 1.5)
		c._lights(s.at.origin, 1.2, 1.4 * exp(-absf(x - LEAVES) / 0.06), 0.6 * exp(-absf(x - LEAVES) / 0.04), 0.3)
		while s.gone < s.goals.size() and x > LEAVES + s.gone * APART:
			_flies(id, s)
	if x > maxf(FALLS, LEAVES + s.goals.size() * APART) + 0.2:
		if not c.says.playing:
			c.stop()
			all.erase(id)
	if x > 1.4 and all.get(id) == s:
		c.stop()
		all.erase(id)


func _flies(id: int, s: Shield) -> void:
	var i := s.gone
	s.gone += 1
	var t: Cast = main.words._free()
	t.take(id == 0)
	t.burns(true)
	t.hushed = true
	t.by = id
	t.small = 0.92
	t.tone = 0.92 + 0.05 * i
	var tall := 0.30 if id == 0 else 0.6
	var off := s.at.basis.orthonormalized() * Vector3(_beside(i, s.goals.size()).x * 4.0, 0.12 - 0.08 * i, 0.0)
	t.from = Transform3D(s.at.basis.orthonormalized() * Basis.from_scale(Vector3(tall * 140.0 / 240.0, tall, 1.0)), s.at.origin + off)
	t.fly(s.goals[i], s.normals[i], s.power)
	t.says.stream = Cast.sounds.taku_leaves
	t.says.pitch_scale = t.tone + 0.05 * i
	t.says.position = t.from.origin
	t.says.play()


func shakes() -> Vector3:  # the blow goes through the arms into the eye
	var s: Shield = all.get(0)
	if s == null:
		return Vector3.ZERO
	var x: float = main.time - s.hit
	return Vector3(sin(x * 89.0), 0.7 * sin(x * 101.0 + 1.0), 0.0) * 0.022 * exp(-x / 0.10) if x < 0.6 else Vector3.ZERO


func drop(id: int) -> void:
	_forgets(id)
	if all.has(id):
		all[id].word.says.unit_size = 1.5
		all[id].word.stop()
		all.erase(id)


func forget() -> void:
	for id: int in all.keys() + veils.keys():
		drop(id)
	held = -1.0
	after = -1.0
	rest = 0.0
