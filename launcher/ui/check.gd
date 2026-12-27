extends SceneTree
# Drives the updater without a picture, for tools/launcher.py: -- --home FOLDER/ --from URL --do look|update|stop
const Updater := preload("res://ui/updater.gd")


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var args := {}
	for i in range(0, a.size() - 1, 2):
		args[a[i].trim_prefix("--")] = a[i + 1]
	go.call_deferred(args)


func go(args: Dictionary) -> void:
	var up := Updater.new()
	root.add_child(up)
	for k: String in up.bases:
		up.bases[k] = args.from + k + "/"
	up.begin(args.home)
	await until(up, ["offline", "current", "ready", "fault"])
	print("STATE ", up.state, " ", up.total, " ", up.news().size() if up.latest else 0, " ", up.meets_others())
	if args["do"] != "look" and up.state == "ready":
		up.update()
		if args["do"] == "stop":
			while up.state == "loading" and up.arrived_bytes() < up.total * 0.85:
				await process_frame
			up.stop()
			await create_timer(1.0).timeout
		await until(up, ["done", "fault", "ready"])
		print("STATE ", up.state, " ", up.fault)
	quit()


func until(up: Updater, states: Array) -> void:
	while not up.state in states:
		await process_frame
