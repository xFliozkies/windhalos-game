extends Node3D
## The sound of the ritual and of the player's own God Shard. It follows the same two numbers as the light (effect-ritual-light): t, seconds of the ritual,
## and s, how far the own God Shard is out. So it is right when somebody lets go halfway, presses again, or comes late.
##   var sound := RitualSound.new(); add_child(sound)
##   sound.follow(dt, t, s, holds, stone, hands)     every frame; stone, hands: places in the world. holds: how many shards the own God Shard is made of
const SKIPS := 1.3  # a further shard: the same moments come so much earlier (RitualLight.SKIPS)
const OWN := 2.3
const SHARDS := 10
const REACH := {"stone": 5.0, "hands": 0.6}  # metres at which a sound has its full loudness: the engine never plays it louder than max_db, however close it is
# second (as in the first ritual), file, at the stone or between the hands, dB
const FIRST := [
	[0.02, "breath_in", "stone", -4.0],
	[1.15, "splinter", "stone", 0.0],
	[3.9, "arrives", "hands", -4.0],
	[4.0, "beat", "stone", -1.0],
	[11.2, "one", "hands", -1.0]
]
const FURTHER := [  # these in seconds of the further ritual itself
	[1.85, "beat", "hands", -4.0],
	[2.25, "beat", "stone", -1.0],
	[2.65, "beat", "hands", -2.0],
	[3.6, "seams", "hands", -3.0],
	[9.90, "petal_1", "hands", -10.0],
	[9.93, "petal_2", "hands", -9.5],
	[9.98, "petal_3", "hands", -9.0],
	[10.03, "petal_4", "hands", -8.5],
	[10.09, "petal_5", "hands", -8.0],
	[10.15, "petal_6", "hands", -7.5],
	[9.90, "one", "hands", -1.0]
]
static var _files := {}
var here := ""
var plan := []
var planned := -1
var voices: Array[AudioStreamPlayer3D] = []
var where := {}
var shoal: AudioStreamPlayer3D
var hum: AudioStreamPlayer3D
var was_t := 0.0
var was_s := 0.0
var back := false
var last := 0
var luck := RandomNumberGenerator.new()


## Reads the files; may run beside the game while the world loads
static func prepare(folder: String) -> void:
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".wav") and not _files.has(file.get_basename()):
			var w := AudioStreamWAV.load_from_file(folder.path_join(file))
			if file.get_basename() in ["shoal", "hum"]:
				var raw := w.data
				w.loop_mode = AudioStreamWAV.LOOP_FORWARD
				w.loop_end = raw.size() / 2
				raw.append_array(raw.slice(0, 64))  # the engine reads a little past the end when a loop turns
				w.data = raw
			_files[file.get_basename()] = w


func _init(folder := "") -> void:
	here = folder if folder != "" else "res://sound/ritual"


func _ready() -> void:
	prepare(here)
	for i in 14:
		voices.append(_voice())
	shoal = _voice()
	shoal.stream = _files.shoal
	hum = _voice()
	hum.stream = _files.hum
	hum.unit_size = REACH.hands
	hum.max_distance = 14.0


func _voice() -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.unit_size = 5.0
	p.max_db = 0.0
	p.max_distance = 70.0
	p.attenuation_filter_db = -8.0
	p.panning_strength = 0.6
	p.bus = &"Sounds" if AudioServer.get_bus_index(&"Sounds") >= 0 else &"Master"
	add_child(p)
	return p


func play(file: String, at: String, db: float, pitch := 1.0) -> void:
	var free_ := voices[0]
	for v in voices:
		if not v.playing:
			free_ = v
			break
		if v.get_playback_position() > free_.get_playback_position():  # all are busy: the one that has rung longest
			free_ = v
	free_.stream = _files[file]
	free_.volume_db = db
	free_.pitch_scale = pitch
	where[free_] = at
	free_.unit_size = REACH[at]
	free_.global_position = _places[at]
	free_.play()


var _places := {"stone": Vector3.ZERO, "hands": Vector3.ZERO}


func _plan(holds: int) -> void:  # the moments of this ritual, and when each shard of light clicks into its place: uneven, closer and closer
	planned = mini(holds, 1)
	plan = (FURTHER if planned else FIRST).duplicate()
	luck.seed = 5
	var many := 24 if planned else 36
	var time := 8.0 - (SKIPS if planned else 0.0)
	var long := 3.05
	var k := 0
	for i in many:
		k = (k + luck.randi_range(1, SHARDS - 1)) % SHARDS  # never the same one twice in a row
		var part := pow((i + luck.randf_range(-0.45, 0.45)) / float(many), 0.75)
		plan.append(
			[
				time + long * clampf(part, 0.0, 1.0),
				"shard_%d" % (k + 1),
				"hands",
				lerpf(-17.0, -10.0, part if part > 0.0 else 0.0) + luck.randf_range(-2.5, 1.5)
			]
		)


func follow(dt: float, t: float, s: float, holds: int, stone: Vector3, hands: Vector3) -> void:
	t = maxf(t - 3.6, 0.0)
	_places.stone = stone
	_places.hands = hands
	if planned != mini(holds, 1) and t > 0.0:
		_plan(holds)
	for v in voices:
		if v.playing:
			v.global_position = _places[where[v]]
	# ---- the ritual
	if t > was_t:
		back = false
		for e: Array in plan:
			if was_t < e[0] and e[0] <= t:
				play(e[1], e[2], e[3])
	elif t < was_t and t > 0.0 and not back:  # they have let go too early
		back = true
		for v in voices:
			if v.playing and v.stream in [_files.breath_in, _files.one, _files.seams]:
				v.stop()
		if t > 1.15 - SKIPS * planned:
			play("goes_back", "hands" if t > 6.0 else "stone", -4.0 if t > 4.0 else -10.0)
	elif t == 0.0:
		back = false
	var u := t + SKIPS * planned
	var flows := smoothstep(4.1, 6.4, u) * (1.0 - smoothstep(10.2, 11.4, u)) if t > 0.0 else 0.0
	_loop(shoal, flows * (0.6 if back else 1.0), -1.5, dt)
	if shoal.playing:
		shoal.unit_size = lerpf(REACH.stone, REACH.hands, smoothstep(5.6, 9.0, u))
		shoal.global_position = stone.lerp(hands, smoothstep(5.6, 9.0, u))
		shoal.pitch_scale = move_toward(shoal.pitch_scale, 0.8 if back else lerpf(0.94, 1.06, smoothstep(4.1, 11.0, u)), dt * 1.5)
	# ---- the own God Shard. Sinking in: s runs from OWN to 0, the heart beats 1.4 and 2.0 s after they let go
	var ended := was_t > 0.0 and t == 0.0 and s > OWN - 0.1
	if s < was_s or ended:
		if (was_s >= OWN or ended) and s > 0.5:
			play("sinks", "hands", -3.0)
		for beat: Array in [[OWN - 1.4, 0.0], [OWN - 2.0, -5.0]]:
			if was_s > beat[0] and beat[0] >= s:
				play("heart", "hands", beat[1])
	elif s > was_s:
		if was_s <= 0.6 and s < 1.2:
			play("heart", "hands", -4.0)
			play("comes_out", "hands", -4.0)
	var out := smoothstep(1.4, 2.2, s)
	if t > 0.0 and not planned:
		out = maxf(out, smoothstep(11.6, 13.2, t))
	_loop(hum, out, -2.0, dt)
	if hum.playing:
		hum.global_position = hands
	was_t = t
	was_s = s


func _loop(p: AudioStreamPlayer3D, much: float, db: float, dt: float) -> void:
	var now := db_to_linear(p.volume_db - db) if p.playing else 0.0
	now = move_toward(now, much, dt * 2.5)
	if now > 0.001:
		p.volume_db = linear_to_db(now) + db
		if not p.playing:
			p.play(luck.randf_range(0.0, 5.0))
	elif p.playing:
		p.stop()
