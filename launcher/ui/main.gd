extends Control
# The launcher: play, and bring what is new if one wants to. It never updates by itself, and one can always play what one has.
# Tests and pictures: see ../README.md
const Updater := preload("res://ui/updater.gd")
const Plate := preload("res://ui/plate.gd")
const Corner := preload("res://ui/corner.gd")
const Sounds := preload("res://ui/sounds.gd")
const INK := Color(0.97, 0.95, 0.90)
const GOLD := Color(0.95, 0.83, 0.58)
const LEFT := 72.0
const SCENES := [  # picture, shift and zoom at the beginning and at the end, the color of its shade
	["dragon", Vector3(0.03, 0.02, 1.08), Vector3(0.0, 0.03, 1.15), Color("#17364a")],
	["red_far", Vector3(-0.11, -0.03, 1.30), Vector3(-0.09, -0.01, 1.22), Color("#3a1c27")],
	["start", Vector3(0.04, 0.02, 1.10), Vector3(0.06, 0.04, 1.17), Color("#1f3b41")],
]
const STAY := 16.0
const FADE := 2.5
var up: Updater
var sounds: Sounds
var before := ""
var args := {}
var font := FontFile.new()
var thin := FontFile.new()
var back: ColorRect
var mat := ShaderMaterial.new()
var art := []
var clock := 0.0
var shown := -1
var lean := Vector2.ZERO
var head: Label
var note: Label
var list := VBoxContainer.new()
var play: Plate
var offer: Plate
var dated: Label
var bar: Control
var filled := 0.0
var leaving := false


func _ready() -> void:
	get_tree().auto_accept_quit = false  # leave() ends it
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2):
		args[a[i].trim_prefix("--")] = a[i + 1]
	place_window()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	font.load_dynamic_font("res://ui/Barlow-Medium.ttf")
	thin.load_dynamic_font("res://ui/Barlow-Regular.ttf")
	sounds = Sounds.new()
	add_child(sounds)
	build()
	up = Updater.new()
	add_child(up)
	if args.has("from"):  # tests: a server on this computer instead of GitHub
		for k: String in up.bases:
			up.bases[k] = args.from + k + "/"
	up.changed.connect(show_state)
	if from_source():  # started out of the project, not out of the zip: there updates come with git
		up.home = ProjectSettings.globalize_path("res://")
		up.go("source")
	else:
		up.begin(args.get("home", ProjectSettings.globalize_path("res://")))
	if args.has("pics"):
		pictures()
	if args.has("leaves"):  # a test: closes by itself after so many seconds, the way "Play" does
		await get_tree().create_timer(float(args.leaves)).timeout
		sounds.tell("play")
		leave(0.6)


func place_window() -> void:  # two thirds of the screen, on every screen
	if DisplayServer.get_name() == "headless":
		return
	var w := get_window()
	var room := DisplayServer.screen_get_usable_rect(w.current_screen)
	var k := clampf(room.size.y * 0.70 / 720.0, 0.8, 3.0)
	if args.has("pics"):
		k = float(args.get("scale", "1.5"))
	w.size = Vector2i(roundi(1280 * k), roundi(720 * k))
	w.position = room.position + (room.size - w.size) / 2
	w.title = "Windhalos"
	var i := Image.load_from_file(ProjectSettings.globalize_path("res://ui/icon.png"))
	if i:
		DisplayServer.set_icon(i)


func label(text: String, size_: int, at: Vector2, color := INK, f: Font = font) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_color", color)
	l.position = at
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func picture(path: String) -> ImageTexture:
	var i := Image.load_from_file(ProjectSettings.globalize_path(path))
	i.generate_mipmaps()
	return ImageTexture.create_from_image(i)


func build() -> void:
	back = ColorRect.new()
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mat.shader = load("res://ui/backdrop.gdshader")
	back.material = mat
	back.gui_input.connect(
		func(e: InputEvent) -> void:  # the window has no frame: one takes hold of it anywhere on the picture
			if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
				get_window().start_drag()
	)
	add_child(back)
	for s: Array in SCENES:
		art.append(picture("res://ui/%s.jpg" % s[0]))
	var logo := TextureRect.new()
	logo.texture = picture("res://ui/logo.png")
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.position = Vector2(LEFT - 4, 62)
	logo.size = Vector2(380, 380.0 * logo.texture.get_height() / logo.texture.get_width())
	logo.modulate = INK
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(logo)
	head = label("", 30, Vector2(LEFT, 0))
	add_child(head)
	list.position = Vector2(LEFT, 0)
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.add_theme_constant_override("separation", 12)
	add_child(list)
	note = label("", 18, Vector2(LEFT, 0), Color(INK, 0.86), thin)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.size.x = 520
	add_child(note)
	bar = Control.new()
	bar.position = Vector2(LEFT, 540)
	bar.size = Vector2(520, 6)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.draw.connect(
		func() -> void:
			bar.draw_rect(Rect2(Vector2.ZERO, bar.size), Color(INK, 0.22))
			bar.draw_rect(Rect2(0, 0, bar.size.x * filled, bar.size.y), GOLD)
	)
	add_child(bar)
	play = Plate.new(font, "Play", true, Vector2(250, 72))
	play.position = Vector2(LEFT, 590)
	play.pressed.connect(start)
	add_child(play)
	offer = Plate.new(font, "Update", false, Vector2(246, 72))
	offer.position = Vector2(LEFT + 274, 590)
	offer.pressed.connect(second)
	add_child(offer)
	for b: Plate in [play, offer]:
		b.mouse_entered.connect(func() -> void: if not b.disabled: sounds.tell("hover"))
	offer.pressed.connect(sounds.tell.bind("click"))
	dated = label("", 18, Vector2(0, 0), Color(INK, 0.9), thin)
	dated.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	dated.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	dated.offset_left = -500
	dated.offset_right = -36
	dated.offset_top = -56
	dated.offset_bottom = -30
	dated.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(dated)
	var tone := Corner.new(false)
	tone.speaker = true
	tone.loud = sounds.on
	tone.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	tone.offset_left = -156
	tone.offset_right = -104
	tone.offset_top = 0
	tone.offset_bottom = 44
	tone.tooltip_text = "Sound"
	tone.pressed.connect(
		func() -> void:
			sounds.turn()
			tone.loud = sounds.on
	)
	add_child(tone)
	for i in 2:
		var c := Corner.new(i == 1)
		c.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		c.offset_left = -104 + i * 52
		c.offset_right = c.offset_left + 52
		c.offset_top = 0
		c.offset_bottom = 44
		c.pressed.connect(func() -> void: get_window().mode = Window.MODE_MINIMIZED if i == 0 else Window.MODE_WINDOWED)
		if i == 1:
			c.pressed.connect(leave)
		add_child(c)


# ---- what the words say
func day(t: float) -> String:
	if t <= 0:
		return ""
	var d := Time.get_datetime_dict_from_unix_time(int(t) + int(Time.get_time_zone_from_system().bias) * 60)
	var months := "January February March April May June July August September October November December".split(" ")
	return "%s %d, %d" % [months[d.month - 1], d.day, d.year]


func show_state() -> void:
	var s := up.state
	if s == "done" and before != "done":
		sounds.tell("done")
	before = s
	var can_play: bool = FileAccess.file_exists(game_folder() + "/project.godot")
	var lines := []
	play.disabled = s == "placing" or not can_play
	offer.visible = s in ["ready", "loading", "fault", "offline"]
	offer.small = ""
	bar.visible = s in ["loading", "placing"]
	note.text = ""
	match s:
		"looking":
			head.text = "Looking for news"
		"source":
			head.text = ""  # the button says it
		"offline":
			head.text = ""
			note.text = "GitHub does not answer, so nobody knows whether there is something new. You can play what you have."
			offer.text = "Look again"
		"current":
			head.text = "You have the newest version"
			lines = up.latest.get("news", []).slice(0, 2)
		"ready":
			head.text = "There is something new"
			lines = up.news().slice(0, 3)
			offer.text = "Update"
			offer.small = Updater.size(up.total)
			if not can_play:
				note.text = "Parts of the game are missing. The update brings them back."
			elif not up.meets_others():
				note.text = "You can go on without it. Only friends who have updated cannot meet you until you do too."
		"loading":
			head.text = "Bringing the update"
			offer.text = "Stop"
		"placing":
			head.text = "Almost there"
			note.text = "Please leave this window open for a moment."
		"done":
			head.text = "Updated"
			lines = up.latest.get("news", []).slice(0, 2)
		"fault":
			head.text = "The update did not work"
			note.text = up.fault
			offer.text = "Try again"
	dated.text = "Your version: " + day(up.have.get("time", 0)) if up.have.get("time", 0) else ""
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	for n: Dictionary in lines:
		var l := label(str(n.title).left(140), 21, Vector2.ZERO, Color(INK, 0.95), thin)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.max_lines_visible = 2
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.custom_minimum_size.x = 520
		list.add_child(l)
	if s == "loading":
		tell_progress()
	arrange.call_deferred()


func arrange() -> void:  # everything stands on the buttons, from below upward
	var y := 562.0
	if bar.visible:
		y -= 22.0
		bar.position.y = y
		y -= 16.0
	if note.text != "":
		note.size = Vector2(520, 0)
		y -= note.get_minimum_size().y
		note.position.y = y
		y -= 16.0
	if list.get_child_count() > 0:
		list.reset_size()
		y -= list.get_combined_minimum_size().y
		list.position.y = y
		y -= 16.0
	head.position.y = y - head.get_minimum_size().y


func tell_progress() -> void:
	var left := maxf(up.total - up.arrived_bytes(), 0.0)
	var t := "%s of %s" % [Updater.size(up.arrived_bytes()), Updater.size(up.total)]
	if up.speed > 1000.0:
		var s := left / up.speed
		t += "      %.1f MB per second" % (up.speed / 1e6)
		t += "      about %d min left" % ceili(s / 60.0) if s > 90 else "      less than two minutes left"
	note.text = t


# ---- what the buttons do
func second() -> void:
	match up.state:
		"ready":
			up.update()
		"fault":
			if up.latest.is_empty():
				up.look()
			else:
				up.update()
		"loading":
			up.stop()
		"offline":
			up.look()


func from_source() -> bool:
	var here := ProjectSettings.globalize_path("res://")
	return not args.has("home") and not DirAccess.dir_exists_absolute(here + "game") and FileAccess.file_exists(here + "../game/project.godot")


func game_folder() -> String:
	if from_source():
		return ProjectSettings.globalize_path("res://").path_join("../game").simplify_path()
	return args.get("home", ProjectSettings.globalize_path("res://")).trim_suffix("/") + "/game"


func start() -> void:
	if leaving:
		return
	up.stop()
	var program: String = up.home + "Windhalos.exe"
	if OS.get_name() != "Windows" or not FileAccess.file_exists(program):
		program = OS.get_executable_path()
	OS.unset_environment("DRI_PRIME")  # Linux: the small card is enough for this window, but not for the game (show_launcher in play.py)
	if OS.create_process(program, ["--path", game_folder()]) < 0:
		head.text = "The game did not start"
		note.text = "Please try once more. If it stays like this, unzip the game again."
		arrange()
		return
	sounds.tell("play")
	leave(0.6)


func leave(wait := 0.0) -> void:
	if up.state == "placing":  # a few seconds; closing now would only put it off
		return
	if leaving:
		return
	leaving = true
	up.stop()
	sounds.end(0.18 + wait * 2.0)
	var t := create_tween()
	t.tween_property(self, "modulate", Color(0, 0, 0), 0.18 + wait)
	t.tween_callback(func() -> void: get_window().mode = Window.MODE_MINIMIZED)  # the engine cannot hide its main window
	t.tween_interval(maxf(sounds.rest("play") - 0.18 - wait, 0.02))  # the gate rings on while the game begins
	t.tween_callback(sounds.stop)
	t.tween_interval(0.15)  # what still sounds when the engine stops is never given back
	t.tween_callback(get_tree().quit)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and up:
		leave()


# ---- the picture behind it
func _process(dt: float) -> void:
	clock += dt
	var turn := int(clock / STAY)
	var into := fmod(clock, STAY)
	var i := turn % SCENES.size()
	var j := (i + 1) % SCENES.size()
	if turn != shown:
		shown = turn
		mat.set_shader_parameter("one", art[i])
		mat.set_shader_parameter("two", art[j])
	var mouse := (get_local_mouse_position() / size - Vector2(0.5, 0.5)).clamp(Vector2(-0.5, -0.5), Vector2(0.5, 0.5))
	lean = lean.lerp(mouse * 0.012, 1.0 - exp(-3.0 * dt))
	var blend := smoothstep(STAY - FADE, STAY, into)
	mat.set_shader_parameter("blend", blend)
	# each picture begins to move while it fades in, so that nothing starts with a jerk
	mat.set_shader_parameter("view_one", at(i, (into + FADE) / (STAY + FADE)))
	mat.set_shader_parameter("view_two", at(j, maxf(into - STAY + FADE, 0.0) / (STAY + FADE)))
	var c: Color = SCENES[i][3].lerp(SCENES[j][3], blend)
	mat.set_shader_parameter("shade", Vector3(c.r, c.g, c.b))
	if up and bar.visible:
		var want := 1.0 if up.state == "placing" else up.part()
		filled = lerpf(filled, want, 1.0 - exp(-6.0 * dt))
		bar.queue_redraw()
		if up.state == "loading":
			tell_progress()
	else:
		filled = 0.0


func at(i: int, t: float) -> Vector4:
	var v: Vector3 = SCENES[i][1].lerp(SCENES[i][2], t)
	return Vector4(v.x + lean.x, v.y + lean.y, v.z, 0)


# ---- pictures of every state, for whoever changes something here: --pics DIR
func pictures() -> void:
	await get_tree().create_timer(1.0).timeout
	up.changed.disconnect(show_state)
	var now := int(Time.get_unix_time_from_system())
	var titles := [
		"Ven Tur, the dragon: he crosses the sky now and then, and lets only those ride who smell of a God Shard",
		"A town 350 m from the start, and the void storage",
		"Health: the God Shard in the chest"
	]
	up.have = {"time": now - 400000, "protocol": 116, "files": {}}
	up.latest = {"time": now, "protocol": 117, "files": {}, "news": []}
	for k in 3:
		up.latest.news.append({"time": now - k * 80000, "title": titles[k]})
	up.total = 184_000_000
	for k: Array in [["ready", 0], ["loading", 1], ["current", 2], ["fault", 0], ["done", 1], ["offline", 2], ["looking", 0]]:
		up.set_process(false)
		up.got = 71_000_000 if k[0] == "loading" else 0
		up.speed = 6_400_000.0
		up.fault = "The connection was lost. Your game is unchanged, and what has arrived is kept."
		up.state = k[0]
		clock = k[1] * STAY + 5.0
		show_state()
		await get_tree().create_timer(0.9).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args.pics + "/" + k[0] + ".png")
	get_tree().quit()
