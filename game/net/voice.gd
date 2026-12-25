extends Node
# Voices of the players nearby. V turns the microphone on and off; it is off until the player turns it on, and off again in the next world.
# 20 ms of sound at a time, 16000 values a second, pressed to a quarter (IMA ADPCM, each packet by itself): 8 KB a second while one speaks, nothing while one is silent.
const RATE := 16000
const LONG := 320
const SOUND := 163
const STEPS: PackedInt32Array = [
	7,
	8,
	9,
	10,
	11,
	12,
	13,
	14,
	16,
	17,
	19,
	21,
	23,
	25,
	28,
	31,
	34,
	37,
	41,
	45,
	50,
	55,
	60,
	66,
	73,
	80,
	88,
	97,
	107,
	118,
	130,
	143,
	157,
	173,
	190,
	209,
	230,
	253,
	279,
	307,
	337,
	371,
	408,
	449,
	494,
	544,
	598,
	658,
	724,
	796,
	876,
	963,
	1060,
	1166,
	1282,
	1411,
	1552,
	1707,
	1878,
	2066,
	2272,
	2499,
	2749,
	3024,
	3327,
	3660,
	4026,
	4428,
	4871,
	5358,
	5894,
	6484,
	7132,
	7845,
	8630,
	9493,
	10442,
	11487,
	12635,
	13899,
	15289,
	16818,
	18500,
	20350,
	22385,
	24623,
	27086,
	29794,
	32767
]
const GO: PackedInt32Array = [-1, -1, -1, -1, 2, 4, 6, 8]
# ear() -> where we listen
var net: Node
var friends: Node
var ear: Callable
var on := false
var level := 0.0
var until := 0
var index := 0
var mic: AudioStreamPlayer
var capture := AudioEffectCapture.new()
var mouths := {}


func _init(n: Node, f: Node, e: Callable) -> void:
	net = n
	friends = f
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	ear = e
	net.voiced.connect(hear)
	net.left.connect(drop)
	net.changed.connect(
		func() -> void:
			if not net.together():
				switch(false)
	)
	for b: String in ["Voices", "Microphone"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	# one does not hear oneself
	var i := AudioServer.get_bus_index("Microphone")
	AudioServer.set_bus_mute(i, true)
	while AudioServer.get_bus_effect_count(i) > 0:  # the ear of the land we come from
		AudioServer.remove_bus_effect(i, 0)
	AudioServer.add_bus_effect(i, capture)


func speaking() -> bool:
	return on and Time.get_ticks_msec() < until


func flags() -> int:
	return (1 if on else 0) | (2 if speaking() else 0)


func switch(want: bool) -> void:
	if want == on:
		return
	on = want
	level = 0.0
	until = 0
	if on:
		if mic == null:
			mic = AudioStreamPlayer.new()
			mic.stream = AudioStreamMicrophone.new()
			mic.bus = "Microphone"
			add_child(mic)
		capture.clear_buffer()
		mic.play()
	elif mic:
		mic.stop()


func press(sound: PackedInt32Array) -> PackedByteArray:  # first value, step, then four bits a value
	var out := PackedByteArray()
	out.resize(SOUND)
	var guess := sound[0]
	var i := index
	out.encode_s16(0, guess)
	out[2] = i
	for n in LONG:
		var step := STEPS[i]
		var d := sound[n] - guess
		var bits := 0
		if d < 0:
			bits = 8
			d = -d
		var part := step >> 3
		if d >= step:
			bits |= 4
			d -= step
			part += step
		if d >= step >> 1:
			bits |= 2
			d -= step >> 1
			part += step >> 1
		if d >= step >> 2:
			bits |= 1
			part += step >> 2
		guess = clampi(guess - part if bits & 8 else guess + part, -32768, 32767)
		i = clampi(i + GO[bits & 7], 0, 88)
		out[3 + (n >> 1)] |= bits << (4 if n & 1 else 0)
	index = i
	return out


static func unfold(b: PackedByteArray) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(LONG)
	var guess := b.decode_s16(0)
	var i := clampi(b[2], 0, 88)
	for n in LONG:
		var bits := b[3 + (n >> 1)] >> (4 if n & 1 else 0) & 15
		var step := STEPS[i]
		var part := step >> 3
		if bits & 4:
			part += step
		if bits & 2:
			part += step >> 1
		if bits & 1:
			part += step >> 2
		guess = clampi(guess - part if bits & 8 else guess + part, -32768, 32767)
		i = clampi(i + GO[bits & 7], 0, 88)
		out[n] = Vector2.ONE * (guess / 32768.0)
	return out


func utter(s: PackedVector2Array) -> void:  # 20 ms from the microphone, or from a test
	var sound := PackedInt32Array()
	sound.resize(LONG)
	var power := 0.0
	for n in LONG:  # the microphone runs faster: the mean of the values that fall into one of ours
		var a := n * s.size() / LONG
		var z := maxi((n + 1) * s.size() / LONG, a + 1)
		var v := 0.0
		for j in range(a, z):
			v += s[j].x + s[j].y
		v *= 0.5 / (z - a)
		power += v * v
		sound[n] = clampi(roundi(v * 32767.0), -32768, 32767)
	var db := linear_to_db(maxf(sqrt(power / LONG), 0.00001))
	level = lerpf(level, smoothstep(-49.0, -16.0, db), 0.4)
	var now := Time.get_ticks_msec()
	# somebody speaks; the end of a word is not cut off
	if db > -45.0:
		until = now + 350
	if now < until:
		net.speak(press(sound))


func _process(_dt: float) -> void:
	if on and mic and mic.playing:
		# rather skip than fall behind
		var many := roundi(AudioServer.get_mix_rate() / 50.0)
		if capture.get_frames_available() > many * 6:
			capture.clear_buffer()
		while capture.get_frames_available() >= many:
			utter(capture.get_buffer(many))
	var at: Vector3 = ear.call()
	for id: int in mouths:
		var p: AudioStreamPlayer3D = mouths[id]
		var to: Vector3 = friends.head(id)
		if to.is_finite():
			p.global_position = to
			p.volume_db = loud(at.distance_to(to))


func loud(d: float) -> float:
	return linear_to_db(maxf(0.0001, pow(1.0 - smoothstep(3.0, 40.0, d), 1.5)))


func hear(id: int, b: PackedByteArray) -> void:
	if b.size() != SOUND:
		return
	if not mouths.has(id):
		var g := AudioStreamGenerator.new()
		g.mix_rate = RATE
		g.buffer_length = 0.24
		var n := AudioStreamPlayer3D.new()
		n.stream = g
		n.bus = "Voices"
		n.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		n.max_distance = 0.0
		n.attenuation_filter_cutoff_hz = 20500.0
		n.area_mask = 0
		n.volume_db = -80.0
		add_child(n)
		mouths[id] = n
	var p: AudioStreamPlayer3D = mouths[id]
	var fresh := not p.playing
	if fresh:
		p.play()
	var play: AudioStreamGeneratorPlayback = p.get_stream_playback()
	if play == null:
		return
	# 60 ms in hand, for packets that come unevenly
	if fresh or play.get_frames_available() > 0.235 * RATE:
		var lead := PackedVector2Array()
		lead.resize(LONG * 3)
		play.push_buffer(lead)
	if play.can_push_buffer(LONG):
		play.push_buffer(unfold(b))


func drop(id: int) -> void:
	if mouths.has(id):
		mouths[id].queue_free()
		mouths.erase(id)
