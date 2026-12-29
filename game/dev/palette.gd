extends Control
# The place where everything the developer tool can do is found (F1 or "/"). One line to write in, below it what fits, the best first.
# Why it looks so (sources and the longer guide: game/dev/README.md):
# - One place, one key that opens and closes it. No pages, no panel at the side: the world stays free.
# - Few things first, the rest on request: six commands, the seventh is cut off and says that there is more. Under a command stand its choices, never a third level.
# - Seen before read: a drawing for each command, a photograph for each place, the Kirren sign for each word. Titles are plain English; the short name for writing stands small beside the chosen one, so that one learns it.
# - Big letters (18 pixels at least), few of them, much room. One accent color, only for what is chosen.
# - The plate is the approved one of the list of players: the land and the sky of this hour. Never a black or gray box.
const Players := preload("../net/players.gd")
const Wheel := preload("../words/wheel.gd")
const WIDE := 800.0
const HEAD := 128.0
const MARGIN := 26.0
const ROW := 66.0
const SEEN := 7.2  # rows at the same time: the last one is cut
const ACROSS := 3  # cards beside each other
const GAP := 12.0
const SIDE := 16.0
const PICTURE := 139.0
const SIGN := 164.0
# drawn for this tool, 24 x 24, lines
const ICONS := {
	"find": '<circle cx="10.5" cy="10.5" r="6.5"/><path d="M15.5 15.5 L21 21"/>',
	"pin": '<path d="M12 21.5 C7 15.5 5 12.6 5 9.5 a7 7 0 0 1 14 0 C19 12.6 17 15.5 12 21.5 Z"/><circle cx="12" cy="9.5" r="2.4"/>',
	"shard": '<path d="M13 2 L18.5 9 L11 22 L5.5 13 Z M13 2 L11.5 11.5 L11 22 M5.5 13 L11.5 11.5 L18.5 9"/>',
	"sun":
	'<circle cx="12" cy="13" r="4.2"/><path d="M12 3.2 V5.6 M5 6 L6.7 7.7 M19 6 L17.3 7.7 M2.2 13 H4.6 M19.4 13 H21.8 M4 20.5 H20"/>',
	"wing":
	'<path d="M3 18 C5 9 11 4 21 4 C20 7 18.5 8.5 16 9.3 C17 9.6 17.6 9.7 18.6 9.7 C17 12.2 14.8 13.3 12.2 13.4 C13 13.9 13.6 14.1 14.6 14.2 C11.5 17 7.5 17.5 3 18 Z"/>',
	"person": '<circle cx="12" cy="7" r="3.6"/><path d="M4.8 20.5 C5 15.5 8 13.4 12 13.4 C16 13.4 19 15.5 19.2 20.5"/>',
	"curve": '<path d="M3 20.5 H21 M4 16 L8.5 11 L12 14 L16 5.5 L20 9.5"/>',
	"camera": '<path d="M3.5 7.5 H7.5 L9 5 H15 L16.5 7.5 H20.5 V19 H3.5 Z"/><circle cx="12" cy="13" r="3.6"/>',
	"clock": '<circle cx="12" cy="12" r="8.5"/><path d="M12 7 V12 L15.5 14"/>',
	"wind": '<path d="M3 9 H14 a2.8 2.8 0 1 0 -2.7 -3.6 M3 13 H18.5 a2.8 2.8 0 1 1 -2.7 3.6 M3 17 H10.5 a2 2 0 1 1 -1.9 2.6"/>',
	"eye":
	'<path d="M2.5 12 C5 7.6 8.3 5.6 12 5.6 C15.7 5.6 19 7.6 21.5 12 C19 16.4 15.7 18.4 12 18.4 C8.3 18.4 5 16.4 2.5 12 Z"/><circle cx="12" cy="12" r="3"/>',
	"sound":
	'<path d="M4 9.5 V14.5 H7.5 L12 18.5 V5.5 L7.5 9.5 Z M15.3 9 C16.7 10.7 16.7 13.3 15.3 15 M18 6.5 C20.9 9.6 20.9 14.4 18 17.5"/>',
	"drop": '<path d="M12 3 C16.5 8.5 18.5 11.6 18.5 14.8 a6.5 6.5 0 0 1 -13 0 C5.5 11.6 7.5 8.5 12 3 Z M9 15 a3 3 0 0 0 3 3"/>',
	"warn": '<path d="M12 4 L21.5 20 H2.5 Z M12 10 V14.6 M12 17 V17.4"/>',
	"copy": '<path d="M9 8 H19 V20.5 H9 Z M6 16 H5 V3.5 H15 V5"/>',
	"back": '<path d="M9 5 L4 10 L9 15 M4 10 H14 a5.5 5.5 0 0 1 0 11 H9"/>',
	"bolt": '<path d="M13.5 2.5 L5.5 13.5 H11.5 L10 21.5 L18.5 10 H12.5 Z"/>',
	"spark": '<path d="M12 3 C12.7 9 15 11.3 21 12 C15 12.7 12.7 15 12 21 C11.3 15 9 12.7 3 12 C9 11.3 11.3 9 12 3 Z"/>',
	"stop": '<path d="M6 6 H18 V18 H6 Z"/>',
	"save": '<path d="M12 3.5 V14.5 M7.5 10 L12 14.5 L16.5 10 M4 16.5 V20.5 H20 V16.5"/>'
}
static var drawings := {}
static var pictures := {}
var dev: CanvasLayer
var main: Node3D
var font: Font
var thin: Font
var root := Control.new()  # everything on the plate; on a screen higher than 1080 it grows
var plate := ColorRect.new()
var paint := ShaderMaterial.new()
var line := LineEdit.new()
var list := Control.new()
var items := []
var rects: Array[Rect2] = []
var inside := ""  # the command whose choices stand there
var cards := false
var at := 0
var full := 0.0  # height of all items
var roll := 0.0  # how far the list is scrolled
var goal := 0.0
var high := 0.0  # of the list, now
var shown := 0.0
var fault := ""
var due := 0.0
var from := -1  # which of the lines written before


func _init(d: CanvasLayer) -> void:
	dev = d
	main = d.main
	visible = false
	set_anchors_preset(PRESET_FULL_RECT)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _build() -> void:
	font = main.menu.font
	thin = main.menu.thin
	add_child(root)
	root.mouse_filter = MOUSE_FILTER_STOP
	paint.shader = preload("res://shaders/vista.gdshader")
	paint.set_shader_parameter("size", Vector2(WIDE, 400))
	plate.material = paint
	plate.show_behind_parent = true
	plate.mouse_filter = MOUSE_FILTER_IGNORE
	plate.position = -Vector2.ONE * MARGIN
	root.add_child(plate)
	root.draw.connect(_head)
	var none := StyleBoxEmpty.new()
	for s: String in ["normal", "focus"]:
		line.add_theme_stylebox_override(s, none)
	line.add_theme_font_override("font", font)
	line.add_theme_font_size_override("font_size", 30)
	line.add_theme_color_override("font_color", dev.INK)
	line.add_theme_color_override("caret_color", dev.GOLD)
	line.add_theme_color_override("font_placeholder_color", Color(dev.INK, 0.8))
	line.add_theme_constant_override("caret_width", 2)
	line.context_menu_enabled = false
	line.placeholder_text = "What do you want to do?"
	line.position = Vector2(66, 40)
	line.size = Vector2(WIDE - 100, 48)
	root.add_child(line)
	line.text_changed.connect(
		func(_t: String) -> void:
			from = -1
			look()
	)
	line.gui_input.connect(_keys)
	list.clip_contents = true
	list.position = Vector2(0, HEAD + 6)
	root.add_child(list)
	list.draw.connect(_list)
	list.gui_input.connect(_mouse)


func _exit_tree() -> void:  # never opened: its parts hang nowhere yet, and nobody else would free them
	if font == null:
		for n: Control in [root, plate, line, list]:
			n.free()


func begin(text := "") -> void:
	if font == null:
		_build()
	visible = true
	shown = 0.0
	high = 0.0
	from = -1
	write(text)
	line.grab_focus()
	line.caret_column = text.length()


func end() -> void:
	if visible:
		visible = false
		line.release_focus()


func back() -> void:  # Esc: out of the choices of a command, then out of the palette
	if line.text != "":
		write("")
	else:
		dev.close()


func write(t: String) -> void:
	line.text = t
	line.caret_column = t.length()
	look()


func tell(t: String) -> void:
	fault = t
	root.queue_redraw()


# ---- what stands there
func look() -> void:
	fault = ""
	items = dev.offers(line.text)
	inside = dev.scope(line.text.trim_prefix("/"))
	cards = not items.is_empty() and items.all(func(i: Dictionary) -> bool: return i.has("picture") or i.has("sign"))
	rects.clear()
	var y := 0.0
	var wide := (WIDE - 2.0 * SIDE - GAP * (ACROSS - 1)) / ACROSS
	var tall := (PICTURE + 38.0) if items.any(func(i: Dictionary) -> bool: return i.has("picture")) else SIGN
	for n in items.size():
		var i: Dictionary = items[n]
		if cards:
			rects.append(Rect2(SIDE + (n % ACROSS) * (wide + GAP), 8 + (n / ACROSS) * (tall + GAP), wide, tall))
			y = rects[-1].end.y + 14.0
		else:
			var h := 46.0 if i.has("heading") else ROW
			rects.append(Rect2(SIDE, y, WIDE - 2.0 * SIDE, h))
			y += h
	full = y
	goal = 0.0
	roll = 0.0
	at = 0
	list.queue_redraw()
	root.queue_redraw()


func room() -> float:  # how high the list may be
	return minf(ROW * SEEN if not cards else 510.0, get_viewport_rect().size.y / root.scale.x - HEAD - 170.0)


func mark(n: int, follow := true) -> void:
	if items.is_empty():
		return
	at = clampi(n, 0, items.size() - 1)
	if follow:
		var r := rects[at]
		goal = clampf(goal, r.end.y - room() + (ROW * 0.55 if at < items.size() - 1 else 0.0), maxf(r.position.y - 8.0, 0.0))
		goal = clampf(goal, 0.0, maxf(full - room(), 0.0))
	list.queue_redraw()


func step(by: int) -> void:
	var n := at + by
	while n >= 0 and n < items.size() and items[n].has("heading"):
		n += signi(by)
	if n >= 0 and n < items.size():
		mark(n)
	elif cards and n >= items.size() and at / ACROSS < (items.size() - 1) / ACROSS:
		mark(items.size() - 1)


func take(n: int, by_hand := false) -> void:
	if n >= items.size() or items[n].has("heading"):
		return
	var i: Dictionary = items[n]
	match i.does:
		"into":
			write(i.line + " ")
			line.grab_focus()
		"dial":
			if main.net.state == "visiting":
				tell("Write the number behind it: hour 21" if main.net.may else "This world belongs to somebody else")
				return
			dev.tune(i.dial)
		_:
			var stays: bool = i.get("stays", false) or by_hand and i.has("on")
			if not stays:
				dev.close()
			var said: String = dev.typed(i.line)
			if not stays or said.begins_with("This world"):
				dev.say(said)
			list.queue_redraw()


func enter() -> void:
	var t := line.text.trim_prefix("/").strip_edges()
	if t == "" and items.is_empty():
		return
	if not "," in t and items and not items[at].has("typed"):
		take(at)
		return
	var said: String = dev.typed(t)
	if dev.wrong and dev.apart(t).size() == 1:  # one stays and corrects it
		dev.past.erase(t)
		tell(said)
		return
	dev.close()
	dev.say(said)


func _keys(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed):
		return
	match e.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			enter()
		KEY_TAB:
			if at < items.size() and items[at].has("line"):
				write(items[at].line + ("" if items[at].does == "run" else " "))
		KEY_UP, KEY_DOWN:
			var down: bool = e.keycode == KEY_DOWN
			if from >= 0 or not down and at == 0 and line.text in ["", "/"]:  # what was written before
				from = clampi(dev.past.size() - 1 if from < 0 else from + (1 if down else -1), 0, dev.past.size())
				var keep := from
				write(dev.past[from] if from < dev.past.size() else "")
				from = keep if keep < dev.past.size() else -1
			else:
				step((ACROSS if cards else 1) * (1 if down else -1))
		KEY_LEFT, KEY_RIGHT:
			if not cards:
				return
			step(1 if e.keycode == KEY_RIGHT else -1)
		_:
			return
	if visible:
		line.accept_event()
	else:
		get_viewport().set_input_as_handled()


func _gui_input(e: InputEvent) -> void:  # beside the plate
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		dev.close()


func _mouse(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		goal = clampf(goal + ROW * (1.5 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1.5), 0.0, maxf(full - room(), 0.0))
		list.accept_event()
		return
	if not (e is InputEventMouseMotion or e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	var p: Vector2 = e.position + Vector2(0, roll)
	for n in rects.size():
		if rects[n].has_point(p) and not items[n].has("heading"):
			if e is InputEventMouseButton:
				list.accept_event()
				at = n
				take(n, true)
			elif n != at:
				mark(n, false)
			return


func _process(dt: float) -> void:
	if not visible:
		return
	dt /= maxf(Engine.time_scale, 0.01)
	var screen := get_viewport_rect().size
	root.scale = Vector2.ONE * minf(maxf(screen.y / 1080.0, 1.0), (screen.x - 40.0) / WIDE)
	var want := minf(full, room())
	high = want if shown == 0.0 else lerpf(high, want, 1.0 - exp(-dt * 24.0))
	shown = move_toward(shown, 1.0, dt / 0.14)
	var k := 1.0 - pow(1.0 - shown, 3.0)
	root.modulate.a = k
	root.size = Vector2(WIDE, HEAD + 6.0 + roundf(high) + 14.0)
	root.position = Vector2(roundf((screen.x - WIDE * root.scale.x) * 0.5), roundf(screen.y * 0.13 - 12.0 * (1.0 - k)))
	list.size = Vector2(WIDE, roundf(high))
	plate.size = root.size + Vector2.ONE * MARGIN * 2.0
	var was := roll
	roll = lerpf(roll, goal, 1.0 - exp(-dt * 22.0)) if absf(roll - goal) > 0.4 else goal
	Players.view(main, paint, root.size, HEAD)
	paint.set_shader_parameter("now", Players.now())
	due -= dt
	if roll != was or due <= 0.0:  # the values beside the commands go on
		due = 0.2
		list.queue_redraw()
		root.queue_redraw()


# ---- drawing
static func drawn(kind: String) -> Texture2D:
	if not drawings.has(kind):
		var i := Image.new()
		(
			i
			. load_svg_from_string(
				(
					'<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" fill="none" stroke="#fff" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">%s</svg>'
					% ICONS[kind]
				),
				4.0
			)
		)
		i.generate_mipmaps()
		drawings[kind] = ImageTexture.create_from_image(i)
	return drawings[kind]


static func picture(file: String) -> Texture2D:
	if not pictures.has(file):
		var i := Image.load_from_file(ProjectSettings.globalize_path(file)) if FileAccess.file_exists(file) else null
		if i:
			i.generate_mipmaps()
		pictures[file] = ImageTexture.create_from_image(i) if i else null
	return pictures[file]


func put(on: Control, t: String, x: float, y: float, s: int, c: Color, f: Font, to_right := false) -> float:
	return Players.write(on, t, x, y, s, c, f, to_right)


func short(t: String, f: Font, s: int, wide: float) -> String:
	if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x <= wide:
		return t
	while t.length() > 1 and f.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > wide:
		t = t.left(-1).strip_edges()
	return t + "…"


func _head() -> void:
	var top := (
		"%s, %s"
		% [
			(
				"Desert"
				if main.space_at(main.walker.position) == 2
				else (
					"Arena"
					if main.space >= main.ARENA
					else "Below the sand" if main.space_at(main.walker.position) == 3 else "Red land" if main.share > 0.5 else "Highland"
				)
			),
			main.day.clock()
		]
	)
	var tone := Color(dev.INK, 0.86)
	if fault or items.is_empty():
		top = fault if fault else "Nothing with this name. Esc empties the line"
		tone = Color("#ffc4ae")
	elif inside:
		top = dev.commands[inside].title
		tone = dev.GOLD
	root.draw_texture_rect(drawn("find"), Rect2(26, 51, 26, 26), false, Color(dev.INK, 0.9))
	put(root, top, 27, 27, 18, tone, thin if tone.a < 1.0 else font)


func _list() -> void:
	for n in items.size():
		var r := rects[n]
		r.position.y -= roll
		if r.end.y < 0.0 or r.position.y > list.size.y:
			continue
		if items[n].has("heading"):
			put(list, items[n].heading, r.position.x + 12, r.position.y + 27, 18, Color(dev.INK, 0.66), thin)
		elif cards:
			card(items[n], r, n == at)
		else:
			row(items[n], r, n == at)


func broken(r: Rect2, left: Color, right: Color) -> void:  # a plate with the same broken corner
	var e := r.end
	var p := r.position
	list.draw_polygon(
		PackedVector2Array([p, Vector2(e.x, p.y), Vector2(e.x, e.y - 9), Vector2(e.x - 9, e.y), Vector2(p.x, e.y)]),
		PackedColorArray([left, right, right, right, left])
	)


func row(i: Dictionary, r: Rect2, chosen: bool) -> void:
	var y := r.position.y
	if chosen:
		broken(r.grow_individual(0, -2, 0, -2), Color(dev.INK, 0.19), Color(dev.INK, 0.07))
		list.draw_rect(Rect2(r.position.x, y + 2, 3, r.size.y - 4), dev.GOLD)
	list.draw_texture_rect(drawn(i.icon), Rect2(r.position.x + 18, y + 20, 26, 26), false, dev.GOLD if chosen else Color(dev.INK, 0.85))
	var x := r.end.x - 18.0
	if i.has("on"):
		switch_(Vector2(x - 44.0, y + 21.0), i.on.call())
		x -= 60.0
	elif i.has("color"):
		list.draw_rect(Rect2(x - 58.0, y + 20, 58, 26), i.color.call())
		x -= 74.0
	elif i.has("value"):
		x -= put(list, i.value.call(), x, y + 33, 21, dev.INK, font, true) + 18.0
	if chosen and i.get("line", "") != "" and not i.has("plain"):  # what one could have written instead
		x -= put(list, "/" + i.line, x, y + 33, 18, Color(dev.INK, 0.62), thin, true) + 18.0
	var title: String = i.title
	if i.get("alias", "") != "":
		title += " (%s)" % i.alias
	var from_ := r.position.x + 62.0
	var single: bool = i.help == ""
	put(list, short(title, font, 23, x - from_), from_, y + (33.0 if single else 23.0), 23, dev.INK, font)
	if not single:
		put(list, short(i.help.left(1).to_upper() + i.help.substr(1), thin, 18, x - from_), from_, y + 47, 18, Color(dev.INK, 0.8), thin)


func switch_(p: Vector2, on: bool) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = dev.GOLD if on else Color(dev.INK, 0.28)
	s.set_corner_radius_all(12)
	list.draw_style_box(s, Rect2(p, Vector2(44, 24)))
	list.draw_circle(p + Vector2(32 if on else 12, 12), 8.5, Color(0.10, 0.16, 0.22) if on else dev.INK, true, -1.0, true)


func card(i: Dictionary, r: Rect2, chosen: bool) -> void:
	broken(r, Color(dev.INK, 0.20 if chosen else 0.08), Color(dev.INK, 0.10 if chosen else 0.04))
	var under := r.position.y + r.size.y
	if i.has("picture"):
		var t := picture(i.picture)
		var p := Rect2(r.position, Vector2(r.size.x, PICTURE))
		if t:
			list.draw_texture_rect(t, p, false)
		put(list, short(i.title, font, 20, r.size.x - 22), r.position.x + 11, under - 19, 20, dev.GOLD if chosen else dev.INK, font)
	else:
		var x := r.position.x + r.size.x * 0.5
		if i.sign:
			var f: Font = Wheel.kirren
			var s := 84
			while s > 30 and f.get_string_size(i.sign, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > r.size.x - 30:
				s -= 4
			var w := f.get_string_size(i.sign, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
			var base := r.position.y + 62 + (f.get_ascent(s) - f.get_descent(s)) * 0.5
			list.draw_string(f, Vector2(x - w * 0.5, base), i.sign, HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color("#ffdccf"))
		else:
			list.draw_texture_rect(drawn(i.icon), Rect2(x - 22, r.position.y + 34, 44, 44), false, dev.INK)
		var title := short(i.title, font, 21, r.size.x - 20)
		put(
			list,
			title,
			x - font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x * 0.5,
			under - 47,
			21,
			dev.GOLD if chosen else dev.INK,
			font
		)
		var help := short(i.help.left(1).to_upper() + i.help.substr(1), thin, 18, r.size.x - 20)
		put(
			list, help, x - thin.get_string_size(help, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x * 0.5, under - 21, 18, Color(dev.INK, 0.8), thin
		)
	if chosen:
		list.draw_rect(Rect2(r.position.x, r.end.y - 3, r.size.x - 9, 3), dev.GOLD)
