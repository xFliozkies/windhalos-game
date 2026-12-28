extends SceneTree
# A test without a picture: many walkers (walker.gd itself) run over the land in all directions, and whoever stops without a reason is reported.
# uv run play.py check [--many 200] [--seconds 30] [--seed 1] [--at x,z]
# uv run play.py check --at -108,34 --turn 90: they begin before the arch that leads into the desert; --at 4,4404 --turn 180 before the one that leads back
# uv run play.py check --route 1 [--many 8] [--seconds 420]: they follow the whole way from the start to the God Shard, and the test says how far each of them came
const Main := preload("res://main.gd")
const Walker := preload("res://walker.gd")
const Menu := preload("res://menu.gd")
const Village := preload("res://village.gd")
const Things := preload("res://things.gd")
const Settle := preload("res://town/settle.gd")
const Dune := preload("res://dune.gd")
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
var off := 0
var through := 0  # from one space to the other
var route: Array = []


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2):
		args[a[i].trim_prefix("--")] = a[i + 1]
	main = Main.new()
	main.read_places()
	main.args = {"tour": ""}
	main.menu = Menu.new(main)
	land()
	main.look = main.read("res://look.json")
	var town := Settle.begin(main, root, main.homes().houses)  # its walls are solid too
	town.finish()
	var r := RandomNumberGenerator.new()
	r.seed = int(args.get("seed", "1"))
	most = int(float(args.get("seconds", "30")) * 120)
	for i in int(args.get("many", "200")):
		var w := Walker.new()
		root.add_child(w)
		var p := somewhere(r, [1, 2, 0, 0][i % 4])
		if args.has("at"):
			var q: PackedStringArray = args.at.split(",")
			p = Vector2(float(q[0]) + r.randf_range(-3, 3), float(q[1]) + r.randf_range(-3, 3))
		w.setup(main, Vector3(p.x, main.ground_at(p.x, p.y) + 0.05, p.y))
		w.set_process(false)
		w.turn = r.randf() * TAU if not args.has("turn") else deg_to_rad(float(args.turn) + r.randf_range(-2, 2))
		w.held = false
		w.collision_layer = 0
		crowd.append({"w": w, "from": w.position, "since": -1000, "told": false, "y": w.position.y, "top": w.position.y})
	if args.has("route"):
		route = main.journey()
		for i in crowd.size():
			crowd[i].next = 3
			crowd[i].w.position = Vector3(0.3 * i - 1.0, main.ground_at(0.3 * i - 1.0, 0) + 0.05, 0)
			crowd[i].from = crowd[i].w.position
			crowd[i].y = crowd[i].w.position.y
			crowd[i].top = crowd[i].y
	for k: Key in [KEY_W, KEY_SHIFT]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.pressed = true
		Input.parse_input_event(e)
	physics_frame.connect(tick)


func somewhere(r: RandomNumberGenerator, space: int) -> Vector2:  # one in four begins on the island, one in the desert. Not in the void, and not behind the range or inside it
	while true:
		if space == 2:  # half of them where the first view, the villages and the arch are
			var wide := 900.0 if r.randf() < 0.5 else 330.0
			return Vector2(r.randf_range(-wide, wide), r.randf_range(-wide, wide)) + Vector2(main.DESERT.x, main.DESERT.z)
		elif space == 1:
			var p := Vector2(r.randf_range(-650, 1150), r.randf_range(-1650, -520)) + Vector2(main.IN.x, main.IN.z)
			if main.floor_at(p.x, p.y) > -100.0:
				return p
		else:
			var p := Vector2(r.randf_range(-650, 3200), r.randf_range(-1650, 130))
			if p.x < main.OUT.x - 1100.0 or p.y > -395.0:
				return p
	return Vector2.ZERO


func _finalize() -> void:
	# The headless test never puts Main or its visual helpers in the scene tree.
	main.menu.free()
	main.village.free()
	main.flora.free()
	main.dune.free()
	main.dragon.free()
	main.free()


func land() -> void:  # the same solid things as in the game: land, rock walls, stones, tree
	for n in ["cliff", "cliff_small", "crag", "crag_wall", "ground"]:
		main.mats[n] = ShaderMaterial.new()
	main.place_spaces()
	main.cliffs()
	main.stones()
	main.village = Village.new(main)
	main.dragon = main.Dragon.new(main)
	main.dragon.prepare()
	main.dragon.setup()
	main.flora = Main.Flora.new(main)
	main.dune = Dune.new(main)
	var t := Things.new()
	main.things = t
	main.add_child(t)
	t.add_child(t.outer)
	t.add_child(t.inner)
	t.main = main
	t.read()
	t.rock()
	t.lone_tree()
	t.solids()
	print(
		(
			"%d pieces of rock wall"
			% (
				main.find_children("cliff_*", "MeshInstance3D", true, false).size()
				+ main.find_children("crag_*", "MeshInstance3D", true, false).size()
			)
		)
	)
	for b: Node in t.get_children() + t.firm.get_children():
		if b is StaticBody3D:
			b.get_parent().remove_child(b)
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


func follow() -> void:
	var there := 0
	for c in crowd:
		var p := Vector2(c.w.position.x, c.w.position.z)
		while c.next < route.size() - 1 and p.distance_to(Vector2(route[c.next][0], route[c.next][1])) < 2.5:
			c.next += 1
		var to := Vector2(route[c.next][0], route[c.next][1]) - p
		c.w.turn = atan2(-to.x, -to.y)
		if c.next == route.size() - 1:
			there += 1
	if there == crowd.size() or ticks >= most - 1:
		for c in crowd:
			print(
				(
					"point %d of %d on the path, at %.0f, %.0f, height %.0f m"
					% [c.next + 1, route.size(), c.w.position.x, c.w.position.z, c.w.position.y]
				)
			)
		print("%d of %d walkers came to the end of the path, %.0f seconds at a run" % [there, crowd.size(), ticks / 120.0])
		most = ticks


func too_steep(w: CharacterBody3D, ahead: Vector3) -> bool:  # one step on and up, as in walker.gd: does the foot come down on something that nobody can stand on?
	var up := Vector3.UP * 0.42
	var hit := KinematicCollision3D.new()
	return w.test_move(w.global_transform.translated(up + ahead * 0.3), -up * 1.1, hit) and hit.get_normal().y < cos(w.floor_max_angle)


func tick() -> void:
	ticks += 1
	if ticks == 12:  # chance has put some inside a rock, where nobody can get to
		var all := crowd.size()
		for c in crowd.filter(func(c: Dictionary) -> bool: return c.w.under_stone(c.w.position)):
			crowd.erase(c)
			c.w.queue_free()
		if crowd.size() < all:
			print("%d began inside a rock and were taken out" % (all - crowd.size()))
	if not route.is_empty():
		follow()
	for c in crowd:  # walker.gd puts back whoever falls through the land: that must never be needed
		var y: float = c.w.position.y
		var here: int = main.space_at(c.w.position)
		if here != c.get("space", here):  # gone over into another space, where the land has another height
			c.y = y
			c.top = y
		c.space = here
		if c.w.fetched > int(c.get("fetched", 0)):  # stepped off the island, and is back
			c.fetched = c.w.fetched
			off += 1
			c.since = ticks  # just put back, still gathering speed
			c.from = c.w.position
			c.top = y
		elif y - c.y > 1.0:
			lost += 1
			if places.size() < 14:
				places.append(
					(
						"fell through the land after %.1f s near %.1f, %.1f, from %.1f to %.1f m"
						% [ticks / 120.0, c.w.position.x, c.w.position.z, c.y, y]
					)
				)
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
			way += gone if gone < 100.0 else 0.0  # through the crack or an arch
			if gone > 100.0:
				through += 1
			c.from = p
			var ahead := Vector3(-sin(w.turn), 0, -cos(w.turn))
			var g: Dictionary = main.grid(p.z)
			var edge: bool = p.x < g.x + 48 or p.x > g.x + g.nx - 48 or p.z < g.z + 48 or p.z > g.z + g.nz - 48
			if (
				ticks > 60
				and ticks - int(c.since) > 60
				and gone < 0.4
				and not edge
				and steep(p, ahead) < 42.0
				and (w.is_on_floor() or w.velocity.y > -6.0)
			):
				# in front of a wall or a high stone one may stop, one sees it
				var over := w.global_transform.translated(Vector3.UP * 0.42)
				var rock := func(i: int) -> bool:  # rock before one's feet that is steeper than one can climb
					var hit := w.get_slide_collision(i)
					for j in hit.get_collision_count():  # one touches it at several points: the ground first, the steep rock perhaps second
						var n := hit.get_normal(j)
						if n.y < 0.80 and Vector3(n.x, 0, n.z).dot(ahead) < -0.12:
							return true
					return false
				if (
					not c.told
					and (w.test_move(over, ahead * 0.35) or range(w.get_slide_collision_count()).any(rock) or too_steep(w, ahead))
				):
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
				"%d walkers, %.1f km together, stopped at a wall or a high stone %d times, without a reason %d times; %d falls of more than 5 m, the deepest %.0f m, off the island and back %d, through the crack or an arch %d, through the land %d times"
				% [crowd.size(), way / 1000.0, stones, stuck, falls, deep, off, through, lost]
			)
		)
		for s in places:
			print("   ", s)
	if ticks >= most:
		quit()
