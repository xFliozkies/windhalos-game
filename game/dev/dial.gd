extends Control
# One value, changed while one looks at the world: the palette is gone, a slim line stands at the bottom. A color has three lines: hue, strength, light.
# Mouse, or the arrow keys (Shift: ten times as far). Enter or a click into the world keeps it, Esc brings back what it was.
const HIGH := 230.0
const WIDE := 900.0
var dev: CanvasLayer
var font: Font
var thin: Font
var it := {}  # title, get, set, says, and low, high, whole, sky for a number; color: true for a color
var was: Variant
var parts: Array[float] = []  # of each line, 0 to 1
var at := 0
var drags := false
var shade: TextureRect
var ramps: Array[GradientTexture1D] = []


func _init(d: CanvasLayer) -> void:
	dev = d
	visible = false
	set_anchors_preset(PRESET_FULL_RECT)
	focus_mode = FOCUS_ALL


func begin(d: Dictionary) -> void:
	it = d
	if font == null:
		font = dev.main.menu.font
		thin = dev.main.menu.thin
		shade = dev.main.menu.shade(Color(0.03, 0.05, 0.08, 0.0), Color(0.03, 0.05, 0.08, 0.66), Vector2(0, 1))
		shade.show_behind_parent = true
		add_child(shade)
	was = it.get.call()
	at = 0
	drags = false
	visible = true
	read()
	ramp()
	grab_focus()


func end() -> void:
	visible = false
	drags = false
	release_focus()


func back() -> void:
	it.set.call(was)
	dev.close()


func color() -> bool:
	return it.get("color", false)


func read() -> void:
	if color():
		var c: Color = it.get.call()
		parts = [c.h, c.s, c.v]
	else:
		parts = [clampf(inverse_lerp(it.low, it.high, it.get.call()), 0.0, 1.0)]


func put(x: float) -> void:
	parts[at] = clampf(x, 0.0, 1.0)
	if color():
		it.set.call(Color.from_hsv(minf(parts[0], 0.9999), parts[1], parts[2]))
		ramp()
	else:
		var v := lerpf(it.low, it.high, parts[0])
		it.set.call(roundf(v) if it.get("whole", false) else v)
	queue_redraw()


func ramp() -> void:  # what a place on the line would give: the sky of each hour, or the color
	ramps.clear()
	if not color() and not it.get("sky", false):
		return
	for k in parts.size():
		var g := Gradient.new()
		var to := PackedColorArray()
		var where := PackedFloat32Array()
		var many := 24
		for i in many + 1:
			var x := i / float(many)
			where.append(x)
			if color():
				to.append(Color.from_hsv(x if k == 0 else parts[0], x if k == 1 else parts[1], x if k == 2 else parts[2]))
			else:
				var angle := fposmod((x * 24.0 - 6.0) * 15.0, 360.0)
				var c: Color = dev.main.day.at(angle, 1 if dev.main.share > 0.5 else 0).sky_low
				to.append(Color(minf(c.r, 1.0), minf(c.g, 1.0), minf(c.b, 1.0)).linear_to_srgb())
		g.offsets = where
		g.colors = to
		var t := GradientTexture1D.new()
		t.gradient = g
		t.width = 512
		ramps.append(t)


func line(k: int) -> Rect2:
	var wide := minf(WIDE, size.x - 120.0)
	return Rect2((size.x - wide) * 0.5, size.y - 104 - 34 * (parts.size() - 1 - k), wide, 12)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not e.pressed:
			drags = false
			return
		for k in parts.size():
			if line(k).grow_individual(30, 11, 30, 11).has_point(e.position):
				at = k
				drags = true
				put((e.position.x - line(k).position.x) / line(k).size.x)
				return
		if e.position.y < size.y - HIGH:
			dev.close()
	elif e is InputEventMouseMotion and drags:
		put((e.position.x - line(at).position.x) / line(at).size.x)
	elif e is InputEventKey and e.pressed:
		accept_event()
		var far := 0.05 if e.shift_pressed else 0.005
		if it.get("whole", false):
			far = 1.0 / (it.high - it.low)
		match e.keycode:
			KEY_LEFT, KEY_RIGHT:
				put(parts[at] + (far if e.keycode == KEY_RIGHT else -far))
			KEY_UP, KEY_DOWN:
				at = posmod(at + (1 if e.keycode == KEY_DOWN else -1), parts.size())
				queue_redraw()
			KEY_ENTER, KEY_KP_ENTER:
				dev.close()


func _process(_dt: float) -> void:
	if not visible:
		return
	if not drags and not color():
		read()
	shade.position = Vector2(0, size.y - HIGH - 130)
	shade.size = Vector2(size.x, HIGH + 130)
	queue_redraw()


func middle(t: String, x: float, y: float, s: int, c: Color, f: Font) -> void:
	draw_string(f, Vector2(x - f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x * 0.5, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, c)


func _draw() -> void:
	if it.is_empty():
		return
	var x := size.x * 0.5
	var top := line(0).position.y
	middle(it.title, x, top - 72, 21, Color(dev.INK, 0.85), thin)
	middle(it.says.call(it.get.call()), x, top - 26, 44, dev.INK, font)
	for k in parts.size():
		var r := line(k)
		var knob := Vector2(r.position.x + r.size.x * parts[k], r.get_center().y)
		if ramps.size() > k:
			draw_texture_rect(ramps[k], r, false)
		else:
			var thin_ := Rect2(r.position.x, r.position.y + 4, r.size.x, 4)
			draw_rect(thin_, Color(dev.INK, 0.35))
			draw_rect(Rect2(thin_.position, Vector2(r.size.x * parts[k], 4)), dev.GOLD)
		if parts.size() > 1:
			var n: String = ["Hue", "Strength", "Light"][k]
			var w := thin.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
			draw_string(
				thin, Vector2(r.position.x - w - 26, r.end.y + 1), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, dev.GOLD if k == at else dev.INK
			)
		draw_circle(knob + Vector2(0, 1.5), 13.0, Color(0, 0, 0, 0.28), true, -1.0, true)
		draw_circle(knob, 11.0, dev.INK, true, -1.0, true)
		if color() and k == at:
			draw_circle(knob, 7.0, Color.from_hsv(parts[0], parts[1], parts[2]), true, -1.0, true)
	middle("Enter keeps it       Esc brings back %s" % it.says.call(was), x, size.y - 44, 19, Color(dev.INK, 0.8), thin)
