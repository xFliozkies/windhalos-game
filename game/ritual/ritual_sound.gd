extends Node3D
## The sound of the ritual and of the player's own God Shard, round 2. It follows the same two numbers as the light:
## x, seconds since the hands began (0: no ritual, 0 to 3.6 the seals, then the word to LIGHT, then x - LIGHT is the second t of the light), and s, how far the own God Shard is out.
## So it is right when somebody lets go halfway, presses again, begins later because their own shard is out, or comes late.
##   var sound := RitualSound.new(); add_child(sound)
##   sound.follow(dt, x, s, holds, stone, hands)     every frame; stone, hands: places in the world. holds: how many shards the own God Shard is made of
const LIGHT := 5.95  # seconds (LIGHT in figure/gestures.gd); ritual second t = x - LIGHT
const SPEAKS := 3.6  # from here to LIGHT the word is pushed into the stone. The lines below know nothing of it: for them time stands still
const PUSHES := 4.8  # the word leaves the palm, flies, strikes the stone, stands in it (figure/gestures.gd)
const STRIKES := 5.17
const STANDS := 5.7
const BREATH := 0.22  # breaths a second of the stone while the word stands in it: the light has the same
const SKIPS := 1.3  # a further shard: the same moments come so much earlier (RitualLight.SKIPS)
const OWN := 2.3
const SHARDS := 10
const LEAD := 0.10  # every hit in files/ has its blow so many seconds after its beginning: sleeve or grating before it, and room for a late frame
const HOLE := 0.12  # x must fall by so much before it counts as letting go: numbers from the network tremble
# metres at which a sound has its full loudness: the engine never plays it louder than max_db, however close it is
const REACH := {"stone": 5.0, "hands": 1.0, "valley": 9.0}
const LOOPS := ["body", "voice_low", "voice_open", "stream_far", "stream_near", "hum", "word_waits", "word_rests", "word_clear"]
# second x, file, where (">": it travels from the stone to the hands, "<": with the word from the hands to the stone), dB, seconds of the file before that second
const SEAL := [
	[0.00, "rise", "hands", -5.0, 0.0],
	[0.45, "seal_1", "hands", -7.0, LEAD],
	[0.47, "answer_1", "stone", -13.0, LEAD],
	[1.10, "seal_2", "hands", -6.0, LEAD],
	[1.12, "answer_2", "stone", -11.0, LEAD],
	[1.70, "seal_3", "hands", -5.0, LEAD],
	[1.72, "answer_3", "stone", -9.0, LEAD],
	[2.25, "seal_4", "hands", -4.0, LEAD],
	[2.27, "answer_4", "stone", -7.0, LEAD],
	[2.75, "seal_5", "hands", -2.5, LEAD],
	[2.77, "answer_5", "stone", -5.0, LEAD],
	[2.75, "strain", "hands", -5.0, 0.0],
	[3.15, "tear", "hands", -2.0, LEAD],
	[3.65, "word_writes", "hands", -5.0, 0.0],
	[PUSHES, "word_spoken", "hands", -0.5, LEAD],
	[PUSHES, "word_flies", "<", -7.0, 0.0],
	[STRIKES, "word_cuts", "stone", 0.0, LEAD],
	[STRIKES, "word_strikes", "stone", 0.0, LEAD],
	[STRIKES, "word_sets", "stone", -4.0, LEAD]
]
# the same, but in seconds t of the light
const FIRST := [
	[0.0, "opens", "stone", -2.0, LEAD],
	[1.15, "splinter", "stone", -1.0, LEAD],
	[1.15, "flight", ">", -5.0, 0.0],
	[3.9, "arrives", "hands", -7.0, LEAD],
	[4.0, "beat", "stone", -8.0, LEAD],
	[4.1, "surge_1", ">", -5.0, 0.3],
	[5.9, "surge_2", ">", -4.0, 0.3],
	[7.4, "surge_3", ">", -3.0, 0.3],
	[11.2, "gather", "hands", -6.0, 1.8],
	[11.2, "closes", "hands", -7.0, LEAD],
	[11.52, "one_near", "hands", -1.5, LEAD],
	[11.52, "one_far", "valley", -1.0, LEAD]
]
const FURTHER := [
	[0.0, "opens", "stone", -4.0, LEAD],
	[1.85, "beat", "hands", -12.0, LEAD],
	[2.25, "beat", "stone", -8.0, LEAD],
	[2.65, "beat", "hands", -9.0, LEAD],
	[2.8, "surge_1", ">", -5.0, 0.3],
	[3.6, "seams", "hands", -5.0, LEAD],
	[4.6, "surge_2", ">", -4.0, 0.3],
	[6.1, "surge_3", ">", -3.0, 0.3],
	[9.90, "gather", "hands", -6.0, 1.8],
	[9.90, "petal_1", "hands", -12.0, LEAD],
	[9.93, "petal_2", "hands", -12.0, LEAD],
	[9.98, "petal_3", "hands", -11.0, LEAD],
	[10.03, "petal_4", "hands", -11.0, LEAD],
	[10.09, "petal_5", "hands", -10.0, LEAD],
	[10.15, "petal_6", "hands", -10.0, LEAD],
	[10.22, "one_near", "hands", -1.5, LEAD],
	[10.22, "one_far", "valley", -1.0, LEAD]
]
# How loud each loop is at which second. The first shard's x; for a further shard everything after 3.6 is read SKIPS later.
# Two holes: 3.2 to 3.6, before the stone answers, and 14.8 to 15.12, before it is one.
const HUSHES: Array[Vector2] = [Vector2(3.12, 3.62), Vector2(14.72, 15.2)]
static var lines := {
	"body":
	_line(
		[0.0, 0.0, 0.45, 0.10, 2.75, 0.35, 3.12, 0.5, 3.16, 0.0, 3.7, 0.0, 4.0, 0.4, 7.5, 0.4, 8.6, 0.7, 14.0, 1.0, 14.76, 1.0, 14.78, 0.0]
	),
	"voice_low":
	_line(
		[
			0.0,
			0.0,
			0.45,
			0.05,
			1.1,
			0.12,
			1.7,
			0.2,
			2.25,
			0.3,
			2.75,
			0.42,
			3.12,
			0.6,
			3.16,
			0.0,
			3.7,
			0.0,
			4.7,
			0.2,
			7.5,
			0.28,
			10.0,
			0.6,
			13.0,
			0.9,
			14.76,
			1.0,
			14.78,
			0.0
		]
	),
	"voice_open": _line([8.2, 0.0, 11.0, 0.35, 13.0, 0.7, 14.5, 1.0, 14.76, 1.0, 14.78, 0.0]),
	"stream_far": _line([7.7, 0.0, 9.0, 0.9, 12.5, 0.7, 14.2, 0.25, 14.76, 0.2, 14.78, 0.0]),
	"stream_near": _line([7.9, 0.0, 9.6, 0.5, 12.0, 1.0, 14.0, 0.8, 14.76, 0.7, 14.78, 0.0])
}
# The word while time stands still, at the second x itself: it waits in the hands (4.6), it stands in the stone (5.7). Gone before the stone opens at LIGHT
static var word_lines := {
	"word_waits": _line([4.0, 0.0, 4.6, 1.0, 4.70, 1.0, 4.80, 0.0]),
	"word_rests": _line([5.30, 0.0, 5.70, 1.0, 5.72, 1.0, 5.93, 0.0]),
	"word_clear": _line([5.50, 0.0, 5.70, 1.0, 5.72, 1.0, 5.93, 0.0])
}
const LOUD := {
	"word_waits": -18.5,
	"word_rests": -10.0,
	"word_clear": -18.0,
	"body": -12.0,
	"voice_low": -10.5,
	"voice_open": -11.0,
	"stream_far": -7.0,
	"stream_near": -10.5,
	"hum": -2.0
}


class Voice:
	var p: AudioStreamPlayer3D
	var file := ""
	var at := ""
	var db := 0.0
	var from := 0.0  # x at which it began
	var long := 1.0
	var gain := 1.0
	var to := 1.0  # 0: it fades and then stops
	var on := false


static var _files := {}
static var clock := -1.0  # the seconds of the world (main.time), so that the stone breathes with its light. Below 0: nobody has told it
var here := ""
var plan := []
var planned := -1
var next := 0  # the first moment of the plan that has not sounded yet
var voices: Array[Voice] = []
var loops := {}
var level := {}
var goal := {}  # where each loop is on its way to
var was_x := 0.0
var was_s := 0.0
var top := 0.0  # the highest x since they pressed
var back := false
var quiet := true  # no loop but the hum plays
var way := 0  # of the own God Shard: 1 it comes out, -1 it sinks in
var turn := 0  # loops take turns: each frame one of them gets its new place and pitch
var stolen := 0  # sounds cut off because all voices were busy; for the test
var breath: Array[float] = [0.0, 0.0]  # of the stone, and of the tone half a second behind it: -1 to 1
var clock_here := 0.0
var luck := RandomNumberGenerator.new()
var _stone := Vector3.ZERO
var _hands := Vector3.ZERO


## Reads the files; may run beside the game while the world loads
static func prepare(folder: String) -> void:
	for file in DirAccess.get_files_at(folder):
		var name_ := file.get_basename()
		if file.ends_with(".wav") and not _files.has(name_):
			var w := AudioStreamWAV.load_from_file(folder.path_join(file))
			if name_ in LOOPS:
				var raw := w.data
				w.loop_mode = AudioStreamWAV.LOOP_FORWARD
				w.loop_end = raw.size() / 2
				raw.append_array(raw.slice(0, 64))  # the engine reads a little past the end when a loop turns
				w.data = raw
			_files[name_] = w


static func _line(points: Array) -> PackedVector2Array:  # pairs of second and loudness
	var c := PackedVector2Array()
	for i in range(0, points.size(), 2):
		c.append(Vector2(points[i], points[i + 1]))
	return c


static func _read(c: PackedVector2Array, y: float) -> float:
	var a := c[0]
	if y <= a.x:
		return a.y
	for b in c:
		if y < b.x:
			return lerpf(a.y, b.y, (y - a.x) / (b.x - a.x))
		a = b
	return a.y


func _init(folder := "") -> void:
	here = folder if folder != "" else "res://sound/ritual"


func _ready() -> void:
	prepare(here)
	for i in 18:
		var v := Voice.new()
		v.p = _player()
		voices.append(v)
	for file: String in LOOPS:
		loops[file] = _player()
		loops[file].stream = _files[file]
		level[file] = 0.0
		goal[file] = 0.0
	loops.word_waits.unit_size = REACH.hands
	loops.hum.unit_size = 0.6
	loops.hum.max_distance = 14.0


func _player() -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.top_level = true  # its position is a place in the world
	p.unit_size = 5.0
	p.max_db = 0.0
	p.max_distance = 70.0
	p.attenuation_filter_db = -8.0
	p.panning_strength = 0.6
	p.bus = &"Sounds" if AudioServer.get_bus_index(&"Sounds") >= 0 else &"Master"
	add_child(p)
	return p


func play(file: String, at: String, db: float, late := 0.0) -> void:  # late: begin so far inside the file
	var stream: AudioStreamWAV = _files[file]
	var long := stream.get_length()
	if late > 0.4 and long < 0.9 or late > long - 0.1:
		return
	var v := voices[0]
	for o in voices:
		if not o.p.playing:
			v = o
			break
		if o.p.get_playback_position() > v.p.get_playback_position():  # all are busy: the one that has rung longest
			v = o
	if v.p.playing:
		stolen += 1
	v.file = file
	v.at = at
	v.db = db
	v.from = was_x
	v.long = long
	v.gain = 1.0 if late <= LEAD + 0.02 else 0.0  # begun in the middle: it fades in
	v.to = 1.0
	v.on = true
	v.p.stream = stream
	v.p.volume_db = db + linear_to_db(maxf(v.gain, 0.001))
	v.p.max_distance = 140.0 if at == "valley" else 70.0
	if at in REACH:
		v.p.unit_size = REACH[at]
	_place(v, was_x)
	v.p.play(late)


func _place(v: Voice, x: float) -> void:
	if v.at == "<":
		var u := clampf((x - PUSHES) / (STRIKES - PUSHES), 0.0, 1.0)
		var f := u * u * (0.45 + 0.55 * u)  # the way of the word in ritual_light.gd, show_word()
		_move(v.p, _hands.lerp(_stone, f))
		v.p.unit_size = REACH.hands * pow(REACH.stone / REACH.hands, f)
	elif v.at == ">":
		var k := smoothstep(0.1, 0.9, (x - v.from) / v.long)
		_move(v.p, _stone.lerp(_hands, k))
		v.p.unit_size = REACH.stone * pow(REACH.hands / REACH.stone, k)
	else:
		_move(v.p, _hands if v.at == "hands" else _stone)


static func _move(p: AudioStreamPlayer3D, to: Vector3) -> void:  # less than a centimetre cannot be heard, but costs
	if p.position.distance_squared_to(to) > 0.0001:
		p.position = to


func _fade(only: Array, but: Array) -> void:  # empty `only`: all
	for v in voices:
		if v.p.playing and (only.is_empty() or v.file in only) and not v.file in but:
			v.to = 0.0


func _plan(holds: int) -> void:  # the moments of this ritual, and when each crystal locks into its place: uneven, closer and closer
	planned = mini(holds, 1)
	plan = []
	for e: Array in SEAL:
		plan.append([e[0] - e[4], e[1], e[2], e[3]])
	for e: Array in FURTHER if planned else FIRST:
		plan.append([LIGHT + e[0] - e[4], e[1], e[2], e[3]])
	luck.seed = 5
	var many := 24 if planned else 36
	var time := LIGHT + 8.0 - (SKIPS if planned else 0.0)
	var k := 0
	for i in many:
		k = (k + luck.randi_range(1, SHARDS - 1)) % SHARDS  # never the same one twice in a row
		var part := clampf(pow(maxf(i + luck.randf_range(-0.45, 0.45), 0.0) / float(many - 1), 0.75), 0.0, 1.0)
		plan.append([time + 3.05 * part - LEAD, "shard_%d" % (k + 1), "hands", lerpf(-18.0, -11.5, part) + luck.randf_range(-2.5, 1.5)])
	plan.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


func follow(dt: float, x: float, s: float, holds: int, stone: Vector3, hands: Vector3) -> void:
	_stone = stone
	_hands = hands
	if x > 0.0 and (was_x == 0.0 or planned < 0):  # it begins: with the seals, with the stone, or somebody comes late and sees the rest
		_plan(holds)
		was_x = maxf(x - 0.15, 0.0)
		top = was_x
		back = false
		next = 0
		while next < plan.size() and plan[next][0] < was_x:
			next += 1
	# ---- the ritual
	if x == 0.0:
		if back and was_x > LIGHT:  # the game ends it here, the hands do not make the seals backwards
			_shuts()
		back = false
		top = 0.0
	elif back and x > was_x:  # they press again
		back = false
		top = x
		_fade(["goes_back", "lets_go", "shuts"], [])
	elif x < top - HOLE and (not back or absf(top - STANDS) < 0.01):  # they have let go too early, or the word goes out of the stone after the light went back
		back = true
		_lets_go(top, x)
		if top < LIGHT and x < STANDS - 0.02:
			top = x
	if back and absf(x - STANDS) < 0.01 and absf(was_x - x) < 0.01:
		top = STANDS  # the light is back, the word still stands there
	if back:
		if was_x > LIGHT and x <= LIGHT and x > 0.0:
			_shuts()
		while next > 0 and plan[next - 1][0] > x:
			next -= 1
	elif x > top or top == 0.0 and x > 0.0:
		was_x = x
		top = x
		var soon := x + clampf(dt, 0.012, 0.07)  # the engine starts a placed sound only at its next physics step, one frame later
		while next < plan.size() and plan[next][0] <= soon:
			var e: Array = plan[next]
			if e[1] == "tear":
				_fade(["strain", "answer_4", "answer_5"], [])  # and then nothing, for a breath
			elif e[1] == "word_spoken":
				_fade(["word_writes"], [])  # the palm takes it along
			play(e[1], e[2], e[3], soon - e[0])
			next += 1
	turn += 1
	var i := turn % 3
	for v in voices:
		i += 1
		if v.on:
			if i % 3 == 0 or v.at == "<":  # every third frame is enough to move it
				v.on = v.p.playing
				_place(v, x if not back else maxf(x, v.from))
			if v.gain != v.to:
				v.gain = move_toward(v.gain, v.to, dt * 7.0)
				v.p.volume_db = v.db + linear_to_db(maxf(v.gain, 0.001))
				if v.gain == 0.0:
					v.p.stop()
	_flow(dt, x)
	_waits(dt, x)
	_own(dt, x, s)
	was_x = x
	was_s = s


func _shuts() -> void:  # the light is home, the stone closes over it
	if top > LIGHT + 0.6:
		play("shuts", "stone", lerpf(-9.0, -3.0, smoothstep(0.6, 5.0, top - LIGHT)))


func _lets_go(from: float, to: float) -> void:
	var t := from - LIGHT
	var stays: Array = ["word_cuts", "word_sets"] if from > STANDS and t < 0.0 else []  # the second click was only touched: the word is still there
	_fade([], ["heart_1", "heart_2", "sinks", "comes_out"] + stays)
	if from >= STRIKES and t < 0.0 and to < STANDS - 0.02:
		play("word_leaves", "stone", -1.0)
	elif t < 0.25:
		play(
			"lets_go",
			"hands",
			(
				lerpf(-14.0, -3.0, smoothstep(0.2, 2.6, from))
				- 8.0 * smoothstep(STANDS, STANDS + 0.05, from) * (1.0 - smoothstep(0.0, 0.25, t))
			)
		)
	else:
		play("goes_back", "hands" if t > 3.9 - SKIPS * planned else "stone", lerpf(-10.0, -2.0, smoothstep(0.3, 6.0, t)))


func _flow(dt: float, x: float) -> void:  # what does not stop: the body, the voice, the stream
	var y := x - clampf(x - SPEAKS, 0.0, LIGHT - SPEAKS) + (SKIPS * planned if x > LIGHT else 0.0)
	var hush := false
	for h in HUSHES:
		hush = hush or y > h.x and y < h.y
	var there := smoothstep(9.0, 12.6, y)  # from the stone to the hands
	var on := x > 0.0
	if not on and quiet:
		return
	var i := -1
	quiet = not on
	for file: String in lines:
		i += 1
		var mine := turn % 5 == i
		if mine or hush or not on:
			goal[file] = (_read(lines[file], y) * (0.6 if back else 1.0)) if on else 0.0
		var p: AudioStreamPlayer3D = loops[file]
		if level[file] != goal[file]:
			_loop(file, goal[file], dt * (14.0 if hush else 2.5))
		quiet = quiet and not p.playing
		if mine and p.playing:
			var k := there * (1.0 if file == "stream_near" else (0.8 if file == "stream_far" else 0.55))  # the voice stays in the space between them
			_move(p, _stone.lerp(_hands, k))
			p.unit_size = REACH.stone * pow(REACH.hands / REACH.stone, k)
			if file == "stream_near" or file == "stream_far":
				p.pitch_scale = move_toward(p.pitch_scale, 0.75 if back else lerpf(0.88, 1.12, smoothstep(7.7, 14.6, y)), dt * 7.5)


func _waits(dt: float, x: float) -> void:  # the word while it stands still: a closed throat in the hands, then the sleep of the stone. It breathes with the light
	clock_here = clock if clock >= 0.0 else clock_here + dt
	for i in 2:  # the hand of the clock may jump when a friend's game sets it: the breath does not
		breath[i] = move_toward(breath[i], sin(TAU * BREATH * (clock_here - 0.5 * i)), dt * 2.5)
	for file: String in word_lines:
		var much := _read(word_lines[file], x)
		if level[file] == 0.0 and much == 0.0:
			continue
		var p: AudioStreamPlayer3D = loops[file]
		_move(p, _hands if file == "word_waits" else _stone)
		_loop(file, much, dt * (10.0 if much < level[file] and x > was_x else 2.2))
		if p.playing and file != "word_waits":
			p.volume_db = linear_to_db(level[file]) + LOUD[file] + 2.5 * breath[0 if file == "word_rests" else 1]


func _own(dt: float, x: float, s: float) -> void:  # sinking in: s runs from OWN to 0, the heart beats 1.4 and 2.0 s after they let go
	if s < was_s and was_s - s < 1.0:
		if way != -1:
			way = -1
			_fade(["comes_out"], [])
			if s > 1.05:
				play("sinks", "hands", -8.0, OWN - s)
		if was_s > OWN - 1.4 + LEAD and s <= OWN - 1.4 + LEAD:
			play("heart_1", "hands", -7.0)
		if was_s > OWN - 2.0 + LEAD and s <= OWN - 2.0 + LEAD:
			play("heart_2", "hands", -10.0)
	elif s > was_s and s - was_s < 1.0:
		if way != 1:
			way = 1
			_fade(["sinks"], [])
			if s < 0.7:
				play("heart_1", "hands", -8.0)
			if s < 1.9:
				play("comes_out", "hands", -4.0, maxf(s - 0.65, 0.0) / 1.2)
	elif s == 0.0 or s - was_s >= 1.0:  # inside, or it was built just now
		way = 0
	var out := smoothstep(1.4, 2.2, s)
	if planned == 0 and x > 0.0:
		out = maxf(out, smoothstep(12.0, 13.4, x - LIGHT))
	elif x > 0.0:  # it holds its breath with everything else
		out *= 1.0 - smoothstep(9.2, 9.85, x - LIGHT) + smoothstep(10.8, 12.1, x - LIGHT)
	_loop("hum", out, dt * 2.5)
	if loops.hum.playing:
		_move(loops.hum, _hands)


func _loop(file: String, much: float, step: float) -> void:
	var p: AudioStreamPlayer3D = loops[file]
	var now := move_toward(level[file] as float, much, step)
	if now == level[file] and (now == 0.0 or p.playing):
		return
	level[file] = now
	if now > 0.001:
		p.volume_db = linear_to_db(now) + LOUD[file]
		if not p.playing:
			p.play(luck.randf_range(0.0, 5.0))
	elif p.playing:
		p.stop()
