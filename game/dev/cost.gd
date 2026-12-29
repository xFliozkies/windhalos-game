extends Node
# What a frame of the whole game costs the processor, with player, skills, health, town and sound: uv run play.py --devtest DIR --part cost [--views start,town] [--frames 400] [--without words,life]
# --measure asks the graphics card alone, with none of that. Only whole versions in turns can be compared, see "Speed" in ../README.md
const VIEWS := "start,back,pond,town,town_green,red_way,red_plain"


class Mark:  # tells when its turn comes: one stands before all others, one behind them
	extends Node
	var scripts := 0
	var steps := 0

	var settled := 0  # by then all deferred calls of the scripts are done

	func _process(_dt: float) -> void:
		scripts = Time.get_ticks_usec()
		settle.call_deferred()

	func settle() -> void:
		settled = Time.get_ticks_usec()

	func _physics_process(_dt: float) -> void:
		steps = Time.get_ticks_usec()


# The whole game at 1920 x 1080, shown in a tiny window: to hand a large picture to an invisible screen takes 20 ms, and card and processor doze meanwhile
static func full_size(w: Window) -> void:
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	w.content_scale_size = Vector2i(1920, 1080)
	w.size = Vector2i(320, 180)
	await w.get_tree().create_timer(5.0).timeout  # until then the loading picture still parts
	for c: Dictionary in w.size_changed.get_connections():  # the menu makes everything smaller for a small window (menu.gd, fit)
		if c.callable.get_method() == &"fit":
			w.size_changed.disconnect(c.callable)
	w.content_scale_factor = 1.0
	await w.get_tree().create_timer(0.3).timeout
	print("draws %s" % w.get_texture().get_size())
	Engine.max_fps = 100  # a card without a pause begins a frame while it still draws the last one, and its clock counts both


var main: Node3D
var first := Mark.new()
var last := Mark.new()


func run(m: Node3D) -> void:
	main = m
	await full_size(main.get_window())
	first.process_priority = -100000
	first.process_physics_priority = -100000
	last.process_priority = 100000
	last.process_physics_priority = 100000
	main.add_child(first)
	main.add_child(last)
	for n: String in (main.args.get("without", "") as String).split(",", false):
		(main.get(n) as Node).process_mode = Node.PROCESS_MODE_DISABLED
	var id: RID = main.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(id, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var many := int(main.args.get("frames", "200"))
	for n: String in (main.args.get("views", VIEWS) as String).split(","):
		var a: Array = main.view(n)
		var w: Node3D = main.walker
		w.position = Vector3(a[0], main.ground_at(a[0], a[1]) + 0.05, a[1])
		w.step_y = w.position.y
		w.turn = deg_to_rad(a[3])
		w.tilt = deg_to_rad(a[4])
		w.velocity = Vector3.ZERO
		w.reset_physics_interpolation()
		await main.get_tree().create_timer(1.0).timeout
		var all := {"frame": [], "scripts": [], "physics": [], "to_draw": [], "drawing": [], "draw": [], "card": []}
		var was := Time.get_ticks_usec()
		for i in many:
			await RenderingServer.frame_pre_draw
			var before := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			all.frame.append(now - was)
			was = now
			all.scripts.append(last.scripts - first.scripts)
			all.physics.append(last.steps - first.steps)
			all.to_draw.append(before - last.scripts)  # the engine: hands what has changed to the renderer
			all.drawing.append(now - before)  # and all of the drawing, with the wait for the card and the screen
			all.draw.append(
				(RenderingServer.viewport_get_measured_render_time_cpu(id) + RenderingServer.get_frame_setup_time_cpu()) * 1000.0
			)
			all.card.append(RenderingServer.viewport_get_measured_render_time_gpu(id) * 1000.0)
		var line := "COST %-10s" % n
		for k: String in all:
			all[k].sort()
			line += "  %s %.2f" % [k, all[k][many / 2] / 1000.0]
		print(line + "  (ms; one frame in 20 over %.2f)" % (all.frame[many * 19 / 20] / 1000.0))
