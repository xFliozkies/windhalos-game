extends Node3D
# Everything one hears of the dragon: wings, the wind of flying, feet, breath, voice. It only listens to walk.gd, fly.gd and life.gd and never changes them.
# The files are made by the workshop (sound/stable-audio, then dragon/cut.py): the loud moment of a wing beat lies PEAK seconds after the start of its file.
const DIR := "res://sound/dragon/"
const TAKES := {
	"flap": 4,
	"soft": 3,
	"leap": 2,
	"land": 2,
	"step": 4,
	"out": 4,
	"snore": 2,
	"snort": 3,
	"growl": 3,
	"yawn": 2,
	"startle": 2,
	"shake": 2,
	"sniff": 2,
	"unfold": 2,
	"roar": 2
}
const LOOPS := ["wind", "dive", "flutter"]
const PEAK := 0.22
const HEARD := {  # dB, metres where it is as loud as in the file, metres where it ends
	"flap": [-1.0, 20.0, 500.0],
	"soft": [-4.0, 14.0, 200.0],
	"leap": [-3.0, 20.0, 400.0],
	"land": [-2.0, 20.0, 400.0],
	"step": [1.0, 11.0, 160.0],
	"out": [-13.0, 7.0, 40.0],
	"snore": [-1.0, 7.0, 60.0],
	"snort": [-5.0, 9.0, 90.0],
	"growl": [-5.0, 10.0, 90.0],
	"yawn": [-3.0, 11.0, 140.0],
	"startle": [-2.0, 13.0, 150.0],
	"shake": [-5.0, 11.0, 120.0],
	"sniff": [-8.0, 7.0, 50.0],
	"unfold": [-6.0, 12.0, 120.0],
	"roar": [1.0, 45.0, 1200.0]
}
# what it does of its own: the sound, seconds after the act begins, from the mouth?
const ACTS := {
	"yawn": ["yawn", 0.7, true],
	"shake": ["shake", 0.1, false],
	"stretch": ["unfold", 1.0, false],
	"wings": ["unfold", 0.3, false],
	"sniff": ["sniff", 1.2, true],
	"snort": ["snort", 0.3, true],
	"greets": ["growl", 0.6, true],
	"startle": ["startle", 0.05, true],
	"lash": ["soft", 0.5, false],
	"lie": ["snort", 2.2, true],
	"roar": ["roar", 0.75, true]
}
var main: Node3D
var walk: RefCounted
var dragon: Node3D
var loader := Thread.new()
var streams := {}
var last := {}
var places: Array[AudioStreamPlayer3D] = []
var loops := {}
var pan := AudioEffectPanner.new()
var luck := RandomNumberGenerator.new()
var late := []  # [seconds left, name, from the mouth, dB]
var beats := 0
var mode := 0
var fast_fall := 0.0
var act := ""
var stood := [true, true, true, true]
var breath := 0.0
var greeted := 99.0  # seconds since it last growled at somebody
var played := {}  # how often, for the test


func _init(m: Node3D, d: Node3D) -> void:
	main = m
	dragon = d
	walk = d.walk
	name = "sound"


func _ready() -> void:
	luck.randomize()
	for b: Array in [["Dragon", "World"], ["DragonAir", "Dragon"]]:
		if AudioServer.get_bus_index(b[0]) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b[0])
			AudioServer.set_bus_send(AudioServer.bus_count - 1, b[1] if AudioServer.get_bus_index(b[1]) >= 0 else "Master")
	var most := AudioEffectHardLimiter.new()  # many at once never crackle
	most.ceiling_db = -2.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Dragon"), most)
	AudioServer.add_bus_effect(AudioServer.get_bus_index("DragonAir"), pan)
	loader.start(_fetch)


func _exit_tree() -> void:
	if loader.is_started():
		loader.wait_to_finish()


func _fetch() -> void:  # on a thread of its own
	var names: Array = LOOPS.duplicate()
	for k: String in TAKES:
		for i: int in TAKES[k]:
			names.append("%s_%d" % [k, i + 1])
	for n: String in names:
		var s := AudioStreamWAV.load_from_file(DIR + n + ".wav")
		if s == null:
			push_error("sound file missing: " + n)
			continue
		if n in LOOPS:
			var b := s.data
			s.loop_end = b.size() / (4 if s.stereo else 2)
			b.append_array(b.slice(0, 64))  # the engine reads a little past the end when a loop turns
			s.data = b
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		streams[n] = s


func _open() -> void:
	loader.wait_to_finish()
	for n: String in LOOPS:
		var p := AudioStreamPlayer.new()
		p.stream = streams.get(n)
		p.bus = "DragonAir"
		p.volume_db = -80.0
		add_child(p)
		loops[n] = p
	for i in 10:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Dragon"
		p.max_db = 6.0
		p.attenuation_filter_cutoff_hz = 6000.0
		p.panning_strength = 0.7
		p.area_mask = 0
		add_child(p)
		places.append(p)


func say(n: String, mouth := false, db := 0.0, pitch := 1.0) -> void:
	var i := luck.randi_range(1, TAKES[n])
	if TAKES[n] > 1 and last.get(n) == i:
		i = i % (TAKES[n] as int) + 1  # never the same one twice in a row
	last[n] = i
	var s: AudioStream = streams.get("%s_%d" % [n, i])
	if s == null:
		return
	var at: Vector3 = walk.skeleton.transform * (walk.at[walk.id.head if mouth else walk.id.chest] as Vector3)
	var ear: Vector3 = main.walker.cam.global_position
	if ear.distance_to(at) > HEARD[n][2]:
		return
	var best := places[0]
	for p in places:
		if not p.playing:
			best = p
			break
		if p.get_playback_position() > best.get_playback_position():
			best = p
	best.stream = s
	best.position = at
	best.volume_db = HEARD[n][0] + db + luck.randf_range(-1.2, 1.2)
	best.unit_size = HEARD[n][1]
	best.max_distance = HEARD[n][2]
	best.pitch_scale = pitch * luck.randf_range(0.94, 1.06)
	best.play()
	best.set_meta("mouth", mouth)
	played[n] = played.get(n, 0) + 1


func _loop(n: String, much: float, db: float, pitch: float, dt: float) -> void:
	var p: AudioStreamPlayer = loops[n]
	var to := db + linear_to_db(maxf(much, 0.0001))
	p.volume_db = lerpf(p.volume_db, maxf(to, -80.0), 1.0 - exp(-dt * 3.0))
	p.pitch_scale = lerpf(p.pitch_scale, pitch, 1.0 - exp(-dt * 2.0))
	if much > 0.001 and not p.playing:
		p.volume_db = -50.0
		p.play(luck.randf() * p.stream.get_length())
	elif much <= 0.001 and p.playing and p.volume_db < -55.0:
		p.stop()


func _process(dt: float) -> void:
	if loops.is_empty():
		if loader.is_started() and not loader.is_alive():
			_open()
		return
	dt = minf(dt, 0.05)
	var here: bool = not main.inside and dragon.visible
	var life: RefCounted = walk.life
	for p in places:  # the voice goes with the head
		if p.playing:
			p.position = walk.skeleton.transform * (walk.at[walk.id.head if p.get_meta("mouth", false) else walk.id.chest] as Vector3)
	_air(dt, here and dragon.ride != null and dragon.ride.rides())
	if not here:
		beats = walk.beats
		mode = walk.mode
		late.clear()
		return
	# wings
	if walk.beats != beats:
		beats = walk.beats
		var works: float = 1.0 - walk.glides
		if works > 0.35 and walk.flies():
			var hard: float = clampf(0.45 + 0.4 * walk.climbs + walk.climb * 0.04, 0.0, 1.0)
			say("flap", false, lerpf(-6.0, 1.5, hard) + 4.0 * (works - 1.0), lerpf(1.08, 0.94, hard))
	# leaves the ground, comes down
	if walk.mode != mode:
		if walk.mode == walk.LEAPS:
			say("unfold", false, -2.0)
			late.append([walk.CROUCH - 0.05, "leap", false, 0.0])
		elif walk.mode == walk.GROUND and mode == walk.LANDS:
			say("land")
			late.append([0.9, "snort", true, 0.0])
		elif walk.mode == walk.LANDS:
			late.append([0.5, "soft", false, 0.0])
		mode = walk.mode
	# feet
	for i in 4:
		var stands: bool = walk.legs[i].air < 0.0
		if stands and not stood[i] and walk.mode == walk.GROUND and walk.since > 0.3:
			var hurry := clampf((absf(walk.speed) - 2.0) / 3.0, 0.0, 1.0)
			say("step", false, lerpf(-4.0, 2.0, hurry) - (0.0 if walk.legs[i].fore else 2.0), 1.0 if walk.legs[i].fore else 0.92)
		stood[i] = stands
	# breath: one hears it go out
	if breath > 0.0 and life.breath <= 0.0:
		if life.asleep:
			say("snore", true)
		elif life.act not in ["yawn", "roar", "sniff", "startle"]:
			say("out", true, 7.0 * life.effort, lerpf(0.92, 1.22, life.effort))
	breath = life.breath
	# what it does of its own
	if life.act != act:
		act = life.act
		if ACTS.has(act):
			late.append([ACTS[act][1], ACTS[act][0], ACTS[act][2], 0.0])
	# whoever comes near is greeted with a growl from deep in the throat
	greeted += dt
	if life.knows > 2.5 and life.v.low > 0.45 and greeted > 40.0 and not life.asleep:
		greeted = 0.0
		say("growl", true)
	for l: Array in late:
		l[0] -= dt
		if l[0] <= 0.0:
			say(l[1], l[2], l[3])
	late = late.filter(func(l: Array) -> bool: return l[0] > 0.0)


func _air(dt: float, rides: bool) -> void:  # what a rider hears: the wind of the ride grows with speed, roars in a dive, and pulls at the skin of the wings in a turn
	var much := 0.0
	var falls := 0.0
	var shivers := 0.0
	var quick: float = walk.speed / 14.0
	if rides and walk.flies() and walk.mode != walk.LEAPS:
		much = 0.16 + 0.84 * clampf(quick / 1.8, 0.0, 1.0) ** 1.4
		falls = clampf((-walk.climb - 1.5) / 5.0, 0.0, 1.0) * clampf(quick, 0.25, 1.0) + 0.35 * clampf(quick - 1.1, 0.0, 0.7)
		shivers = clampf(absf(walk.bank) * 1.5 - 0.1, 0.0, 1.0) * clampf(quick, 0.0, 1.2) + 0.28 * walk.glides
	elif rides and walk.speed > 1.0:
		much = 0.05 * walk.speed / 5.0
	_loop("wind", much, -7.0, 0.86 + 0.22 * clampf(quick, 0.0, 1.8), dt)
	_loop("dive", falls, -6.0, 0.92 + 0.12 * clampf(quick, 0.0, 1.8), dt)
	_loop("flutter", shivers, -11.0, 0.9 + 0.2 * clampf(quick, 0.0, 1.5), dt)
	pan.pan = lerpf(pan.pan, clampf(walk.bank * 0.9, -0.55, 0.55), 1.0 - exp(-dt * 2.5))  # in a turn to the left the outer, right side has more wind
