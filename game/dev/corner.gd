extends Control
# What stands in the corners while one plays on: what a command answered, for a moment, and what a frame costs, if one asked for it.
# Letters straight on the picture with a soft shadow, no box behind them.
const STAYS := 5.0  # seconds
const MANY := 150  # frames in the small curve
var dev: CanvasLayer
var says := ""
var left := 0.0
var costs := false
var due := 0.0
var lines: Array[String] = []
var fps := ""


func _init(d: CanvasLayer) -> void:
	dev = d
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)


func tell(t: String) -> void:
	says = t
	left = STAYS
	queue_redraw()


func measure(on: bool) -> void:
	costs = on
	due = 0.0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), on)
	queue_redraw()


func write(t: String, at: Vector2, s: int, c: Color, f: Font) -> void:
	draw_string_outline(f, at + Vector2(0, 1), t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, 9, Color(0.03, 0.05, 0.08, 0.16 * c.a))
	draw_string_outline(f, at + Vector2(0, 1), t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, 4, Color(0.03, 0.05, 0.08, 0.42 * c.a))
	draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, c)


func _draw() -> void:
	var font: Font = dev.main.menu.font
	if left > 0.0:
		var a := clampf(left / 0.6, 0.0, 1.0)
		var rows := says.split("\n")
		for i in rows.size():
			write(rows[i], Vector2(40, size.y - 60 - 30 * (rows.size() - 1 - i)), 23, Color(dev.INK, a), font)
	if not costs:
		return
	write(fps, Vector2(38, 72), 52, dev.INK, font)
	var x := font.get_string_size(fps, HORIZONTAL_ALIGNMENT_LEFT, -1, 52).x
	write("FPS", Vector2(46 + x, 72), 22, Color(dev.INK, 0.85), font)
	for i in lines.size():
		write(lines[i], Vector2(40, 164 + 27 * i), 19, Color(dev.INK, 0.92), font)
	# the last frames, high is slow; those that miss 144 FPS are gold
	var times: PackedFloat32Array = dev.parts.times.slice(-MANY)
	for i in times.size():
		var h := clampf(times[i] / 20.0, 0.04, 1.0) * 44.0
		draw_rect(Rect2(40 + i * 2.0, 132 - h, 2, h), dev.GOLD if times[i] > 6.95 else Color(dev.INK, 0.6))


func _process(dt: float) -> void:
	if left > 0.0:
		left -= dt / maxf(Engine.time_scale, 0.01)
		queue_redraw()
	if not costs:
		return
	due -= dt / maxf(Engine.time_scale, 0.01)
	if due <= 0.0:
		due = 0.25
		var n: Dictionary = dev.parts.costs()
		fps = str(int(n.fps))
		lines = [
			"%.1f ms the slowest of 100 frames" % n.worst,
			"%.1f ms graphics card" % n.card,
			"%.1f ms scripts at most" % n.scripts,
			"%d draw calls" % n.calls,
			"%.1f million triangles" % n.triangles
		]
		queue_redraw()
