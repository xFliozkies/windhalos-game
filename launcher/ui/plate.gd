extends BaseButton
# A button with the broken corners of this world. full: the one thing one came for. Otherwise only its edge.
const INK := Color(0.97, 0.95, 0.90)
const GOLD := Color(0.95, 0.83, 0.58)
const DARK := Color(0.13, 0.13, 0.12)
var text := "":
	set(t):
		text = t
		queue_redraw()
var small := "":  # a second, quieter word beside the first
	set(t):
		small = t
		queue_redraw()
var full := false
var font: Font
var letters := 26
var warm := 0.0
var sheen := 1.0


func _init(f: Font, t: String, big: bool, wide: Vector2) -> void:
	font = f
	text = t
	full = big
	size = wide
	letters = 34 if big else 24
	pivot_offset = wide / 2.0
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL
	mouse_entered.connect(func() -> void: sheen = 0.0)


func _process(dt: float) -> void:
	var want := 1.0 if (is_hovered() or has_focus()) and not disabled else 0.0
	var s := 0.975 if button_pressed and not disabled else 1.0
	if absf(want - warm) > 0.002 or sheen < 1.0 or absf(scale.x - s) > 0.0005:
		warm = lerpf(warm, want, 1.0 - exp(-14.0 * dt))
		sheen = minf(sheen + dt * 1.9, 1.0)
		scale = Vector2.ONE * lerpf(scale.x, s, 1.0 - exp(-26.0 * dt))
		queue_redraw()


func shape(grow := 0.0) -> PackedVector2Array:
	var a := Vector2(-grow, -grow)
	var b := size + Vector2(grow, grow)
	var c := minf(size.y * 0.26, 18.0)
	return PackedVector2Array(
		[Vector2(a.x + c, a.y), Vector2(b.x, a.y), Vector2(b.x, b.y - c), Vector2(b.x - c, b.y), Vector2(a.x, b.y), Vector2(a.x, a.y + c)]
	)


func _draw() -> void:
	var fade := 0.45 if disabled else 1.0
	var p := shape()
	var word := INK
	if full:
		var gold := Color(GOLD.lerp(Color(1.0, 0.93, 0.74), warm), fade)
		draw_colored_polygon(p, gold)
		if not disabled:  # smooth edges for the cut corners
			var rim := p.duplicate()
			rim.append(p[0])
			draw_polyline(rim, gold, 1.0, true)
		if sheen < 1.0:
			var x := lerpf(-60.0, size.x + 60.0, sheen)
			var band := PackedVector2Array([Vector2(x, 0), Vector2(x + 46, 0), Vector2(x + 16, size.y), Vector2(x - 30, size.y)])
			for q in Geometry2D.intersect_polygons(p, band):
				draw_colored_polygon(q, Color(1, 1, 1, 0.34 * (1.0 - sheen)))
		word = DARK
	else:
		draw_colored_polygon(p, Color(INK, lerpf(0.08, 0.20, warm)))
		var ring := p.duplicate()
		ring.append(p[0])
		draw_polyline(ring, Color(INK, lerpf(0.55, 1.0, warm) * fade), 1.5, true)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	var w2 := font.get_string_size(small, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 14.0 if small != "" else 0.0
	var at := Vector2((size.x - w - w2) / 2.0, size.y / 2.0 + (font.get_ascent(letters) - font.get_descent(letters)) / 2.0)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Color(word, fade))
	if small != "":
		draw_string(font, at + Vector2(w + 14.0, 0), small, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(word, 0.75 * fade))
	if has_focus() and full:
		var edge := shape(4.0)
		edge.append(edge[0])
		draw_polyline(edge, Color(INK, 0.8), 1.5, true)
