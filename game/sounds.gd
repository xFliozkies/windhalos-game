extends Node3D
# THE SOUND OF THE OPEN HIGHLAND. main.gd adds it: add_child(load("res://sounds.gd").new(self)). Everything plays through the bus "Sounds".
# It asks the land and never remembers it: gust_at, under, ground_at, pond_at. Only the lone tree has a fixed spot; the palms of the desert are known to dune.gd.
# The desert has no files of its own: its sand hisses with the grass at a higher pitch, and a foot in it is the path, deeper and dull.
const TREES := [Vector3(20.2, 9., -24.)]  # x, height of the crown's middle over the ground, z
# metres a second
const DIR := "res://sound/"
const EYE := 1.7
const ECHO := 343.
const TAKES := {
	"turf": 8,
	"path": 8,
	"grit": 6,
	"stone": 8,
	"tall": 8,
	"heather": 6,
	"wet": 6,
	"shallow": 7,
	"wade": 7,
	"thud": 3,
	"rockland": 4,
	"pipit": 8,
	"raven": 4,
	"lark": 2,
	"hopper_a": 10,
	"hopper_b": 4
}
const LOOPS := [
	"grass_soft_a", "grass_soft_b", "grass_strong_a", "grass_strong_b", "air", "hollow", "leaf_soft", "leaf_strong", "laps", "night"
]
# loudness, dB. The files are set to equal loudness (src/make.py), so these numbers are the mix
var mix := {
	"grass": -5.5,
	"air": -6.0,
	"far": -4.5,
	"leaf": -1.5,
	"hollow": -4.5,
	"laps": -3.5,
	"steps": -3.5,
	"brush": -11.5,
	"land": -1.5,
	"lark": -14.,
	"pipit": -9.,
	"raven": -14.,
	"hopper": -9.,
	"echo": -13.,
	"night": -7.
}

var main: Node3D
var walker: Node3D
var streams := {}
var loader := Thread.new()
var stage := 0
var rng := RandomNumberGenerator.new()
var clock := 0.
var usec := 0
var took := {"load": 0, "open": 0}
var ear := Vector3.ZERO
var wind := Vector3.RIGHT
var still := 0.
var near := 0.
var frame := 0
var debt := 0.
var blow := 0.
var front := 0.
var rim: Array[Dictionary] = []
var air: AudioStreamPlayer
var night: AudioStreamPlayer
var fields: Array[Dictionary] = []
var leaf: Array[AudioStreamPlayer3D] = []
var laps: AudioStreamPlayer3D
var hollow: AudioStreamPlayer3D
var leaf_gust := 0.
# log_: what was played, for the proof
var feet: Array[AudioStreamPlayer3D] = []
var foot_next := 0
var last := {}
var late: Array[Dictionary] = []
var log_: Array[String] = []
var lark: AudioStreamPlayer3D
var lark_at := Vector3.ZERO
var lark_wait := 14.
var lark_left := 0.
var lark_db := -60.
var call: AudioStreamPlayer3D
var call_wait := {"pipit": 9., "raven": 150.}
var call_db := 0.
var hoppers: Array[Dictionary] = []
var wall := {"d": 999., "way": Vector3.ZERO, "next": 0, "far": PackedFloat32Array()}
var wall_near := 0.


func _init(m: Node3D) -> void:
	main = m


func _ready() -> void:
	# after the walker has moved the ear
	walker = main.walker
	rng.randomize()
	process_priority = 5
	if AudioServer.get_bus_index("Sounds") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Sounds")
	if AudioServer.get_bus_index("World") < 0:  # everything but the ritual, which makes the world hold its breath (ritual.gd)
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "World")
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Sounds")
	walker.stepped.connect(step)
	walker.jumped.connect(jump)
	walker.landed.connect(land)
	loader.start(fetch)


func _exit_tree() -> void:
	if loader.is_started():
		loader.wait_to_finish()


func fetch() -> void:  # on a thread of its own
	var t := Time.get_ticks_usec()
	var names := LOOPS.duplicate()
	for k: String in TAKES:
		for i in TAKES[k]:
			names.append("%s_%d" % [k, i + 1])
	for n: String in names:
		var s := AudioStreamWAV.load_from_file(DIR + n + ".wav")
		if s == null:
			push_error("sound file missing: " + n)
			continue
		# its own beginning behind the end: Godot reads a little past it when a loop turns, and clicks without
		if n in LOOPS:
			var size := 4 if s.stereo else 2
			var end := s.data.size() / size
			var b := s.data
			b.append_array(b.slice(0, 64))
			s.data = b
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_end = end
		streams[n] = s
	took.load = Time.get_ticks_usec() - t


# its loudness is worked out here, the engine only gives the direction. Muffling: see place()
func voice(n := "") -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = "World"
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	p.max_distance = 0.
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	p.attenuation_filter_cutoff_hz = 20500.
	p.volume_db = -80.
	if n != "":
		p.stream = streams[n]
	# area_mask: without this the engine asks the land for sound areas at every physics step
	p.area_mask = 0
	add_child(p)
	return p


func open() -> void:
	air = AudioStreamPlayer.new()
	air.bus = "World"
	air.stream = streams.air
	air.volume_db = -80.
	add_child(air)
	air.play(rng.randf() * 20.)
	night = AudioStreamPlayer.new()
	night.bus = "World"
	night.stream = streams.night
	night.volume_db = -80.
	add_child(night)
	for i in 3:  # the meadow around the ear: one spot against the wind, two behind. The wave passes one after the other
		var v := {
			"way": Vector3([-1., .5, .5][i], 0, [0., -.87, .87][i]),
			"s": .3,
			"g": .5,
			"grass": .5,
			"soft": voice("grass_soft_" + "abb"[i]),
			"strong": voice("grass_strong_" + "abb"[i])
		}
		fields.append(v)
	# the gust that is still coming, and the one that has gone by
	for i in 2:
		rim.append({"way": [-1., 1.][i], "p": voice("grass_strong_" + "ba"[i]), "s": 0., "grass": .6})
		rim[i].p.attenuation_filter_cutoff_hz = 2600.
		rim[i].p.attenuation_filter_db = -7.
	for n in ["leaf_soft", "leaf_strong"]:
		leaf.append(voice(n))
	laps = voice("laps")
	hollow = voice("hollow")
	lark = voice()
	call = voice()
	for i in 8:
		feet.append(voice())
	for i in 3:
		hoppers.append({"p": voice(), "cell": Vector2i(9999, 9999), "at": Vector3.ZERO, "wait": 1., "kind": "a", "calm": 0., "left": 0})
	wall.far.resize(16)
	wall.far.fill(999.)


func _process(dt: float) -> void:
	if stage == 0:
		if not loader.is_alive():
			loader.wait_to_finish()
			stage = 1
	elif stage == 1:
		var t := Time.get_ticks_usec()
		open()
		took.open = Time.get_ticks_usec() - t
		stage = 2
	else:
		var t := Time.get_ticks_usec()
		tick(minf(dt, .05))
		usec = Time.get_ticks_usec() - t


func ease_(now: float, to: float, sec: float, dt: float) -> float:
	return lerpf(now, to, 1. - exp(-dt / sec))


# the small waves of 3 to 5 m that ride on the wide gust (main.front_at, 75 m), 0 to 1
func swell(g: float) -> float:
	return smoothstep(-.45, .75, g)


# 0 to 1: is the sun on its way between a and b? 0 rises, 180 sets
func hours(a: float, b: float, soft := 6.) -> float:
	var x: float = main.day.angle
	var w := fposmod(b - a, 360.)
	var i := fposmod(x - a, 360.)
	return smoothstep(0., soft, i) * smoothstep(0., soft, w - i) if i < w else 0.


func dark() -> void:  # crickets and the still night, from dusk to first light; quieter while a gust goes over
	var k := hours(184., 354., 14.)
	var db: float = mix.night - 7. * main.sand + linear_to_db(maxf(k, .0001)) - 4. * blow + 2. * near
	if k < .01:
		if night.playing:
			night.stop()
			log_.append("night ends")
		return
	night.volume_db = db
	if not night.playing:
		night.play(rng.randf() * 30.)
		log_.append("night begins")


func set_voice(p: AudioStreamPlayer3D, at: Vector3, db: float) -> void:  # a loop: stops when nobody would hear it
	# the files lie near -30 LUFS, so this is about -65: below hearing. Every loop that runs costs time on the sound thread
	if db < -36.:
		if p.playing:
			p.stop()
		return
	p.volume_db = db
	p.global_position = at
	var d := at.distance_to(ear)
	p.panning_strength = 1.4 * smoothstep(.4, 5., d)
	if not p.playing:
		p.play(rng.randf() * p.stream.get_length() * .9)


func pick(kind: String) -> AudioStreamWAV:  # never the same one twice in a row
	var n: int = TAKES[kind]
	var i := rng.randi_range(1, n)
	if n > 1 and i == last.get(kind, 0):
		i = i % n + 1
	last[kind] = i
	return streams["%s_%d" % [kind, i]]


# a few times 8 ms: each time one of three thirds of the work, so everything is looked at 40 times a second at any frame rate
func tick(dt: float) -> void:
	clock += dt
	debt = minf(debt + dt, .05)
	ear = walker.cam.global_position
	# an echo that has come back
	for e in late:
		if clock >= e.when:
			shot(e.stream, e.at, e.db, e.pitch, 1800.)
			late.erase(e)
			break
	while debt >= .008:
		debt -= .008
		frame += 1
		third(frame % 3, .024)


func closed() -> void:  # in the sanctuary: no wind, no birds, no shore, only steps and what the quest plays
	air.volume_db = -80.
	night.stop()
	lark.stop()
	call.stop()
	for v in fields:
		v.soft.stop()
		v.strong.stop()
	for v in rim + hoppers:
		v.p.stop()
	for p: AudioStreamPlayer3D in leaf + [laps, hollow]:
		p.stop()
	wall.d = 999.


func third(n: int, dt: float) -> void:
	if main.space_at(ear) == 3:
		closed()
		if main.golden:  # the kingdom remembered lies under the open sky: a light wind that never grows. Its market and its water are played by the quest
			air.volume_db = mix.air - 5.
		return
	# 1. the wind. The wide gust makes the large swell, the small waves only ripple on it. In the calm the grass nearly falls silent
	if n == 0:
		wind = Vector3(main.look.wind.x, 0, main.look.wind.z).normalized()
		var side := Vector3(-wind.z, 0, wind.x)
		front = main.front_at(ear.x, ear.z)
		for v in fields:
			var at: Vector3 = ear + (wind * v.way.x + side * v.way.z) * 2.6
			var s: float = ease_(v.s, swell(main.gust_at(ear.x + (at.x - ear.x) * .3, ear.z + (at.z - ear.z) * .3)), .1, dt)
			v.s = s
			v.g = ease_(v.g, v.grass, .4, dt)
			var db: float = (
				mix.grass
				- 3. * main.sand
				+ linear_to_db(maxf(v.g, .05)) * .8
				- 11.5 * (1. - front)
				- 6. * (1. - s)
				+ (1.5 if v.way.x < 0. else 0.)
			)
			var m := smoothstep(.45, .75, .6 * front + .4 * s)
			at.y -= 1.2
			v.soft.pitch_scale = lerpf(1., 1.7, main.sand)  # sand that runs over sand
			v.strong.pitch_scale = lerpf(1., 1.45, main.sand)
			set_voice(v.soft, at, db + linear_to_db(maxf(cos(m * PI / 2.), .0001)))
			set_voice(v.strong, at, db + linear_to_db(maxf(sin(m * PI / 2.), .0001)))
		# how loud the gust is out there: the nearer, the louder, so it grows while it comes
		var v := rim[(frame / 3) % 2]
		var way: Vector3 = wind * v.way
		var most := 0.
		for q: Vector2 in [Vector2(16., .8), Vector2(34., .5), Vector2(58., .27)]:
			most = maxf(most, q.y * main.front_at(ear.x + way.x * q.x, ear.z + way.z * q.x))
		v.s = ease_(v.s, most, .35, dt * 2.)
		set_voice(v.p, ear + way * 24., mix.far + linear_to_db(maxf(v.s * v.grass, .0001)))
		return
	if n == 1:
		blow = ease_(blow, front, .8, dt)
		air.volume_db = mix.air + 2.5 * main.sand - 11. * (1. - blow) - 5. * wall_near + .8 * near
		bird(dt)
		dark()
		hop(hoppers[0], dt)
		hop(hoppers[1], dt)
		hop(hoppers[2], dt)
		return
	var pace := Vector2(walker.velocity.x, walker.velocity.z).length()
	still = 0. if pace > .3 else still + dt
	near = ease_(near, 1. if still > 8. else 0., 2.5 if still > 8. else .7, dt)
	var k := (frame / 3) % 4
	# 6. places
	if k == 0:
		tree(dt * 4.)
	elif k == 1:
		shore()
	elif k == 2:
		look_for_wall()
	else:
		var v := fields[(frame / 12) % 3]
		var side := Vector3(-wind.z, 0, wind.x)
		var at: Vector3 = ear + (wind * v.way.x + side * v.way.z) * 2.6
		var u: Dictionary = main.under(at.x, at.z)
		var w := rim[(frame / 12) % 2]
		u = main.under(ear.x + wind.x * w.way * 24., ear.z + wind.z * w.way * 24.)
		var bare: float = .45 * u.get("sand", 0.)
		w.grass = ease_(
			w.grass, clampf(bare + .4 * u.turf + u.tall + .7 * u.heather, .15, 1.) * (1. - .7 * smoothstep(.05, .3, u.water)), .5, .1
		)
		u = main.under(at.x, at.z)
		v.grass = (
			clampf(.45 * u.get("sand", 0.) + .3 * u.turf + u.tall + .6 * u.heather, .1, 1.)
			* (1. - smoothstep(.05, .3, u.water))
			* (1. - .8 * u.stone)
		)
	var dw: float = wall.d
	wall_near = ease_(wall_near, 1. - smoothstep(12., 75., dw), .8, dt)
	set_voice(
		hollow, ear + wall.way * minf(dw, 40.) + Vector3.UP * 6., mix.hollow + linear_to_db(maxf(wall_near, .0001)) - 7. * (1. - blow)
	)


func tree(dt: float) -> void:  # leaves only at the tree, and at the nearest palm
	var best := Vector3.INF
	if ear.z > main.BORDER:
		best = main.dune.leaves(ear - main.DESERT) + main.DESERT
	for t: Vector3 in TREES:
		var c := Vector3(t.x, main.ground_at(t.x, t.z) + t.y, t.z)
		if c.distance_to(ear) < best.distance_to(ear):
			best = c
	var d := best.distance_to(ear)
	if d > 65.:
		set_voice(leaf[0], ear, -80.)
		set_voice(leaf[1], ear, -80.)
		return
	leaf_gust = ease_(leaf_gust, .7 * main.front_at(best.x, best.z) + .3 * swell(main.gust_at(best.x, best.z)), .35, dt)
	var db: float = mix.leaf - 20. * log(maxf(d, 7.) / 9.) / log(10.) - 12. * smoothstep(28., 60., d) - 17. * (1. - leaf_gust)
	var m := smoothstep(.4, .9, leaf_gust)
	set_voice(leaf[0], best, db + linear_to_db(maxf(cos(m * PI / 2.), .001)))
	set_voice(leaf[1], best, db + linear_to_db(maxf(sin(m * PI / 2.), .0001)))


func shore() -> void:  # small waves at the nearest edge of the pond
	var p: Dictionary = main.pond_at(ear.z)
	var q := Vector2((ear.x - p.x) / p.rx, (ear.z - p.z) / p.rz)
	var l := maxf(q.length(), .001)
	var at := Vector3(p.x + q.x / l * p.rx, p.level, p.z + q.y / l * p.rz)
	var d := at.distance_to(ear)
	set_voice(
		laps, at, -80. if d > 45. else mix.laps - 20. * log(maxf(d, 2.) / 2.5) / log(10.) - 14. * smoothstep(22., 45., d) - 6. * (1. - blow)
	)


func look_for_wall() -> void:  # one of 16 directions each time: does the land rise like a wall there?
	var k: int = wall.next
	wall.next = (k + 1) % 16
	var a := k * TAU / 16.
	var way := Vector3(cos(a), 0, sin(a))
	var found := 999.
	var low: float = main.ground_at(ear.x, ear.z)
	for i in range(1, 13):
		var h: float = main.ground_at(ear.x + way.x * i * 8., ear.z + way.z * i * 8.)
		if h - low > 9.:  # here; now to the metre, the echo needs it
			found = i * 8. - 8.
			while found < i * 8. and main.ground_at(ear.x + way.x * found, ear.z + way.z * found) - low < 5.:
				found += 1.
			break
		low = h
	wall.far[k] = found
	var best := 0
	for i in 16:
		if wall.far[i] < wall.far[best]:
			best = i
	wall.d = wall.far[best]
	if wall.d < 900.:
		wall.way = Vector3(cos(best * TAU / 16.), 0, sin(best * TAU / 16.))


# 2. steps and 3. landings
func shot(s: AudioStream, at: Vector3, db: float, pitch: float, dull := 20500.) -> void:
	var p := feet[foot_next]
	foot_next = (foot_next + 1) % feet.size()
	p.stop()
	p.stream = s
	p.global_position = at
	p.volume_db = db
	p.pitch_scale = pitch
	p.panning_strength = 1.4 * smoothstep(.4, 5., at.distance_to(ear)) + .25
	p.attenuation_filter_cutoff_hz = dull
	p.attenuation_filter_db = -8.
	p.play()


func ground() -> Array:  # what the foot meets: [kind, how much], the strongest two
	var p: Vector3 = walker.global_position
	var u: Dictionary = main.under(p.x, p.z)
	var w: float = u.water if main.golden or p.y < main.pond_at(p.z).level + .05 else 0.
	if walker.on_rock:
		return [["stone", 1.]]
	if w > .32:
		return [["wade", 1.]]
	if w > .03:
		return [["shallow", 1.]]
	var l := [
		["stone", u.stone * 1.2],
		["path", u.path],
		["wet", u.wet],
		["heather", u.heather],
		["turf", .25 + .6 * maxf(u.turf, u.tall) * (1. - u.path)]
	]
	if u.has("sand"):
		l = [["path", 1.], ["wet", 1.5 * u.wet], ["turf", u.tall]]
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return l.slice(0, 2 if l[1][1] > .3 else 1)


func step(foot: int, speed: float) -> void:
	if stage < 2 or speed < .4:
		return
	var fast := clampf((speed - 4.2) / 3.4, 0., 1.)
	var slow := clampf(speed / 4.2, .3, 1.)
	var db: float = mix.steps + 3.5 * fast + 8. * log(slow) / log(10.) + rng.randf_range(-1.5, 1.)
	hit(foot, db, rng.randf_range(.94, 1.06) * (1. + .05 * fast), fast)


func hit(foot: int, db: float, pitch: float, fast: float) -> void:
	var p: Vector3 = walker.global_position
	var side: Vector3 = walker.cam.global_basis.x * (.16 if foot == 1 else -.16)
	var g := ground()
	var u: Dictionary = main.under(p.x, p.z)
	var deep: float = u.get("sand", 0.) * (1. - .7 * u.path)  # loose sand gives way under the foot
	var sum := 0.
	for k in g:
		sum += k[1]
	for k in g:
		var into: float = deep if k[0] == "path" else 0.
		shot(
			pick(k[0]),
			p + side,
			db - 1.5 * into + 10. * log(k[1] / sum) / log(10.),
			pitch * (1. - .2 * into),
			lerpf(20500., 2600., sqrt(into))
		)
		log_.append(k[0])
	if g[0][0] == "path" and rng.randf() < .6:
		shot(pick("grit"), p + side, db - 2. - 7. * deep + rng.randf_range(-4., 2.), rng.randf_range(.92, 1.1))
	# stalks along the legs
	if u.tall > .25 and u.water < .1 and not walker.on_rock:
		shot(
			pick("tall"),
			p + side + Vector3.UP * .4,
			mix.brush + 10. * log(u.tall) / log(10.) + 4. * fast + rng.randf_range(-2., 1.),
			rng.randf_range(.92, 1.06) * (.96 + .2 * fast)
		)
	answer(streams["%s_%d" % [g[0][0], last[g[0][0]]]], db, pitch)


# the rock wall gives it back once, after the true time for the way there and back
func answer(s: AudioStream, db: float, pitch: float) -> void:
	var d: float = wall.d
	if d < 14. or d > 90. or late.size() > 6:
		return
	late.append(
		{
			"when": clock + 2. * d / ECHO,
			"stream": s,
			"at": ear + wall.way * d,
			"db": db + mix.echo - 20. * log(d / 20.) / log(10.),
			"pitch": pitch * .98
		}
	)
	log_.append("echo")


func jump() -> void:
	if stage < 2:
		return
	hit(1, mix.steps - 1., 1.08, .6)
	log_.append("jump")


func land(fell: float) -> void:  # by the ground and by how fast one fell: 4.6 m/s is a jump on the spot, 10 a fall of four metres
	if stage < 2:
		return
	var hard := clampf((fell - 2.) / 9., 0., 1.)
	var g := ground()
	var p: Vector3 = walker.global_position
	var db: float = mix.land - 5. * (1. - hard)
	for k in 2:
		shot(
			pick(g[0][0]), p + walker.cam.global_basis.x * (.18 * (2 * k - 1)), db - 2. * k, rng.randf_range(.84, .92) + .1 * k - .08 * hard
		)
	shot(pick("rockland" if g[0][0] == "stone" else "thud"), p, db + (-6. if g[0][0] in ["wade", "shallow"] else 0.), 1.02 - .22 * hard)
	if main.under(p.x, p.z).tall > .25 and not walker.on_rock:
		shot(pick("tall"), p, mix.brush + 3., .9)
	answer(streams["%s_%d" % [g[0][0], last[g[0][0]]]], db + 2., .9)
	log_.append("land " + g[0][0])


# 4. the birds
func bird(dt: float) -> void:
	var red: bool = main.share > .4 or main.sand > .4  # nothing sings in the red land and in the desert
	var lift := 3. * near
	if lark.playing:  # it hangs in the sky and drifts slowly against the wind; before it falls silent it sinks away
		lark_left = minf(lark_left, 6.) - dt if red else lark_left - dt
		lark_at += (Vector3(sin(clock * .11), .25 * sin(clock * .23), cos(clock * .09)) * 1.6 - wind * .4) * dt
		lark_db = ease_(lark_db, 0. if lark_left > 6. else -45., 2.5, dt)
		var d := lark_at.distance_to(ear)
		lark.global_position = lark_at
		lark.panning_strength = 1.2
		lark.volume_db = mix.lark + lark_db + lift - 20. * log(maxf(d, 30.) / 90.) / log(10.)
		if lark_left <= 0.:
			lark.stop()
			lark_wait = rng.randf_range(70., 200.)
	else:
		lark_wait -= dt
		# it sings from first light until sunset
		if lark_wait <= 0. and (red or hours(346., 176.) <= 0.):
			lark_wait = rng.randf_range(4., 20.)
		if lark_wait <= 0.:
			var a := rng.randf() * TAU
			var r := rng.randf_range(35., 80.)
			lark_at = ear + Vector3(cos(a) * r, rng.randf_range(50., 75.), sin(a) * r)
			lark.stream = pick("lark")
			lark_left = minf(lark.stream.get_length() - .5, rng.randf_range(38., 80.))
			lark_db = -30.
			lark.play()
			log_.append("lark")
	for k: String in call_wait:
		call_wait[k] -= dt
		if call_wait[k] > 0. or call.playing:
			continue
		# asleep
		if red or hours(355., 183.) <= 0.:
			call_wait[k] = rng.randf_range(5., 25.)
			continue
		var a := rng.randf() * TAU
		var far := 0.
		if k == "pipit":  # it sits in the grass
			far = rng.randf_range(18., 45.)
			call_wait[k] = rng.randf_range(14., 55.)
			var q := ear + Vector3(cos(a), 0, sin(a)) * far
			if main.under(q.x, q.z).tall < .25:
				call_wait[k] = 1.5
				continue
		else:
			far = rng.randf_range(180., 350.)
			call_wait[k] = rng.randf_range(300., 700.)
		var at := ear + Vector3(cos(a), 0, sin(a)) * far
		at.y = main.ground_at(at.x, at.z) + (1. if k == "pipit" else 35.)
		call.stream = pick(k)
		call.global_position = at
		call.panning_strength = 1.2
		call.pitch_scale = rng.randf_range(.97, 1.03)
		call_db = mix[k] - (20. * log(far / 25.) / log(10.) if k == "pipit" else 0.) + lift
		call.volume_db = call_db
		call.play()
		log_.append(k)


# 5. grasshoppers: the meadow has patches (one in three squares of 14 m, always the same ones); the three nearest are awake
func patch(c: Vector2i) -> Vector3:
	var h := hash(Vector3i(c.x, c.y, 77))
	if h % 100 >= 36:
		return Vector3.INF
	var x := (c.x + .15 + .7 * ((h >> 8) & 255) / 255.) * 14.
	var z := (c.y + .15 + .7 * ((h >> 16) & 255) / 255.) * 14.
	if main.share_at(x, z) > .4 or z > main.BORDER:  # nor there
		return Vector3.INF
	var u: Dictionary = main.under(x, z)
	return Vector3(x, main.ground_at(x, z) + .3, z) if u.tall > .4 and u.path < .2 and u.wet < .2 and u.water <= 0. else Vector3.INF


var patches := {}
var look_cell := 0


func hop(h: Dictionary, dt: float) -> void:
	if h == hoppers[0] and (frame / 3) % 2 == 0:  # one square a time
		var c := Vector2i(floori(ear.x / 14.), floori(ear.z / 14.)) + Vector2i(look_cell % 5 - 2, look_cell / 5 - 2)
		look_cell = (look_cell + 1) % 25
		if patches.size() > 400:
			patches.clear()
		if not patches.has(c):
			patches[c] = patch(c)
		var at: Vector3 = patches[c]
		var far: Dictionary = hoppers[0]
		var mine := false
		for o in hoppers:
			mine = mine or o.cell == c
			if o.at.distance_to(ear) > far.at.distance_to(ear):
				far = o
		if at.is_finite() and not mine and not far.p.playing and at.distance_to(ear) < far.at.distance_to(ear) - 3.:
			far.cell = c
			far.at = at
			far.kind = "b" if hash(c) % 3 == 0 else "a"
			far.wait = rng.randf_range(.5, 3.)
			far.calm = 0.
	var d: float = h.at.distance_to(ear)
	var p: AudioStreamPlayer3D = h.p
	if d < 3.4:  # it notices one, stops, and begins again later
		h.calm = rng.randf_range(6., 14.)
		if p.playing:
			p.volume_db = move_toward(p.volume_db, -70., 900. * dt)
		if p.volume_db < -60.:
			p.stop()
		return
	# only while it is warm
	h.calm -= dt
	h.wait -= dt
	if d > 34. or h.calm > 0. or h.wait > 0. or p.playing or hours(16., 190.) <= 0.:
		return
	if h.left <= 0:
		h.left = rng.randi_range(3, 9)
	h.left -= 1
	h.wait = rng.randf_range(7., 20.) if h.left <= 0 else rng.randf_range(1.1, 2.6) if h.kind == "a" else rng.randf_range(2.6, 5.)
	p.stream = pick("hopper_" + h.kind)
	p.global_position = h.at
	p.panning_strength = 1.4 * smoothstep(.4, 5., d)
	p.pitch_scale = rng.randf_range(.98, 1.02)
	p.volume_db = mix.hopper - 20. * log(maxf(d, 2.) / 6.) / log(10.) - 8. * smoothstep(16., 34., d) + 2. * near
	p.play()
	log_.append("hopper")
