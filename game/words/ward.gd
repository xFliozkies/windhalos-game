extends "grave.gd"
# "rag mulu", Wrath does not sleep!  The third of the gravest words of Wrath, carved into the gate of the red island: it answers blows.
# The first thrust goes against their own chest, and "rag" sinks into it. The light goes out of the land, embers are sucked into their hands, and between these their own God Shard comes out. They crush it, and its glass becomes nine words of Wrath.
# The second thrust opens the arms: a wave runs over the land, "mulu" stands before them, and the words are flung out and come back to wheel round them, each on a way of its own: it hesitates, runs ahead, turns the other way round.
# For twenty seconds a blow does not touch whoever stands near: a word throws itself between, holds it, and brings it back to whoever sent it, where it burns itself into the ground. Nine words, nine blows. An answer is never answered, and it can be dodged at the very end.
# When the time is over, or all nine are spent, they are torn back from wherever they struck, and are one shard again. Then the hands are stone.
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
const HOLDS := 0.28  # seconds a word holds the blow
const LOCKS := 0.30  # before it strikes its goal stands still: whoever runs or jumps then is not hit fully
const HARMS := 20.0  # health in the middle of it (life/life.gd)
const HITS := 2.4
const WORDS := ["rag", "mulu", "sen", "lir", "rin", "gar", "tak", "tur", "hos"]  # Wrath does not sleep: it sees, hears, wakes, burns, breaks, returns, kills
# The way of each of them; the same numbers go into ward_ring.gdshader. Where it begins, how fast it goes round (below 0: the other way), metres from the body, metres above the feet
const WAYS: Array[Vector4] = [
	Vector4(0.0, 1.05, 2.3, 1.15),
	Vector4(0.9, -1.30, 3.1, 1.75),
	Vector4(1.5, 0.85, 2.7, 0.70),
	Vector4(2.3, 1.55, 1.9, 1.45),
	Vector4(3.0, -0.80, 2.5, 0.95),
	Vector4(3.6, 1.25, 3.4, 1.30),
	Vector4(4.3, -1.65, 2.1, 0.75),
	Vector4(5.0, 0.70, 2.9, 2.05),
	Vector4(5.6, 1.40, 2.4, 1.60),
]
# how far it runs ahead and falls back, how much its distance and its height change, how often
const WHIMS: Array[Vector4] = [
	Vector4(0.80, 0.20, 0.45, 1.30),
	Vector4(0.60, 0.15, 0.55, 1.70),
	Vector4(0.95, 0.24, 0.25, 0.95),
	Vector4(0.45, 0.16, 0.60, 2.10),
	Vector4(0.90, 0.26, 0.40, 1.15),
	Vector4(0.70, 0.22, 0.65, 1.45),
	Vector4(0.55, 0.18, 0.30, 2.30),
	Vector4(1.05, 0.20, 0.35, 0.85),
	Vector4(0.65, 0.25, 0.70, 1.60),
]
const TALL: Array[float] = [1.10, 0.84, 0.70, 0.62, 0.92, 0.80, 1.02, 0.74, 0.90]  # metres
# tools/word_sounds.py. A blow comes Cast.LEAD after the beginning of its file
const FILES := ["ward_sinks", "ward_crushed", "ward_opens", "ward_hums", "ward_flies", "ward_joins"]
const TAKES := ["ward_catch", "ward_strikes", "ward_passes"]  # three of each
const PRESSES := 1.55  # seconds from the beginning of "ward_crushed" until the shard gives way
const FLIES := 1.60  # in "ward_flies" the word strikes at this second: a shorter way begins later in it
const PASSES := 0.45  # in "ward_passes" the word is nearest at this second
static var sounds := {}
static var shapes: Array[ArrayMesh] = []
static var glasses: Array[ShaderMaterial] = []
static var middles: Array[Vector3] = []  # where each lies in the shard
static var sizes: Array[float] = []  # each is stretched to the length of a whole shard, so that the glass of the shard fits it (ritual/crystal.gdshader)
static var rings: ArrayMesh
static var tails: ArrayMesh
static var sparks: ArrayMesh
static var fires: Array[ShaderMaterial] = []  # one for each word
var shells := {}  # player: Shell


class Shell:
	extends Node3D
	const IN_HAND := 0.055  # metres for one of the shard's own
	const HELD := 1.55  # metres high is a word that holds a blow
	const RUNS := 17.0  # metres a second, the wave
	const RITE_OUT := 1.5
	const CRUSH := 1.98
	var ward: Node3D
	var main: Node3D
	var id := 0
	var began := 0.0
	var ends := LAST
	var broken := -1.0
	var spent := {}  # word: {at, long, by, from, holds, goal, told, hit}
	var splinters: Array[MeshInstance3D] = []  # of the God Shard: when it breaks, and when it is one again
	var signs: Array = []  # the nine words: each itself, and three weaker ones behind it on its way
	var ring := MeshInstance3D.new()
	var veil := MeshInstance3D.new()
	var embers: Array[MeshInstance3D] = []  # one that is sucked in or bursts out, one that rises
	var marks: Array[MeshInstance3D] = []  # what burns in the ground: under them, and three where words have struck
	var tail: Array[MeshInstance3D] = []
	var glow: Array[MeshInstance3D] = []  # one for the hands and the body, three for blows
	var burst: Array[MeshInstance3D] = []
	var says: Array[AudioStreamPlayer3D] = []  # 0: the body; then three each for the blow that is caught, its flight, and where it strikes; two for words that go past the ear; the hands
	var hums := AudioStreamPlayer3D.new()
	var passing := [-1, -1]  # the words that are heard going past
	var nears: Array[Vector2] = []  # of each word: how far it will be from the ear, the last two times it was asked
	var asks := 0
	var rests := 0.0  # until the next one may be heard
	var passed := 0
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
		for i in MANY:
			var four: Array[MeshInstance3D] = []
			for k in 4:
				four.append(_part(QuadMesh.new(), ward.fires[i]))
			signs.append(four)
		var lines := Cast.look("ward_ring", 2)
		lines.set_shader_parameter(&"ways", WAYS)
		lines.set_shader_parameter(&"whims", WHIMS)
		ring = _part(ward.rings, lines)
		veil = _part(BoxMesh.new(), Cast.look("ward_veil", 0))
		for i in 2:
			embers.append(_part(ward.sparks, Cast.look("ward_embers", 2)))
		for i in 4:
			marks.append(_part(Cast.box, Cast.look("scar", 1)))
		for i in 3:
			tail.append(_part(ward.tails, Cast.look("ward_tail", 2)))
			burst.append(_part(Cast.chips, Cast.look("chips", 3)))
		for i in 4:
			var q := QuadMesh.new()
			q.size = Vector2(2, 2)
			glow.append(_part(q, Cast.look("glow", 2)))
		for n: MeshInstance3D in tail + burst + glow + embers + ([ring] as Array[MeshInstance3D]):
			n.custom_aabb = AABB(Vector3.ONE * -70.0, Vector3.ONE * 140.0)
		nears.resize(MANY)
		for i in 13:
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

	func _hum(at: Vector3, much: float) -> void:  # the words burn and murmur, and the heart. It runs with the clock of the picture, so the heart is heard when they burn up
		if much < 0.004 or not ward.is_processing():
			hums.stop()
			return
		hums.position = at
		hums.volume_db = (-6.0 if id == 0 else -3.0) + linear_to_db(much) - 4.0 * spent.size() / MANY
		hums.max_db = hums.volume_db
		if not hums.playing:
			hums.play(fposmod(main.time, hums.stream.get_length()))

	# A word that comes near the ear of whoever sits at this computer is heard going past, two at once at most. Three words are asked each frame where they will be PASSES seconds from now: that is when its sound is loudest
	func _passes(s: float, dt: float) -> void:
		var ear: Vector3 = main.walker.cam.global_position
		var foot: Vector3 = ward.where(id)
		for k in 2:
			if says[10 + k].playing:
				says[10 + k].position = foot + way(passing[k], s)
		rests -= dt
		if s < SECOND + 0.9 or s > ends - 0.6 or not ward.is_processing() or foot.distance_to(ear) > 7.0:
			return
		for n in 3:
			var i := asks % MANY
			asks += 1
			var far := ear.distance_to(foot + way(i, s + PASSES))
			var was := nears[i]
			nears[i] = Vector2(was.y, far)
			if was.y < was.x and was.y <= far and was.y < 3.2 and rests <= 0.0 and not spent.has(i) and not says[10 + passed % 2].playing:
				var k := passed % 2
				passed += 1
				passing[k] = i
				rests = 0.8 + 1.2 * fposmod(passed * 0.618, 1.0)
				says[10 + k].pitch_scale = clampf(0.72 + 0.24 * absf(WAYS[i].y), 0.85, 1.15)
				sound(10 + k, "ward_passes_%d" % (1 + passed % 3), foot + way(i, s), -6.0, 0.0, 2.0)

	func once(what: String, now: bool) -> bool:
		if not now or played.has(what):
			return false
		played[what] = true
		return true

	# ---- where they are
	static func spread(x: float) -> float:  # flung out, and back into their round
		return 0.0 if x <= 0.0 else smoothstep(0.0, 0.20, x) * (1.0 + 0.9 * exp(-x / 0.30))

	func way(i: int, s: float) -> Vector3:  # from their feet. The same in ward_ring.gdshader
		var w := WAYS[i]
		var q := WHIMS[i]
		var a := w.x + w.y * s + q.x * sin(q.w * s + w.x * 3.0) + 0.35 * sin(q.w * 0.43 * s + w.x * 7.0)
		var r := w.z * (1.0 + q.y * sin(q.w * 0.7 * s + w.x * 5.0) + 0.10 * sin(q.w * 1.9 * s + w.x))
		return Vector3(cos(a) * r, w.w + q.z * sin(a + w.x * 2.0) + 0.14 * sin(q.w * 1.3 * s + w.x * 4.0), sin(a) * r)

	func lies(i: int, s: float) -> Vector3:
		var k := spread(s - SECOND)
		var at: Vector3 = ward.where(id) + way(i, s) * Vector3(k, 1.0, k)
		at.y = maxf(at.y, main.ground_at(at.x, at.z) + 0.35)
		return at

	func leans(i: int, s: float) -> Vector2:  # out of the look of whoever sees it, and to the side: they are no labels
		var q := WHIMS[i]
		return Vector2(0.62 * sin(q.w * 0.9 * s + i * 2.0), 0.30 * sin(q.w * 1.1 * s + i) + 0.10 * sin(q.w * 3.1 * s))

	func hide_word(i: int) -> void:
		for n: MeshInstance3D in signs[i]:
			n.visible = false

	# One word. behind: where it was a moment ago, up to three places
	func write(
		i: int,
		at: Vector3,
		tall: float,
		lean: Vector2,
		strength: float,
		flare := 0.0,
		behind: Array[Vector3] = [],
		written := 1.0,
		broken_ := 0.0
	) -> void:
		var look: Vector3 = main.walker.cam.global_position
		for k in 4:
			var n: MeshInstance3D = signs[i][k]
			n.visible = strength > 0.004 and tall > 0.001 and k <= behind.size()
			if not n.visible:
				continue
			var here := at if k == 0 else behind[k - 1]
			var z := look - here
			var close := smoothstep(0.7, 1.7, z.length()) if tall > 0.3 else 1.0  # right before the eye it would only be a flat stain
			z = z.normalized() if z.length() > 0.05 else Vector3.BACK
			var x := Vector3.UP.cross(z)
			x = x.normalized() if x.length() > 0.05 else Vector3.RIGHT
			var b := Basis(x, z.cross(x), z) * Basis(Vector3.UP, lean.x) * Basis(Vector3.BACK, lean.y)
			n.global_transform = Transform3D(b * Basis.from_scale(Vector3(tall * 140.0 / 240.0, tall, 1.0)), here)
			n.set_instance_shader_parameter(&"strength", strength * close * [1.0, 0.42, 0.24, 0.12][k])
			n.set_instance_shader_parameter(&"ghost", float(k > 0))
			n.set_instance_shader_parameter(&"flare", flare)
			n.set_instance_shader_parameter(&"written", written)
			n.set_instance_shader_parameter(&"broken", broken_)
			n.set_instance_shader_parameter(&"moment", main.time + i * 3.7)

	func clears(at: Vector3) -> float:  # it does not stand before what they aim at
		if id != 0:
			return 1.0
		var cam: Camera3D = main.walker.cam
		var to := at - cam.global_position
		return 1.0 - 0.45 * smoothstep(0.94, 0.995, to.normalized().dot(-cam.global_basis.z))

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
			var d := lies(i, since()).distance_to(to)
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
			"from": lies(i, since()),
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
		var tall: float = TALL[i]
		var hot := Vector2(0.10 * sin(x * 61.0), 0.07 * sin(x * 83.0))
		if x < HOLDS:  # it throws itself between, stands as high as a door, and trembles under the blow
			var u := 1.0 - pow(1.0 - clampf(x / 0.10, 0.0, 1.0), 2.0)
			var hit := exp(-maxf(x - 0.08, 0.0) / 0.10) * smoothstep(0.02, 0.08, x)
			var at: Vector3 = q.from.lerp(q.holds, u) + Vector3(sin(x * 190.0), sin(x * 230.0), sin(x * 170.0)) * 0.035 * u
			var was: Array[Vector3] = []
			for b in 3:
				was.append(q.from.lerp(q.holds, maxf(u - 0.16 * (b + 1), 0.0)))
			write(i, at, lerpf(tall, HELD * (1.0 + 0.25 * hit), u), hot * u, 1.15, 0.35 + 1.2 * hit, was)
			shine(1 + k, at, 2.6, 3.4 * hit + 0.7, 1.3 * hit, 0.4)
			tail[k].visible = false
			marks[1 + k].visible = false
			burst[k].visible = x > 0.06
			burst[k].global_transform = Transform3D(Basis(Vector3.UP, i * 2.1), q.holds)
			burst[k].set_instance_shader_parameter(&"size", 0.7)
			burst[k].set_instance_shader_parameter(&"age", x - 0.06)
			return
		var u: float = (x - HOLDS) / q.long
		if u < 1.0:
			if (1.0 - u) * q.long > LOCKS:
				q.goal = ward.where(q.by) + Vector3.UP * 0.9
			var top: Vector3 = (q.holds + q.goal) * 0.5 + Vector3.UP * (0.4 + 0.10 * q.holds.distance_to(q.goal))
			var v := u * (0.45 + 0.55 * u)
			var at: Vector3 = q.holds.bezier_interpolate(top, top, q.goal, v)
			var was: Array[Vector3] = []
			for b in 3:
				was.append(q.holds.bezier_interpolate(top, top, q.goal, maxf(v - 0.035 * (b + 1), 0.0)))
			write(i, at, HELD * lerpf(0.75, 1.15, u), Vector2(0.5 * sin(x * 23.0), 0.35 * sin(x * 17.0)) * (1.0 - u), 1.2, 0.8, was)
			if not q.has("flies"):
				q.flies = true
				sound(4 + k, "ward_flies", at, 0.0, FLIES - q.long + x - HOLDS, 14.0)
			says[4 + k].position = at
			if (1.0 - u) * q.long < Cast.LEAD:
				_struck(q)
			var soft := smoothstep(0.8, 4.0, at.distance_to(main.walker.cam.global_position))
			shine(1 + k, at, 1.9, 1.9 * maxf(soft, 0.2), 0.2 * soft)
			burst[k].set_instance_shader_parameter(&"age", x - 0.06)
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
		var foot: Vector3 = q.goal
		foot.y = main.ground_at(foot.x, foot.z)
		if not q.hit:
			q.hit = true
			if after < 0.5:
				main.words.knocks(q.goal - Vector3.UP * 0.9, HITS, 5.0, 10.0, 4.6, i, id, q.by, HARMS)
				_struck(q)
			burst[k].global_transform = Transform3D(Basis(Vector3.UP, i * 1.7), foot + Vector3.UP * 0.2)
			burst[k].set_instance_shader_parameter(&"size", 1.35)
			burst[k].set_instance_shader_parameter(&"red", main.share_at(q.goal.x, q.goal.z))
			var flat_: Vector3 = (q.goal - q.holds) * Vector3(1, 0, 1)
			marks[1 + k].global_transform = Cast.laid(
				foot, Vector3.UP, flat_.normalized() if flat_.length() > 0.1 else Vector3.FORWARD, 1.0
			)
			(marks[1 + k].material_override as ShaderMaterial).set_shader_parameter(&"word_map", Cast.pictures[WORDS[i]])
			marks[1 + k].set_instance_shader_parameter(&"size", 1.0)
			marks[1 + k].set_instance_shader_parameter(&"kind", 0.0)
			marks[1 + k].set_instance_shader_parameter(&"luck", float(i) * 5.3)
		# it stands there, breaks in two, and is burnt into the ground
		var breaks := smoothstep(0.10, 0.40, after)
		write(
			i,
			foot + Vector3.UP * (HELD * 0.62 - 0.4 * breaks * breaks),
			HELD * 1.25,
			Vector2.ZERO,
			1.3 * (1.0 - breaks),
			exp(-after / 0.12),
			[],
			1.0,
			breaks
		)
		if after < 6.0 and not taken(k, i):  # the next blow needs its light and dust
			var soft := 0.16 if q.by == 0 else 1.0  # right before their own eyes it would be nothing but a red picture
			shine(1 + k, q.goal, 4.2, 3.4 * soft * exp(-after / 0.15), 0.9 * soft * exp(-after / 0.07), 0.5)
			burst[k].visible = after < 2.4
			burst[k].set_instance_shader_parameter(&"age", after)
			marks[1 + k].visible = true
			marks[1 + k].set_instance_shader_parameter(&"age", after)
			marks[1 + k].set_instance_shader_parameter(&"strength", 1.0 - smoothstep(3.5, 6.0, after))
			var m: ShaderMaterial = tail[k].material_override
			m.set_shader_parameter(&"head", 1.0)
			m.set_shader_parameter(&"left", exp(-after / 0.16))
			tail[k].visible = after < 0.7
		elif not taken(k, i):
			burst[k].visible = false
			marks[1 + k].visible = false

	func _struck(q: Dictionary) -> void:
		if not q.has("sounded"):
			q.sounded = true
			sound(7 + q.k, "ward_strikes_%d" % (1 + q.k), q.goal, 0.0, maxf(since() - q.at - HOLDS - q.long + Cast.LEAD, 0.0), 7.0)

	func taken(k: int, i: int) -> bool:  # by a later blow
		for j: int in spent:
			if j != i and spent[j].k == k and spent[j].at > spent[i].at:
				return true
		return false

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
				says[12].stop()
				hums.stop()
			for n: MeshInstance3D in splinters + glow + embers + ([ring, veil] as Array[MeshInstance3D]):
				n.visible = false
			return
		_world(s, foot, seat)
		if once("crush", s > CRUSH - PRESSES and s < CRUSH + 0.3):
			sound(12, "ward_crushed", seat, 0.0, s - CRUSH + PRESSES)
		if s < CRUSH:
			return
		var bang := exp(-(s - CRUSH) / 0.16)
		var opened := smoothstep(SECOND, SECOND + 0.75, s)
		var home := smoothstep(ends, ends + JOINS, s)
		var meets := foot + Vector3.UP * 1.44 + ahead * 0.62  # here they come together: whoever carries it sees it too
		_hum(chest, opened * (1.0 - home))
		_passes(s, dt)
		if once("one", s > ends):
			sound(0, "ward_joins", chest, 0.0, s - ends)
		if s > ends + JOINS:  # it is one, and sinks into them
			for n: MeshInstance3D in tail + burst + marks + ([ring, glow[1], glow[2], glow[3]] as Array[MeshInstance3D]):
				n.visible = false
			for i in MANY:
				hide_word(i)
			var x: float = s - ends - JOINS
			var u := smoothstep(0.16, 0.48, x)
			var mid := meets.lerp(chest, u)
			for i in MANY:
				put(i, joined(i, mid, turned, IN_HAND * 1.3), turned, IN_HAND * 1.3 * (1.0 - 0.8 * u) * float(u < 1.0))
			shine(0, mid, 1.1, 1.9 * exp(-x / 0.13) + 0.4 * (1.0 - u), 1.1 * exp(-x / 0.08))
			return
		var thump := pow(maxf(sin(main.time * 2.6), 0.0), 6.0)  # all of them burn up with the heart
		for i in MANY:
			# the glass bursts out of their hands, and is gone before it is an arm's length away: it has become the words
			var x := s - CRUSH
			var flown := 1.0 - exp(-x / 0.12)
			var a := i * 2.4
			var off := Vector3(cos(a), 0.5 * sin(i * 1.7) + 0.2, sin(a)) * 0.30 * flown * zoom
			var b := (turned * Basis(Vector3(cos(i * 2.1), sin(i * 1.3), 0.3).normalized(), x * 9.0)).orthonormalized()
			put(i, joined(i, seat, turned, hand) + off, b, hand * (1.0 - smoothstep(0.10, 0.34, x)))
			if spent.has(i) and s < ends:
				answers(i, s)
				continue
			if s >= ends:
				_returns(i, s, meets)
				continue
			var y := s - SECOND
			var out_ := smoothstep(0.0, 0.16, y)
			var fast := s * 9.0 + i * TAU / MANY  # they rage between the hands, each on a round of its own
			var small := (0.05 + 0.10 * smoothstep(CRUSH, SECOND, s)) * zoom * (0.8 + 0.4 * sin(i * 5.0))
			var near := seat + Vector3(cos(fast), sin(fast * (0.7 + 0.1 * (i % 3)) + i), sin(fast)) * small
			var tall: float = lerpf(0.085 * zoom, TALL[i] * (1.0 + 0.35 * exp(-maxf(y, 0.0) / 0.35)), out_)
			var at := near.lerp(lies(i, s), out_)
			var was: Array[Vector3] = []
			if y > 0.05:
				for k in 3:
					was.append(near.lerp(lies(i, s - 0.05 * (k + 1)), out_))
			var burns_up := 0.8 * exp(-maxf(y, 0.0) / 0.5) + 0.22 + 0.60 * thump if y > 0.0 else 0.5
			write(
				i,
				at,
				tall,
				leans(i, s) * out_,
				lerpf(1.0, 1.25 * clears(at), out_),
				burns_up,
				was,
				smoothstep(0.04 + 0.03 * i, 0.30 + 0.03 * i, x)
			)
		if s >= ends:
			for n: MeshInstance3D in tail + burst + marks + ([glow[1], glow[2], glow[3]] as Array[MeshInstance3D]):
				n.visible = false
		var alive := 0
		for i in MANY:
			alive |= int(not spent.has(i)) << i
		ring.visible = opened > 0.0 and home < 1.0
		ring.global_position = foot
		ring.set_instance_shader_parameter(&"round_", s)
		ring.set_instance_shader_parameter(&"opens", s - SECOND)
		ring.set_instance_shader_parameter(&"much", smoothstep(SECOND, SECOND + 0.2, s) * (1.0 - smoothstep(0.0, 0.25, home)))
		ring.set_instance_shader_parameter(&"alive", float(alive))
		if s < SECOND + 1.2:
			var opens := maxf(s - SECOND, 0.0)
			shine(
				0,
				seat + ahead * 1.6 * smoothstep(0.0, 0.10, opens),  # beyond the hands: it is flat, and must not cut through a sleeve
				lerpf(0.42 * zoom, 3.2, smoothstep(0.0, 0.10, opens)),
				2.8 * bang + 0.8 + 2.4 * smoothstep(0.0, 0.05, opens) * exp(-opens / 0.13) - 0.8 * smoothstep(0.1, 0.6, opens),
				1.1 * bang + 1.2 * smoothstep(0.0, 0.05, opens) * exp(-opens / 0.09)
			)
		else:
			shine(0, chest, 1.1, 0.10 + 0.14 * thump if id != 0 else 0.0)
		_mulu(s, seat, ahead)
		if once("opens", s > SECOND + 0.08 - Cast.LEAD and s < SECOND + 0.3):
			sound(0, "ward_opens", chest, 0.0, s - SECOND - 0.08 + Cast.LEAD)

	# They are torn back, one after the other, in a spiral that closes; those that have struck rise out of the ground
	func _returns(i: int, s: float, meets: Vector3) -> void:
		var late := 0.05 * i
		var x: float = clampf((s - ends - late) / (JOINS - 0.42), 0.0, 1.0)
		var was: Array[Vector3] = []
		for k in 3:
			was.append(_spiral(i, maxf(x - 0.045 * (k + 1), 0.0), meets))
		var tall: float = lerpf(TALL[i] * (1.0 + 0.5 * sin(x * PI)), 0.12, smoothstep(0.75, 1.0, x))
		write(
			i,
			_spiral(i, x, meets),
			tall,
			leans(i, ends) * (1.0 - x),
			float(x < 1.0) * smoothstep(0.0, 0.1, x + float(not spent.has(i))),
			0.3 + 0.9 * x,
			was
		)

	func _spiral(i: int, x: float, meets: Vector3) -> Vector3:
		var start: Vector3 = spent[i].goal if spent.has(i) else lies(i, ends)
		var u := x * x * (0.35 + 0.65 * x)
		var out_ := start - meets
		var far := out_.length() * (1.0 - u) * (1.0 + 0.35 * sin(minf(x * 2.0, 1.0) * PI))  # first they draw back
		return (
			meets
			+ (Basis(Vector3.UP, 3.6 * u * signf(WAYS[i].y)) * out_).normalized() * far
			+ Vector3.UP * 1.1 * sin(x * PI) * float(spent.has(i))
		)

	# What it does to the land, the light and the air
	func _world(s: float, foot: Vector3, seat: Vector3) -> void:
		var x := s - SECOND
		var dark := (
			smoothstep(0.15, 1.7, s) * (1.0 - smoothstep(-0.02, 0.10, x))
			+ 0.85 * smoothstep(-0.02, 0.10, x) * (1.0 - smoothstep(0.35, 1.9, x))
		)
		dark *= 1.0 - 0.35 * exp(-(s - CRUSH) / 0.05) * float(s > CRUSH)
		var ending := s - ends
		dark = maxf(dark, 0.55 * smoothstep(0.0, JOINS * 0.8, ending) * (1.0 - smoothstep(JOINS, JOINS + 0.12, ending)))
		if id != 0:  # for others it only grows dusky, and only near them: nobody is blinded by somebody else's word
			dark *= 0.55 * (1.0 - smoothstep(15.0, 90.0, foot.distance_to(main.walker.position)))
		var wave := -1.0
		var force := 0.0
		if ending > JOINS:  # they are one: a small wave
			wave = 0.3 + (ending - JOINS) * RUNS * 0.7
			force = 0.5 * exp(-(ending - JOINS) / 0.22)
		elif x > 0.0 and x < 2.6:
			wave = 0.2 + x * RUNS
			force = exp(-x / 0.75)
		elif s < 1.2:  # "rag" has struck their chest
			wave = 0.2 + maxf(s - 0.22, 0.0) * 7.0
			force = 0.55 * smoothstep(0.20, 0.26, s) * exp(-maxf(s - 0.24, 0.0) / 0.30)
		var carries := smoothstep(0.0, 0.6, x) * (1.0 - smoothstep(0.0, 1.0, ending))
		var beat := fposmod(main.time * 2.6 - PI * 0.5, TAU) / 2.6
		var wide := 1600.0 if dark > 0.004 or force > 0.02 else 16.0
		veil.visible = true
		veil.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * wide), foot)
		veil.set_instance_shader_parameter(&"dark", dark)
		veil.set_instance_shader_parameter(&"wave", wave)
		veil.set_instance_shader_parameter(&"force", force)
		veil.set_instance_shader_parameter(&"beats", 0.3 + beat * 4.0 if carries > 0.5 else -1.0)
		veil.set_instance_shader_parameter(&"ember", 0.9 * carries + 0.5 * smoothstep(0.3, 1.9, s) * float(x < 0.0))
		var bursts := x > 0.0 and x < 1.7
		embers[0].visible = s > 0.25 and x < 1.7 or ending > 0.0 and ending < JOINS
		embers[0].global_position = seat if x < 1.8 else foot + Vector3.UP * 1.25
		embers[0].set_instance_shader_parameter(&"kind", 1.0 if bursts else 0.0)
		embers[0].set_instance_shader_parameter(&"age", x if bursts else s)
		var sucks := smoothstep(0.25, 1.1, s) * (1.0 - smoothstep(CRUSH - 0.05, CRUSH + 0.05, s) * 0.5)
		embers[0].set_instance_shader_parameter(&"much", 1.0 if bursts or ending > 0.0 else sucks)
		embers[1].visible = carries > 0.0
		embers[1].global_position = foot + Vector3.UP * 1.0
		embers[1].set_instance_shader_parameter(&"kind", 2.0)
		embers[1].set_instance_shader_parameter(&"age", s)
		embers[1].set_instance_shader_parameter(&"much", 0.8 * carries)
		if x > 0.0 and x < 8.0:  # the ground has cracked under them
			if once("cracks", true):
				var under := Vector3(foot.x, main.ground_at(foot.x, foot.z), foot.z)
				marks[0].global_transform = Cast.laid(under, Vector3.UP, ward.looks(id), 1.0).scaled_local(Vector3(1.0, 0.45, 1.0))  # flat: it is not to be seen on their coat
				marks[0].set_instance_shader_parameter(&"kind", 3.0)
				marks[0].set_instance_shader_parameter(&"size", 1.05)
				marks[0].set_instance_shader_parameter(&"luck", fposmod(under.x * 7.1 + under.z * 3.7, 50.0))
			marks[0].visible = true
			marks[0].set_instance_shader_parameter(&"age", x)
			marks[0].set_instance_shader_parameter(&"strength", 1.0 - smoothstep(5.0, 8.0, x))
		else:
			marks[0].visible = false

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
		var at := seat + (ahead * 3.0 + Vector3.UP * 0.55) * u
		var face := (look - at) * Vector3(1, 0, 1)
		face = face.normalized() if face.length() > 0.05 else -ahead
		var tall := lerpf(0.2, maxf(1.9, look.distance_to(at) * 0.11), u)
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
		_fire()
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
	rings = _strips([[MANY, 40, 1.0]])
	tails = _strips([[1, 24, 1.0]])


static func _fire() -> void:
	for w: String in WORDS:
		var m := Cast.look("ward_word", 2)
		m.set_shader_parameter(&"word_map", Cast.pictures[w])
		fires.append(m)
	var r := RandomNumberGenerator.new()
	r.seed = 83
	var v := PackedVector3Array()
	var c := PackedColorArray()
	for i in 260:
		var luck := Color(r.randf(), r.randf(), r.randf(), r.randf())
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			v.append(Vector3(q.x, q.y, 0))
			c.append(luck)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_COLOR] = c
	sparks = ArrayMesh.new()
	sparks.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)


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


# A blow is about to hit somebody. -> a word has caught it
func catches(victim: int, foot: Vector3, by: int) -> bool:
	if by < 0 or by == victim:
		return false
	var at := where(victim)
	var best: Shell = null
	for id: int in shells:
		var s: Shell = shells[id]
		if id == by or not s.open() or not s.there() or where(id).distance_to(at) > GUARDS or main.space_at(where(id)) != main.space_at(at):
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


func hushes() -> float:  # the world holds its breath from the first word to the shout
	var least := 0.0
	for id: int in shells:
		var s: Shell = shells[id]
		if s.broken < 0.0 and s.since() > 0.3 and s.since() < SECOND:
			var far := where(id).distance_to(main.walker.position)
			least = minf(least, -26.0 if id == 0 else -12.0 * (1.0 - smoothstep(15.0, 60.0, far)))
	return least


func shakes() -> Vector3:
	if not shells.has(0):
		return Vector3.ZERO
	var s: float = shells[0].since()
	var much := (
		0.035 * exp(-absf(s - 0.24) / 0.10)
		+ 0.014 * smoothstep(0.9, Shell.CRUSH, s) * float(s < SECOND)
		+ 0.045 * exp(-absf(s - Shell.CRUSH) / 0.09)
		+ 0.11 * exp(-absf(s - SECOND - 0.06) / 0.17)
		+ 0.05 * exp(-absf(s - shells[0].ends - JOINS) / 0.10)
	)
	for q: Dictionary in shells[0].spent.values():
		much += 0.055 * exp(-absf(s - q.at - 0.08) / 0.10)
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
	for n: MeshInstance3D in (
		s.splinters + s.glow + s.burst + s.tail + s.marks + s.embers + s.signs[0] + ([s.ring, s.veil] as Array[MeshInstance3D])
	):
		n.visible = true
		if n != s.ring and n != s.veil:
			n.global_position = at
	for i in 3:
		s.burst[i].set_instance_shader_parameter(&"age", 0.3)
	for i in 3:
		await RenderingServer.frame_post_draw
	clear()
	main.words.wake.tired.erase(0)
	set_process(true)
