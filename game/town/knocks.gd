extends Node3D
# THE SOUND OF DOORS, LIDS, SHUTTERS AND CURTAINS: an iron latch, wood that creaks a little while it turns, a dull shut. The files come from ../tools/town/sounds.py, nothing is recorded.
# Behind a wall it is quieter and dull. Plays through the bus "World", like the steps (sounds.gd).
const DIR := "res://town/sound/"
const TAKES := {"latch": 3, "creak": 3, "shut": 3, "small_creak": 3, "small_shut": 3, "lid_creak": 3, "lid_shut": 3, "rings": 3}
const SOUNDS := {  # kind of leaf: [first, while it turns, when it is shut, pitch, loudness in dB]
	"door": ["latch", "creak", "shut", 1.0, 0.0],
	"cupboard": ["", "small_creak", "small_shut", 1.0, -4.0],
	"lid": ["", "lid_creak", "lid_shut", 1.0, -3.0],
	"shutter": ["", "small_creak", "small_shut", 0.80, -1.0],
	"casement": ["", "small_creak", "small_shut", 1.12, -4.0],
	"curtain": ["", "rings", "", 1.0, -5.0]
}
const FAR := 45.0  # metres
var main: Node3D
var streams := {}
var last := {}
var rng := RandomNumberGenerator.new()
var voices: Array[AudioStreamPlayer3D] = []
var next := 0
var log_: Array[String] = []  # what was played, for the test


func _init(m: Node3D) -> void:
	main = m


func _ready() -> void:
	rng.randomize()
	for k: String in TAKES:
		for i: int in TAKES[k]:
			var n := "%s_%d" % [k, i + 1]
			streams[n] = AudioStreamWAV.load_from_file(DIR + n + ".wav")
			if streams[n] == null:
				push_error("sound file missing: " + n)
	for i in 8:
		var p := AudioStreamPlayer3D.new()
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED  # worked out here, like in sounds.gd
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		p.area_mask = 0
		add_child(p)
		voices.append(p)


func begins(d: Dictionary, _to: float) -> void:
	var s: Array = SOUNDS[d.kind]
	stop(d)
	if s[0] != "" and d.share == 0.0:
		play(d, s[0], s[3], s[4])
	d.voice = play(d, s[1], s[3], s[4] - 3.0)


func turns(d: Dictionary) -> void:
	if d.get("held", false):  # it goes on after somebody has stepped aside
		d.held = false
		d.voice = play(d, SOUNDS[d.kind][1], SOUNDS[d.kind][3], SOUNDS[d.kind][4] - 5.0)


func waits(d: Dictionary) -> void:
	if not d.get("held", false):
		d.held = true
		stop(d)


func ends(d: Dictionary) -> void:
	stop(d)
	if d.share == 0.0 and SOUNDS[d.kind][2] != "":
		play(d, SOUNDS[d.kind][2], SOUNDS[d.kind][3], SOUNDS[d.kind][4])


func stop(d: Dictionary) -> void:  # the creak dies away with the turning
	var v: Variant = d.get("voice")
	if v != null and v[0].get_meta("turn", 0) == v[1]:
		v[0].set_meta("fades", true)
	d.voice = null


func tick(dt: float) -> void:
	for p in voices:
		if p.get_meta("fades", false):
			p.volume_db -= dt * 220.0
			if p.volume_db < -60.0 or not p.playing:
				p.stop()
				p.set_meta("fades", false)


func play(d: Dictionary, what: String, pitch: float, db: float) -> Variant:
	var at: Vector3 = d.at * (d.box as AABB).get_center()
	log_.append(d.kind + " " + what)
	if main.walker == null or not main.walker.is_inside_tree():
		return null
	var ear: Vector3 = main.walker.cam.global_position
	var far := ear.distance_to(at)
	if far > FAR:
		return null
	var i := rng.randi_range(1, TAKES[what])
	if i == last.get(what):  # never the same one twice in a row
		i = i % TAKES[what] + 1
	last[what] = i
	var behind := walled(ear, at, d.hinge)
	var p := voices[next]
	next = (next + 1) % voices.size()
	p.set_meta("fades", false)
	p.set_meta("turn", p.get_meta("turn", 0) + 1)
	p.bus = "World" if AudioServer.get_bus_index("World") >= 0 else "Master"
	p.stream = streams["%s_%d" % [what, i]]
	p.global_position = at
	p.volume_db = db + rng.randf_range(-1.5, 1.0) - 20.0 * log(maxf(far, 1.2) / 1.2) / log(10.0) * 0.85 - (11.0 if behind else 0.0)
	p.pitch_scale = pitch * rng.randf_range(0.94, 1.06)
	p.attenuation_filter_cutoff_hz = 800.0 if behind else 20500.0
	p.attenuation_filter_db = -24.0
	p.play()
	return [p, p.get_meta("turn")]


func walled(ear: Vector3, at: Vector3, hinge: Variant) -> bool:  # a wall or a floor stands between
	var q := PhysicsRayQueryParameters3D.create(ear, at, main.ROCK)
	q.exclude = [main.walker.get_rid()]
	var hit := main.walker.get_world_3d().direct_space_state.intersect_ray(q) as Dictionary
	return not hit.is_empty() and hit.collider != hinge and (hit.position as Vector3).distance_to(at) > 0.35
