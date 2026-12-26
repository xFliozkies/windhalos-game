extends CanvasLayer
# The one tool for whoever makes this game: F1. Everything it can do is a command with a name; the panel builds itself out of them, the line at the top runs them by name,
# and `uv run play.py --dev "go red_plain, hour 21, storm"` runs them right after the start, so that an agent does the same as a hand.
# Something new in the game gets its commands in parts.gd, or from its own file: main.dev.act(), number(), toggle(), pick(). Nothing else needs a panel, a key or an argument of its own.
# F1 opens it and gives the mouse. A click into the world goes on playing, the panel stays; F1 again gives the mouse back; once more closes it.
# "/" opens only one line, at the bottom, and one plays on (console.gd).
# As the guest of somebody else one only looks and measures: whatever changes the world is refused (free = false).
const Parts := preload("parts.gd")
const Panel_ := preload("../net/panel.gd")
const Console := preload("console.gd")
const INK := Color(0.97, 0.95, 0.90)
const GOLD := Color(0.95, 0.83, 0.58)
const WIDE := 600.0
const PAGES := ["Go", "Sky", "Words", "Look", "Sound", "Measure", "Log"]


class Ear:  # hears every error and warning of the engine and of all scripts, from any thread
	extends Logger
	var lock := Mutex.new()
	var all := []  # [text, how often]

	func _log_error(
		_function: String,
		file: String,
		line: int,
		code: String,
		rationale: String,
		_editor: bool,
		type: int,
		traces: Array[ScriptBacktrace]
	) -> void:
		var where := "%s:%d" % [file, line]
		for t in traces:
			if t.get_frame_count():
				where = "%s:%d, %s()" % [t.get_frame_file(0), t.get_frame_line(0), t.get_frame_function(0)]
				break
		var text := "%s  %s\n%s" % ["Warning" if type == 1 else "ERROR", rationale if rationale else code, where]
		lock.lock()
		if all and all[-1][0] == text:
			all[-1][1] += 1
		else:
			all.append([text, 1])
			if all.size() > 200:
				all.pop_front()
		lock.unlock()

	func list() -> Array:
		lock.lock()
		var out := all.duplicate(true)
		lock.unlock()
		return out


var main: Node3D
var ear := Ear.new()
var commands := {}  # name: {page, help, does, kind, get, low, high, options, free}
var order: Array[String] = []
var parts: Parts
var console: Console
var open := false
var page := "Go"
var box := PanelContainer.new()
var line := LineEdit.new()
var answer := Label.new()
var tabs := {}
var sheets := {}
var watching: Array[Callable] = []  # what the open page shows is asked anew a few times a second
var since := 0.0
var past: Array[String] = []  # what was typed before


func _init(m: Node3D) -> void:
	main = m
	layer = 60
	OS.add_logger(ear)
	parts = Parts.new(self)
	add_child(parts)
	console = Console.new(self)
	add_child(console)


func _exit_tree() -> void:
	OS.remove_logger(ear)


# ---- a new command. does gets what was written behind the name (or the number, or true and false) and may return a sentence
func act(page_: String, name_: String, help: String, does: Callable, free := false) -> void:
	_add(name_, {"page": page_, "help": help, "does": does, "kind": "act", "free": free})


func toggle(page_: String, name_: String, help: String, get_: Callable, does: Callable, free := false) -> void:
	_add(name_, {"page": page_, "help": help, "does": does, "kind": "toggle", "get": get_, "free": free})


func number(page_: String, name_: String, help: String, low: float, high: float, get_: Callable, does: Callable, free := false) -> void:
	_add(name_, {"page": page_, "help": help, "does": does, "kind": "number", "get": get_, "low": low, "high": high, "free": free})


func pick(page_: String, name_: String, help: String, options: Array, does: Callable, free := false) -> void:
	_add(name_, {"page": page_, "help": help, "does": does, "kind": "pick", "options": options, "free": free})


func _add(name_: String, c: Dictionary) -> void:
	if commands.has(name_):
		push_error("Two commands of the developer tool have the name " + name_)
		return
	commands[name_] = c
	order.append(name_)


# "hour 21", "storm": the longest name that fits counts. -> what is to be said
func run(text: String) -> String:
	text = text.strip_edges().trim_prefix("/")
	var best := ""
	for n: String in commands:
		if (text == n or text.begins_with(n + " ")) and n.length() > best.length():
			best = n
	if best == "":
		var near := order.filter(func(n: String) -> bool: return n.begins_with(text.get_slice(" ", 0)))
		return "No command: %s%s" % [text, "   (%s)" % ", ".join(near) if near else ""]
	var c: Dictionary = commands[best]
	if not c.free and main.net.state == "visiting":
		return "This world belongs to somebody else"
	var rest := text.substr(best.length()).strip_edges()
	var v: Variant = rest
	match c.kind:
		"number":
			if not rest.is_valid_float():
				return "%s is %s. Give a number from %s to %s" % [best, c.get.call(), c.low, c.high]
			v = clampf(rest.to_float(), c.low, c.high)
		"toggle":
			v = not c.get.call() if rest == "" else rest in ["on", "yes", "1", "true"]
		"pick":
			if rest == "":
				return "%s: %s" % [best, ", ".join(c.options)]
	var said: Variant = c.does.call(v) if c.kind != "act" or c.does.get_argument_count() else c.does.call()
	return said if said is String else "%s%s" % [best, " " + str(v) if str(v) else ""]


# What one can write from here on. -> [the whole line, what it does]
func offers(text: String) -> Array[Array]:
	var begin := "/" if text.begins_with("/") else ""
	text = text.trim_prefix("/")
	var out: Array[Array] = []
	for n in order:
		var c: Dictionary = commands[n]
		if n.begins_with(text):
			out.append([begin + n, c.help])
		elif text.begins_with(n + " "):
			var rest := text.substr(n.length() + 1)
			if c.kind == "number":
				out.append([begin + n + " " + (rest if rest else String.num(c.get.call(), 3)), "%s to %s: %s" % [c.low, c.high, c.help]])
			for o: String in {"pick": c.get("options", []), "toggle": ["on", "off"]}.get(c.kind, []):
				if o.begins_with(rest):
					out.append([begin + n + " " + o, c.help])
	return out


func many(text: String) -> void:  # from the command line of the computer
	for t in text.split(",", false):
		print("DEV %s: %s" % [t.strip_edges(), run(t)])
		await get_tree().process_frame


# ---- the panel
func text(t: String, size := 20, color := INK, thin := false) -> Label:
	return main.menu.label(t, size, Vector2.ZERO, color, main.menu.thin if thin else main.menu.font)


func _build() -> void:
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.07, 0.10, 0.13, 0.84)
	back.set_corner_radius_all(10)
	back.set_content_margin_all(22)
	box.add_theme_stylebox_override("panel", back)
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	box.offset_left = -WIDE - 24
	box.offset_right = -24
	box.offset_top = 24
	box.offset_bottom = -24
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 12)
	box.add_child(all)
	Panel_.dress(line)
	line.placeholder_text = "A command, for example: hour 21"
	all.add_child(line)
	line.text_submitted.connect(_typed)
	line.focus_entered.connect(func() -> void: main.menu.typing = true)
	line.focus_exited.connect(func() -> void: main.menu.typing = false)
	line.gui_input.connect(_history)
	answer = text("", 18, GOLD, true)
	answer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	answer.custom_minimum_size = Vector2(WIDE - 60, 24)
	all.add_child(answer)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	all.add_child(row)
	for p: String in PAGES:
		var b: Button = main.menu.choice(p, 21)
		b.pressed.connect(show_page.bind(p))
		row.add_child(b)
		tabs[p] = b
		var roll := ScrollContainer.new()
		roll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		roll.visible = false
		all.add_child(roll)
		var sheet := VBoxContainer.new()
		sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sheet.add_theme_constant_override("separation", 8)
		roll.add_child(sheet)
		sheets[p] = sheet
	show_page(page)


func show_page(p: String) -> void:
	page = p
	watching.clear()
	parts.leave()
	for k: String in tabs:
		tabs[k].add_theme_color_override("font_color", GOLD if k == p else Color(INK, 0.6))
		sheets[k].get_parent().visible = k == p
	var sheet: VBoxContainer = sheets[p]
	for c in sheet.get_children():
		sheet.remove_child(c)
		c.queue_free()
	for n in order:
		if commands[n].page == p:
			sheet.add_child(_row(n, commands[n]))
	parts.more(p, sheet)
	for w in watching:
		w.call()


func _row(n: String, c: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.tooltip_text = c.help
	if c.kind == "act":
		var b: Button = main.menu.choice(n.capitalize(), 20)
		b.tooltip_text = c.help
		b.pressed.connect(func() -> void: say(run(n)))
		row.add_child(b)
		var h := text(c.help, 16, Color(INK, 0.55), true)
		h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(h)
		return row
	if c.kind == "pick":
		var flow := HFlowContainer.new()
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		flow.add_theme_constant_override("h_separation", 16)
		flow.add_theme_constant_override("v_separation", 0)
		var head := text(n.capitalize(), 20, Color(INK, 0.55))
		flow.add_child(head)
		for o: String in c.options:
			var b: Button = main.menu.choice(o, 18)
			b.tooltip_text = c.help
			b.pressed.connect(func() -> void: say(run(n + " " + o)))
			flow.add_child(b)
		return flow
	var name_ := text(n.capitalize(), 20)
	name_.custom_minimum_size.x = 170
	name_.mouse_filter = Control.MOUSE_FILTER_STOP
	name_.tooltip_text = c.help
	row.add_child(name_)
	if c.kind == "toggle":
		var b: Button = main.menu.choice("", 20)
		b.pressed.connect(func() -> void: say(run(n)))
		row.add_child(b)
		watching.append(
			func() -> void:
				var on: bool = c.get.call()
				b.text = "on" if on else "off"
				b.add_theme_color_override("font_color", GOLD if on else Color(INK, 0.6))
		)
		return row
	var s := slider(c.low, c.high)
	row.add_child(s)
	var v := text("", 18, Color(INK, 0.8))
	row.add_child(v)
	s.value_changed.connect(func(x: float) -> void: say(run("%s %f" % [n, x])))
	watching.append(
		func() -> void:
			var x: float = c.get.call()
			s.set_value_no_signal(x)
			v.text = String.num(x, 3)
	)
	return row


func slider(low: float, high: float, wide := 270.0) -> HSlider:
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = (high - low) / 500.0
	s.custom_minimum_size = Vector2(wide, 24)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_NONE
	for k: Array in [["slider", Color(INK, 0.30)], ["grabber_area", GOLD], ["grabber_area_highlight", GOLD]]:
		var f := StyleBoxFlat.new()
		f.bg_color = k[1]
		f.content_margin_top = 1.5
		f.content_margin_bottom = 1.5
		s.add_theme_stylebox_override(k[0], f)
	return s


func say(t: String) -> void:
	answer.text = t
	for w in watching:
		w.call()


func _typed(t: String) -> void:
	if t.strip_edges() == "":
		line.release_focus()
		return
	line.clear()
	say(typed(t))
	line.grab_focus()


func typed(t: String) -> String:  # one line, with commas several commands. -> what the last one says
	past.erase(t)
	past.append(t)
	var out := ""
	for one in t.split(",", false):
		out = run(one)
	return out


func _history(e: InputEvent) -> void:  # arrow up: what was typed before. Tab: the rest of the name
	if not (e is InputEventKey and e.pressed):
		return
	if e.keycode == KEY_UP and past:
		var i := past.find(line.text)
		line.text = past[i - 1 if i > 0 else past.size() - 1 if i < 0 else 0]
		line.caret_column = line.text.length()
		line.accept_event()
	elif e.keycode == KEY_TAB:
		var near := order.filter(func(n: String) -> bool: return n.begins_with(line.text))
		if near:
			line.text = near[0] + " "
			line.caret_column = line.text.length()
			answer.text = "%s: %s" % [near[0], commands[near[0]].help]
		line.accept_event()


# ---- open and closed
func _input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo) or main.walker == null or main.menu.at_home or main.menu.page == null:
		return
	if e.unicode == 47 and not main.menu.typing and not main.menu.open and not open:  # "/", wherever it lies on this keyboard
		get_viewport().set_input_as_handled()
		console.begin()
	elif e.physical_keycode == KEY_ESCAPE and console.is_open():  # before the menu hears it
		get_viewport().set_input_as_handled()
		console.close()
	elif e.physical_keycode == KEY_F1:
		get_viewport().set_input_as_handled()
		if not open:
			set_open(true)
		elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			set_open(false)
	elif e.physical_keycode == KEY_ESCAPE and open and line.has_focus():
		get_viewport().set_input_as_handled()
		line.release_focus()


func set_open(on: bool) -> void:
	open = on
	if on and box.get_parent() == null:
		_build()
	elif on:
		show_page(page)
	else:
		parts.leave()
		watching.clear()
		line.release_focus()
	box.visible = on
	if not main.menu.testing:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


func _process(dt: float) -> void:
	if not open:
		return
	since += dt
	if since > 0.25 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		since = 0.0
		for w in watching:
			w.call()
