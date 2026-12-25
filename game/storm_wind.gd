extends Node3D
# THE SOUND OF THE TURNING STORM over the red land. main.gd adds it behind sounds.gd. The files are made by tools/storm_wind.py.
# Three layers: "bed", the whole wheel from afar; "arm", the thick arm of cloud that passes overhead; "shaft", the roar that circles in the opening over the God Shard.
# Where the arms are is asked with the formula of the sky (arm() in shaders/sky.gdshader) and main.time, so one hears what one sees, and all players hear the same.
# Everything counts from where one sees the heart (storm.heart + storm.shift): the step through the crack changes nothing.
const FILES := ["storm_bed", "storm_arm", "storm_shaft"]
const PITCH := 0.42  # these three: the same numbers as in the shader
const ARMS := 3.0
const TURNS := 0.030
const RIM := 185.0  # radius of the shaft, metres
const ROUND := 0.30  # the roar goes round in 21 s, faster than the cloud and the same way
const SKY := 3  # directions in the sky in which one listens for an arm
# metres to the heart: loudness in dB. The files are equally loud (-30 LUFS), so these numbers are the mix. The thunder must stay well over them
var mix := {
	"bed": [[0, -7.0], [400, -5.5], [700, -7.0], [1100, -9.5], [2000, -14.0]],
	"arm": [[0, -7.0], [150, -4.0], [400, -1.5], [700, -1.5], [1100, -4.5], [2000, -13.0]],
	"shaft": [[0, 5.5], [60, 5.0], [200, -0.5], [420, -8.5], [700, -15.5], [1100, -23.0], [2000, -42.0]],
}
var clear := [[0, 5000.0], [100, 4000.0], [400, 2100.0], [700, 1700.0], [1100, 1200.0], [2000, 650.0]]  # and up to which tone one hears it, Hz

var main: Node3D
var cam: Camera3D
var loader := Thread.new()
var streams := {}
var bus := -1
var dull := AudioEffectLowPassFilter.new()
var bed: AudioStreamPlayer
var sky: Array[AudioStreamPlayer3D] = []
var rim: Array[AudioStreamPlayer3D] = []
var over := [0.0, 0.0, 0.0, 0.0]  # how thick the arm is in each direction, 0 to 1; the last one: straight overhead
var part := 0.0  # how much of all this there is: 0 in the highland
var rock := 0.0  # 1: in the crack
var calm := 0.0  # 1: a ritual is going on
var turn := 0
var level := {"bed": -80.0, "arm": -80.0, "shaft": -80.0, "all": -80.0}  # what plays now, dB, for the tests


func _init(m: Node3D) -> void:
	main = m


func _ready() -> void:
	cam = main.walker.cam
	process_priority = 6  # after the walker has moved the ear and main has changed the space
	bus = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus, "Storm")
	AudioServer.set_bus_send(bus, "Sounds")
	dull.db = AudioEffectFilter.FILTER_12DB
	AudioServer.add_bus_effect(bus, dull)
	AudioServer.set_bus_volume_db(bus, -80.0)
	loader.start(fetch)


func _exit_tree() -> void:
	if loader.is_started():
		loader.wait_to_finish()


func fetch() -> void:  # on a thread of its own
	for n: String in FILES:
		var s := AudioStreamWAV.load_from_file("res://sound/%s.wav" % n)
		if s == null:
			push_error("sound file missing: " + n)
			continue
		var b := s.data
		s.loop_end = b.size() / (4 if s.stereo else 2)
		b.append_array(b.slice(0, 64))  # the engine reads a little past the end when a loop turns
		s.data = b
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		streams[n] = s


func open() -> void:
	bed = AudioStreamPlayer.new()
	bed.bus = "Storm"
	bed.stream = streams.storm_bed
	add_child(bed)
	for i in SKY:  # one file three times, a third of its length apart and never in step: together they do not repeat
		sky.append(voice("storm_arm", [0.96, 1.0, 1.05][i]))
	for i in 2:
		rim.append(voice("storm_shaft", [1.0, 0.93][i]))


func voice(n: String, pitch: float) -> AudioStreamPlayer3D:  # it hangs on the camera: when the crack moves us two kilometres, it comes along
	var p := AudioStreamPlayer3D.new()
	p.bus = "Storm"
	p.stream = streams[n]
	p.pitch_scale = pitch
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	p.attenuation_filter_cutoff_hz = 20500.0
	p.panning_strength = 1.4
	p.max_db = 6.0
	p.area_mask = 0
	cam.add_child(p)
	return p


func _process(dt: float) -> void:
	if bed == null:
		if loader.is_started() and not loader.is_alive():
			loader.wait_to_finish()
			if streams.size() == FILES.size():
				open()
			else:
				set_process(false)
		return
	var ease_ := 1.0 - exp(-minf(dt, 0.1) / 0.4)
	part = lerpf(part, main.share, ease_)
	if main.share <= 0.0 and part < 0.004:  # the highland: nothing plays at all
		part = 0.0
		if bed.playing:
			hush()
		return
	follow(dt, ease_)


func hush() -> void:
	bed.stop()
	for p: AudioStreamPlayer3D in sky + rim:
		p.stop()
	AudioServer.set_bus_volume_db(bus, -80.0)
	for k: String in level:
		level[k] = -80.0


func follow(dt: float, ease_: float) -> void:
	var t: float = main.time
	var ear := cam.global_position
	var heart: Vector3 = main.storm.heart + main.storm.shift
	var to := heart - ear
	var d := to.length()
	var flat := Vector2(-to.x, -to.z)
	# 1. the bed breathes slowly, in a rhythm that does not come back
	level.bed = by(mix.bed, d) + 1.6 * sin(t * 0.231) + 1.2 * sin(t * 0.143 + 1.9)
	loop(bed, level.bed, 0.0)
	# 2. the arms: is there one overhead, and is there one on this side? One question each time, and the ear glides after it.
	# So an arm is heard first on the side from which it comes, then from everywhere, then on the side to which it goes
	turn = (turn + 1) % (SKY + 1)
	var up: float = maxf(to.y + main.storm.deck(flat.length()), 60.0)
	over[turn] = lerpf(
		over[turn], arm(flat + (way(turn) * up * 0.6 if turn < SKY else Vector2.ZERO), t), 1.0 - exp(-minf(dt, 0.1) * (SKY + 1) / 0.4)
	)
	var loudest: float = by(mix.arm, d)
	var sum := 0.0
	for i in SKY:
		var w := way(i)
		var db: float = loudest + linear_to_db(lerpf(0.16, 1.0, 0.6 * over[SKY] + 0.4 * over[i]))
		sum += db_to_linear(db) ** 2
		sky[i].position = cam.basis.inverse() * Vector3(w.x, 0.8, w.y).normalized() * 40.0
		loop(sky[i], db, i / float(SKY))
	level.arm = linear_to_db(sqrt(sum))
	# 3. the shaft: one roar goes round on its rim, a weaker one opposite. Whatever is on this side of it is louder
	sum = 0.0
	for i in 2:
		var a := -ROUND * t + PI * i
		var at := to + Vector3(cos(a) * RIM, main.storm.high + 100.0, sin(a) * RIM)
		var near := clampf((to.length() - (to + Vector3(cos(a), 0, sin(a)) * RIM).length()) / RIM, -1.0, 1.0)
		var db: float = by(mix.shaft, d) + 3.5 * near - 7.0 * i
		sum += db_to_linear(db) ** 2
		rim[i].position = cam.basis.inverse() * at.normalized() * 40.0
		loop(rim[i], db, 0.5 * i)
	level.shaft = linear_to_db(sqrt(sum))
	# all of it: brighter while the arm is overhead, muffled between the walls of the crack, and it leaves room for the ritual
	rock = lerpf(rock, between(ear), ease_)
	calm = lerpf(calm, 1.0 if main.ritual and main.ritual.t > 0.0 else 0.0, ease_)
	dull.cutoff_hz = by(clear, d) * lerpf(0.75, 1.2, over[SKY]) * lerpf(1.0, 0.4, rock)
	level.all = linear_to_db(maxf(part * part, 0.0001)) - 5.0 * rock - 6.0 * calm
	AudioServer.set_bus_volume_db(bus, level.all)


func loop(p: Node, db: float, from: float) -> void:
	p.volume_db = db
	if db < -40.0:  # nobody would hear it
		p.stop()
	elif not p.playing:
		p.play(from * p.stream.get_length())


func way(i: int) -> Vector2:
	return Vector2.from_angle(TAU * i / SKY)


func by(points: Array, d: float) -> float:
	for i in range(1, points.size()):
		if d < points[i][0]:
			return remap(d, points[i - 1][0], points[i][0], points[i - 1][1], points[i][1])
	return points[-1][1]


# arm() with the bend from bellies() in shaders/sky.gdshader: how thick the cloud is there, 0 to 1. q counts from the heart
func arm(q: Vector2, t: float) -> float:
	var x := q.angle() / TAU
	var y := log(q.length() + 90.0)
	var u := x + TURNS / TAU * t
	var v := y + 0.0036 * t
	main.read_wind()
	var bend: float = (main._wave(0, 128, u + v * PITCH / TAU, 2.0 * (v / (PITCH * TAU) - u), 0) - 0.5) * 4.2
	return smoothstep(0.0, 1.0, 0.5 + 0.5 * sin(ARMS * (y / PITCH - TAU * x - TURNS * t) + bend))


func between(p: Vector3) -> float:  # 1 where rock stands on both sides: in the crack, the same in both spaces
	var z: float = p.z if main.within(p) else p.z + main.IN.z - main.OUT.z
	z -= main.red.fog[1]
	if z > 90.0 or z < -60.0:
		return 0.0
	var side := absf(p.x - main.middle_at(p))
	return smoothstep(80.0, 50.0, z) * smoothstep(-50.0, -25.0, z) * smoothstep(20.0, 12.0, side) * smoothstep(40.0, 20.0, p.y)
