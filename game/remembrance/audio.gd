extends Node
# The sounds of Remembrance. All but the still water are worked out here, on threads, so there is no file and no recording behind them; always the same, the noise has a fixed seed.
#     var audio := Audio.new()    # once; add it to the scene
#     audio.begin()    # beside the game, then "loaded"
#     audio.play("note_moon", place)    # a place in the world, or none: it is everywhere. Gives the player back, for loops
# Each sound has its line of text (strings.json). "sounded" says it also when nothing can be heard: muted, not ready yet, or too many at once.
const Threads := preload("threads.gd")
signal loaded
signal sounded(line: String)
const RATE := 32000
const MOST := 24  # at once
const LINES := {
	"note_moon": "SOUND_NOTE_MOON",
	"note_star": "SOUND_NOTE_STAR",
	"note_sun": "SOUND_NOTE_SUN",
	"note_water": "SOUND_NOTE_WATER",
	"wrong": "SOUND_NOTE_WRONG",
	"right": "SOUND_SHARD",
	"shard": "SOUND_SHARD",
	"reward": "SOUND_SHARD",
	"bell_1": "SOUND_BELL",
	"bell_2": "SOUND_BELL",
	"bell_3": "SOUND_BELL",
	"bell_4": "SOUND_BELL",
	"bell_5": "SOUND_BELL",
	"bell_6": "SOUND_BELL",
	"bell_7": "SOUND_BELL",
	"bell_8": "SOUND_BELL",
	"bell_wind": "SOUND_BELL",
	"gust": "SOUND_GUST",
	"sand": "SOUND_SAND",
	"hoop": "SOUND_HOOP",
	"laughter_fades": "SOUND_LAUGHTER_FADES",
	"door": "SOUND_DOOR",
	"mirror": "SOUND_MIRROR",
	"water": "SOUND_WATER",
	"seal": "SOUND_SEAL",
	"slide": "SOUND_SLIDE",
	"whisper": "SOUND_WHISPER",
	"answer": "SOUND_ANSWER",
	"guardian": "SOUND_GUARDIAN",
	"market": "SOUND_MARKET"
}
const BELLS := [392.0, 440.0, 493.9, 587.3, 659.3, 784.0, 880.0, 987.8]  # from the longest to the shortest
# dB. All are made equally loud, so these numbers are the mix
var mix := {
	"wrong": -8.0,
	"right": -8.0,
	"shard": -12.0,
	"reward": -3.0,
	"gust": -5.0,
	"sand": -14.0,
	"hoop": -8.0,
	"laughter_fades": -9.0,
	"bell_wind": -8.0,
	"mirror": -7.0,
	"water": 0.0,
	"seal": -2.0,
	"slide": -11.0,
	"whisper": -10.0,
	"answer": -7.0,
	"guardian": -3.0,
	"market": -13.0
}
var streams := {}
var done := false
var held := 0  # the longest time the main thread was needed at once, microseconds
var _group := -1
var _lock := Mutex.new()


func begin() -> void:
	if _group >= 0 or done:
		return
	var t := Time.get_ticks_usec()
	var jobs: Array[Callable] = []
	for n: String in LINES:
		jobs.append(_make.bind(n))
	_group = Threads.begin(jobs)
	held = Time.get_ticks_usec() - t


func _process(_dt: float) -> void:
	if _group < 0 or not WorkerThreadPool.is_group_task_completed(_group):
		return
	WorkerThreadPool.wait_for_group_task_completion(_group)
	_group = -1
	set_process(false)
	done = true
	loaded.emit()


func _exit_tree() -> void:
	Threads.over = true
	if _group >= 0:
		Threads.finish_group(_group)
		_group = -1


func play(n: String, at: Variant = null) -> Node:
	sounded.emit(LINES[n])
	if not streams.has(n) or get_child_count() >= MOST:
		return null
	var p: Node
	if at == null:
		p = AudioStreamPlayer.new()
	else:
		p = AudioStreamPlayer3D.new()
		p.position = at
		p.unit_size = 6.0
		p.max_distance = 90.0
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		p.area_mask = 0  # without this the engine asks the land for sound areas at every step
	p.stream = streams[n]
	p.volume_db = mix.get(n, -6.0)
	p.bus = "World"  # of sounds.gd: the menu and the ritual turn it down. Where there is none, the engine takes the first
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()
	return p


func _make(n: String) -> void:  # on a thread
	var s: AudioStreamWAV
	if n == "water":
		s = AudioStreamWAV.load_from_file("res://sound/laps.wav")
		if s == null:
			push_error("sound file missing: laps")
			return
		_round(s)
	elif n.begins_with("bell_") and n != "bell_wind":
		var w := _still(3.2)
		_tube(w, 0.0, BELLS[int(n.right(1)) - 1], 0.6)
		s = _pack(w)
	else:
		s = _pack(call("_" + n), n == "market")
	_lock.lock()
	streams[n] = s
	_lock.unlock()


# ---- what sounds are made of
func _still(seconds: float) -> PackedFloat32Array:
	var w := PackedFloat32Array()
	w.resize(int(seconds * RATE))
	return w


# a tone that comes within "rise" seconds and dies away: after "fall" seconds a third is left
func _tone(w: PackedFloat32Array, at: float, hz: float, much: float, fall: float, rise := 0.002) -> void:
	for q: Array in [[fall, much], [rise, -much]]:
		var k: float = exp(-1.0 / (RATE * q[0]))
		var turn := TAU * hz / RATE
		var c := 2.0 * k * cos(turn)
		var k2 := k * k
		var a := 0.0
		var b: float = -q[1] * sin(turn) / k
		for i in range(int(at * RATE), mini(w.size(), int((at + q[0] * 7.0) * RATE))):
			w[i] += a
			var next := c * a - k2 * b
			b = a
			a = next


func _tube(w: PackedFloat32Array, at: float, hz: float, much: float) -> void:  # a hanging bronze tube
	for q: Array in [[1.0, 1.0, 1.3], [2.0, 0.40, 0.8], [3.01, 0.22, 0.45], [4.17, 0.12, 0.2], [6.9, 0.06, 0.05]]:
		_tone(w, at, hz * q[0], much * q[1], q[2])


# Noise between two pitches. shape(t) -> Vector3(how loud, from Hz, to Hz), asked 500 times a second
func _blow(w: PackedFloat32Array, at: float, seconds: float, seed_: int, shape: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var a := 0.0
	var b := 0.0
	var c := 0.0
	var loud := 0.0
	var from := int(at * RATE)
	for i in range(0, mini(int(seconds * RATE), w.size() - from), 64):
		var v: Vector3 = shape.call(float(i) / RATE)
		var low := 1.0 - exp(-TAU * v.y / RATE)
		var high := 1.0 - exp(-TAU * v.z / RATE)
		var by := (v.x - loud) / 64.0
		for j in range(from + i, mini(from + i + 64, w.size())):
			loud += by
			a += (rng.randf() * 2.0 - 1.0 - a) * high
			b += (a - b) * high
			c += (b - c) * low
			w[j] += (b - c) * loud


# A voice without words: beats of the throat through two hollows of the mouth. sounds: list of [begin, length, Hz at the begin, Hz at the end, how loud]
func _voice(w: PackedFloat32Array, sounds: Array, mouth: Vector2, seed_: int, breath: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var c := 1.97 * cos(TAU * mouth.x / RATE)
	var d := 1.97 * cos(TAU * mouth.y / RATE)
	for s: Array in sounds:
		var from := int(s[0] * RATE)
		var many := mini(int(s[1] * RATE), w.size() - from)
		var hz: float = s[2] / RATE
		var bend: float = (s[3] - s[2]) / RATE / many
		var loud := 0.0
		var by := 0.0
		var beat := 0.0
		var a := 0.0
		var a2 := 0.0
		var b := 0.0
		var b2 := 0.0
		for i in many:
			if i % 64 == 0:
				by = (s[4] * 0.1 * sin(PI * pow(minf((i + 64.0) / many, 1.0), 0.6)) - loud) / 64.0
			loud += by
			hz += bend
			beat += hz
			var push := (rng.randf() - 0.5) * breath
			if beat >= 1.0:
				beat -= 1.0
				push += 1.0
			var y := push + c * a - 0.970225 * a2
			a2 = a
			a = y
			y = push + d * b - 0.970225 * b2
			b2 = b
			b = y
			w[from + i] += (a + 0.5 * b) * loud


func _laugh(at: float, hz: float, many: int, loud: float) -> Array:  # ha ha ha, each a little lower and softer
	var out := []
	for i in many:
		var f := hz * (1.12 - 0.05 * i) * (1.0 + 0.05 * sin(i * 2.7))
		out.append([at + i * 0.155 + 0.012 * sin(i * 5.0), 0.115, f * 1.10, f * 0.90, loud * (1.0 - 0.09 * i)])
	return out


func _dull(w: PackedFloat32Array, from: float, to: float) -> void:  # as if it went away: the high tones go first
	var a := 0.0
	var b := 0.0
	for i in w.size():
		var k := 1.0 - exp(-TAU * lerpf(from, to, float(i) / w.size()) / RATE)
		a += (w[i] - a) * k
		b += (a - b) * k
		w[i] = b


func _pack(w: PackedFloat32Array, turns := false) -> AudioStreamWAV:
	if turns:  # its end goes over into its beginning
		var many := RATE
		for i in many:
			var k := float(i) / many
			w[i] = w[i] * sqrt(k) + w[w.size() - many + i] * sqrt(1.0 - k)
		w.resize(w.size() - many)
	var mean := 0.0
	for v in w:
		mean += v
	mean /= w.size()
	# equally loud: the loudest 0.3 s count; and never over 0.89
	var piece := int(0.3 * RATE)
	var most := 0.0
	var peak := 0.0001
	var sum := 0.0
	for i in w.size():
		w[i] -= mean
		if not turns:
			w[i] *= minf(minf(i / (0.003 * RATE), (w.size() - 1 - i) / (0.05 * RATE)), 1.0)
		peak = maxf(peak, absf(w[i]))
		sum += w[i] * w[i]
		if i % piece == piece - 1:
			most = maxf(most, sqrt(sum / piece))
			sum = 0.0
	var by := minf(0.16 / maxf(most, 0.0001), 0.89 / peak) * 32767.0
	var raw := PackedByteArray()
	raw.resize(w.size() * 2)
	for i in w.size():
		raw.encode_s16(i * 2, int(w[i] * by))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = raw
	if turns:
		_round(s)
	return s


func _round(s: AudioStreamWAV) -> void:  # plays without an end. The engine reads a little past it when a loop turns
	var raw := s.data
	s.loop_end = raw.size() / (4 if s.stereo else 2)
	raw.append_array(raw.slice(0, 64))
	s.data = raw
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD


# ---- the sounds
func _note_moon() -> PackedFloat32Array:  # low and round, comes slowly
	var w := _still(3.4)
	for q: Array in [[196.0, 0.8, 1.1], [196.9, 0.3, 1.0], [392.0, 0.14, 0.7], [588.0, 0.05, 0.4]]:
		_tone(w, 0.0, q[0], q[1], q[2], 0.09)
	return w


func _note_star() -> PackedFloat32Array:  # bright, short, and once more like a sparkle
	var w := _still(2.2)
	for q: Array in [[0.0, 1.0], [0.36, 0.35], [0.54, 0.18]]:
		_tone(w, q[0], 784.0, 0.6 * q[1], 0.42)
		_tone(w, q[0], 784.0 * 2.76, 0.30 * q[1], 0.18)
		_tone(w, q[0], 784.0 * 5.4, 0.14 * q[1], 0.06)
	return w


func _note_sun() -> PackedFloat32Array:  # warm: many tones over one, swelling
	var w := _still(3.0)
	for q: Array in [[1.0, 0.50], [1.004, 0.30], [2.0, 0.34], [3.0, 0.22], [4.0, 0.12], [5.0, 0.07]]:
		_tone(w, 0.0, 293.7 * q[0], q[1], 0.85, 0.16)
	return w


func _note_water() -> PackedFloat32Array:  # falls like a drop, and rings on
	var w := _still(2.4)
	var turn := 0.0
	for i in w.size():
		var t := float(i) / RATE
		turn += TAU * (440.0 + 220.0 * exp(-t * 3.2)) / RATE
		w[i] = (sin(turn) + 0.18 * sin(turn * 2.0)) * exp(-t * 2.1) * (1.0 - exp(-t * 90.0))
	_tone(w, 0.62, 1174.7, 0.10, 0.09)
	_tone(w, 0.86, 987.8, 0.07, 0.09)
	return w


func _wrong() -> PackedFloat32Array:
	var w := _still(1.0)
	_tone(w, 0.0, 146.8, 0.6, 0.16, 0.012)
	_tone(w, 0.0, 155.6, 0.5, 0.14, 0.012)
	_blow(w, 0.0, 0.3, 11, func(t: float) -> Vector3: return Vector3(1.2 * exp(-t * 22.0), 60, 320))
	return w


func _right() -> PackedFloat32Array:
	var w := _still(2.2)
	_tone(w, 0.0, 1174.7, 0.4, 0.45, 0.006)
	_tone(w, 0.11, 1568.0, 0.4, 0.6, 0.006)
	return w


func _shard() -> PackedFloat32Array:
	var w := _still(4.5)
	for q: Array in [[1568.0, 0.4], [1572.5, 0.35], [2349.3, 0.16], [2356.0, 0.13], [3136.0, 0.07]]:
		_tone(w, 0.0, q[0], q[1], 1.0, 0.35)
	return w


func _reward() -> PackedFloat32Array:
	var w := _still(6.0)
	for i in 5:
		_tube(w, i * 0.24, [392.0, 493.9, 587.3, 784.0, 987.8][i], 0.45)
	for hz: float in [98.0, 196.0, 196.8, 293.7, 392.0]:
		_tone(w, 0.0, hz, 0.22, 1.7, 0.8)
	_tone(w, 1.3, 1568.0, 0.12, 1.0, 0.3)
	_tone(w, 1.3, 1973.5, 0.08, 1.0, 0.3)
	return w


func _bell_wind() -> PackedFloat32Array:  # small, old and cracked; the wind strikes it when it likes
	var w := _still(5.5)
	for q: Array in [[0.1, 0.7], [0.83, 0.32], [1.22, 0.5], [2.75, 0.4], [3.1, 0.18]]:
		for k: Array in [
			[0.5, 0.35, 1.0], [1.0, 0.6, 0.8], [1.007, 0.3, 0.7], [1.19, 0.4, 0.5], [1.5, 0.22, 0.4], [2.0, 0.3, 0.3], [2.74, 0.12, 0.12]
		]:
			_tone(w, q[0], 554.4 * k[0], q[1] * k[1], k[2])
	return w


func _gust() -> PackedFloat32Array:
	var w := _still(5.0)
	var swell := func(t: float) -> float: return pow(sin(PI * clampf(t / 5.0, 0.0, 1.0)), 1.6) * (0.85 + 0.15 * sin(t * 5.1 + sin(t * 2.3)))
	_blow(w, 0.0, 5.0, 21, func(t: float) -> Vector3: return Vector3(swell.call(t), 120.0, 350.0 + 900.0 * swell.call(t)))
	_blow(w, 0.0, 5.0, 22, func(t: float) -> Vector3: return Vector3(0.7 * swell.call(t - 0.25) ** 2, 2600.0, 6500.0))  # the sand in it
	return w


func _sand() -> PackedFloat32Array:
	var w := _still(2.8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var fall := func(t: float) -> Vector3:
		return Vector3((0.25 + 0.75 * rng.randf() ** 3) * exp(-t * 1.1) * minf(t * 9.0, 1.0), 2200.0, 7000.0)
	_blow(w, 0.0, 2.8, 32, fall)
	return w


func _hoop() -> PackedFloat32Array:
	var w := _still(5.0)
	_voice(w, _laugh(0.25, 372.0, 6, 0.55) + _laugh(2.35, 395.0, 5, 0.45), Vector2(820, 1450), 41, 0.10)
	_voice(w, _laugh(0.85, 318.0, 5, 0.45) + _laugh(3.0, 330.0, 6, 0.40), Vector2(760, 1300), 42, 0.10)
	# the hoop: wood over stone, once round in half a second
	_blow(
		w, 0.0, 5.0, 43, func(t: float) -> Vector3: return Vector3(0.75 * minf(t * 2.0, 1.0) * (0.55 + 0.45 * sin(t * 12.6)), 260.0, 1100.0)
	)
	for i in 17:
		_tone(w, 0.1 + i * 0.27 + 0.03 * sin(i * 3.1), 610.0 + 60.0 * sin(i * 1.7), 0.30, 0.016)
	return w


func _laughter_fades() -> PackedFloat32Array:
	var w := _still(4.2)
	_voice(w, _laugh(0.1, 380.0, 7, 0.7) + _laugh(1.75, 372.0, 6, 0.38) + _laugh(3.0, 360.0, 5, 0.15), Vector2(820, 1450), 51, 0.12)
	_voice(w, _laugh(0.55, 322.0, 6, 0.5) + _laugh(2.2, 315.0, 5, 0.25), Vector2(760, 1300), 52, 0.12)
	_dull(w, 5000.0, 420.0)
	return w


func _rumble(w: PackedFloat32Array, at: float, seconds: float, seed_: int, much: float) -> void:  # stone on stone
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var swell := func(t: float) -> float: return minf(minf(t * 3.0, (seconds - t) * 3.0), 1.0)
	_blow(w, at, seconds, seed_ + 1, func(t: float) -> Vector3: return Vector3(much * 2.2 * swell.call(t), 32.0, 120.0))
	_blow(w, at, seconds, seed_ + 2, func(t: float) -> Vector3: return Vector3(much * 0.8 * swell.call(t) * rng.randf() ** 2, 180.0, 900.0))


func _thud(w: PackedFloat32Array, at: float, much: float) -> void:
	_tone(w, at, 58.0, much, 0.16, 0.004)
	_tone(w, at, 91.0, much * 0.6, 0.10, 0.003)
	_blow(w, at, 0.4, 61, func(t: float) -> Vector3: return Vector3(much * 1.6 * exp(-t * 26.0), 80.0, 700.0))


func _door() -> PackedFloat32Array:  # the hinge complains, then the leaf stands
	var w := _still(3.2)
	var creak := []
	for i in 9:
		creak.append([0.15 + i * 0.24, 0.27, 46.0 + 26.0 * sin(i * 0.9), 52.0 + 26.0 * sin(i * 0.9 + 0.9), 0.5 + 0.3 * sin(i * 1.9)])
	_voice(w, creak, Vector2(340, 910), 62, 0.05)
	_blow(w, 0.0, 2.7, 63, func(t: float) -> Vector3: return Vector3(0.9 * minf(minf(t * 4.0, (2.7 - t) * 4.0), 1.0), 45.0, 210.0))
	_thud(w, 2.55, 0.8)
	return w


func _mirror() -> PackedFloat32Array:
	var w := _still(1.3)
	_blow(
		w,
		0.0,
		0.5,
		71,
		func(t: float) -> Vector3:
			return Vector3((0.35 + 0.25 * sin(t * 95.0)) * minf(minf(t * 20.0, (0.5 - t) * 20.0), 1.0), 700.0, 2600.0)
	)
	for q: Array in [[0.52, 1.0], [0.56, 0.5]]:
		_tone(w, q[0], 430.0, 0.5 * q[1], 0.03)
		_tone(w, q[0], 1730.0, 0.35 * q[1], 0.09)
		_tone(w, q[0], 2890.0, 0.22 * q[1], 0.06)
	return w


func _seal() -> PackedFloat32Array:
	var w := _still(5.0)
	_rumble(w, 0.0, 4.4, 81, 1.0)
	_thud(w, 0.02, 0.5)
	_thud(w, 4.2, 0.9)
	return w


func _slide() -> PackedFloat32Array:  # a slab along a rail, and it stands
	var w := _still(1.8)
	_rumble(w, 0.05, 1.1, 71, 0.55)
	_thud(w, 1.12, 0.5)
	return w


func _whisper() -> PackedFloat32Array:  # breath without a voice; nobody could say the words. They are written
	var w := _still(4.2)
	for i in 9:
		var at := 0.15 + i * 0.36 + 0.12 * (i / 4)
		var tone: float = [2100.0, 1300.0, 2600.0, 1700.0, 1100.0, 2300.0, 1500.0, 2800.0, 1200.0][i]
		var breath := func(t: float) -> Vector3: return Vector3(0.7 * sin(minf(t / 0.32, 1.0) * PI) ** 2, tone * 0.7, tone * 1.5)
		_blow(w, at, 0.32, 81 + i, breath)
	return w


func _answer() -> PackedFloat32Array:  # two low bowls under water, the second a little later
	var w := _still(4.5)
	for q: Array in [[0.0, 261.6, 0.5], [0.0, 523.9, 0.2], [0.55, 392.0, 0.4], [0.55, 785.5, 0.14]]:
		_tone(w, q[0], q[1], q[2], 0.9, 0.05)
	return w


func _guardian() -> PackedFloat32Array:  # breathes in and out, then a knee comes down
	var w := _still(6.0)
	_blow(
		w,
		0.0,
		4.2,
		91,
		func(t: float) -> Vector3: return Vector3(0.9 * sin(PI * fposmod(t, 2.1) / 2.1) ** 2, 90.0, 260.0 if t > 2.1 else 420.0)
	)
	_tone(w, 0.2, 49.0, 0.35, 1.8, 0.9)
	_rumble(w, 2.6, 2.4, 92, 0.6)
	_thud(w, 4.75, 1.0)
	return w


func _market() -> PackedFloat32Array:  # nobody can be understood. Far away, behind a well
	var w := _still(9.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 101
	for who in 5:
		var hz := rng.randf_range(105.0, 240.0)
		var talk := []
		var t := rng.randf() * 1.5
		while t < 8.6:
			var long := rng.randf_range(0.09, 0.24)
			talk.append([t, long, hz * rng.randf_range(0.9, 1.25), hz * rng.randf_range(0.8, 1.1), rng.randf_range(0.2, 0.55)])
			t += long + (rng.randf_range(0.5, 2.2) if rng.randf() < 0.16 else 0.03)
		_voice(w, talk, Vector2(rng.randf_range(420.0, 720.0), rng.randf_range(1000.0, 1700.0)), 102 + who, 0.06)
	_dull(w, 850.0, 850.0)
	_blow(w, 0.0, 9.0, 110, func(q: float) -> Vector3: return Vector3(0.10 + 0.03 * sin(q * 3.3), 900.0, 2600.0))
	for q: Array in [[2.2, 1318.5], [2.5, 1318.5], [6.4, 1046.5]]:  # a smith, somewhere
		_tone(w, q[0], q[1], 0.05, 0.12)
	return w
