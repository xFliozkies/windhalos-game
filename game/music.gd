extends AudioStreamPlayer
# THE MUSIC of the loading picture and the main menu. menu.gd adds it and says when. The piece: tools/menu_music.py.
# While the land loads the main thread stands still for seconds. The sound runs on a thread of its own, so it goes on without a gap; only a fade needs pictures, that is why the start has none.
const FILE := "res://sound/menu.ogg"
const LOOP := 30.476190  # seconds: from the end it goes on here, where the same notes have just ended. tools/menu_music.py prints it
const BUS := "Music"
var fade: Tween


func _init() -> void:
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
	bus = BUS
	var s := AudioStreamOggVorbis.load_from_file(FILE)
	if s == null:
		push_error("music missing: " + FILE)
		return
	s.loop = true
	s.loop_offset = LOOP
	stream = s


func loudness(percent: float) -> void:  # what the player has chosen, 0 to 100
	var v := pow(percent / 100.0, 1.6)
	var i := AudioServer.get_bus_index(BUS)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(i, v <= 0.0001)


func rise() -> void:  # from the start; if it still sounds, it only comes back up
	if stream == null:
		return
	if fade:
		fade.kill()
	if not playing:
		volume_linear = 1.0
		play()
	elif volume_linear < 1.0:
		fade = create_tween()
		fade.tween_property(self, "volume_linear", 1.0, 1.5)


func sink() -> void:  # into the world: the land takes over
	if not playing:
		return
	if fade:
		fade.kill()
	fade = create_tween()
	fade.tween_property(self, "volume_linear", 0.0, 5.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.tween_callback(stop)
