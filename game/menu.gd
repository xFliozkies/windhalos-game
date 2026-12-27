extends CanvasLayer
# The loading picture, the main menu, the menu in the world (Esc) and what the player has chosen. The world goes on behind the menu, so a change shows at once.
# Choices are kept in user://settings.json, the graphics for each graphics chip by itself: a laptop with two of them keeps two choices.
const LEVELS := [
	["low", "Low", "The same place with fewer blades of grass. For a strong graphics chip inside the processor."],
	["medium", "Medium", "For small or older graphics cards."],
	["high", "High", "The full picture, for graphics cards."]
]
const INK := Color(0.97, 0.95, 0.90)
const GOLD := Color(0.95, 0.83, 0.58)
const KEEP := "user://settings.json"
const Music := preload("res://music.gd")
var main: Node3D
var kept := {}
var music: Music  # null in the tests
var chip := RenderingServer.get_video_adapter_name()
var testing := false
var font := FontFile.new()
var thin := FontFile.new()
# typing: somebody writes a chat message
var cover: Control
var page: Control
var hint: Label
var rate: Label
var percent: Label
var levels := {}
var open := false
var since := 0.0
var bus := -1
var typing := false
var sheets := {}
var at_home := false
var fights_: Array[Button] = []  # whether players can hurt each other: when a world is opened, and later
var now := ""
var who: LineEdit
var to: LineEdit
var word: Label
var spot: Label
var copy: Button
var opened: Button
var found_: VBoxContainer
var near_: VBoxContainer
var state_: Label
var look_again := 0.0
var public_note := "Looking ..."
var public_list := []


func _init(m: Node3D) -> void:
	main = m
	layer = 50
	testing = (
		m.picturing
		or m.args.has("tour")
		or m.args.has("meet")
		or m.args.has("rite")
		or m.args.has("words")
		or m.args.has("devtest")
		or m.args.has("life")
		or m.args.has("hom")
		or m.args.has("quest-tour")
	)
	font.load_dynamic_font("res://assets/ui/Barlow-Medium.ttf")
	thin.load_dynamic_font("res://assets/ui/Barlow-Regular.ttf")
	if not testing and FileAccess.file_exists(KEEP):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(KEEP))
		if d is Dictionary:
			kept = d


func keep() -> void:
	if testing:
		return
	var f := FileAccess.open(KEEP, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(kept, " "))


# What makes it easier to see and to hear, asked from everywhere: "subtitles" (sounds are also written), "calm" (little motion), "large" (larger letters of the quest)
func wants(n: String) -> bool:
	return kept.get(n, n == "subtitles") == true


func level() -> String:  # the player's choice for this chip, or what suits it
	var l: String = kept.get("graphics", {}).get(chip, "")
	return (
		l
		if l in ["low", "medium", "high"]
		else "high" if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU else "low"
	)


const WORLD := "one"  # another word when there is much new to draw


# the graphics driver translates all shaders once, that takes a while
func first_time() -> bool:
	return not kept.get("drawn", {}).get(chip, []).has(WORLD)


func label(text: String, size: int, at: Vector2, color := INK, f: Font = font) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.position = at
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func full(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


func shade(a: Color, b: Color, to: Vector2) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, a)
	g.set_color(1, b)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 256
	t.height = 256
	t.fill_from = Vector2.ZERO
	t.fill_to = to
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func logo(width: float) -> TextureRect:
	var r := TextureRect.new()
	var i := Image.load_from_file(ProjectSettings.globalize_path("res://assets/ui/logo.png"))
	i.generate_mipmaps()
	r.texture = ImageTexture.create_from_image(i)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.size = Vector2(width, width * i.get_height() / i.get_width())
	r.modulate = INK
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


# ---- the loading picture: the sky of this place, the name, nothing else
func show_cover() -> void:
	fit()
	if not testing:
		music = Music.new()
		add_child(music)
		music.loudness(float(kept.get("music", 100)))
		music.rise()
	cover = full(Control.new())
	add_child(cover)
	cover.add_child(full(shade(Color("#5f94c9"), Color("#c3daea"), Vector2(0, 1))))
	var middle := CenterContainer.new()
	cover.add_child(full(middle))
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 34)
	middle.add_child(column)
	var l := logo(620)
	l.custom_minimum_size = l.size
	column.add_child(l)
	var t := label("Preparing the land for the first time. This takes a little longer." if first_time() else "Loading", 22, Vector2.ZERO)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(t)


func lift_cover() -> void:
	if cover == null:
		return
	var t := create_tween()
	t.tween_property(cover, "modulate:a", 0.0, 1.1).set_trans(Tween.TRANS_SINE)
	t.tween_callback(cover.queue_free)


# ---- the menu
func choice(text: String, size := 28) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", size)
	var none := StyleBoxEmpty.new()
	none.content_margin_top = 6
	none.content_margin_bottom = 8
	for s: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(s, none)
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", GOLD)
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_color_override("font_hover_pressed_color", GOLD)
	return b


func build() -> void:
	page = full(Control.new())
	page.visible = false
	page.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(page)
	if cover:
		move_child(cover, -1)
	var dark := shade(Color(0.07, 0.10, 0.13, 0.86), Color(0.07, 0.10, 0.13, 0.0), Vector2(1, 0))
	page.add_child(dark)
	dark.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	dark.offset_right = 1250
	var l := logo(400)
	l.position = Vector2(112, 120)
	page.add_child(l)
	for n: String in ["home", "host", "join", "world", "settings"]:
		sheets[n] = full(Control.new())
		sheets[n].mouse_filter = Control.MOUSE_FILTER_IGNORE
		sheets[n].visible = false
		page.add_child(sheets[n])
	home(sheets.home)
	hosting(sheets.host)
	joining(sheets.join)
	world(sheets.world)
	settings(sheets.settings)
	(
		page
		. add_child(
			label(
				"W A S D  walk      Shift  run      Space  jump      F  use      J  journal      Enter  chat      V  microphone      Tab  players      Hold T  time runs faster      F3  FPS",
				19,
				Vector2(120, 990),
				Color(INK, 0.62),
				thin
			)
		)
	)


func put(p: Control, text: String, y: float, does: Callable, size := 28, x := 120.0) -> Button:
	var b := choice(text, size)
	b.position = Vector2(x, y)
	b.pressed.connect(does)
	p.add_child(b)
	return b


func field(p: Control, at: Vector2, wide: float, empty: String, most: int) -> LineEdit:
	var e := LineEdit.new()
	preload("res://net/panel.gd").dress(e)
	e.position = at
	e.size = Vector2(wide, 46)
	e.placeholder_text = empty
	e.max_length = most
	p.add_child(e)
	return e


func folded(l: Label, wide: float) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size.x = wide
	return l


func player_name() -> String:
	return main.net.clean(who.text if who else str(kept.get("name", "")))


func home(p: Control) -> void:
	p.add_child(label("Your name", 22, Vector2(120, 366), Color(INK, 0.78)))
	who = field(p, Vector2(120, 400), 380, "Traveler", 20)
	who.text = str(kept.get("name", ""))
	who.text_changed.connect(func(t: String) -> void: kept.name = t)
	who.focus_exited.connect(keep)
	who.text_submitted.connect(func(_t: String) -> void: who.release_focus())
	put(p, "Play alone", 504, func() -> void: main.play())
	put(p, "Host a world", 564, show_sheet.bind("host"))
	put(p, "Join a world", 624, show_sheet.bind("join"))
	put(p, "Settings", 684, show_sheet.bind("settings"))
	put(p, "Leave the game", 760, func() -> void: get_tree().quit())
	word = folded(label("", 22, Vector2(120, 838), GOLD), 760)
	p.add_child(word)


func hosting(p: Control) -> void:
	p.add_child(label("Who may come into your world?", 28, Vector2(120, 372)))
	put(p, "Friends", 440, open_world.bind(false))
	p.add_child(
		folded(
			label("With the invite code that you give them, or from your own network.", 20, Vector2(120, 488), Color(INK, 0.78), thin), 700
		)
	)
	put(p, "Everybody", 546, open_world.bind(true))
	p.add_child(
		folded(
			label(
				"Your world also stands in the public list, under your name. Every player of Windhalos can find it and come in.",
				20,
				Vector2(120, 594),
				Color(INK, 0.78),
				thin
			),
			700
		)
	)
	harm(p, 676)
	put(p, "Back", 760, back)


func harm(p: Control, y: float) -> void:  # the host decides whether players can hurt each other
	var b := put(p, "", y, turn_harm)
	fights_.append(b)


func turn_harm() -> void:
	main.net.fights = not main.net.fights
	kept.fights = main.net.fights
	keep()
	fresh()


func joining(p: Control) -> void:
	p.add_child(label("Invite code or address", 22, Vector2(120, 366), Color(INK, 0.78)))
	to = field(p, Vector2(120, 400), 380, "XXXX-XXXX-XXXX", 45)
	to.text_submitted.connect(func(t: String) -> void: go_to(t))
	put(p, "Join", 398, func() -> void: go_to(to.text), 28, 530)
	state_ = folded(label("", 22, Vector2(120, 462), GOLD), 760)
	p.add_child(state_)
	p.add_child(label("Public worlds", 28, Vector2(120, 520)))
	var roll := ScrollContainer.new()
	roll.position = Vector2(120, 566)
	roll.size = Vector2(460, 300)
	roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(roll)
	found_ = VBoxContainer.new()
	found_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roll.add_child(found_)
	p.add_child(label("On your network", 28, Vector2(640, 520)))
	near_ = VBoxContainer.new()
	near_.position = Vector2(640, 566)
	near_.size.x = 420
	p.add_child(near_)
	put(p, "Back", 890, back)


func world(p: Control) -> void:
	put(p, "Continue", 366, close)
	spot = folded(label("", 22, Vector2(120, 436), Color(INK, 0.85)), 760)
	p.add_child(spot)
	copy = put(
		p,
		"Copy the invite code",
		500,
		func() -> void:
			DisplayServer.clipboard_set(dashed(main.net.code))
			copy.text = "Copied"
	)
	opened = put(p, "Let others in", 500, show_sheet.bind("host"))
	harm(p, 560)
	put(p, "Settings", 620, show_sheet.bind("settings"))
	put(
		p,
		"Back to the main menu",
		680,
		func() -> void:
			main.net.stop()
			show_home()
	)
	put(p, "Leave the game", 760, func() -> void: get_tree().quit())


func dashed(c: String) -> String:
	return "%s-%s-%s" % [c.left(4), c.substr(4, 4), c.right(4)]


func show_sheet(n: String) -> void:
	now = n
	for k: String in sheets:
		sheets[k].visible = k == n
	main.net.look_for_worlds(n == "join")
	look_again = 0.0
	if n == "join":
		state_.text = ""
		public_note = "Looking ..."
		public_list = []
		lists()
	fresh()


func back() -> void:
	if main.net.state == "joining":
		main.net.stop()
	show_sheet("home" if at_home else "world")


func open_world(for_all: bool) -> void:  # from the main menu it begins a new day; out of a world one walks alone it goes on
	main.net.my_name = player_name()
	main.net.fights = kept.get("fights", true)
	main.net.host(true, main.net.PORT, for_all)
	if at_home:
		main.play()
	else:
		show_sheet("world")


func go_to(where: String, port := 24877) -> void:
	state_.text = "Joining ..."
	main.net.look_for_worlds(false)
	main.net.my_name = player_name()
	main.net.join(where, port)


func lists() -> void:
	for part: Array in [
		[found_, public_list, public_note],
		[
			near_,
			main.net.worlds.keys().map(
				func(a: String) -> Dictionary: return {"code": a, "name": main.net.worlds[a].name, "players": main.net.worlds[a].players}
			),
			"No open world here."
		]
	]:
		for c: Node in part[0].get_children():
			part[0].remove_child(c)
			c.queue_free()
		for w: Dictionary in part[1]:
			var b := choice("%s      %d player%s" % [w.name, w.players, "" if w.players == 1 else "s"], 24)
			b.pressed.connect(go_to.bind(w.code))
			part[0].add_child(b)
		if part[1].is_empty():
			part[0].add_child(label(part[2], 20, Vector2.ZERO, Color(INK, 0.62), thin))


func fresh() -> void:  # what the pages say about the present world
	if page == null:
		return
	var n: Node = main.net
	copy.visible = n.state == "hosting" and n.code != ""
	opened.visible = n.state == "alone"
	for b in fights_:
		b.text = "Players can hurt each other:  %s" % ("yes" if n.fights else "no")
		b.visible = b.get_parent() != sheets.world or n.state == "hosting"
	if now != "world":
		copy.text = "Copy the invite code"
	spot.text = (
		"You are alone in this world."
		if n.state == "alone"
		else (
			"You are visiting the world of %s." % (n.players[1].name if n.players.has(1) else "another player")
			if n.state == "visiting"
			else (
				n.code_state
				if n.code == ""
				else (
					"Invite code:  %s%s"
					% [
						dashed(n.code),
						(
							"\n" + n.code_state
							if n.code_state != ""
							else "\nEverybody can find this world in the public list." if n.public else ""
						)
					]
				)
			)
		)
	)
	if now == "join":
		lists()


func settings(p: Control) -> void:
	var y := 372.0
	p.add_child(label("Graphics", 28, Vector2(120, y + 6)))
	var x := 300.0
	var group := ButtonGroup.new()
	for q: Array in LEVELS:
		var b := choice(q[1])
		b.flat = false
		b.toggle_mode = true
		b.button_group = group
		b.position = Vector2(x, y)
		var line := StyleBoxFlat.new()
		line.bg_color = Color.TRANSPARENT
		line.border_color = GOLD
		line.border_width_bottom = 2
		line.content_margin_top = 6
		line.content_margin_bottom = 6
		for s: String in ["pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(s, line)
		b.add_theme_color_override("font_color", Color(INK, 0.62))
		b.pressed.connect(choose.bind(q[0]))
		b.mouse_entered.connect(func() -> void: hint.text = q[2])
		b.mouse_exited.connect(tell)
		p.add_child(b)
		levels[q[0]] = b
		x += b.get_minimum_size().x + 38
	hint = label("", 19, Vector2(300, y + 54), Color(INK, 0.78), thin)
	p.add_child(hint)
	y += 122
	p.add_child(label("Sound", 28, Vector2(120, y + 6)))
	var s := HSlider.new()
	s.min_value = 0
	s.max_value = 100
	s.step = 1
	s.position = Vector2(300, y + 16)
	s.size = Vector2(300, 20)
	s.focus_mode = Control.FOCUS_NONE
	s.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for k: Array in [["slider", Color(INK, 0.30)], ["grabber_area", GOLD], ["grabber_area_highlight", GOLD]]:
		var f := StyleBoxFlat.new()
		f.bg_color = k[1]
		f.content_margin_top = 1.5
		f.content_margin_bottom = 1.5
		f.set_corner_radius_all(2)
		s.add_theme_stylebox_override(k[0], f)
	var dot := Image.create(22, 22, false, Image.FORMAT_RGBA8)
	for i in 22:
		for j in 22:
			dot.set_pixel(i, j, Color(INK, clampf(9.5 - Vector2(i - 10.5, j - 10.5).length(), 0.0, 1.0)))
	for k: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		s.add_theme_icon_override(k, ImageTexture.create_from_image(dot))
	percent = label("", 22, Vector2(620, y + 10), Color(INK, 0.78))
	p.add_child(percent)
	s.value = float(kept.get("sound", 100))
	percent.text = "%d" % s.value
	s.value_changed.connect(
		func(v: float) -> void:
			kept.sound = v
			percent.text = "%d" % v
			loudness()
	)
	s.drag_ended.connect(func(_c: bool) -> void: keep())
	p.add_child(s)
	y += 76
	p.add_child(label("Music", 28, Vector2(120, y + 6)))
	var m := s.duplicate(0)
	m.position.y = y + 16
	m.value = float(kept.get("music", 100))
	var tune := label("%d" % m.value, 22, Vector2(620, y + 10), Color(INK, 0.78))
	p.add_child(tune)
	m.value_changed.connect(
		func(x_: float) -> void:
			kept.music = x_
			tune.text = "%d" % x_
			if music:
				music.loudness(x_)
	)
	m.drag_ended.connect(func(_c: bool) -> void: keep())
	p.add_child(m)
	y += 76
	p.add_child(label("Voices", 28, Vector2(120, y + 6)))
	var v := s.duplicate(0)
	v.position.y = y + 16
	v.value = float(kept.get("voices", 100))
	var much := label("%d" % v.value, 22, Vector2(620, y + 10), Color(INK, 0.78))
	p.add_child(much)
	v.value_changed.connect(
		func(x_: float) -> void:
			kept.voices = x_
			much.text = "%d" % x_
			voices()
	)
	v.drag_ended.connect(func(_c: bool) -> void: keep())
	p.add_child(v)
	y += 64
	voices()
	for q: Array in [
		["Subtitles", "subtitles", "On", "Off"], ["Motion", "calm", "Reduced", "Full"], ["Letters", "large", "Large", "Normal"]
	]:
		either(p, y, q[0], q[1], q[2], q[3])
		y += 50
	put(p, "Back", y + 10, back)
	rate = label("", 19, Vector2(300, y + 22), Color(INK, 0.62), thin)
	p.add_child(rate)


func either(p: Control, y: float, what: String, n: String, yes: String, no: String) -> void:  # one of two, for wants()
	p.add_child(label(tr(what), 28, Vector2(120, y + 6)))
	var both := {}
	var show := func() -> void:
		for v: bool in both:
			both[v].add_theme_color_override("font_color", GOLD if v == wants(n) else Color(INK, 0.62))
	var x := 300.0
	for v: bool in [n == "subtitles", n != "subtitles"]:  # what everybody begins with stands first
		var set_ := func() -> void:
			kept[n] = v
			keep()
			show.call()
		both[v] = put(p, tr(yes if v else no), y, set_, 28, x)
		x += both[v].get_minimum_size().x + 38
	show.call()


func voices() -> void:
	var i := AudioServer.get_bus_index("Voices")
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(pow(float(kept.get("voices", 100)) / 100.0, 1.6), 0.0001)))


# the same size on every screen
func fit() -> void:
	var w := get_window()
	w.content_scale_factor = maxf(w.size.y / 1080.0, 0.3)


func choose(n: String) -> void:
	if n != main.level:
		main.quality(n)
	if not kept.has("graphics"):
		kept.graphics = {}
	kept.graphics[chip] = n
	keep()
	tell()


func tell() -> void:
	for q: Array in LEVELS:
		if q[0] == main.level:
			hint.text = q[2]


func loudness(part := 1.0) -> void:
	bus = AudioServer.get_bus_index("Sounds")
	if bus >= 0:
		var v: float = pow(float(kept.get("sound", 100)) / 100.0, 1.6) * part
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(v, 0.0001)))
		AudioServer.set_bus_mute(bus, v <= 0.0001)


func begin() -> void:  # the land is ready: the picture lifts and the sound rises with it
	get_window().size_changed.connect(fit)
	lift_cover()
	voices()
	main.net.changed.connect(fresh)
	main.net.found.connect(
		func(l: Array, n: String) -> void:
			public_list = l
			public_note = n
			if now == "join":
				lists()
	)
	var t := create_tween()
	t.tween_method(loudness, 0.0, 1.0, 2.5)
	if first_time():
		if not kept.has("drawn"):
			kept.drawn = {}
		kept.drawn[chip] = kept.drawn.get(chip, []) + [WORLD]
		keep()
	if not kept.get("graphics", {}).has(chip):
		choose(main.level)


func show_home(why := "") -> void:  # the main menu, the land behind it
	at_home = true
	if music:
		music.rise()
	main.walker.held = true
	main.net.fights = kept.get("fights", true)
	word.text = why
	show_menu("home")
	var w: Node3D = main.walker
	w.velocity = Vector3.ZERO
	w.position = Vector3(0, main.ground_at(0, 0) + 0.05, 0)
	w.step_y = w.position.y
	w.turn = 0.0
	w.tilt = 0.0
	w.reset_physics_interpolation()


# into the world
func away() -> void:
	at_home = false
	if music:
		music.sink()
	keep()
	main.net.look_for_worlds(false)
	close()


func show_menu(sheet := "world") -> void:
	show_sheet(sheet)
	open = true
	page.visible = true
	page.modulate.a = 0.0
	create_tween().tween_property(page, "modulate:a", 1.0, 0.18)
	levels[main.level].button_pressed = true
	tell()
	if not testing:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	open = false
	page.visible = false
	if not testing:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(dt: float) -> void:
	look_again -= dt
	if open and now == "join" and look_again <= 0.0:
		look_again = 6.0
		main.net.browse()
	since += dt
	if open and since > 0.25:
		since = 0.0
		rate.text = "%d FPS on %s" % [Engine.get_frames_per_second(), chip]


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE and page and main.net and not typing:
		if open and now in ["host", "join", "settings"]:
			back()
		elif at_home:
			pass
		elif open:
			close()
		else:
			show_menu()
		get_viewport().set_input_as_handled()
