extends SceneTree
# A test without a picture: many walkers (walker.gd itself) run over the land in all directions, and whoever stops without a reason is reported.
# uv run play.py check [--many 200] [--seconds 30] [--seed 1] [--at x,z]
const Main := preload("res://main.gd")
const Walker := preload("res://walker.gd")
const Menu := preload("res://menu.gd")
const Things := preload("res://things.gd")
var main: Node3D
var crowd: Array[Dictionary] = []
var args := {}
var ticks := 0
var stuck := 0
var way := 0.0
var most := 0
var places: Array[String] = []
var stones := 0
var lost := 0
var falls := 0
var deep := 0.0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2):
		args[a[i].trim_prefix("--")] = a[i + 1]
	main = Main.new()
	main.place = JSON.parse_string(FileAccess.get_file_as_string("res://data/place.json"))
	main.height = FileAccess.get_file_as_bytes("res://data/fine_height.f32").to_float32_array()
	main.args = {"tour": ""}
	main.menu = Menu.new(main)
	land()
	var r := RandomNumberGenerator.new()
	r.seed = int(args.get("seed", "1"))
	most = int(float(args.get("seconds", "30")) * 120)
	for i in int(args.get("many", "200")):
		var w := Walker.new()
		root.add_child(w)
		var x := r.randf_range(-650, 1150)
		var z := r.randf_range(-1650, 130)
		if args.has("at"):
			var p: PackedStringArray = args.at.split(",")
			x = float(p[0]) + r.randf_range(-3, 3)
			z = float(p[1]) + r.randf_range(-3, 3)
		w.setup(main, Vector3(x, main.ground_at(x, z) + 0.05, z))
		w.set_process(false)
		w.turn = r.randf() * TAU if not args.has("turn") else deg_to_rad(float(args.turn) + r.randf_range(-2, 2))
		w.held = false
		w.collision_layer = 0
		crowd.append({"w": w, "from": w.position, "since": 0, "told": false, "y": w.position.y, "top": w.position.y})
	for k: Key in [KEY_W, KEY_SHIFT]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.pressed = true
		Input.parse_input_event(e)
	physics_frame.connect(tick)


func land() -> void:  # the same solid things as in the game: land, rock walls, stones, tree
	for n in ["cliff", "cliff_small", "ground"]:
		main.mats[n] = ShaderMaterial.new()
	main.cliffs()
	var t := Things.new()
	main.things = t
	main.add_child(t)
	t.main = main
	t.list = main.read("res://data/things.json")
	t.stones = t.list.stones
	t.rock()
	t.lone_tree()
	t.solids()
	print("%d pieces of rock wall" % main.find_children("cliff_*", "MeshInstance3D", true, false).size())
	for b: Node in t.get_children():
		if b is StaticBody3D:
			t.remove_child(b)
			root.add_child(b)


func steep(p: Vector3, d: Vector3) -> float:
	return rad_to_deg(
		atan(
			(
				maxf(
					main.ground_at(p.x + d.x, p.z + d.z) - main.ground_at(p.x, p.z),
					main.ground_at(p.x + d.x * 0.5, p.z + d.z * 0.5) - main.ground_at(p.x, p.z)
				)
				/ 1.0
			)
		)
	)


func tick() -> void:
	ticks += 1
	for c in crowd:  # walker.gd puts back whoever falls through the land: that must never be needed
		var y: float = c.w.position.y
		if y - c.y > 1.0:
			lost += 1
			if places.size() < 14:
				places.append("fell through the land near %.1f, %.1f" % [c.w.position.x, c.w.position.z])
		if c.w.is_on_floor():
			if c.top - y > 5.0:
				falls += 1
				deep = maxf(deep, c.top - y)
		if c.w.is_on_floor():
			c.top = y
		c.y = y
	if ticks % 30 == 0:
		for c in crowd:
			var w: CharacterBody3D = c.w
			var p := w.position
			var gone := Vector2(p.x - c.from.x, p.z - c.from.z).length()
			way += gone
			c.from = p
			var ahead := Vector3(-sin(w.turn), 0, -cos(w.turn))
			var edge: bool = p.x < -720 or p.x > 1230 or p.z < -1745 or p.z > 205
			if ticks > 60 and gone < 0.4 and not edge and steep(p, ahead) < 42.0:
				# in front of a wall or a high stone one may stop, one sees it
				var over := w.global_transform.translated(Vector3.UP * 0.45)
				if not c.told and w.test_move(over, ahead * 0.35):
					stones += 1
					c.told = true
				if not c.told:
					stuck += 1
					c.told = true
					if places.size() < 14:
						places.append(
							(
								"%.2f, %.2f, height %.3f over the ground, turned %.0f, %.0f degrees up ahead, on the floor %s, wall %s, speed %.2f %.2f %.2f, hits %d %s"
								% [
									p.x,
									p.z,
									p.y - main.ground_at(p.x, p.z),
									rad_to_deg(w.turn),
									steep(p, ahead),
									w.is_on_floor(),
									w.is_on_wall(),
									w.velocity.x,
									w.velocity.y,
									w.velocity.z,
									w.get_slide_collision_count(),
									range(w.get_slide_collision_count()).map(
										func(i: int) -> String: return "%.2v" % w.get_slide_collision(i).get_normal()
									)
								]
							)
						)
			elif gone > 1.0:
				c.told = false
	if ticks >= most:
		print(
			(
				"%d walkers, %.1f km together, stopped at a wall or a high stone %d times, without a reason %d times; %d falls of more than 5 m, the deepest %.0f m, through the land %d times"
				% [crowd.size(), way / 1000.0, stones, stuck, falls, deep, lost]
			)
		)
		for s in places:
			print("   ", s)
	if ticks >= most:
		quit()
