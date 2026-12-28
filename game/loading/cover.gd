extends Control
# The loading picture. One arrives: wind in the dark, then the starting place comes out of the mist, near things first, and at the end the mist parts into the living world.
# Picture and sound follow one list of moments: see README.md. main.gd says with step() how far the loading is.
const INK := Color(0.97, 0.95, 0.90)
# where each step of the loading begins, as a part of the whole: measured (--loading 1 prints it)
const STEPS := {
	"ground": 0.03,
	"town": 0.07,
	"meadow": 0.12,
	"things": 0.125,
	"cliffs": 0.3,
	"stones": 0.302,
	"storm": 0.305,
	"village": 0.32,
	"flora": 0.33,
	"solids": 0.43,
	"walker": 0.74,
	"warm": 0.79
}
const MUSIC := 0.22  # so long the wind is alone
const WIND := -19.0
const GUST := -13.0
const LIFT := 2.6
var menu: CanvasLayer
var mat := ShaderMaterial.new()
var halo := ShaderMaterial.new()
var sky := ColorRect.new()
var name_: TextureRect
var words: Label
var wind := AudioStreamPlayer.new()
var gust := AudioStreamPlayer.new()
var share := 0.0  # what the player chose for the sound
var begun := Time.get_ticks_msec()
var last := begun
var shown := 0.0
var stage := 0.0
var ahead := 0.0
var whole := 15.0  # seconds: how long it took the last time
var parted := 0.0
var leaving := false
var gaps := []  # milliseconds between two pictures, for --loading 1
var drawn := 0
var pause := []  # milliseconds that each picture itself took
var marks := []
var shots := 0
var tape := AudioEffectCapture.new()
var heard := PackedVector2Array()


func _init(m: CanvasLayer) -> void:
	menu = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	whole = 30.0 if menu.first_time() else clampf(float(menu.kept.get("took", {}).get(menu.chip, 15.0)), 3.0, 120.0)
	share = pow(float(menu.kept.get("sound", 100)) / 100.0, 1.6)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat.shader = load("res://loading/cover.gdshader")
	for n: String in ["place", "far"]:
		var i := Image.load_from_file(ProjectSettings.globalize_path("res://loading/%s.webp" % ("start" if n == "place" else n)))
		if n == "place":
			i.generate_mipmaps()
		mat.set_shader_parameter(n, ImageTexture.create_from_image(i))
	sky.material = mat
	add_child(sky)
	name_ = menu.logo(620)
	halo.shader = load("res://loading/halo.gdshader")
	name_.material = halo
	add_child(name_)
	if menu.first_time():
		words = menu.label("Preparing the land for the first time. This takes a little longer.", 22, Vector2.ZERO, Color(INK, 0.8))
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(words)
	add_child(wind)
	add_child(gust)
	if not menu.testing:
		for a: Array in [[wind, "wind"], [gust, "gust"]]:
			a[0].stream = AudioStreamOggVorbis.load_from_file("res://sound/loading/%s.ogg" % a[1])
		wind.stream.loop = true
		wind.volume_linear = 0.0


func _ready() -> void:
	place()
	var into: String = menu.main.args.get("loading", "")
	if into.contains("/"):  # and the sound of it
		tape.buffer_length = 4.0
		AudioServer.add_bus_effect(0, tape)
		tree_exiting.connect(func() -> void: FileAccess.open(into + "/sound.f32", FileAccess.WRITE).store_buffer(heard.to_byte_array()))
	if wind.stream:
		wind.play()
	draw_now()


func place() -> void:  # the name in the middle, a little above it
	var room := size if size.x > 0.0 else get_viewport_rect().size
	name_.position = Vector2((room.x - name_.size.x) / 2.0, room.y * 0.40 - name_.size.y / 2.0)
	if words:
		words.size.x = room.x
		words.position = Vector2(0, room.y * 0.525)


func step(n: String) -> void:
	marks.append([n, Time.get_ticks_msec() - begun])
	stage = maxf(stage, STEPS[n])
	var later := STEPS.values().filter(func(v: float) -> bool: return v > stage)
	ahead = later.min() if not later.is_empty() else 1.0


func note_gap(where: String) -> void:  # --loading 1: which piece of work held up the picture
	if drawn == 0:
		drawn = begun * 1000
	var t := Time.get_ticks_usec()
	gaps.append([(t - drawn) / 1000.0, where])


func note_picture() -> void:
	var t := Time.get_ticks_usec()
	if not gaps.is_empty():
		pause.append((t - drawn) / 1000.0 - gaps[-1][0])
	drawn = t


func _process(_dt: float) -> void:
	var t := Time.get_ticks_msec()
	var into: String = menu.main.args.get("loading", "")
	if into.contains("/"):
		heard.append_array(tape.get_buffer(tape.get_frames_available()))
	if into.contains("/") and t - begun > shots * 400:  # --loading DIR: pictures of the whole course
		var i := get_viewport().get_texture().get_image()
		i.resize(960, 540, Image.INTERPOLATE_BILINEAR)
		i.save_jpg("%s/%02d-%04d.jpg" % [into, shots, t - begun], 0.92)
		shots += 1
	var dt := (t - last) / 1000.0
	last = t
	if not leaving:
		place()
		# goes on evenly between two steps, never past the next one
		var goal := maxf(stage, minf(shown + dt / whole * 1.15, ahead * 0.995))
		shown += (goal - shown) * (1.0 - exp(-dt * (2.2 if goal > shown + 0.02 else 30.0)))
		if wind.stream:
			wind.volume_linear = db_to_linear(WIND) * share * smoothstep(0.0, 1.8, (t - begun) / 1000.0)
		if menu.music and shown > MUSIC and not menu.music.playing:
			menu.music.rise()
	draw_now()


func draw_now() -> void:
	var c := (Time.get_ticks_msec() - begun) / 1000.0
	mat.set_shader_parameter("clock", c)
	mat.set_shader_parameter("shape", size.x / maxf(size.y, 1.0))
	mat.set_shader_parameter("sight", lerpf(lerpf(0.06, 0.52, clampf((shown - 0.08) / 0.92, 0.0, 1.0)), 1.0, smoothstep(0.0, 0.75, parted)))  # the far land stays in the mist until the gust
	mat.set_shader_parameter("dawn", smoothstep(0.03, 0.68, shown))
	mat.set_shader_parameter("parted", parted)
	halo.set_shader_parameter("done", shown)
	halo.set_shader_parameter("clock", c)


# the land is ready. home: the main menu comes, and the name goes to its place there
func part_(home: bool) -> void:
	leaving = true
	if not menu.testing:
		menu.kept.get_or_add("took", {})[menu.chip] = (Time.get_ticks_msec() - begun) / 1000.0
		menu.keep()
	var t := create_tween().set_parallel()
	t.tween_property(self, "shown", 1.0, 0.45).set_trans(Tween.TRANS_SINE)
	t.tween_property(self, "parted", 1.0, LIFT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).set_delay(0.25)
	if words:
		t.tween_property(words, "modulate:a", 0.0, 0.4)
	if home:
		var k := 400.0 / name_.size.x
		(
			t
			. tween_property(name_, "position", Vector2(112, 120), LIFT * 0.8)
			. set_trans(Tween.TRANS_CUBIC)
			. set_ease(Tween.EASE_IN_OUT)
			. set_delay(0.3)
		)
		t.tween_property(name_, "scale", Vector2(k, k), LIFT * 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT).set_delay(0.3)
		menu.emblem.visible = false
		t.tween_callback(arrive).set_delay(LIFT + 0.1)
	else:
		t.tween_property(name_, "modulate:a", 0.0, 0.8)
	if wind.stream:
		gust.volume_linear = db_to_linear(GUST) * share
		gust.play()
		t.tween_property(wind, "volume_linear", 0.0, LIFT + 1.0).set_trans(Tween.TRANS_SINE)
	t.chain().tween_interval(1.6)  # the gust runs out
	t.chain().tween_callback(queue_free)


func arrive() -> void:  # from here on the menu's own name stands there
	name_.visible = false
	menu.emblem.visible = true


func report() -> void:  # --loading 1
	var sum: float = pause.reduce(func(a: float, b: float) -> float: return a + b, 0.0)
	pause.sort()
	print("LOADING the pictures themselves: %.1f s, middle %.1f ms, longest %d ms" % [sum / 1000.0, pause[pause.size() / 2], pause[-1]])
	gaps.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print(
		(
			"LOADING %.1f s, %d pictures. The longest pieces of work between two of them:"
			% [(Time.get_ticks_msec() - begun) / 1000.0, gaps.size()]
		)
	)
	for g: Array in gaps.slice(0, 16):
		print("LOADING   %5d ms before %s" % g)
	for m: Array in marks:
		print("LOADING   %-8s %5d ms  %.2f" % [m[0], m[1], m[1] / float(Time.get_ticks_msec() - begun)])
