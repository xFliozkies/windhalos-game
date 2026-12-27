extends Node
# THE SOUND OF THE STORM "rin rag" as long as it lasts. wake.gd adds it and knows nothing more of it. It reads the storm (since, strikes, aims, felt) and never changes it. Spoken words, hiss and thunder are not here: wake.gd, storm.gd.
# From the second thrust the wheel of cloud turns overhead, gusts pass from side to side, it growls inside the cloud. While a hand is up and until its bolt strikes, all that holds its breath: dull and low, so the hiss of the ground stands alone.
# With the bolt it comes back, louder than before. The caller alone hears the tension in their hand and the air that spits there; it stops when they let go. After the last bolt the wheel runs down, and flakes of ash fall.
# In the red land the storm of the shard goes on (storm_wind.gd) and is the body of it: the wheel only lies under it (RED), gusts and growls are the same.
# The files are made by a script of our own and are equally loud (-24 LUFS, charge -30), so the numbers here are the mix.
const Gestures := preload("../figure/gestures.gd")
const BUS := "WakeAir"
const FILES := {"wheel": 0, "tension": 0, "gust": 5, "growl": 5, "charge": 8, "ash": 2}  # 0: a loop, else so many takes
const MIX := {"wheel": -6.0, "tension": 3.0, "gust": -3.0, "growl": -3.0, "charge": 0.0, "ash": -7.0}
const RED := -4.0
const CLOUD := 9.0  # dB for wheel, gusts and growls together: the thunder of a called bolt rolls for seconds at -13 LUFS, below -25 nobody hears them
const BREATH := -8.0  # dB while they aim
const SWELL := 4.0  # dB after a bolt
const DUCK := -8.0  # dB in the moment of its thunder
const GRIP := 2.6  # seconds of holding until the tension is at its height
var wake: Node3D
var main: Node3D
var loader := Thread.new()
var streams := {}
var bus := -1
var dull := AudioEffectLowPassFilter.new()
var wheel: Array[AudioStreamPlayer3D] = []
var gusts: Array[AudioStreamPlayer3D] = []
var growls: Array[AudioStreamPlayer3D] = []
var ash: Array[AudioStreamPlayer3D] = []
var charge: AudioStreamPlayer3D
var tension: AudioStreamPlayer
var rng := RandomNumberGenerator.new()
var last := {}  # the take that was played last
var on := false
var breath := 0.0  # 1: the storm holds it
var held := 0.0  # seconds that their hand is up
var pull := 0.0  # how loud the tension is, 0 to 1
var next_gust := 0.0
var next_growl := 0.0
var next_charge := 0.0
var from := INF  # where the next gust comes from: the last bolt; INF: from anywhere
var struck := {}
var usec := 0  # what the last frame cost


func _init(w: Node3D) -> void:
	wake = w
	main = w.main


func _ready() -> void:
	bus = AudioServer.get_bus_index(BUS)
	if bus < 0:
		bus = AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(bus, BUS)
		AudioServer.set_bus_send(bus, wake.BUS)
	while AudioServer.get_bus_effect_count(bus) > 0:
		AudioServer.remove_bus_effect(bus, 0)
	dull.db = AudioEffectFilter.FILTER_12DB
	AudioServer.add_bus_effect(bus, dull)
	loader.start(fetch)


func _exit_tree() -> void:
	if loader.is_started():
		loader.wait_to_finish()


func fetch() -> void:  # on a thread of its own
	for n: String in FILES:
		for i in maxi(FILES[n], 1):
			var file: String = n if FILES[n] == 0 else "%s_%d" % [n, i + 1]
			var s := AudioStreamWAV.load_from_file("res://sound/words/rag_%s.wav" % file)
			if s == null:
				push_error("sound file missing: rag_" + file)
				return
			if FILES[n] == 0:
				var b := s.data
				s.loop_end = b.size() / 2
				b.append_array(b.slice(0, 64))  # the engine reads a little past the end when a loop turns
				s.data = b
				s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			streams[file] = s
	streams.whole = true


func open() -> void:
	for i in 2:
		wheel.append(voice(BUS))
		gusts.append(voice(BUS))
		growls.append(voice(BUS))
		ash.append(voice(wake.BUS))
		wheel[i].stream = streams.wheel
		wheel[i].pitch_scale = 0.94
	charge = voice(wake.BUS)
	tension = AudioStreamPlayer.new()
	tension.bus = wake.BUS
	tension.stream = streams.tension
	add_child(tension)


func voice(to: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = to
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	p.attenuation_filter_cutoff_hz = 20500.0
	p.panning_strength = 1.4
	p.max_db = 6.0
	p.area_mask = 0
	add_child(p)
	return p


func _process(dt: float) -> void:
	if tension == null:
		if loader.is_started() and not loader.is_alive():
			loader.wait_to_finish()
			if streams.has("whole"):
				open()
			else:
				set_process(false)
		return
	var s: float = wake.since()
	if s < Gestures.SECOND or wake.felt <= 0.0 or not wake.is_processing():  # not processing: it is only drawn once behind the loading picture
		if on:
			hush()
		return
	var t := Time.get_ticks_usec()
	if not on:
		begin()
	follow(s, minf(dt, 0.1))
	usec = Time.get_ticks_usec() - t


func begin() -> void:
	on = true
	rng.seed = wake.seed_
	breath = 0.0
	held = 0.0
	pull = 0.0
	next_gust = 1.4
	next_growl = 2.2
	from = INF
	struck.clear()
	var at := rng.randf()
	for i in 2:  # one file twice, half its length apart and never in step
		wheel[i].volume_db = -80.0
		wheel[i].play(fposmod(at + 0.5 * i, 1.0) * streams.wheel.get_length())


func hush() -> void:
	on = false
	tension.stop()
	charge.stop()
	for p: AudioStreamPlayer3D in wheel + gusts + growls + ash:
		p.stop()


func follow(s: float, dt: float) -> void:
	var ear: Vector3 = main.walker.cam.global_position
	var there: float = wake.felt * wake.alive(s)
	var far := Vector2(ear.x - wake.place.x, ear.z - wake.place.z).length()
	# 1. what the bolts do to it
	var waits := false
	var swell := 0.0
	var duck := 0.0
	for i: int in wake.strikes:
		var foot: Vector3 = wake.strikes[i].foot
		var x: float = s - wake.strikes[i].at
		waits = waits or x < 0.0
		var late := ear.distance_to(foot) / 343.0  # its thunder needs that long
		duck = maxf(duck, smoothstep(-0.08, 0.0, x - late) * (1.0 - smoothstep(0.35, 0.9, x - late)))
		if i < wake.BOLTS:
			var after := x - minf(late, 2.0)  # first the thunder, then the storm answers
			swell = maxf(swell, smoothstep(0.3, 1.0, after) * exp(-maxf(after - 1.0, 0.0) / 1.3))
		if x >= 0.0 and not struck.has(i):
			struck[i] = true
			if x < 0.5:
				from = atan2(foot.z - ear.z, foot.x - ear.x)
				next_gust = 0.45 + minf(late, 2.0)
				next_growl = rng.randf_range(1.0, 2.1) + minf(late, 2.0)
	var aims: float = wake.aims if wake.caller == 0 else 0.0
	var to := maxf(aims, float(waits))
	breath = move_toward(breath, to, dt / (0.30 if to > breath else 0.15))
	# 2. all of the cloud: how near, how much, how clear
	var high: float = there * smoothstep(Gestures.SECOND + 0.1, Gestures.SECOND + 2.0, s)
	var db := CLOUD + linear_to_db(maxf(high, 0.0001)) - 3.0 * smoothstep(100.0, 700.0, far) - 6.0 * smoothstep(700.0, 1900.0, far)
	db += BREATH * breath + SWELL * swell * (1.0 - breath) + DUCK * duck
	AudioServer.set_bus_volume_db(bus, db - 2.0 * (1.0 - smoothstep(6.0, 14.0, s)))
	dull.cutoff_hz = lerpf(4200.0, 1100.0, smoothstep(0.0, 1900.0, far)) * lerpf(1.0, 0.22, breath)
	# 3. the wheel turns, a little faster all the time, and runs down when its word is broken
	var ends := smoothstep(wake.LAST, wake.OVER, s)
	for i in 2:
		var a: float = -0.33 * main.time + PI * i
		wheel[i].position = ear + Vector3(cos(a), 0.8, sin(a)) * 30.0
		wheel[i].pitch_scale = ((0.92 + 0.14 * smoothstep(5.0, wake.LAST, s)) * [1.0, 0.89][i]) * (1.0 - 0.45 * ends)
		wheel[i].volume_db = MIX.wheel - 3.0 * i + (RED if wake.in_red else 0.0) + linear_to_db(maxf((1.0 - ends) ** 2, 0.0001))
	# 4. gusts and growls at uneven times
	next_gust -= dt * (1.0 - breath)
	next_growl -= dt * (1.0 - 0.7 * breath)
	if next_gust <= 0.0 and s < wake.LAST + 1.0:
		blow()
	for p in gusts:
		if p.playing:
			var u := p.get_playback_position() / p.stream.get_length()
			var a: float = p.get_meta("from") + p.get_meta("way") * u
			p.position = ear + Vector3(cos(a), 0.15, sin(a)) * 30.0
	if next_growl <= 0.0 and s < wake.GONE - 6.0:
		var a := rng.randf() * TAU
		var p := spare(growls)
		p.position = ear + Vector3(cos(a), 0.9, sin(a)) * 30.0
		play(p, "growl", rng.randf_range(-3.0, 1.0) - 15.0 * smoothstep(wake.LAST, wake.OVER + 2.0, s), 0.12)
		next_growl = rng.randf_range(1.6, 4.6)
	# 5. their own hand
	held = held + dt if aims > 0.0 else 0.0
	hand(ear, aims, there, dt)
	# 6. ash
	if not struck.has("ash") and s > wake.LAST + 0.6 and s < wake.LAST + 3.0:
		struck.ash = true
		for i in 2:
			ash[i].stream = streams["ash_%d" % (i + 1)]
			ash[i].pitch_scale = rng.randf_range(0.93, 1.07)
			ash[i].play()
	var side: Vector3 = main.walker.cam.global_basis.x
	for i in 2:
		ash[i].position = ear + (side * (2 * i - 1) + Vector3.UP * 0.4) * 30.0
		ash[i].volume_db = MIX.ash + linear_to_db(maxf(there * (1.0 - smoothstep(wake.GONE - 2.0, wake.GONE, s)), 0.0001))


func blow() -> void:  # one gust: over them and away to the other side. The first one after a bolt comes from there
	var p := spare(gusts)
	var bolt := from != INF
	p.set_meta("from", from if bolt else rng.randf() * TAU)
	p.set_meta("way", -rng.randf_range(2.2, 3.4))  # the way the cloud turns
	play(p, "gust", 2.0 if bolt else rng.randf_range(-5.0, 0.0), 0.12)
	from = INF
	next_gust = rng.randf_range(1.7, 4.2)


func hand(ear: Vector3, aims: float, there: float, dt: float) -> void:
	var idle: bool = wake.asked >= wake.BOLTS or wake.since() + wake.LEAD > wake.RESTS  # no bolt will come any more
	var grips := smoothstep(0.0, GRIP, held)
	pull = move_toward(pull, aims * there * (0.35 if idle else 1.0), dt / (0.25 if aims > 0.0 else 0.10))
	if pull > 0.0:
		if not tension.playing:
			tension.play(rng.randf() * tension.stream.get_length())
		if aims > 0.0:
			tension.pitch_scale = 0.92 + 0.22 * grips
		tension.volume_db = MIX.tension + linear_to_db(pull) - 7.0 * (1.0 - grips)
	elif tension.playing:
		tension.stop()
	if aims <= 0.0:
		next_charge = 0.15
		charge.volume_db = -80.0 if pull <= 0.0 else charge.volume_db - dt * 400.0  # nothing of it in the time of the hiss
		return
	next_charge -= dt
	if next_charge <= 0.0 and not idle:
		var cam: Transform3D = main.walker.cam.global_transform
		charge.position = ear + cam.basis * Vector3(0.45, 0.25, -0.85) * 30.0  # the right hand is up
		play(charge, "charge", rng.randf_range(-6.0, 0.0) + linear_to_db(maxf(there, 0.0001)) - 5.0 * (1.0 - grips), 0.15)
		next_charge = rng.randf_range(0.18, 0.75) * (1.0 - 0.45 * grips)


func spare(of: Array[AudioStreamPlayer3D]) -> AudioStreamPlayer3D:  # whichever is silent, or has played the longest
	if not of[0].playing or of[1].playing and of[0].get_playback_position() > of[1].get_playback_position():
		return of[0]
	return of[1]


func play(p: AudioStreamPlayer3D, n: String, db: float, bend: float) -> void:
	var i := rng.randi_range(1, FILES[n] - 1)  # never the same take twice in a row
	last[n] = (last.get(n, 0) + i) % FILES[n]
	p.stream = streams["%s_%d" % [n, last[n] + 1]]
	p.pitch_scale = rng.randf_range(1.0 - bend, 1.0 + bend)
	p.volume_db = MIX[n] + db
	p.play()
