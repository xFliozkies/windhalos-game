extends CanvasLayer
# What lies over the picture while playing together. Tab, held: who is here (net/players.gd). Enter: chat. V: microphone. At the left below: messages.
const Friends := preload("res://net/friends.gd")
const Players := preload("res://net/players.gd")
const Session := preload("res://net/session.gd")
const INK := Color(0.97, 0.95, 0.90)
const GOLD := Color("#ffcf6b")
var main: Node3D
var net: Node
var friends: Node
var voice: Node
var list: Players
var log_ := VBoxContainer.new()
var line := LineEdit.new()
var mic := TextureRect.new()
var hint: Label


func _init(m: Node3D, n: Node, f: Node, v: Node) -> void:
	main = m
	net = n
	friends = f
	voice = v
	layer = 45


func text(t: String, size: int, c := INK) -> Label:
	var l: Label = main.menu.label(t, size, Vector2.ZERO, c)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	return l


func _ready() -> void:
	list = Players.new(main, net, friends, voice)
	add_child(list)
	var left := VBoxContainer.new()
	left.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	left.grow_vertical = Control.GROW_DIRECTION_BEGIN
	left.offset_left = 30
	left.offset_bottom = -96
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_theme_constant_override("separation", 10)
	add_child(left)
	left.add_child(log_)
	log_.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.custom_minimum_size = Vector2(620, 0)
	line.max_length = Session.LONGEST
	line.placeholder_text = "Say something. Enter sends, Esc closes"
	line.visible = false
	dress(line)
	line.text_submitted.connect(
		func(t: String) -> void:
			shut()
			if t.begins_with("/") and main.dev.allowed:  # a command, as in the palette
				var answer: String = main.dev.typed(t)
				if answer:
					tell(answer)
			else:
				net.say(t)
	)
	left.add_child(line)
	mic.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	mic.offset_left = -76
	mic.offset_top = -104
	mic.offset_right = -32
	mic.offset_bottom = -60
	mic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mic.pivot_offset = Vector2(22, 22)
	mic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mic)
	hint = text("V", 19, Color(INK, 0.7))
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.offset_left = -60
	hint.offset_top = -54
	hint.offset_bottom = -28
	hint.offset_right = -40
	add_child(hint)
	net.said.connect(func(id: int, t: String) -> void: tell(t, net.players[id].name if net.players.has(id) else "?"))
	net.joined.connect(func(id: int) -> void: tell("%s is here" % net.players[id].name))
	net.left.connect(
		func(id: int) -> void:
			if gone_.has(id) and net.together():
				tell("%s has left" % gone_[id])
	)
	net.problem.connect(func(t: String) -> void: tell(t))
	net.changed.connect(remember)


var gone_ := {}  # names of those who were here a moment ago


func remember() -> void:
	for id: int in net.players:
		gone_[id] = net.players[id].name


static func dress(e: LineEdit) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.05, 0.08, 0.11, 0.72)
	s.border_color = Color(INK, 0.35)
	s.border_width_bottom = 2
	s.set_corner_radius_all(4)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	var f := s.duplicate()
	f.border_color = GOLD
	e.add_theme_stylebox_override("normal", s)
	e.add_theme_stylebox_override("focus", f)
	var font := FontFile.new()
	font.load_dynamic_font("res://assets/ui/Barlow-Medium.ttf")
	e.add_theme_font_override("font", font)
	e.add_theme_font_size_override("font_size", 22)
	e.add_theme_color_override("font_color", INK)
	e.add_theme_color_override("caret_color", GOLD)
	e.add_theme_color_override("font_placeholder_color", Color(INK, 0.45))
	e.context_menu_enabled = false


func tell(t: String, who := "") -> void:
	var l := text(t if who == "" else "%s:  %s" % [who, t], 22, Color(INK, 0.75) if who == "" else INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 620
	log_.add_child(l)
	l.set_meta("at", Time.get_ticks_msec())
	while log_.get_child_count() > 9:
		var o := log_.get_child(0)
		log_.remove_child(o)
		o.queue_free()


func playing() -> bool:
	return main.walker != null and not main.walker.held and not main.menu.open


func shut() -> void:
	line.text = ""
	line.visible = false
	line.release_focus()
	get_tree().create_timer(0.05).timeout.connect(func() -> void: main.menu.typing = false)


func _input(e: InputEvent) -> void:
	if not e is InputEventKey or not e.pressed or e.echo:
		return
	if line.visible:
		if e.physical_keycode == KEY_ESCAPE:
			shut()
			get_viewport().set_input_as_handled()
		return
	if not playing() or main.menu.typing:  # or somebody writes a command (dev/)
		return
	if e.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		if net.together():
			main.menu.typing = true
			line.visible = true
			line.grab_focus()
		else:
			tell("Nobody else is here. Esc opens the menu, there you can open this world to others.")
	elif e.physical_keycode == KEY_V and net.together():
		voice.switch(not voice.on)
	elif e.physical_keycode == KEY_TAB:
		get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	var now := Time.get_ticks_msec()
	for l: Label in log_.get_children():
		var age: float = (now - int(l.get_meta("at"))) / 1000.0
		l.modulate.a = 1.0 if line.visible else 1.0 - smoothstep(11.0, 13.0, age)
	visible = main.walker != null and not main.walker.held and not main.menu.open
	var here: bool = net.together()
	mic.visible = here
	hint.visible = here
	if here:
		var s: Array = Friends.show_sign(voice.flags())
		mic.texture = Friends.sign_(s[0])
		mic.modulate = s[1]
		mic.scale = Vector2.ONE * (1.0 + 0.35 * voice.level if voice.speaking() else 1.0)
	var want: bool = playing() and not main.menu.typing and not line.visible and Input.is_physical_key_pressed(KEY_TAB)
	list.show_while(want, dt)
