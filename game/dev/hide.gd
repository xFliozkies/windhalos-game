extends Node
# What does each part of the live game cost the card? Stands at a view and hides one part after the other: uv run play.py --devtest DIR --part hide [--views red_plain] [--frames 60]
const Cost := preload("res://dev/cost.gd")

var main: Node3D
var id: RID


func run(m: Node3D) -> void:
	main = m
	await Cost.full_size(main.get_window())
	id = main.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(id, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for n: String in (main.args.get("views", "red_plain") as String).split(","):
		var a: Array = main.view(n)
		var w: Node3D = main.walker
		w.position = Vector3(a[0], main.ground_at(a[0], a[1]) + 0.05, a[1])
		w.step_y = w.position.y
		w.turn = deg_to_rad(a[3])
		w.tilt = deg_to_rad(a[4])
		w.reset_physics_interpolation()
		await main.get_tree().create_timer(2.0).timeout
		if main.args.has("plain"):
			await plain(n)
			continue
		var all: Array[Node] = []
		for p: Node in [main, main.walker, main.walker.cam, main.get_tree().root]:
			for c in p.get_children():
				if (
					c != main
					and (c is Node3D or c is CanvasLayer or c is CanvasItem)
					and c.visible
					and not (c is Camera3D or c is AudioStreamPlayer3D or c is CollisionShape3D)
					and c != main.walker
				):
					all.append(c)
		var lines := []
		var base := await card()
		for c in all:
			var before := await card()
			c.visible = false
			var gone := await card()
			var script: String = c.get_script().resource_path.trim_prefix("res://") if c.get_script() else ""
			c.visible = true
			lines.append([before - gone, "%s %s %s" % [c.name, c.get_class(), script]])
		lines.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
		print("HIDE %s: %.2f ms, at the end %.2f" % [n, base, await card()])
		for l: Array in lines:
			if absf(l[0]) > 0.04:
				print("   %5.2f  %s" % l)


func card() -> float:
	var many := int(main.args.get("frames", "24"))
	var g := []
	for i in many + 6:
		await RenderingServer.frame_post_draw
		if i >= 6:
			g.append(RenderingServer.viewport_get_measured_render_time_gpu(id))
	g.sort()
	return g[g.size() / 2]


func plain(n: String) -> void:  # --plain 1: the same place through the plain camera of --measure
	var live := main.get_viewport()
	tell(n + " live", await card(), id)
	var s: Array = main.stage()
	var v: SubViewport = s[0]
	(s[1] as Camera3D).global_transform = main.walker.cam.global_transform
	id = v.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(id, true)
	tell(n + " plain", await card(), id)
	v.queue_free()
	live.disable_3d = false
	id = live.get_viewport_rid()
	tell(n + " live again", await card(), id)
	live.positional_shadow_atlas_size = 0
	tell(n + " live, no atlas", await card(), id)
	main.walker.cam.get_children().map(
		func(c: Node) -> void: print("   at the eye: ", c, " ", c.get_script().resource_path if c.get_script() else "")
	)
	print(
		(
			"   live: size %s, msaa %d, taa %s, scale %.2f, debanding %s, aa %d, fps %d"
			% [
				live.get_visible_rect().size,
				live.msaa_3d,
				live.use_taa,
				live.scaling_3d_scale,
				live.use_debanding,
				live.screen_space_aa,
				Engine.get_frames_per_second()
			]
		)
	)


func tell(what: String, ms: float, of: RID) -> void:
	var info := func(k: int) -> int:
		return RenderingServer.viewport_get_render_info(of, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, k)
	var shade := func(k: int) -> int:
		return RenderingServer.viewport_get_render_info(of, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, k)
	print(
		(
			"PLAIN %-24s %.2f ms, %d calls, %.2f million, shadows %d calls, %.2f million"
			% [what, ms, info.call(2), info.call(1) / 1e6, shade.call(2), shade.call(1) / 1e6]
		)
	)
