extends CanvasLayer
# The one tool for whoever makes this game: F1 or "/". Everything it can do is a command with a name, and there is one place to find them: the palette (palette.gd).
# One chooses there with the eyes, or writes "hour 21" or "/give tak mor" as in Minecraft. `uv run play.py --dev "go red_plain, hour 21, storm"` runs the same lines after the start, so that an agent does the same as a hand.
# Something new in the game gets its commands in parts.gd, or from its own file: main.dev.act(), number(), toggle(), pick(), group(). Its title, drawing and other words for it stand in parts.gd, SHOWN.
# Nothing else needs a panel, a key or an argument of its own. How this looks and why: the guide at the top of palette.gd. No dark box with a list of buttons, ever (director, 2026-12-26).
# As the guest of somebody else one only looks and measures: whatever changes the world is refused (free = false).
const Parts := preload("parts.gd")
const Palette := preload("palette.gd")
const Dial := preload("dial.gd")
const Corners := preload("corner.gd")
const INK := Color(0.97, 0.95, 0.90)
const GOLD := Color("#ffcf6b")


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


# other names for the same, as one knows them from other games
const ALSO := {"store all": "give all things", "store": "give", "go": "tp", "teleport": "tp", "time": "hour", "pardon": "unban"}
var main: Node3D
var allowed := false  # the tool is for those who make the game. In the version players install it stays shut (director, 2026-12-28), but it still carries out what a host sends
var ear := Ear.new()
var commands := {}  # name: {group, help, does, kind, get, low, high, options, items, free}
var order: Array[String] = []
var parts: Parts
var palette: Palette
var dial: Dial
var corner: Corners
var wrong := false  # the last line could not be understood
var past: Array[String] = []  # what was run before


func _init(m: Node3D) -> void:
	main = m
	allowed = by_makers() and not m.args.has("as-player")
	layer = 60
	OS.add_logger(ear)
	parts = Parts.new(self)
	add_child(parts)
	corner = Corners.new(self)
	add_child(corner)
	dial = Dial.new(self)
	add_child(dial)
	palette = Palette.new(self)
	add_child(palette)


func _exit_tree() -> void:
	OS.remove_logger(ear)


# ---- a new command. does gets what was written behind the name (or the number, or true and false) and may return a sentence
func act(group_: String, name_: String, help: String, does: Callable, free := false) -> void:
	_add(name_, {"group": group_, "help": help, "does": does, "kind": "act", "free": free})


func toggle(group_: String, name_: String, help: String, get_: Callable, does: Callable, free := false) -> void:
	_add(name_, {"group": group_, "help": help, "does": does, "kind": "toggle", "get": get_, "free": free})


func number(group_: String, name_: String, help: String, low: float, high: float, get_: Callable, does: Callable, free := false) -> void:
	_add(name_, {"group": group_, "help": help, "does": does, "kind": "number", "get": get_, "low": low, "high": high, "free": free})


func pick(group_: String, name_: String, help: String, options: Array, does: Callable, free := false) -> void:
	_add(name_, {"group": group_, "help": help, "does": does, "kind": "pick", "options": options, "free": free})


# Several things under one name. items() -> what stands there, as in items_of() below; without it all commands that begin with this name
func group(group_: String, name_: String, help: String, does := Callable(), items := Callable(), free := false) -> void:
	_add(name_, {"group": group_, "help": help, "does": does, "kind": "group", "items": items, "free": free})


# Free text behind the name, for example a player and then a thing. does(text) -> what is to be said; items(text so far) -> what could stand there, whole lines
func words(group_: String, name_: String, help: String, does: Callable, items: Callable) -> void:
	_add(name_, {"group": group_, "help": help, "does": does, "kind": "words", "items": items, "free": false})


func _add(name_: String, c: Dictionary) -> void:
	if commands.has(name_):
		push_error("Two commands of the developer tool have the name " + name_)
		return
	var s: Array = Parts.SHOWN.get(name_, [])
	c.title = s[0] if s else name_.capitalize()
	c.icon = s[1] if s.size() > 1 else Parts.GROUPS.get(c.group, "spark")
	c.also = s[2] if s.size() > 2 else ""
	commands[name_] = c
	order.append(name_)


static func plain(text: String) -> String:  # without "/", and with our own name for the command
	text = text.strip_edges(true, false).trim_prefix("/")
	for a: String in ALSO:
		if text == a or text.begins_with(a + " "):
			return ALSO[a] + text.substr(a.length())
	return text


func apart(text: String) -> PackedStringArray:  # several commands in one line. A comma in a name or a sentence does not part it
	var out := text.split(",", false)
	for one in out:
		var t := plain(one).strip_edges()
		if not order.any(func(n: String) -> bool: return t == n or t.begins_with(n + " ")):
			return [text]
	return out


static func by_makers() -> bool:  # play.py lies beside game/ wherever the game is made, and is never packed for players (contents() in play.py)
	return FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../play.py"))


func name_in(text: String) -> String:  # the command a line begins with
	text = plain(text)
	var best := ""
	for n: String in commands:
		if (text == n or text.begins_with(n + " ")) and n.length() > best.length():
			best = n
	return best


# "hour 21", "storm": the longest name that fits counts. -> what is to be said
func run(text: String) -> String:
	text = plain(text).strip_edges()
	wrong = false
	var best := name_in(text)
	if best == "":
		wrong = true
		return "No command: " + text
	var c: Dictionary = commands[best]
	if main.net.state == "visiting" and main.net.may and best in parts.others.BY_GUESTS:  # the host does it for us
		main.net.command(text)
		return ""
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
		"group":
			if rest == "" or not c.does.is_valid():
				return (
					"%s: %s" % [best, ", ".join(items_of(best).map(func(i: Dictionary) -> String: return i.line.trim_prefix(best + " ")))]
				)
	var said: Variant = c.does.call(v) if c.kind != "act" or c.does.get_argument_count() else c.does.call()
	wrong = said is String and said.begins_with("No ")
	if said is String:
		return said
	match c.kind:
		"number":
			return "%s: %s" % [c.title, parts.said(best, v)]
		"toggle":
			return "%s: %s" % [c.title, "on" if v else "off"]
	return c.title if str(v) == "" else "%s: %s" % [c.title, v]


func many(text: String) -> void:  # from the command line of the computer
	for t in apart(text):
		print("DEV %s: %s" % [t.strip_edges(), run(t)])
		await get_tree().process_frame


func typed(t: String) -> String:  # one line, with commas several commands. -> what the last one says
	past.erase(t)
	past.append(t)
	var out := ""
	for one in apart(t):
		out = run(one)
	return out


# ---- what the palette shows
# An item: line (what is written to do the same), title, help, does ("run", "into" what stands under it, "dial"), icon, and what it has of:
# picture (of a place), sign (a word in Kirren), value() -> String, on() -> bool, color() -> Color, dial (for dial.gd), stays (the palette stays open)
func item(n: String) -> Dictionary:
	var c: Dictionary = commands[n]
	var i := {"line": n, "title": c.title, "help": c.help, "icon": c.icon, "also": c.also, "does": "run", "group": c.group}
	match c.kind:
		"toggle":
			i.on = c.get
		"number":
			i.does = "dial"
			i.value = func() -> String: return parts.said(n, c.get.call())
			i.dial = {
				"title": c.title,
				"low": c.low,
				"high": c.high,
				"get": c.get,
				"set": func(v: float) -> void: run("%s %f" % [n, v]),
				"says": func(v: float) -> String: return parts.said(n, v),
				"whole": n == "shards",
				"sky": n == "hour"
			}
		"words":
			i.does = "run" if n == "clear" and main.net.guests().is_empty() else "into"
		"pick", "group":
			i.does = "into"
			if n == "errors":
				i.value = func() -> String: return str(ear.list().size()) if ear.list() else "none"
	return i


func items_of(n: String) -> Array:  # what stands under a name
	var c: Dictionary = commands[n]
	if c.kind == "pick":
		return c.options.map(func(o: String) -> Dictionary: return parts.option(n, o))
	if c.kind == "toggle":
		return ["on", "off"].map(
			func(o: String) -> Dictionary:
				return {"line": n + " " + o, "title": "%s: %s" % [c.title, o], "help": c.help, "icon": c.icon, "does": "run"}
		)
	if c.kind != "group":
		return []
	if c.items.is_valid():
		return c.items.call()
	return order.filter(func(o: String) -> bool: return o.begins_with(n + " ")).map(item)


func scope(text: String) -> String:  # the command whose choices stand there now
	text = plain(text)
	var best := ""
	for n: String in commands:
		if text.begins_with(n + " ") and commands[n].kind != "act" and n.length() > best.length():
			best = n
	return best


# What fits to what is written, the best first
func offers(text: String) -> Array:
	text = plain(text)
	var out := []
	var inside := scope(text)
	if inside:
		var rest := text.substr(inside.length() + 1).strip_edges()
		if commands[inside].kind == "number":
			var c: Dictionary = commands[inside]
			if rest.is_valid_float():
				out.append(
					{
						"line": text.strip_edges(),
						"title": "%s: %s" % [c.title, parts.said(inside, clampf(rest.to_float(), c.low, c.high))],
						"help": c.help,
						"icon": c.icon,
						"does": "run"
					}
				)
			else:
				out.append(item(inside))
		elif commands[inside].kind == "words":
			out = best_of(commands[inside].items.call(text.substr(inside.length() + 1)), rest, inside + " ")
			if out.is_empty():  # a number, a reason: what cannot be shown before
				out = [
					{
						"line": text.strip_edges(),
						"title": text.strip_edges(),
						"help": "Enter does it",
						"icon": commands[inside].icon,
						"does": "run",
						"typed": true
					}
				]
		else:
			out = best_of(items_of(inside), rest, inside + " ")
	elif text.strip_edges() == "":
		return first()
	else:
		out = best_of(order.map(item), text.strip_edges(), "")
	return out


func first() -> Array:  # nothing is written yet: what one needs most, then the rest under its headings
	var out: Array = Parts.FIRST.map(item)
	for g: String in Parts.GROUPS:
		var rest := order.filter(func(n: String) -> bool: return commands[n].group == g and not n in Parts.FIRST and scope(n) == "")
		if rest:
			out.append({"heading": g})
			out += rest.map(item)
	return out


func best_of(items: Array, words: String, before: String) -> Array:
	var rated := []
	for n in items.size():
		var r := fits(items[n], words.to_lower(), before)
		if r[0] >= 0:
			items[n].alias = r[1]
			rated.append([r[0] * 1000 + n, items[n]])
	rated.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return rated.map(func(r: Array) -> Dictionary: return r[1])


static func fits(i: Dictionary, words: String, before: String) -> Array:  # -> [0 is best, -1 not at all; the other word that was meant]
	var line: String = i.line.trim_prefix(before).to_lower()
	if words == "" or line == words:
		return [0, ""]
	if line.begins_with(words):
		return [1, ""]
	var worst := 0
	var alias := ""
	var title: String = i.title.to_lower()
	for w in words.split(" ", false):
		var r := 9
		if (" " + title).contains(" " + w) or (" " + line).contains(" " + w):
			r = 2
		else:
			for a: String in i.get("also", "").split(" ", false):
				if a.begins_with(w):
					r = 3
					alias = a
					break
			if r == 9 and w.length() > 1 and (title.contains(w) or line.contains(w)):
				r = 4
			elif r == 9 and w.length() > 2 and w.is_subsequence_of(title):
				r = 5
		worst = maxi(worst, r)
	return [worst if worst < 9 else -1, alias]


# ---- open and closed
func is_open() -> bool:
	return palette.visible or dial.visible


func _input(e: InputEvent) -> void:
	if (
		not allowed
		or not (e is InputEventKey and e.pressed and not e.echo)
		or main.walker == null
		or main.menu.at_home
		or main.menu.page == null
	):
		return
	if e.physical_keycode == KEY_F1 and not main.menu.open and (is_open() or not main.menu.typing):
		get_viewport().set_input_as_handled()
		if is_open():
			close()
		else:
			show_palette()
	elif e.unicode == 47 and not main.menu.typing and not main.menu.open and not is_open():  # "/", wherever it lies on this keyboard
		get_viewport().set_input_as_handled()
		show_palette()
	elif e.physical_keycode == KEY_ESCAPE and is_open():  # before the menu hears it
		get_viewport().set_input_as_handled()
		if dial.visible:
			dial.back()
		else:
			palette.back()


func _takes() -> void:  # keys and mouse belong to this tool now
	main.menu.typing = true
	if not main.menu.testing:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func show_palette(text := "") -> void:
	_takes()
	palette.begin(text)


func tune(d: Dictionary) -> void:  # the palette goes, only a slim line stays: one looks at the world while one changes it
	palette.end()
	_takes()
	dial.begin(d)


func close() -> void:
	palette.end()
	dial.end()
	if not main.menu.testing:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# a moment later, or the same Enter opens the chat
	get_tree().create_timer(0.05).timeout.connect(func() -> void: main.menu.typing = is_open())


func say(t: String) -> void:
	if palette.visible:
		palette.tell(t)
	else:
		corner.tell(t)
