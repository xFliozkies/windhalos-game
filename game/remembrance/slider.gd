extends Control
# A sliding puzzle of sandstone, drawn by script alone: 3 x 3 is one mural of the lost kingdom, 4 x 4 the numbers 1 to 15 as Egypt wrote them.
#     setup(size, cells, reference)    shows a board. cells: the stone at each place, row by row, 0 is the gap; 1, 2, 3 ... 0 is solved. Once more with other cells: the stones glide there
#     moved(index)                     somebody pushes the stone at this place into the gap. Nothing moves by itself: whoever holds the rules answers with setup()
#     painted()                        the picture is finished. Only for who draws the board into a picture of their own, once
# With reference it is the whole picture, only to look at; cells may be empty then.
# The mouse pushes the stone under it. Arrows or A D W S push a stone that way, while the board has the focus.
# All of it is painted once on a sheet, one small job in each picture, because at once it would hold the game for 20 ms. The stones only show their part of the sheet.
signal moved(index: int)
signal painted

const WAYS := {
	KEY_LEFT: Vector2i.LEFT,
	KEY_A: Vector2i.LEFT,
	KEY_RIGHT: Vector2i.RIGHT,
	KEY_D: Vector2i.RIGHT,
	KEY_UP: Vector2i.UP,
	KEY_W: Vector2i.UP,
	KEY_DOWN: Vector2i.DOWN,
	KEY_S: Vector2i.DOWN,
}
const EDGE := 0.05  # the frame, as a part of the board
const JOINT := 0.005  # between two stones
const QUICK := 16.0  # how fast a stone glides
const SAND := Color(0.80, 0.63, 0.41)
const PALE := Color(0.93, 0.79, 0.56)
const SHADE := Color(0.62, 0.44, 0.27)
const DARK := Color(0.27, 0.16, 0.09)
const PIT := Color(0.13, 0.085, 0.055)
const BLUE := Color(0.13, 0.33, 0.47)
const TEAL := Color(0.20, 0.52, 0.51)
const RED := Color(0.65, 0.26, 0.15)
const GOLD := Color(0.94, 0.71, 0.29)
const GREEN := Color(0.36, 0.44, 0.20)
static var grain: NoiseTexture2D  # wear of the stone, one for all boards; the engine makes it on a thread

var calm := false  # little motion: stones do not glide
var wide := 0
var whole := false
var cells: Array[int] = []
var stones := {}  # number: its Control
var spots := {}  # number: where it is now, in cells
var hover := -1
var sheet := SubViewport.new()  # the solved board with its frame
var pen := Control.new()  # paints on it
var jobs: Array[Callable] = []  # still to paint
var job := Callable()
var done := false  # the sheet is finished; until then the board is a dark slab
var zero := Vector2.ZERO  # where the picture begins on the sheet, and how long 1 is
var unit := 1.0


func _init() -> void:
	custom_minimum_size = Vector2(480, 480)
	set_process(false)
	sheet.disable_3d = true
	sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED
	sheet.add_child(pen)
	add_child(sheet)
	pen.draw.connect(draw_job)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	mouse_exited.connect(point.bind(-1))
	if grain:
		return
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.36, 0.60, 0.74, 1.0])
	ramp.colors = PackedColorArray([Color(DARK, 0.55), Color(DARK, 0.05), Color(PALE, 0.04), Color(PALE, 0.42), Color(SAND, 0.75)])
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.022
	noise.fractal_octaves = 6
	noise.fractal_gain = 0.62
	grain = NoiseTexture2D.new()
	grain.color_ramp = ramp
	grain.noise = noise


func setup(size_: int, cells_: Array, reference: bool) -> void:
	var solved: Array[int] = []
	for i in size_ * size_:
		solved.append((i + 1) % (size_ * size_))
	var next: Array[int] = []
	for c: Variant in cells_:
		next.append(int(c))  # JSON knows only floats
	if reference:
		next = solved
	var one_each := next.duplicate()
	one_each.sort()
	if not size_ in [3, 4] or one_each != range(size_ * size_):
		push_error("slider: no board of %d with %s" % [size_, cells_])
		return
	cells = next
	if size_ != wide or reference != whole:
		wide = size_
		whole = reference
		build()
	mouse_filter = Control.MOUSE_FILTER_IGNORE if whole else Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE if whole else Control.FOCUS_ALL
	set_process(true)
	point(hover)


func build() -> void:
	for s: Control in stones.values():
		s.queue_free()
	stones.clear()
	spots.clear()
	for n: int in [] if whole else range(1, wide * wide):
		var s := Control.new()
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.draw.connect(draw_stone.bind(s, n))
		add_child(s)
		stones[n] = s
		spots[n] = Vector2(place(cells.find(n)))
	paint()


func place(i: int) -> Vector2i:
	return Vector2i(i % wide, i / wide)


func board() -> Rect2:  # with its frame
	var s := floorf(minf(size.x, size.y))
	return Rect2(((size - Vector2(s, s)) * 0.5).floor(), Vector2(s, s))


func inner() -> Rect2:  # where the stones lie: each a whole number of points wide, so that all are sharp
	var b := board()
	var s := floorf(b.size.x * (1.0 - EDGE * 2.0) / wide) * wide
	return Rect2(b.position + ((b.size - Vector2(s, s)) * 0.5).floor(), Vector2(s, s))


func joint() -> float:
	return maxf(roundf(inner().size.x * JOINT * 0.5), 1.0) * 2.0


func lay() -> void:
	var r := inner()
	var step := r.size.x / wide
	for n: int in stones:
		var s: Control = stones[n]
		s.position = r.position + spots[n] * step + Vector2.ONE * joint() * 0.5
		s.size = Vector2.ONE * maxf(step - joint(), 0.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_ENTER_TREE:
		paint()
	elif what == NOTIFICATION_EXIT_TREE and beat().is_connected(work):
		beat().disconnect(work)


func paint() -> void:  # begins the sheet anew
	if wide == 0 or not is_inside_tree() or size.x < 16.0 or size.y < 16.0:
		return
	lay()
	show_sheet(false)
	var side := clampi(roundi(board().size.x * get_viewport_transform().get_scale().x), 256, 2048)
	sheet.size = Vector2i(side, side)
	sheet.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	jobs.assign([sky, winged_sun, hills, houses, towers, palace, bridge, water, falls, left_bank, right_bank] if wide == 3 else [ground])
	jobs.append_array([wear, cracks, rims])
	if wide == 4:
		for n in range(1, 16):
			jobs.append(number.bind(n))
	for i in 4:
		jobs.append(frame.bind(i))
	jobs.append(frame_lines)
	if not beat().is_connected(work):
		beat().connect(work)
	work()


func show_sheet(on: bool) -> void:
	done = on
	queue_redraw()
	for s: Control in stones.values():
		s.visible = on
		s.queue_redraw()


func beat() -> Signal:  # after each picture; without a screen there are none
	return get_tree().process_frame if DisplayServer.get_name() == "headless" else RenderingServer.frame_post_draw


func work() -> void:  # one job after each picture
	if jobs.is_empty():
		beat().disconnect(work)
		show_sheet(true)
		painted.emit()
		return
	if jobs[0] == wear and grain.get_image() == null:  # the thread still makes it
		return
	job = jobs.pop_front()
	pen.queue_redraw()
	sheet.render_target_update_mode = SubViewport.UPDATE_ONCE


func _process(dt: float) -> void:
	var rest := false
	for n: int in stones:
		var goal := Vector2(place(cells.find(n)))
		var at: Vector2 = spots[n].lerp(goal, 1.0 - exp(-dt * QUICK))
		if calm or at.distance_to(goal) < 0.004:
			at = goal
		rest = rest or at != goal
		spots[n] = at
	lay()
	set_process(rest)


func may(i: int) -> bool:  # does the stone at this place lie beside the gap
	if whole or i < 0:
		return false
	var d := (place(i) - place(cells.find(0))).abs()
	return d.x + d.y == 1


func under(at: Vector2) -> int:  # the place there, or -1
	if wide == 0 or not inner().has_point(at):
		return -1
	var r := inner()
	var c := Vector2i((at - r.position) / r.size.x * wide)
	return c.y * wide + c.x


func point(i: int) -> void:  # the stone one could push there grows a little lighter
	hover = i
	var on: int = cells[i] if i < cells.size() and may(i) else 0
	for n: int in stones:
		stones[n].modulate = Color(1.13, 1.11, 1.06) if n == on else Color.WHITE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if on else Control.CURSOR_ARROW


func _gui_input(e: InputEvent) -> void:
	if whole or wide == 0:
		return
	if e is InputEventMouseMotion:
		point(under(e.position))
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		var i := under(e.position)
		if may(i):
			moved.emit(i)
	elif e is InputEventKey and e.pressed and e.physical_keycode in WAYS:
		accept_event()  # also at the edge, or the focus would leave the board
		var from: Vector2i = place(cells.find(0)) - WAYS[e.physical_keycode]
		if not e.echo and Rect2i(0, 0, wide, wide).has_point(from):
			moved.emit(from.y * wide + from.x)


# ---- drawing. x to the right and y downwards, from 0 to 1 over the whole picture


func to(x: float, y: float) -> Vector2:
	return zero + Vector2(x, y) * unit


func carve(points: PackedVector2Array, line := 0.0032, c := DARK) -> void:  # a line cut into the stone: its lower edge catches the light
	pen.draw_set_transform(Vector2.ONE * maxf(line * unit * 0.6, 0.8))
	pen.draw_polyline(points, Color(PALE, 0.55), line * unit, true)
	pen.draw_set_transform(Vector2.ZERO)
	pen.draw_polyline(points, c, line * unit, true)


func shape(points: PackedVector2Array, c: Color, line := 0.0032) -> void:  # points from 0 to 1
	var all := PackedVector2Array()
	for p in points:
		all.append(to(p.x, p.y))
	pen.draw_colored_polygon(all, c)
	if line > 0.0:
		all.append(all[0])
		carve(all, line)


func box(x: float, y: float, w: float, h: float, c: Color, line := 0.0032) -> void:  # like shape(), but at a quarter of its cost
	var r := Rect2(to(x, y), Vector2(w, h) * unit)
	pen.draw_rect(r, c)
	if line > 0.0:
		pen.draw_rect(Rect2(r.position + Vector2.ONE * maxf(line * unit * 0.6, 0.8), r.size), Color(PALE, 0.55), false, line * unit, true)
		pen.draw_rect(r, DARK, false, line * unit, true)


func bow(x: float, y: float, rx: float, ry: float, from := 0.0, till := TAU) -> PackedVector2Array:  # a part of a round, clockwise, 0 is to the right
	var all := PackedVector2Array()
	var many := ceili(absf(till - from) * 7.0)
	for i in many + (0 if is_equal_approx(till - from, TAU) else 1):
		var a := lerpf(from, till, float(i) / many)
		all.append(Vector2(x + cos(a) * rx, y + sin(a) * ry))
	return all


func door(x: float, y: float, w: float, h: float, c := DARK) -> void:  # x: its middle, y: its foot
	var all := bow(x, y - h + w * 0.5, w * 0.5, w * 0.5, PI, TAU)
	all.append(Vector2(x + w * 0.5, y))
	all.append(Vector2(x - w * 0.5, y))
	shape(all, c, 0.002)


func dome(x: float, y: float, r: float, c: Color) -> void:
	box(x - r * 1.06, y - r * 0.02, r * 2.12, r * 0.20, GOLD, 0.0025)
	shape(bow(x, y, r, r * 1.08, PI, TAU), c)
	for k: float in [-0.62, -0.22, 0.22, 0.62]:  # its ribs
		var rib := PackedVector2Array()
		for i in 9:
			var a := i / 8.0 * PI * 0.5
			rib.append(to(x + k * r * cos(a), y - r * 1.06 * sin(a)))
		pen.draw_polyline(rib, Color(PALE, 0.5), 0.0028 * unit, true)
	box(x - r * 0.03, y - r * 1.36, r * 0.06, r * 0.30, GOLD, 0.0015)
	shape(bow(x, y - r * 1.42, r * 0.09, r * 0.09), GOLD, 0.0015)


func tower(x: float, foot: float, top: float, w: float) -> void:
	box(x - w * 0.5, top, w, foot - top, PALE)
	box(x + w * 0.18, top, w * 0.32, foot - top, SHADE, 0.0)
	box(x - w * 0.68, top - 0.012, w * 1.36, 0.016, GOLD, 0.0025)
	dome(x, top - 0.016, w * 0.50, TEAL)
	door(x, top + 0.065, w * 0.34, 0.040)
	box(x - w * 0.5, (top + foot) * 0.5, w, 0.012, RED, 0.002)


func obelisk(x: float, foot: float, top: float, w: float) -> void:
	shape(
		PackedVector2Array(
			[Vector2(x - w * 0.5, foot), Vector2(x - w * 0.36, top), Vector2(x + w * 0.36, top), Vector2(x + w * 0.5, foot)]
		),
		SAND
	)
	shape(PackedVector2Array([Vector2(x - w * 0.36, top), Vector2(x, top - w), Vector2(x + w * 0.36, top)]), GOLD)
	for i in 5:
		var y := lerpf(top + 0.022, foot - 0.03, i / 4.0)
		if i % 2:
			box(x - w * 0.18, y, w * 0.36, 0.007, DARK, 0.0)
		else:
			shape(bow(x, y, w * 0.17, w * 0.17), DARK, 0.0)


func house(x: float, foot: float, w: float, h: float, c: Color) -> void:
	box(x, foot - h, w, h, c)
	box(x + w * 0.78, foot - h, w * 0.22, h, Color(SHADE, 0.75), 0.0)
	box(x - 0.004, foot - h - 0.008, w + 0.008, 0.012, PALE, 0.002)
	for i in 2:
		door(x + w * (0.25 + 0.32 * i), foot - h + 0.044, 0.014, 0.024)


func palm(x: float, foot: float, h: float, lean: float) -> void:
	var trunk := PackedVector2Array()
	for side: float in [-1.0, 1.0]:
		for i in 6:
			var t := i / 5.0 if side < 0.0 else 1.0 - i / 5.0
			trunk.append(Vector2(x + lean * t * t + side * lerpf(0.008, 0.005, t), foot - h * t))
	shape(trunk, SHADE)
	for i in 7:
		var a := lerpf(-PI * 1.10, PI * 0.10, i / 6.0)
		var way := Vector2(cos(a), sin(a) * 0.62) * h * 0.58
		var leaf := PackedVector2Array()
		for side: float in [-1.0, 1.0]:
			for k in 7:
				var t := k / 6.0 if side < 0.0 else 1.0 - k / 6.0
				if side > 0.0 and (k == 0 or k == 6):  # the two ends are there already
					continue
				leaf.append(
					(
						Vector2(x + lean, foot - h)
						+ way * t
						+ Vector2(0, h * 0.40 * t * t * absf(cos(a)))
						+ way.orthogonal() * side * 0.13 * sin(t * PI)
					)
				)
		shape(leaf, GREEN if i % 2 else GREEN.lightened(0.16), 0.002)
	for k: float in [-0.009, 0.009]:
		shape(bow(x + lean + k, foot - h + 0.010, 0.008, 0.008), RED, 0.0015)


func star(x: float, y: float, r: float) -> void:  # five thin rays, as on the ceilings of the tombs
	var all := PackedVector2Array()
	for i in 10:
		var a := i * PI / 5.0 - PI * 0.5
		all.append(Vector2(x, y) + Vector2(cos(a), sin(a)) * (r * 0.30 if i % 2 else r))
	shape(all, GOLD, 0.0018)


func bird(x: float, y: float, s: float) -> void:
	var all := PackedVector2Array()
	for p: Vector2 in [
		Vector2(-1, -0.42),
		Vector2(-0.42, -0.34),
		Vector2(0, 0.02),
		Vector2(0.42, -0.34),
		Vector2(1, -0.42),
		Vector2(0.46, -0.08),
		Vector2(0.10, 0.24),
		Vector2(0, 0.62),
		Vector2(-0.10, 0.24),
		Vector2(-0.46, -0.08)
	]:
		all.append(Vector2(x, y) + p * s)
	shape(all, PALE, 0.0022)


func winged_sun() -> void:
	var x := 0.5
	var y := 0.135
	for side: float in [-1.0, 1.0]:
		for row: Array in [[9, 0.300, RED], [7, 0.215, TEAL], [5, 0.135, GOLD]]:  # feathers, the longest first
			for i: int in row[0]:
				var a: float = lerpf(0.62, -0.10, i / (row[0] - 1.0))
				var way: Vector2 = Vector2(cos(a) * side, sin(a)) * row[1] * lerpf(0.62, 1.0, i / (row[0] - 1.0))
				var over := way.orthogonal().normalized() * 0.013
				var tip := Vector2(x, y) + way
				var foot := Vector2(x, y) + way * 0.2
				var c: Color = row[2]
				shape(
					PackedVector2Array([foot - over * 0.6, tip - over, tip + way.normalized() * 0.013, tip + over, foot + over * 0.6]),
					c if i % 2 else c.lightened(0.14),
					0.002
				)
	for i in 9:  # its light falls on the dome
		var a := lerpf(PI * 0.24, PI * 0.76, i / 8.0)
		pen.draw_line(to(x + cos(a) * 0.07, y + sin(a) * 0.07), to(x + cos(a) * 0.15, y + sin(a) * 0.15), GOLD, 0.004 * unit, true)
	shape(bow(x, y, 0.066, 0.066), GOLD, 0.004)
	shape(bow(x, y, 0.047, 0.047), RED, 0.003)


func boat(x: float, y: float) -> void:
	box(x - 0.003, y - 0.115, 0.006, 0.115, SHADE, 0.002)
	shape(
		PackedVector2Array(
			[Vector2(x + 0.006, y - 0.110), Vector2(x + 0.066, y - 0.050), Vector2(x + 0.058, y - 0.018), Vector2(x + 0.006, y - 0.022)]
		),
		PALE
	)
	shape(PackedVector2Array([Vector2(x - 0.010, y - 0.100), Vector2(x - 0.010, y - 0.022), Vector2(x - 0.046, y - 0.022)]), RED)
	var hull := bow(x, y - 0.018, 0.085, 0.040, PI * 0.96, PI * 0.04)
	hull.append(Vector2(x + 0.100, y - 0.050))
	hull.append(Vector2(x + 0.060, y - 0.008))
	hull.append(Vector2(x - 0.060, y - 0.008))
	hull.append(Vector2(x - 0.100, y - 0.050))
	shape(hull, GOLD)


func sky() -> void:
	var corners := PackedVector2Array([to(0, 0), to(1, 0), to(1, 0.66), to(0, 0.66)])
	pen.draw_polygon(corners, PackedColorArray([BLUE, BLUE, PALE, PALE]))
	for s: Vector3 in [
		Vector3(0.27, 0.06, 0.020),
		Vector3(0.05, 0.24, 0.018),
		Vector3(0.24, 0.29, 0.014),
		Vector3(0.40, 0.05, 0.015),
		Vector3(0.62, 0.05, 0.017),
		Vector3(0.76, 0.06, 0.014),
		Vector3(0.94, 0.27, 0.017)
	]:
		star(s.x, s.y, s.z)
	var moon := bow(0.115, 0.115, 0.062, 0.062, 0.649, TAU - 1.215)  # both rounds end where they meet
	var bite := bow(0.146, 0.106, 0.050, 0.050, 1.194, TAU - 1.760)
	bite.reverse()
	moon.append_array(bite.slice(1, -1))
	shape(moon, PALE, 0.004)
	for b: Vector3 in [Vector3(0.90, 0.09, 0.042), Vector3(0.80, 0.145, 0.030), Vector3(0.93, 0.185, 0.026)]:
		bird(b.x, b.y, b.z)


func hills() -> void:  # far away: the stepped one on the left, two pyramids on the right
	for i in 5:
		box(0.015 + i * 0.026, 0.56 - (i + 1) * 0.038, 0.25 - i * 0.052, 0.038, SAND if i % 2 else PALE)
		box(0.022 + i * 0.026, 0.56 - (i + 1) * 0.038 - 0.007, 0.236 - i * 0.052, 0.010, GREEN, 0.0015)
	for p: Vector3 in [Vector3(0.93, 0.40, 0.17), Vector3(0.79, 0.44, 0.12)]:
		shape(PackedVector2Array([Vector2(p.x - p.z, 0.60), Vector2(p.x, p.y), Vector2(p.x + p.z, 0.60)]), PALE)
		shape(PackedVector2Array([Vector2(p.x, p.y), Vector2(p.x + p.z, 0.60), Vector2(p.x + p.z * 0.25, 0.60)]), SHADE)


func houses() -> void:
	for h: Array in [
		[0.0, 0.10, 0.10, SAND],
		[0.09, 0.07, 0.14, PALE],
		[0.24, 0.08, 0.11, SAND],
		[0.68, 0.08, 0.12, PALE],
		[0.84, 0.08, 0.14, SAND],
		[0.91, 0.09, 0.09, PALE]
	]:
		house(h[0], 0.68, h[1], h[2], h[3])


func towers() -> void:
	tower(0.205, 0.68, 0.45, 0.050)
	tower(0.800, 0.68, 0.43, 0.050)
	obelisk(0.302, 0.68, 0.42, 0.030)
	obelisk(0.698, 0.68, 0.42, 0.030)
	tower(0.355, 0.68, 0.43, 0.040)
	tower(0.645, 0.68, 0.43, 0.040)


func palace() -> void:
	box(0.372, 0.47, 0.256, 0.21, PALE)
	box(0.362, 0.462, 0.276, 0.018, GOLD, 0.0025)
	dome(0.5, 0.445, 0.105, TEAL)
	for i in 8:  # a band of lozenges under the roof
		var x := 0.388 + i * 0.032
		shape(
			PackedVector2Array([Vector2(x - 0.012, 0.497), Vector2(x, 0.486), Vector2(x + 0.012, 0.497), Vector2(x, 0.508)]),
			RED if i % 2 else BLUE,
			0.0018
		)
	for i in 6:
		if i != 2 and i != 3:
			door(0.394 + i * 0.0424, 0.67, 0.026, 0.13)
	door(0.5, 0.68, 0.070, 0.155, GOLD)
	door(0.5, 0.68, 0.050, 0.138)
	for i in 5:  # columns
		var x: float = [0.373, 0.415, 0.452, 0.548, 0.585][i]
		box(x - 0.005, 0.535, 0.010, 0.145, SAND, 0.002)
		shape(
			PackedVector2Array(
				[Vector2(x - 0.005, 0.540), Vector2(x - 0.012, 0.522), Vector2(x + 0.012, 0.522), Vector2(x + 0.005, 0.540)]
			),
			TEAL,
			0.0018
		)


func bridge() -> void:  # it carries the water of the city
	box(-0.01, 0.68, 1.02, 0.115, SAND)
	box(-0.01, 0.672, 1.02, 0.016, PALE, 0.0025)
	for i in 15:
		if i != 7:
			door(0.0333 + i * 0.06667, 0.795, 0.040, 0.082, SHADE.darkened(0.35))


func water() -> void:
	box(-0.01, 0.795, 1.02, 0.215, TEAL)
	for i in 7:  # waves, as the sign for water
		var wave := PackedVector2Array()
		for k in 61:
			wave.append(to(k / 60.0, 0.822 + i * 0.026 + (0.0045 if k % 2 else -0.0045)))
		carve(wave, 0.0030, BLUE)


func falls() -> void:
	for x: float in [0.233, 0.367, 0.633, 0.767]:
		box(x - 0.017, 0.690, 0.034, 0.130, Color(0.56, 0.78, 0.74), 0.0025)
		for k: float in [-0.008, 0.0, 0.008]:
			pen.draw_line(to(x + k, 0.695), to(x + k, 0.815), Color(0.90, 0.95, 0.86), 0.0028 * unit, true)
		shape(bow(x, 0.822, 0.030, 0.010), Color(0.90, 0.95, 0.86), 0.002)
	for i in 6:  # the stair from the gate into the water
		box(0.455 - i * 0.012, 0.69 + i * 0.030, 0.09 + i * 0.024, 0.030, PALE if i % 2 else SAND)


func left_bank() -> void:
	shape(bow(0.03, 1.01, 0.27, 0.105, PI, TAU), GREEN.darkened(0.12))
	palm(0.055, 0.945, 0.190, 0.018)
	palm(0.170, 0.955, 0.140, -0.014)


func right_bank() -> void:
	shape(bow(1.02, 1.01, 0.19, 0.075, PI, TAU), GREEN.darkened(0.12))
	palm(0.955, 0.965, 0.170, -0.016)
	boat(0.770, 0.935)
	for l: Vector2 in [Vector2(0.345, 0.965), Vector2(0.405, 0.935), Vector2(0.600, 0.960)]:  # lotus
		for k: float in [-0.9, 0.9, -0.45, 0.45, 0.0]:
			var way := Vector2(sin(k), -cos(k)) * 0.034
			shape(
				PackedVector2Array([l, l + way * 0.6 - way.orthogonal() * 0.26, l + way, l + way * 0.6 + way.orthogonal() * 0.26]),
				PALE if absf(k) != 0.45 else Color(0.80, 0.50, 0.42),
				0.0018
			)


func ground() -> void:
	box(0, 0, 1, 1, SAND, 0.0)


func wear() -> void:
	pen.draw_texture_rect(grain, Rect2(zero, Vector2(unit, unit)), false)


func rims() -> void:  # the edges of the stones: light from above on the left
	var many := 1 if whole and wide == 3 else wide  # the mural as it once was is one piece
	var a := unit / many
	var gap := joint() * unit / inner().size.x
	var bevel := maxf(unit * 0.006, 1.5)
	for i in many * many:
		var cell := Rect2(zero + Vector2(i % many, i / many) * a, Vector2(a, a))
		if i == 15:
			pit(cell)
			continue
		pen.draw_rect(cell, PIT, false, gap)
		var from := cell.position + Vector2(gap, gap) * 0.5
		var till := cell.end - Vector2(gap, gap) * 0.5
		var right := Vector2(till.x, from.y)
		var left := Vector2(from.x, till.y)
		var x := Vector2(bevel, 0)
		var y := Vector2(0, bevel)
		pen.draw_colored_polygon(
			PackedVector2Array([from, right, right - x + y, from + x + y, left + x - y, left]), Color(1.0, 0.92, 0.74, 0.50)
		)
		pen.draw_colored_polygon(
			PackedVector2Array([till, left, left + x - y, till - x - y, right - x + y, right]), Color(0.10, 0.05, 0.02, 0.50)
		)
		if wide == 4:
			pen.draw_rect(cell.grow(-a * 0.10 + a * 0.003), Color(PALE, 0.5), false, a * 0.012)
			pen.draw_rect(cell.grow(-a * 0.10), Color(DARK, 0.7), false, a * 0.012)


func cracks() -> void:  # they run on from stone to stone
	for c: Array in [[0.0, 0.41, 0.34, 0.30], [0.71, 0.0, 0.58, 0.38], [1.0, 0.72, 0.66, 0.86], [0.12, 1.0, 0.21, 0.62]]:
		var from := Vector2(c[0], c[1])
		var till := Vector2(c[2], c[3])
		var line := PackedVector2Array()
		for i in 12:
			var p := from.lerp(till, i / 11.0) + (till - from).orthogonal() * 0.09 * sin(i * i * 2.3 + c[1] * 9.0)
			line.append(to(p.x, p.y))
		carve(line, 0.0022, Color(DARK, 0.75))


func groove(points: PackedVector2Array, w: float) -> void:  # a broad cut with round ends and paint left in its depth. points: 0 to 1 over one stone
	var all := PackedVector2Array()
	for p in points:
		all.append(to(p.x, p.y))
	for cut: Array in [[0.012, w, Color(PALE, 0.9)], [0.0, w, DARK], [0.007, w * 0.62, BLUE]]:
		var off: Vector2 = Vector2.ONE * cut[0] * unit
		var line := PackedVector2Array()
		for p in all:
			line.append(p + off)
		pen.draw_polyline(line, cut[2], cut[1] * unit, true)
		for end: Vector2 in [line[0], line[-1]]:
			pen.draw_circle(end, cut[1] * unit * 0.5, cut[2], true, -1.0, true)


func number(n: int) -> void:  # a heel bone is ten, a stroke is one
	zero += Vector2(place(n - 1)) * unit / 4.0
	unit /= 4.0
	var ones := n % 10
	var rows: Array = [[], [1], [2], [3], [2, 2], [3, 2], [3, 3], [4, 3], [4, 4], [3, 3, 3]][ones]
	var ten := n >= 10
	var apart := 0.115 if ten else 0.155
	var most: int = rows.max() if rows else 0
	var middle := 0.5
	if ten:
		var r := 0.125 if ones else 0.17
		var broad := (most - 1) * apart + 0.15 if ones else 0.0  # of the strokes, with the space before them
		var x := 0.5 - broad * 0.5
		middle = x + r + 0.15 + (most - 1) * apart * 0.5
		var bone := PackedVector2Array([Vector2(x - r, 0.72)])
		bone.append_array(bow(x, 0.30 + r, r, r, PI, TAU))
		bone.append(Vector2(x + r, 0.72))
		groove(bone, 0.075)
	var high := (0.44 - 0.09 * (rows.size() - 1)) / maxf(rows.size(), 1.0)
	for row in rows.size():
		var y := 0.28 + row * (high + 0.09)
		for k: int in rows[row]:
			var x: float = middle + (k - (rows[row] - 1) * 0.5) * apart
			groove(PackedVector2Array([Vector2(x, y), Vector2(x, y + high)]), 0.058 if ten else 0.070)


func frame(side: int) -> void:
	on_board()
	var e := (inner().position.x - board().position.x) / board().size.x
	if side == 0:  # the ground of all four, or one would cover the last blocks of another
		for strip: Rect2 in [Rect2(0, 0, 1, e), Rect2(1 - e, 0, e, 1), Rect2(0, 1 - e, 1, e), Rect2(0, 0, e, 1)]:
			box(strip.position.x, strip.position.y, strip.size.x, strip.size.y, SHADE, 0.0)
	var many := 30  # painted blocks, as round the pictures in a tomb
	var from := e * 0.26
	var broad := e * 0.48
	var long := (1.0 - from * 2.0 - broad) / many
	for i in many:
		var c: Color = [BLUE, PALE, RED, PALE, TEAL, PALE][i % 6]
		var along := from + i * long
		match side:
			0:
				box(along, from, long, broad, c, 0.0018)
			1:
				box(1.0 - from - broad, along, broad, long, c, 0.0018)
			2:
				box(1.0 - along - long, 1.0 - from - broad, long, broad, c, 0.0018)
			3:
				box(from, 1.0 - along - long, broad, long, c, 0.0018)


func frame_lines() -> void:
	on_board()
	var r := inner()
	r.position = (r.position - board().position) / board().size.x * unit
	r.size *= unit / board().size.x
	for strip: Rect2 in [
		Rect2(0, 0, unit, r.position.y),
		Rect2(0, r.end.y, unit, unit - r.end.y),
		Rect2(0, r.position.y, r.position.x, r.size.y),
		Rect2(r.end.x, r.position.y, unit - r.end.x, r.size.y)
	]:
		pen.draw_texture_rect_region(grain, strip, Rect2(strip.position / unit * 512.0, strip.size / unit * 512.0))
	pen.draw_rect(Rect2(0, 0, unit, unit), DARK, false, unit * 0.006)
	pen.draw_rect(r, DARK, false, unit * 0.004)


func pit(r: Rect2, on: Control = pen) -> void:  # where no stone lies, with the shadow of the frame
	on.draw_rect(r, PIT)
	for i in 6:
		var deep := r.size.x * 0.004 * (i + 1)
		on.draw_rect(Rect2(r.position, Vector2(r.size.x, deep)), Color(0, 0, 0, 0.12))
		on.draw_rect(Rect2(r.position, Vector2(deep, r.size.y)), Color(0, 0, 0, 0.12))


func on_board() -> void:  # from here 0 to 1 is the board with its frame
	zero = Vector2.ZERO
	unit = sheet.size.x


func draw_job() -> void:
	if not job.is_valid():
		return
	var k := sheet.size.x / board().size.x
	zero = (inner().position - board().position) * k
	unit = inner().size.x * k
	job.call()


func draw_stone(s: Control, n: int) -> void:
	var step := inner().size.x / wide
	var from := inner().position - board().position + Vector2(place(n - 1)) * step + Vector2.ONE * joint() * 0.5
	var k := sheet.size.x / board().size.x
	s.draw_texture_rect_region(sheet.get_texture(), Rect2(Vector2.ZERO, s.size), Rect2(from * k, s.size * k))


func _draw() -> void:
	var b := board()
	if wide == 0 or b.size.x < 16.0:
		return
	if not done:
		draw_rect(b, PIT)
		return
	draw_texture_rect(sheet.get_texture(), b, false)
	if not whole:
		pit(inner(), self)
	if has_focus(true):  # only for whoever plays by keys
		draw_rect(b.grow(-b.size.x * 0.004), GOLD, false, b.size.x * 0.007)
