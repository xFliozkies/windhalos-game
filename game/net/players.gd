extends Control
# The host can point at a guest there and click Kick or Ban, twice, and below stand those who are banned (net/bans.gd): only then is the mouse free while Tab is held.
# The list of players, shown while Tab is held (net/panel.gd). Above a small view of the place one stands in, with the sun or moon of this hour
# (shaders/vista.gdshader), below a line for each player: voice, name, where they are, their shards of light, their connection.
const Friends := preload("res://net/friends.gd")
const INK := Color(0.97, 0.95, 0.90)
const GOLD := Color("#ffcf6b")
const MOST := 64
const HEAD := 104.0
const MARGIN := 26.0
const BUTTON := 58.0  # how wide Kick and Ban are
const BANNED := 5  # so many of the banned are shown, the newest
const ZOOM := 0.62  # how large the view of the land is drawn
const TIMES := [
	[14, "Sunrise"],
	[38, "Early morning"],
	[82, "Morning"],
	[98, "Midday"],
	[160, "Afternoon"],
	[172, "Golden hour"],
	[184, "Sunset"],
	[198, "Dusk"],
	[325, "Night"],
	[344, "Late night"],
	[360, "First light"]
]
const DRAWINGS := {
	# a shard of Wrath
	"shard":
	[
		18,
		30,
		'<path d="M10 1.5 L15.5 10 L8.5 28.5 L2.5 16 Z" fill="#5a0c14" stroke="#5a0c14" stroke-width="2.4" stroke-linejoin="round"/><path d="M10 1.5 L8 13 L2.5 16 Z" fill="#ffd9c8"/><path d="M10 1.5 L15.5 10 L8 13 Z" fill="#ff7a5e"/><path d="M15.5 10 L8.5 28.5 L8 13 Z" fill="#d42a30"/><path d="M8 13 L8.5 28.5 L2.5 16 Z" fill="#f4503f"/>'
	],
	"arrow": [20, 20, '<path d="M10 2 L16.5 17 L10 13.4 L3.5 17 Z" fill="#fff"/>']
}
static var drawings := {}
var main: Node3D
var net: Node
var friends: Node
var voice: Node
var plate := ColorRect.new()
var paint := ShaderMaterial.new()
var font: Font
var thin: Font
var ids := []
var born := {}  # id: when its line appeared, in seconds
var lines := {}  # id: its Line
var next := 0
var asked := 0.0
var short := {}  # name and width: the name as it fits
var columns := 1
var each := 0  # lines in a column
var high := 38.0
var wide := 600.0
var shown := 0.0
var due := 0.0
var points := false  # the mouse is free and shows on somebody
var mouse := Vector2(-1, -1)
var sure := []  # [id, "Kick" or "Ban"]: clicked once


func _init(m: Node3D, n: Node, f: Node, v: Node) -> void:
	main = m
	net = n
	friends = f
	voice = v
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _ready() -> void:
	font = main.menu.font
	thin = main.menu.thin
	paint.shader = preload("res://shaders/vista.gdshader")
	plate.material = paint
	plate.show_behind_parent = true
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.position = -Vector2.ONE * MARGIN
	add_child(plate)


static func drawn(kind: String) -> Texture2D:
	if not drawings.has(kind):
		var d: Array = DRAWINGS[kind]
		var i := Image.new()
		i.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d">%s</svg>' % d, 4.0)
		i.generate_mipmaps()
		drawings[kind] = ImageTexture.create_from_image(i)
	return drawings[kind]


static func now() -> float:
	return Time.get_ticks_msec() / 1000.0


func show_while(want: bool, dt: float) -> void:
	if want and not visible:
		born.clear()
		for id: int in lines:
			lines[id].visible = false
		due = 0.0
	shown = move_toward(shown, 1.0 if want else 0.0, dt / (0.16 if want else 0.10))
	visible = shown > 0.0
	_point(want and hosts())
	if not visible:
		return
	due -= dt
	if due <= 0.0:
		due = 0.2
		gather()
	var k := 1.0 - pow(1.0 - shown, 3.0)
	modulate.a = k
	position = Vector2(roundf((get_viewport_rect().size.x - wide) * 0.5), 92.0 - 14.0 * (1.0 - k))
	paint.set_shader_parameter("now", now())
	place(dt)


func hosts() -> bool:  # is there anybody to send out, or to let in again?
	return net.state == "hosting" and (net.players.size() > 1 or not main.bans.list.is_empty())


func _point(on: bool) -> void:
	if on == points:
		return
	points = on
	mouse = Vector2(-1, -1)
	sure = []
	if main.menu.testing:
		return
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not main.menu.open and not main.menu.typing and not main.walker.held:  # else the mouse belongs to what has opened
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(e: InputEvent) -> void:
	if not points or not e is InputEventMouse:
		return
	mouse = make_input_local(e).position
	if e is InputEventMouseMotion:
		var on := under()
		if sure and (on.is_empty() or on[0] != sure[0]):  # the mouse has left them
			sure = []
		for id: int in lines:
			lines[id].look(lines[id].size)
		queue_redraw()
	elif e is InputEventMouseButton and e.pressed and not e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		get_viewport().set_input_as_handled()
		if e.button_index == MOUSE_BUTTON_LEFT:
			_click()


func under() -> Array:  # [id of the guest the mouse is on, "Kick", "Ban" or ""], or ["again", place among the banned], or nothing
	for id: int in lines:
		var l: Line = lines[id]
		var p := mouse - l.position
		if id != net.me and net.players.has(id) and l.visible and Rect2(Vector2.ZERO, l.size).has_point(p):
			var from_right := l.size.x - p.x
			return [id, "Ban" if from_right < BUTTON + 6.0 else "Kick" if from_right < 2.0 * BUTTON + 10.0 else ""]
	for n in out().size():
		if Rect2(wide - 130.0, _below(n), 118.0, 30.0).has_point(mouse):
			return ["again", out()[n]]
	return []


func out() -> Array:  # places of the newest among the banned
	var many: int = main.bans.list.size()
	return range(many - 1, maxi(many - BANNED, 0) - 1, -1) if net.state == "hosting" else []


func _below(n: int) -> float:
	return HEAD + 8.0 + each * high + 62.0 + n * 32.0


func _click() -> void:
	var on := under()
	if on.is_empty() or on[1] is String and on[1] == "":
		sure = []
	elif on[0] is String:
		main.panel.tell(main.bans.allow(on[1]))
	elif on == sure:
		sure = []
		main.panel.tell(main.bans.kick(on[0]) if on[1] == "Kick" else main.bans.ban(on[0]))
	else:
		sure = on
	gather()
	for id: int in lines:
		lines[id].look(lines[id].size)


func gather() -> void:  # who is here, how much room that takes, and the light of this hour
	ids = net.players.keys()
	ids.sort()
	if ids.is_empty():
		ids = [net.me]
	if ids.size() > MOST:
		var own: bool = ids.find(net.me) >= MOST
		ids.resize(MOST)
		if own:
			ids[-1] = net.me
	for id: int in lines.keys():
		if not id in ids:
			lines[id].queue_free()
			lines.erase(id)
			born.erase(id)
	for i in ids.size():
		if not lines.has(ids[i]):
			lines[ids[i]] = Line.new(self, ids[i])
			add_child(lines[ids[i]])
		if not born.has(ids[i]):
			born[ids[i]] = now() + (0.1 * i / ids.size() if shown < 1.0 else 0.0)
	columns = 1 if ids.size() <= 14 else 2 if ids.size() <= 28 else 4
	each = ceili(ids.size() / float(columns))
	high = 38.0 if each <= 10 else 33.0
	wide = minf([0.0, 600.0, 940.0, 0.0, 1240.0][columns], get_viewport_rect().size.x - 60.0)
	size = Vector2(
		wide, HEAD + 8.0 + each * high + (36.0 if lonely() or hosts() else 12.0) + (34.0 + out().size() * 32.0 if out() else 0.0)
	)
	plate.size = size + Vector2.ONE * MARGIN * 2.0
	color()
	queue_redraw()


func lonely() -> bool:
	return net.players.size() < 2


# As much of a color as light letters stand on well: its hue stays, its light is held down
static func calm(c: Color, most: float) -> Color:
	var gray := c.get_luminance()
	var out := Color(gray, gray, gray).lerp(c, 1.45).clamp()
	out *= most / (out.get_luminance() + most)
	out.a = 1.0
	return out.linear_to_srgb()


func color() -> void:
	view(main, paint, size, HEAD)


# The land and the sky of this hour behind the letters. Also for other plates (dev/palette.gd)
static func view(main: Node3D, paint: ShaderMaterial, size: Vector2, head: float) -> void:
	var a: float = main.day.angle
	var red: float = main.share
	var s: Dictionary = main.day.at(a, 0)
	var t: Dictionary = main.day.at(a, 1)
	var get_ := func(k: String) -> Color: return (s[k] as Color).lerp(t[k], red)
	var by_sun := a < 180.0
	var part := fmod(a, 180.0) / 180.0
	var tell := paint.set_shader_parameter
	var air: Color = get_.call("air_near")
	tell.call("size", size / ZOOM)
	tell.call("margin", MARGIN / ZOOM)
	tell.call("head", head / ZOOM)
	tell.call("sky_top", calm(get_.call("sky_45"), 0.13))
	tell.call("sky_low", calm(get_.call("sky_low"), 0.30))
	tell.call("far", calm(air, 0.11))
	var dark := smoothstep(178.0, 198.0, a) * (1.0 - smoothstep(340.0, 358.0, a))
	var earth := Color(0.05, 0.19, 0.30).lerp(Color(0.04, 0.09, 0.24), dark).lerp(Color(0.34, 0.05, 0.06), red)
	tell.call("body", calm(air.lerp(earth, 0.7), lerpf(0.075, 0.05, dark)))
	tell.call(
		"light", Color("#cfdcff") if not by_sun else Color("#ff9a56").lerp(Color("#ffe9bd"), smoothstep(0.0, 0.22, minf(part, 1.0 - part)))
	)
	tell.call("rim", INK.lerp(GOLD, 0.5))
	# it rises and sets behind the hills, and goes over the right half only, the left belongs to the letters
	tell.call("lamp", Vector2(size.x - 38.0 - 210.0 * (1.0 - part), head - 7.0 - 72.0 * sin(part * PI)) / ZOOM)
	tell.call("moon", 0.0 if by_sun else 1.0)
	tell.call("stars", lerpf(s.stars, t.stars, red))
	tell.call("red", smoothstep(0.35, 0.65, red))


func hour() -> String:
	for t: Array in TIMES:
		if main.day.angle < t[0]:
			return t[1]
	return TIMES[0][1]


func title() -> String:
	if net.me == 1:
		return "Your world"
	return "%s's world" % net.players[1].name if net.players.has(1) and net.players[1].name != "" else "Another world"


func fit(t: String, f: Font, s: int, room: float) -> String:
	var key := "%s|%d|%d" % [t, s, room]
	if not short.has(key):
		if short.size() > 400:
			short.clear()
		var out := t
		while out.length() > 1 and f.get_string_size(out, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > room:
			out = out.trim_suffix("…").left(-1).strip_edges() + "…"
		short[key] = out
	return short[key]


# One line of letters, y is the middle of its capitals. Returns its width
static func write(on: Control, t: String, x: float, y: float, s: int, c: Color, f: Font, to_right := false) -> float:
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	on.draw_string(f, Vector2(x - w if to_right else x, roundf(y + s * 0.35)), t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, c)
	return w


func _draw() -> void:
	write(self, fit(title(), font, 27, wide * 0.55), 24.0, 36.0, 27, INK, font)
	var many: int = maxi(net.players.size(), 1)
	var says := "%s, %s" % [hour(), "nobody else is here" if many == 1 else "%d players" % many]
	if main.life and main.ritual.holds > 0:
		says += ", my health %d" % main.life.tells()
	if many > MOST:
		says += ", %d shown" % MOST
	var x := 25.0 + write(self, main.day.clock(), 25.0, 62.0, 20, INK, font) + 10.0  # the time in this world, to the minute
	write(self, says, x, 62.0, 17, Color(INK, 0.86), thin)
	if lonely() and net.state == "alone":
		write(self, "Esc opens the menu. There you can let others in.", 24.0, size.y - 22.0, 16, Color(INK, 0.72), thin)
	if hosts() and not lonely():
		write(self, "Point at a player to kick or ban them", 24.0, HEAD + 8.0 + each * high + 14.0, 16, Color(INK, 0.72), thin)
	if out():
		_banned()


func _banned() -> void:  # below the players: whom the host has banned, and the way back
	write(
		self,
		"Banned" if out().size() == main.bans.list.size() else "Banned, the last %d of %d" % [BANNED, main.bans.list.size()],
		24.0,
		_below(0) - 14.0,
		16,
		Color(INK, 0.72),
		thin
	)
	for i in out().size():
		var y := _below(i)
		var b: Dictionary = main.bans.list[out()[i]]
		var on: bool = points and under() == ["again", out()[i]]
		write(self, fit(b.name, font, 18, wide - 190.0), 40.0, y + 15.0, 18, Color(INK, 0.86), font)
		button(self, Rect2(wide - 130.0, y + 2.0, 118.0, 26.0), "Let in again", on, false)


static func button(on: Control, r: Rect2, says: String, over: bool, gold: bool) -> void:  # with the broken corner of all plates here
	var c := 6.0
	var e := r.end
	on.draw_colored_polygon(
		PackedVector2Array(
			[r.position, Vector2(e.x, r.position.y), Vector2(e.x, e.y - c), Vector2(e.x - c, e.y), Vector2(r.position.x, e.y)]
		),
		GOLD if gold else Color(INK, 0.34 if over else 0.15)
	)
	var f: Font = on.font if on is Control and "font" in on else on.all.font
	var wide_ := f.get_string_size(says, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	write(on, says, r.position.x + (r.size.x - wide_) * 0.5, r.get_center().y, 16, Color("#1a2430") if gold else INK, f)


func place(dt: float) -> void:  # moves the lines, and asks some of them each frame whether they have something new to show
	var room := (wide - 24.0 - 10.0 * (columns - 1)) / columns
	var line := Vector2(room, high - 4.0)
	var t := now()
	for i in ids.size():
		var l: Line = lines[ids[i]]
		var k := smoothstep(0.0, 0.22, t - born[ids[i]])
		if k == 0.0:
			l.visible = false
			continue
		if not l.visible or l.size != line:  # it appears, or there is another number of columns
			l.look(line)
			l.visible = true
		l.position = Vector2(12.0 + (i / each) * (room + 10.0) - 8.0 * (1.0 - k), HEAD + 8.0 + (i % each) * high)
		var much := 1.0 + 0.10 * sin(t * 8.0) if l.flags & 2 else 1.0
		l.modulate = Color(much, much, much, k)
		if l.arrow.visible:
			var way := l.at - Vector2(main.walker.position.x, main.walker.position.z)
			l.arrow.rotation = way.angle() + PI / 2.0 + main.walker.turn  # up: straight ahead
	asked += ids.size() * dt / 0.2
	for i in mini(int(asked), ids.size()):
		next = (next + 1) % ids.size()
		if lines[ids[next]].visible:
			lines[ids[next]].look(line)
	asked = fmod(asked, 1.0)


class Line:  # one player. Drawing it from a script is slow, so it is drawn again only when something in it has changed
	extends Control
	var all: Control
	var id := 0
	var flags := 0
	var at := Vector2.ZERO
	var arrow := TextureRect.new()
	var has := []  # what is drawn: name, own, flags, ping, shards, land, distance, size, what the mouse is on, what was clicked once

	func _init(list: Control, who: int) -> void:
		all = list
		id = who
		visible = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		arrow.texture = all.drawn("arrow")
		arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		arrow.size = Vector2(15, 15)
		arrow.pivot_offset = Vector2(7.5, 7.5)
		arrow.modulate = Color(INK, 0.95)
		arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arrow.visible = false
		add_child(arrow)

	func look(room: Vector2) -> void:
		var main: Node3D = all.main
		var friends: Node = all.friends
		var here: bool = all.net.players.has(id)
		var mine: bool = id == all.net.me
		flags = (all.voice.flags() if mine else friends.flags_of(id)) & 3
		var holds := 0
		if main.ritual:
			holds = int(main.ritual.state().z if mine else friends.rite_of(id).z)
		var land := ""
		var far := ""
		arrow.visible = false
		var me: Vector3 = main.walker.position
		if all.columns < 4 and (mine or friends.all.has(id) and not friends.all[id].rows.is_empty()):
			var p: Vector3 = me if mine else friends.all[id].rows[-1][1]
			at = Vector2(p.x, p.z)
			land = (
				"Island"
				if main.within(p)
				else (
					tr("PLACE_KINGDOM")
					if main.golden_at(p)
					else (
						"Desert"
						if main.space_at(p) == 2
						else (
							"Arena"
							if main.space_at(p) >= main.ARENA
							else (
								tr("PLACE_SANCTUARY")
								if main.space_at(p) == 3
								else "Red land" if main.share_at(p.x, p.z) > 0.5 else "Highland"
							)
						)
					)
				)
			)
			if not mine and main.meets(id, p, me):
				var d := at.distance_to(Vector2(me.x, me.z))
				far = "%d m" % roundi(d) if roundi(d) < 1000 else "%.1f km" % (d / 1000.0)
				arrow.visible = d > 3.0
		var who: String = all.net.players[id].name if here else main.menu.player_name()
		var new := [who, mine, flags, all.net.players[id].ping if here else -1, holds, land, far, room]
		var on: Array = all.under() if all.points else []
		new.append(on[1] if on and on[0] is int and on[0] == id else null)
		new.append(all.sure[1] if all.sure and all.sure[0] == id else "")
		if new != has:
			has = new
			size = room
			queue_redraw()

	func _draw() -> void:
		if has.is_empty():
			return
		var mine: bool = has[1]
		var y := size.y * 0.5
		var full: bool = all.columns == 1
		var letters := 19 if size.y > 30.0 else 17
		# the plate, with the same broken corner
		var e := size
		var c := 8.0
		var left := Color(INK, 0.17 if mine else 0.07)
		var right := Color(INK, 0.06 if mine else 0.03)
		if flags & 2:
			left = Color(GOLD, 0.26)
		draw_polygon(
			PackedVector2Array([Vector2.ZERO, Vector2(e.x, 0), Vector2(e.x, e.y - c), Vector2(e.x - c, e.y), Vector2(0, e.y)]),
			PackedColorArray([left, right, right, right, left])
		)
		if mine:
			draw_rect(Rect2(0, 0, 3, e.y), GOLD)
		var s: Array = Friends.show_sign(flags)
		draw_texture_rect(Friends.sign_(s[0]), Rect2(11, y - 10, 20, 20), false, s[1])
		if has[8] != null:  # the host points at them
			for n in 2:
				var what: String = ["Ban", "Kick"][n]
				var again: bool = has[9] == what
				var r := Rect2(e.x - (BUTTON + 4.0) * (n + 1) - 2.0, 4.0, BUTTON, e.y - 8.0)
				all.button(self, r, "Sure?" if again else what, has[8] == what, again)
			arrow.visible = false
			all.write(self, all.fit(has[0], all.font, letters, e.x - 2.0 * BUTTON - 70.0), 40.0, y, letters, INK, all.font)
			return
		# from the right: connection, shards, place; the name takes what is left
		var x := e.x - 12.0
		connection(x, y)
		x -= 88.0 if all.columns < 4 else 50.0
		shards(has[4], x, y, full)
		x -= 78.0 if full else 42.0
		var soft := Color(INK, 0.80)
		if all.columns < 4:
			arrow.position = Vector2(x - 18.0, y - 7.5)
			all.write(self, has[6], x - 24.0, y, 16, soft, all.thin, true)
			x -= 160.0 if full else 84.0
			if full:
				all.write(self, has[5], x, y, 16, soft, all.thin)
		all.write(self, all.fit(has[0], all.font, letters, x - 50.0), 40.0, y, letters, GOLD if mine else INK, all.font)

	func connection(x: float, y: float) -> void:
		if not all.net.players.has(id):
			return
		if id == 1:
			all.write(self, "Host", x, y, 16, Color(INK, 0.80), all.font, true)
			return
		var ping: int = has[3]
		var good := 0 if ping < 0 else 4 if ping < 80 else 3 if ping < 160 else 2 if ping < 300 else 1
		var c: Color = [INK, Color("#ff9a7c"), Color("#ff9a7c"), Color("#f5cc6e"), Color("#b5e09a")][good]
		for i in 4:
			var h := 4.0 + 3.0 * i
			draw_rect(Rect2(x - 15.0 + 4.0 * i, y + 6.0 - h, 3.0, h), c if i < good else Color(INK, 0.22))
		if all.columns < 4:
			all.write(self, "..." if ping < 0 else "%d ms" % ping, x - 22.0, y, 15, Color(INK, 0.80), all.thin, true)

	func shards(n: int, x: float, y: float, full: bool) -> void:  # up to five beside each other, more as one and the number
		if n <= 0:
			return
		var single := full and n <= 5
		if not single and n > 1:
			x -= all.write(self, str(n), x, y, 16, INK, all.font, true) + 4.0
		for i in n if single else 1:
			draw_texture_rect(all.drawn("shard"), Rect2(x - 12.0 - 13.0 * i, y - 10.5, 12.6, 21.0), false)
