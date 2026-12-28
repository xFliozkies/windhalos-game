extends RefCounted
# uv run play.py --devtest DIR --part levels --quality high: changes the graphics setting while the game runs. Do all pictures change their size and come back (pictures.gd),
# how much does the card hold, does any picture take long, and does High look the same afterwards? Pictures go to DIR.
const Pictures := preload("../pictures.gd")
const PLACE := Vector3(337.5, 0, -124.5)  # in a house of the town
var main: Node3D


func shot() -> Image:
	for i in 3:
		await RenderingServer.frame_post_draw
	return main.get_viewport().get_texture().get_image()


func run(m: Node3D) -> void:
	main = m
	var w: CharacterBody3D = main.walker
	w.set_physics_process(false)
	w.position = Vector3(PLACE.x, main.ground_at(PLACE.x, PLACE.z) + 0.1, PLACE.z)
	w.turn = PI / 2.0
	main.dev.run("hold the sun on")
	var bad := 0
	var first: Image
	await main.get_tree().create_timer(2.0).timeout
	for l: String in ["high", "low", "medium", "high", "low", "high", "again", "high"]:
		var began := Time.get_ticks_msec()
		if l == "again":  # somebody who cannot decide: changes it while the pictures still change
			for i in 60:
				main.quality(["low", "high", "medium"][i % 3])
				await main.get_tree().create_timer(0.03 + 0.11 * (i % 5)).timeout
			continue
		if l != main.level:
			main.quality(l)
		var worst := 0.0
		var since := Time.get_ticks_usec()
		while Pictures.busy() and Time.get_ticks_msec() - began < 60000:
			await main.get_tree().process_frame
			var now := Time.get_ticks_usec()
			worst = maxf(worst, (now - since) / 1000.0)
			since = now
		var took := Time.get_ticks_msec() - began
		await main.get_tree().create_timer(0.5).timeout
		var i: Image = await shot()
		i.save_png(main.args.devtest.path_join("level-%s-%d.png" % [l, began]))
		var other := Pictures.known.filter(func(k: Dictionary) -> bool: return k.who.get_ref() != null and k.less != Pictures.less).size()
		print(
			(
				"LEVEL %-6s all pictures there after %5d ms, longest frame %.0f ms, card %.0f MB, %d pictures of the wrong size"
				% [l, took, worst, RenderingServer.get_rendering_device().get_memory_usage(RenderingDevice.MEMORY_TOTAL) / 1e6, other]
			)
		)
		bad += other
		if l == "high":
			if first == null:
				first = i
			else:
				var off := first.compute_image_metrics(i, false)
				print("LEVEL high against high at first: mean %.3f of 255" % off.mean)
				bad += int(off.mean > 1.5)
	print("LEVEL %s" % ("All good." if bad == 0 else "%d faults." % bad))
