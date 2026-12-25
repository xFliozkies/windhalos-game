extends Node
# A test: --travel DIR goes from land to land several times through the menu, takes a picture in each and tells what stays in memory.
const Lands := preload("res://lands.gd")
const ROUNDS := 6


func _ready() -> void:
	run()


func run() -> void:
	var dir: String = get_tree().current_scene.args.travel
	for i in ROUNDS:
		var main: Node3D = get_tree().current_scene
		await get_tree().create_timer(2.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%d-%s.png" % [dir, i, Lands.now])
		print(
			(
				"%d %s: memory %d MB, graphics card %d MB, %d objects, %d nodes, %d without a parent, at %d FPS"
				% [
					i,
					Lands.now,
					OS.get_static_memory_usage() / 1e6,
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1e6,
					Performance.get_monitor(Performance.OBJECT_COUNT),
					Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
					Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
					Engine.get_frames_per_second()
				]
			)
		)
		var t := Time.get_ticks_msec()
		main.menu.travel("highland" if Lands.now == "red" else "red")
		while get_tree().current_scene == null or get_tree().current_scene == main or not get_tree().current_scene.has_meta("home"):
			await get_tree().process_frame
		print("the way took %.1f s" % ((Time.get_ticks_msec() - t) / 1000.0))
	get_tree().quit()
