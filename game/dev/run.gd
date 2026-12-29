extends Node
# Runs through the live game, looks round, and tells which frames came late and why: uv run play.py --devtest DIR --part run [--legs "town,town_street;2395-2660"] [--limit 5.5]
# A leg is a row of views (VIEWS in main.gd) to run to one after the other, or a piece of the way (--tour --walk). At its end one turns round once.
# work: what the processor does for a frame, without waiting for card and screen, and without the step of the physics engine itself (about 0.1 ms). card: what the graphics card does. Both must stay under 6.9 ms for 144 FPS.
const LEGS := "start,tree,pond;town,town_street,town_green,town_lane;red_way,red_gate;2395-2660;red_plain,red_foot;dune_main,dune_square"
const Cost := preload("res://dev/cost.gd")

var main: Node3D
var first := Cost.Mark.new()
var last := Cost.Mark.new()
var id: RID
var all := []  # a frame: work, card, scripts, physics, rest, draw, x, z, pipelines, waited for a core
var done := 0
var ticks := 0
var ticked := 0
var core := 0.0
var stat: FileAccess


func run(m: Node3D) -> void:
	main = m
	await Cost.full_size(main.get_window())
	first.process_priority = -100000
	first.process_physics_priority = -100000
	last.process_priority = 100000
	last.process_physics_priority = 100000
	main.add_child(first)
	main.add_child(last)
	main.get_tree().physics_frame.connect(func() -> void: ticks += 1)
	id = main.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(id, true)
	stat = FileAccess.open("/proc/%d/schedstat" % OS.get_process_id(), FileAccess.READ)  # Linux: how long the main thread stood and waited for a free core
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if main.args.has("census"):
		await main.get_tree().create_timer(1.0).timeout
		census()
	for leg: String in (main.args.get("legs", LEGS) as String).split(";"):
		await go(leg)


func go(leg: String) -> void:
	var to: Array[Vector2] = []
	if "-" in leg and not "," in leg:
		var way: Array = main.journey()
		for i in range(int(leg.get_slice("-", 0)), mini(int(leg.get_slice("-", 1)), way.size()), 3):
			to.append(Vector2(way[i][0], way[i][1]))
	else:
		for n: String in leg.split(","):
			var a: Array = main.view(n)
			to.append(Vector2(a[0], a[1]))
	var w: Node3D = main.walker
	w.position = Vector3(to[0].x, main.ground_at(to[0].x, to[0].y) + 0.1, to[0].y)
	w.step_y = w.position.y
	w.tilt = 0.0
	w.velocity = Vector3.ZERO
	w.turn = atan2(to[0].x - to[1].x, to[0].y - to[1].y)
	w.reset_physics_interpolation()
	await main.get_tree().create_timer(2.0).timeout
	all.clear()
	ticked = ticks
	var i := 1
	var began := Time.get_ticks_msec()
	press(true)
	while i < to.size() and Time.get_ticks_msec() - began < 30000:
		var d := to[i] - Vector2(w.position.x, w.position.z)
		if d.length() < 2.5:
			i += 1
			continue
		w.turn = lerp_angle(w.turn, atan2(-d.x, -d.y), 0.08)
		await frame()
		if not Input.is_physical_key_pressed(KEY_W):
			press(true)
	press(false)
	var walked := all.size()
	var from: float = w.turn
	began = Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < 5000:
		w.turn = from + TAU * (Time.get_ticks_msec() - began) / 5000.0
		await frame()
	tell(leg, walked, i == to.size())


func press(on: bool) -> void:
	for k: Key in [KEY_W, KEY_SHIFT]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.pressed = on
		Input.parse_input_event(e)


func waited() -> float:  # ms since the last question
	if stat == null:
		return 0.0
	stat.seek(0)
	var now := float(stat.get_line().get_slice(" ", 1)) / 1e6
	var d := now - core
	core = now
	return d


func frame() -> void:
	await RenderingServer.frame_pre_draw
	var before := Time.get_ticks_usec()
	await RenderingServer.frame_post_draw
	var draw := (RenderingServer.viewport_get_measured_render_time_cpu(id) + RenderingServer.get_frame_setup_time_cpu()) * 1000.0
	var n := ticks - ticked
	ticked = ticks
	all.append(
		[
			(before - first.scripts + (last.steps - first.steps) * n + draw) / 1000.0,
			RenderingServer.viewport_get_measured_render_time_gpu(id),
			(last.scripts - first.scripts) / 1000.0,
			(last.steps - first.steps) / 1000.0 * n,
			(before - last.settled) / 1000.0,
			draw / 1000.0,
			main.walker.position.x,
			main.walker.position.z,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),
			waited(),
			(last.settled - last.scripts) / 1000.0
		]
	)


func tell(leg: String, walked: int, there: bool) -> void:
	var limit := float(main.args.get("limit", "6.9"))
	print("RUN %s%s, %d frames" % [leg, "" if there else " (did not get there)", all.size()])
	for part: Array in [["running", 0, walked], ["turning", walked, all.size()]]:
		var line := "    %-8s" % part[0]
		for k: Array in [
			["work", 0], ["card", 1], ["scripts", 2], ["physics", 3], ["rest", 4], ["draw", 5], ["waited", 9], ["deferred", 10]
		]:
			var v := all.slice(part[1], part[2]).map(func(f: Array) -> float: return f[k[1]])
			v.sort()
			if v.is_empty():
				continue
			line += "  %s %.2f" % [k[0], v[v.size() / 2]]
			if k[1] < 2:
				var late := v.filter(func(x: float) -> bool: return x > limit).size()
				line += (
					" (1 in 20 %.2f, 1 in 100 %.2f, worst %.1f, over %.1f: %d)"
					% [v[v.size() * 19 / 20], v[v.size() * 99 / 100], v[-1], limit, late]
				)
		print(line)
	var worst := all.duplicate()
	worst.sort_custom(func(a: Array, b: Array) -> bool: return maxf(a[0], a[1]) > maxf(b[0], b[1]))
	for f: Array in worst.slice(0, 6):
		var at := all.find(f)
		print(
			(
				"      frame %d: work %.1f card %.1f | scripts %.1f physics %.1f rest %.1f draw %.1f | waited for a core %.1f deferred %.1f | new pipelines %d | at %.0f, %.0f"
				% [at, f[0], f[1], f[2], f[3], f[4], f[5], f[9], f[10], f[8] - all[maxi(at - 1, 0)][8], f[6], f[7]]
			)
		)


func census() -> void:  # --census 1: who is at work in every frame, here and now
	var many := {}
	var all_ := main.get_tree().root.find_children("*", "", true, false)
	for n: Node in all_:
		if not n.can_process():
			continue
		var does := ""
		if n.is_processing():
			does += " process"
		if n.is_physics_processing():
			does += " physics"
		if n.is_processing_internal():
			does += " own"
		if n.is_physics_processing_internal():
			does += " own-physics"
		if does == "":
			continue
		var file: String = n.get_script().resource_path.trim_prefix("res://") if n.get_script() else ""
		var seen: String = "" if not n is Node3D or n.is_visible_in_tree() else " HIDDEN"
		var k := "%s %s%s%s" % [n.get_class(), file, does, seen]
		many[k] = many.get(k, 0) + 1
	print(
		(
			"CENSUS %d nodes, %d draw calls"
			% [all_.size(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]
		)
	)
	for k: String in many:
		print("   %4d  %s" % [many[k], k])
