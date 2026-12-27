extends Node
# What the launcher sounds like: wind through old stone, a pebble, a tap, a gate, a bowl. One family, all quiet.
# It is silent while the window is not in front, and for good when the player says so.
const KEEP := "user://launcher.json"
const DB := {"hover": -27.0, "click": -17.0, "play": -9.0, "done": -13.0}
const WIND := -21.0
var on := true
var wind := AudioStreamPlayer.new()
var players := {}
var fade: Tween
var last_hover := 0
var front := true
var ended := false


func _ready() -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(KEEP)) if FileAccess.file_exists(KEEP) else null
	if d is Dictionary:
		on = d.get("sound", true)
	for n: String in DB:
		var p := AudioStreamPlayer.new()
		p.stream = AudioStreamWAV.load_from_file("res://ui/sound/%s.wav" % n)
		p.volume_db = DB[n]
		add_child(p)
		players[n] = p
	var s := AudioStreamOggVorbis.load_from_file("res://ui/sound/wind.ogg")
	s.loop = true
	wind.stream = s
	wind.volume_linear = 0.0
	add_child(wind)
	blow(2.5)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		front = what == NOTIFICATION_APPLICATION_FOCUS_IN
		if wind.is_inside_tree():
			blow(0.6)


func blow(seconds: float) -> void:  # the wind rises or falls to where it belongs now
	var want := db_to_linear(WIND) if on and front and not ended else 0.0
	if want > 0.0 and not wind.playing:
		wind.play()
	if fade:
		fade.kill()
	fade = create_tween()
	fade.tween_property(wind, "volume_linear", want, seconds)
	if want == 0.0:
		fade.tween_callback(wind.stop)


func tell(n: String) -> void:
	if not on or not front:
		return
	if n == "hover":
		if Time.get_ticks_msec() - last_hover < 120:
			return
		last_hover = Time.get_ticks_msec()
	players[n].play()


func turn() -> void:
	on = not on
	var f := FileAccess.open(KEEP, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"sound": on}))
	if not on:
		for n: String in players:
			players[n].stop()
	blow(0.4)
	tell("click")


func end(seconds: float) -> void:
	ended = true
	blow(seconds)


func stop() -> void:
	if fade:
		fade.kill()
	for p: AudioStreamPlayer in players.values() + [wind]:
		p.stop()


func rest(n: String) -> float:  # how many seconds it still sounds
	var p: AudioStreamPlayer = players[n]
	return p.stream.get_length() - p.get_playback_position() if p.playing else 0.0
