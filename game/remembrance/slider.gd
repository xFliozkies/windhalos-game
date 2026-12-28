extends Control
# A sliding puzzle of painted stones: 3 x 3 is the village, 4 x 4 the shard, where each stone carries its number as Egypt wrote it. The same pictures hang in the church (tools/expedition.py).
#     art                              the painting, of kit.painting(). To be set before setup()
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
static var grain: NoiseTexture2D  # wear of the stone, one for all boards; the engine makes it on a thread

var art: Texture2D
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
	pen.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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
	jobs.assign([painting, rims])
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
	if jobs[0] == frame_lines and grain.get_image() == null:  # the thread still makes it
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


func box(x: float, y: float, w: float, h: float, c: Color, line := 0.0032) -> void:  # with a line cut round it: its lower edge catches the light
	var r := Rect2(to(x, y), Vector2(w, h) * unit)
	pen.draw_rect(r, c)
	if line > 0.0:
		pen.draw_rect(Rect2(r.position + Vector2.ONE * maxf(line * unit * 0.6, 0.8), r.size), Color(PALE, 0.55), false, line * unit, true)
		pen.draw_rect(r, DARK, false, line * unit, true)


func painting() -> void:
	pen.draw_rect(Rect2(zero, Vector2(unit, unit)), SAND)
	if art:
		pen.draw_texture_rect(art, Rect2(zero, Vector2(unit, unit)), false)


func rims() -> void:  # the edges of the stones: light from above on the left
	var many := 1 if whole else wide  # the painting as it once was is one piece
	var a := unit / many
	var gap := joint() * unit / inner().size.x
	var bevel := maxf(unit * 0.006, 1.5)
	for i in many * many:
		var cell := Rect2(zero + Vector2(i % many, i / many) * a, Vector2(a, a))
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


func pit(r: Rect2) -> void:  # where no stone lies, with the shadow of the frame
	draw_rect(r, PIT)
	for i in 6:
		var deep := r.size.x * 0.004 * (i + 1)
		draw_rect(Rect2(r.position, Vector2(r.size.x, deep)), Color(0, 0, 0, 0.12))
		draw_rect(Rect2(r.position, Vector2(deep, r.size.y)), Color(0, 0, 0, 0.12))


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
		pit(inner())
	if has_focus(true):  # only for whoever plays by keys
		draw_rect(b.grow(-b.size.x * 0.004), GOLD, false, b.size.x * 0.007)
