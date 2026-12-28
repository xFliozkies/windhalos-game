extends SceneTree
# The public behaviour of remembrance/slider.gd: real events in, signal out. Expected cells are written out by hand.
const Board := preload("res://remembrance/slider.gd")
var bad := 0
var got: Array[int] = []
var s: Control


func must(what: String, is_: Variant, want: Variant) -> void:
	var ok: bool = is_ == want
	if not ok:
		bad += 1
	print("%s %s%s" % ["ok  " if ok else "BAD ", what, "" if ok else ": got %s, want %s" % [is_, want]])


func click(at: Vector2) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e, true)


func key(k: Key, echo := false) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = true
	e.echo = echo
	root.push_input(e, true)


func clicks(n: int) -> Array[int]:  # clicks the middle of every cell once
	var all: Array[int] = []
	for i in n * n:
		got.clear()
		click(s.position + s.size * (Vector2(i % n, i / n) + Vector2(0.5, 0.5)).lerp(Vector2(n, n) * 0.5, 0.1) / n)
		if got == [i]:
			all.append(i)
		elif not got.is_empty():
			must("a click on %d names itself" % i, got, [i])
	return all


func keys(which: Array) -> Array[int]:
	got.clear()
	for k: Key in which:
		key(k)
	return got.duplicate()


func places() -> Array:
	return s.get_children().filter(func(c: Node) -> bool: return c is Control).map(func(c: Control) -> Vector2: return c.position)


var done := false


func wait_painted() -> void:  # at most two seconds
	done = false
	s.painted.connect(func() -> void: done = true, CONNECT_ONE_SHOT)
	var till := Time.get_ticks_msec() + 2000
	while not done and Time.get_ticks_msec() < till:
		await process_frame


func _initialize() -> void:
	work.call_deferred()


func work() -> void:
	s = Board.new()
	s.moved.connect(func(i: int) -> void: got.append(i))
	root.add_child(s)
	s.position = Vector2(20, 30)
	s.size = Vector2(600, 600)
	var arrows := [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]
	s.setup(3, [1, 2, 3, 4, 0, 5, 6, 7, 8], false)
	await process_frame
	s.grab_focus()
	must("3x3, blank in the middle: clicks", clicks(3), [1, 3, 5, 7])
	must("3x3, blank in the middle: arrows push a stone their way", keys(arrows), [5, 3, 7, 1])
	must("3x3, WASD as arrows", keys([KEY_A, KEY_D, KEY_W, KEY_S]), [5, 3, 7, 1])
	got.clear()
	key(KEY_LEFT, true)
	must("a held key does not run on", got, [] as Array[int])
	var before := places()
	s.setup(3, [1, 2, 3, 4, 5, 0, 6, 7, 8], false)
	must("a shift does not jump", places(), before)
	await create_timer(0.05).timeout
	var half := places()
	must("a shift is on its way", half != before, true)
	await create_timer(0.8).timeout
	var after := places()
	must("a shift arrives, only one stone moved", range(8).filter(func(i: int) -> bool: return not after[i].is_equal_approx(before[i])).size(), 1)
	must("clicks after the shift", clicks(3), [2, 4, 8])
	s.setup(3, [1, 2, 3, 4, 5, 6, 7, 8, 0], false)
	must("3x3, blank in the corner: clicks", clicks(3), [5, 7])
	must("3x3, blank in the corner: arrows stop at the edge", keys(arrows), [7, 5])
	s.setup(4, [1, 2, 3, 4, 0, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15], false)
	await process_frame
	must("4x4, no way round the edge: clicks", clicks(4), [0, 5, 8])
	must("4x4: arrows", keys(arrows), [5, 8, 0])
	s.setup(4, [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 12.0, 13.0, 14.0, 15.0, 0.0], false)
	must("numbers out of JSON", clicks(4), [11, 14])
	s.setup(4, [1, 1, 0], false)
	must("broken cells change nothing", clicks(4), [11, 14])
	for n: int in [3, 4]:
		s.setup(n, [], true)
		await process_frame
		await wait_painted()
		must("reference %d is painted" % n, done, true)
		must("reference %d is only looked at: clicks" % n, clicks(n), [] as Array[int])
		must("reference %d is only looked at: keys" % n, keys(arrows), [] as Array[int])
	s.setup(3, [0, 1, 2, 3, 4, 5, 6, 7, 8], false)
	await process_frame
	must("a board again after a reference", clicks(3), [1, 3])
	s.calm = true
	s.setup(3, [1, 0, 2, 3, 4, 5, 6, 7, 8], false)
	await process_frame
	await process_frame
	before = places()
	await create_timer(0.3).timeout
	must("little motion: no gliding", places(), before)
	s.setup(4, [], true)  # taken away while it is painted, and put back
	await process_frame
	root.remove_child(s)
	await create_timer(0.1).timeout
	root.add_child(s)
	await wait_painted()
	must("painted to the end after leaving and coming back", done, true)
	s.free()
	print("All good." if bad == 0 else "%d faults." % bad)
	quit(bad)
