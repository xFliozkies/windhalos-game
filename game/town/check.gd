extends "res://crowd.gd"
# A test of the houses without a picture. uv run play.py town --check 1
# 1. The pieces say where one can stand to sleep, cook, sit ...: a way must lead from the grass to each of these places, on every floor.
# 2. All doors stand open: for each place one walker goes in from outside, up the stairs, to the place and out again; others to places picked at random between the furniture.
# 3. The doors are shut, and walkers run against each house from all sides: nobody may come in or end up on a roof.
# 4. A house stays as it is when somebody builds on. Whatever hangs on a hinge opens and shuts with E, and stops before somebody who stands in its way.
# --sizes 1   instead: how much room there is, how high, how wide. --back 1   come in by another door.
# 5. From every place where one can stand nothing of the outside may be seen (eyes.gd). --eyes 1   only this.
# 6. In the town of the game (towns.json) no house touches another. --places 1   only this, and for the rows of --many 40 as well.
# --houses 0,3   only these, in the order of HOMES and SLOPES: so play.py runs them side by side.
const Town := preload("res://town/town.gd")
const Place := preload("res://town/test.gd")
const Ways := preload("res://town/ways.gd")
const Hands := preload("res://town/hands.gd")
const Eyes := preload("res://town/eyes.gd")
const SLOPES := [
	["cottage", 102.0, -228.0, -10.0],
	["two_floors", 128.0, -236.0, -10.0],
	["cutter", 76.0, -232.0, 80.0],
	["cottage", 100.0, -204.0, 80.0]
]  # doors that look downhill and along the slope
const ANY := 12
const PATIENCE := 6 * 120  # ticks without a step ahead: this walker is stuck
const ROUND := 36
var town: Town
var shut := false
var faults := 0
var ways: Array[Ways] = []


func _initialize() -> void:
	main = Main.new()
	main.look = main.read("res://look.json")
	main.read_places()
	main.args = {"tour": ""}
	main.menu = Menu.new(main)
	land()
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2):
		args[a[i].trim_prefix("--")] = a[i + 1]
	if args.has("places"):
		return apart()
	var storey: float = Town.Kit.storey
	town = Town.new(main)
	root.add_child(town)
	var homes: Array = Place.HOMES + ([] if args.get("map", "") == "1" else SLOPES)
	var mine: Array = (
		Array((args.houses as String).split(",")).map(func(t: String) -> int: return int(t)) if args.has("houses") else range(homes.size())
	)
	for i in homes.size():
		if i in mine:
			town.put(homes[i][0], Settle.place_for(main, town, homes[i]), i)
	town.finish()
	town.leaves.open(1.0)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for house in town.standing.size():
		var one := town.standing[house]
		var h := town.plan(one.name)
		var w := Ways.new(town.kit, h, one.yard)
		ways.append(w)
		var cut := 0
		var by_floor := {}
		var gate := entry(one, w)
		if gate == Vector3.INF:
			fault("%s %d: no way from the grass to a door" % [one.name, house])
			continue
		w.settle(gate)
		if args.has("map"):
			for y: float in [0.0, storey, storey * 2.0]:
				print(one.name, " at ", y, ", from ", gate, "\n", w.map(y))
		for s: Dictionary in w.spots:
			var way := w.route(gate, s.stand) if s.reached else PackedVector3Array()
			if way.is_empty():
				cut += 1
				fault("%s: nobody gets to the %s to %s at %s" % [one.name, s.piece, s.do, s.stand])
				continue
			by_floor[roundi(s.stand.y / storey)] = by_floor.get(roundi(s.stand.y / storey), 0) + 1
			send(one, house, way, s.piece)
		for q: Array in one.yard:  # what stands outside and is worked at: over the grass, as straight as one goes
			for u: Dictionary in town.kit.pieces[q[0]].get("use", []):
				if u.do != "take" and q[0] not in ["bench", "wood_pile", "parapet", "parapet_2"]:
					var stand := Town.Kit.place(q) * Vector3(u.stand[0], u.stand[1], u.stand[2])
					var there: Vector3 = one.at * stand
					stand.y = main.ground_at(there.x, there.z) - one.at.origin.y
					var from: Array = one.ends[0]
					for e: Array in one.ends:
						if e[0].distance_to(stand) < from[0].distance_to(stand):
							from = e
					send(one, house, PackedVector3Array([from[0] + from[1] * 0.8, stand]), q[0])
					by_floor["outside"] = by_floor.get("outside", 0) + 1
		var ids := w.net.get_point_ids()
		for i in ANY:
			var way := w.route(gate, w.net.get_point_position(ids[r.randi() % ids.size()]))
			if not way.is_empty():
				send(one, house, way, "place %d" % i)
		print(
			(
				"%s: %d places to do something, by floor %s, %d not reached; %d points to walk on"
				% [one.name, w.spots.size(), by_floor, cut, ids.size()]
			)
		)
	if not args.has("map") and not args.has("sizes"):
		for house in town.standing.size():
			var one := town.standing[house]
			if one.number >= Place.HOMES.size():  # the same houses once more
				continue
			var b: Dictionary = town.made[one.name]
			var eyes := Eyes.new(town.kit, town.plan(one.name), ways[house], b.airy, b.rooms)
			var seen := eyes.look()
			print(
				(
					"%s: %d places to look from, %d triangles; %.0f s"
					% [one.name, eyes.places.size(), eyes.whose.size(), Time.get_ticks_msec() / 1000.0]
				)
			)
			for q: Array in seen.slice(0, int(args.get("most", "24"))):
				fault(
					"%s: one sees %s of %s at %s from %s, %d times" % [one.name, q[1], q[0], q[4].snappedf(0.01), q[3].snappedf(0.01), q[2]]
				)
			if seen.size() > 24:
				print("   and %d more" % (seen.size() - 24))
		if args.has("eyes"):
			return done()
	if args.has("sizes"):
		await physics_frame
		await physics_frame
		for house in town.standing.size():
			await sizes(town.standing[house], ways[house])
		return quit()
	if args.has("map"):
		return quit()
	print("   %.0f s" % (Time.get_ticks_msec() / 1000.0))
	grows()
	most = 150 * 120
	physics_frame.connect(tick)


func sizes(one: Dictionary, w: Ways) -> void:  # --sizes 1: how large it is for somebody who walks there
	var space := root.get_world_3d().direct_space_state
	var gates := []
	for d: Dictionary in one.doors:
		var o: Vector3 = d.at.origin + d.at.basis.x * d.side * d.wide / 2.0
		gates.append(one.back * o)
	var h := town.plan(one.name)
	for q: Array in h.pieces:
		if q[0] in ["stone_door", "inner_door"]:
			gates.append(Town.Kit.place(q).origin)
	print(one.name)
	for mine: Array in w.rooms(gates):
		if mine.size() < 6:
			continue
		var middle := Vector3()
		var low := 99.0
		var high := 0.0
		for n: int in mine:
			var p := w.net.get_point_position(n)
			middle += p / mine.size()
			var from: Vector3 = one.at * (p + Vector3.UP * 0.4)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 12.0, main.ROCK))
			if not hit.is_empty():
				low = minf(low, hit.position.y - from.y + 0.4)
				high = maxf(high, hit.position.y - from.y + 0.4)
		if not inside(one, w.net.get_point_position(mine[mine.size() / 2])):
			continue
		var tight := w.narrowest(mine)
		print(
			(
				"   room at %s: %.1f m2 to stand on; free height %.2f to %.2f; narrowest way %.2f at %s to the %s"
				% [middle.snappedf(0.1), mine.size() / 16.0, low, high, tight[0], (tight[1] as Vector3).snappedf(0.1), tight[2]]
			)
		)
	for d: Dictionary in one.doors:  # between the posts, the leaf open
		town.leaves.turn(d, 1.0)
	await physics_frame
	await physics_frame
	var said := {}
	for g: Vector3 in gates:
		var best := [0.0, 0.0]
		for y: float in [1.0]:
			for turned: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
				var wide := 0.0
				for s: float in [-1.0, 1.0]:
					var from: Vector3 = one.at * (g + Vector3.UP * (y - fposmod(g.y, 0.001)))
					var hit := space.intersect_ray(
						PhysicsRayQueryParameters3D.create(from, from + one.at.basis * turned * s * 3.0, main.ROCK)
					)
					wide += from.distance_to(hit.position) if not hit.is_empty() else 3.0
				if best[0] == 0.0 or wide < best[0]:
					best[0] = wide
		var from: Vector3 = one.at * (g + Vector3.UP * 0.5)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 6.0, main.ROCK))
		best[1] = hit.position.y - from.y + 0.5 if not hit.is_empty() else 0.0
		said["%s" % g.snappedf(0.1)] = "%.2f wide, %.2f high" % best
	print("   openings: ", said)


func apart() -> void:
	for q: Array in [["the town", main.homes().houses], ["the rows for timings", Place.rows(40)]]:
		town = Settle.begin(main, root, q[1])
		town.finish()
		var bad := Settle.touching(town)
		for b: String in bad:
			fault("%s: %s" % [q[0], b])
		print("%s: %d houses, %d of them too close to another" % [q[0], town.standing.size(), bad.size()])
		if q[0] == "the town":
			town.free()
	done()


func fault(text: String) -> void:
	faults += 1
	print(text)


func entry(one: Dictionary, w: Ways) -> Vector3:  # the first place on the net, coming from the grass
	var from: Array = one.ends.duplicate()
	if args.has("back"):  # --back 1: come in by another door
		from.reverse()
	for e: Array in from:
		var p: Vector3 = e[0]
		var low := func(o: Vector3) -> float:  # the land there, seen from the house
			var q: Vector3 = one.at * o
			return main.ground_at(q.x, q.z) - one.at.origin.y
		p.y = low.call(p)
		var best := Vector3.INF
		for n in w.net.get_point_ids():
			var o := w.net.get_point_position(n)
			if (
				o.y > low.call(o) - 0.3
				and not inside(one, o)
				and Vector2(o.x - p.x, o.z - p.z).length() < 2.4
				and (best == Vector3.INF or o.distance_to(p) < best.distance_to(p))
			):
				best = o
		if best != Vector3.INF:
			return best
	return Vector3.INF


func send(one: Dictionary, house: int, way: PackedVector3Array, what: String) -> void:
	var e: Array = one.ends[0]
	for o: Array in one.ends:
		if o[0].distance_to(way[0]) < e[0].distance_to(way[0]):
			e = o
	var all := PackedVector3Array([e[0] + e[1] * 5.0, e[0] + e[1] * 0.6])
	all.append_array(way)
	var back := way.duplicate()
	back.reverse()
	all.append_array(back)
	all.append(e[0] + e[1] * 5.0)
	walker(one.at, all, house, what)


func grows() -> void:  # the old part must not move when a shed is built on
	var h: Dictionary = town.plan("cottage").duplicate(true)
	var kit: Town.Kit = town.kit
	var stands := func() -> PackedVector3Array:
		return kit.join(h.pieces, 1, [Town.Kit.OUT], Town.Kit.Bend.new(h), null, null)[Mesh.ARRAY_VERTEX]
	var a: PackedVector3Array = stands.call()
	h.pieces.append_array([["foot_a", 5, 0, -2, 2], ["shed_wall", 5, 0, 2, 0], ["floor_stone", 5, 0, -1, 0], ["floor_stone", 5, 0, 1, 0]])
	kit.build(h)
	var b: PackedVector3Array = stands.call()
	var far := 0.0
	for i in a.size():
		far = maxf(far, a[i].distance_to(b[i]))
	if far > 1e-5 or b.size() <= a.size():
		fault("the old house moves by %.4f m when something is built on" % far)


func walker(at: Transform3D, way: PackedVector3Array, house: int, what := "") -> void:
	var w := Walker.new()
	root.add_child(w)
	var p := at * way[0]
	w.setup(main, Vector3(p.x, main.ground_at(p.x, p.z) + 0.05, p.z))
	w.set_process(false)
	w.held = false
	w.collision_layer = 0
	crowd.append({"w": w, "way": way, "next": 1, "at": at, "house": house, "in": false, "what": what})


func tick() -> void:
	ticks += 1
	if ticks == 1 and not shut:
		press(KEY_W, true)
	var there := 0
	for c in crowd:
		var p: Vector3 = c.at.affine_inverse() * c.w.position
		if shut and ticks % 12 == 0:
			c.in = c.in or inside(town.standing[c.house], p)
		while c.next < c.way.size():
			var to: Vector3 = c.way[c.next]
			var last: bool = c.next == c.way.size() - 1
			if (
				Vector2(p.x - to.x, p.z - to.z).length() > (0.6 if last or c.next < 2 else 0.17)
				or not shut and c.next > 1 and not last and absf(p.y - to.y) > 0.8
			):
				break
			c.next += 1
			c.since = ticks
		if not shut and c.next == 1 and ticks - c.get("since", 0) > 240 and c.get("tried", 0) < 6:  # something of the yard stands there: come from another side
			c.tried = c.get("tried", 0) + 1
			c.since = ticks
			var foot: Vector3 = c.way[1]
			var from: Vector3 = (
				foot + (c.way[0] - foot).rotated(Vector3.UP, (0.5 if c.tried % 2 else -1.0) * c.tried * (1.0 if c.tried % 2 else 0.5))
			)
			c.way[0] = from
			c.way[c.way.size() - 1] = from
			var start: Vector3 = c.at * from
			c.w.position = Vector3(start.x, main.ground_at(start.x, start.z) + 0.05, start.z)
			continue
		if not shut and c.next < c.way.size() and ticks - c.get("since", 0) > PATIENCE:
			c.w.held = true
			there += 1
			continue
		if c.next >= c.way.size():
			c.w.held = true
			there += 1
			continue
		var to: Vector3 = c.at.basis * Vector3(c.way[c.next].x - p.x, 0, c.way[c.next].z - p.z)
		c.w.turn = atan2(-to.x, -to.z)
	if ticks < most and there < crowd.size():
		return
	if not shut:
		var told := 0
		var places := {}
		for c in crowd:
			if c.next < c.way.size():
				faults += 1
				told += 1
				var at_: Vector3 = (c.at.affine_inverse() * c.w.position).snappedf(0.1)
				var where := "%s %d at %s" % [town.standing[c.house].name, c.house, at_]
				if not places.has(where):  # one line for each place where somebody stopped
					places[where] = [0, "to %s, wanted %s; against %s" % [c.what, c.way[c.next], against(c)]]
				places[where][0] += 1
		for where: String in places:
			print("%d stopped: %s, %s" % [places[where][0], where, places[where][1]])
		print("   %.0f s" % (Time.get_ticks_msec() / 1000.0))
		print("%d of %d walkers went in, to their place and out again, %.0f seconds" % [crowd.size() - told, crowd.size(), ticks / 120.0])
		for c in crowd:
			c.w.queue_free()
		crowd.clear()
		shut = true
		town.leaves.open(0.0)
		for house in town.standing.size():
			for i in ROUND:
				var a := TAU * i / ROUND
				walker(
					town.standing[house].at,
					PackedVector3Array([Vector3(sin(a), 0, cos(a)) * 12.0, Vector3(-sin(a), 0, -cos(a)) * 1.0]),
					house
				)
		ticks = 1
		most = 14 * 120
		return
	for c in crowd:
		var p: Vector3 = c.at.affine_inverse() * c.w.position
		if c.in or p.y > 1.2:
			fault("%s: came in through a wall or up to a roof at %s" % [town.standing[c.house].name, p])
	print("   %.0f s" % (Time.get_ticks_msec() / 1000.0))
	print("%d walkers ran against the houses from all sides" % crowd.size())
	physics_frame.disconnect(tick)
	press(KEY_W, false)
	for c in crowd:
		c.w.queue_free()
	crowd.clear()
	await hand()
	for k: String in [
		"door latch",
		"door creak",
		"door shut",
		"cupboard small_creak",
		"cupboard small_shut",
		"lid lid_creak",
		"lid lid_shut",
		"shutter small_creak",
		"curtain rings"
	]:
		if many > 0 and k not in town.leaves.knocks.log_:
			fault("no sound: " + k)
	done()


func done() -> void:
	print("All good." if faults == 0 else "%d faults" % faults)
	town.free()  # or the engine takes minutes to close
	quit(1 if faults else 0)


func against(c: Dictionary) -> String:  # what stands in the way there
	var said := []
	for i in c.w.get_slide_collision_count():
		var hit: KinematicCollision3D = c.w.get_slide_collision(i)
		said.append("%s at %s" % [(hit.get_collider() as Node).name, (c.at.affine_inverse() * hit.get_position()).snappedf(0.01)])
	return ", ".join(said) if said else "nothing"


func inside(one: Dictionary, p: Vector3) -> bool:  # in a room, not in an open shed
	var rooms: Town.Kit.Rooms = town.made[one.name].rooms
	var c := rooms.cell(p + Vector3(0, 0.3, 0))
	return rooms.holds(c) and rooms.open[rooms.index(c)] == 1 and not town.made[one.name].airy.has(c)


func press(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)


func hand() -> void:  # every door by hand, from both sides; and somebody in the way of every leaf
	var w := Walker.new()
	root.add_child(w)
	w.setup(main, Vector3(0, main.ground_at(0, 0) + 0.05, 0))
	w.held = false
	w.set_process(false)
	w.set_physics_process(false)
	main.walker = w
	var hands := Hands.new(main, town)
	root.add_child(hands)
	var tried := 0
	var stood := 0
	for house in town.standing.size():
		var one := town.standing[house]
		if one.number >= Place.HOMES.size():  # the same houses once more
			continue
		for n in one.doors.size():
			var d: Dictionary = one.doors[n]
			var at: Transform3D = d.at
			var called := "%s, door %d%s" % [one.name, n, " (inner)" if d.indoors else ""]
			for side: float in [1.0, -1.0]:
				w.position = stand(at, d, side)
				if w.position == Vector3.INF:
					fault("%s: no room to stand before it on side %d" % [called, side])
					continue
				tried += 1
				for step: Array in [[1.0, "open"], [0.0, "shut"]]:
					var aim := at * (d.box as AABB).get_center()
					for i in 130:
						await physics_frame
						w.cam.global_position = w.position + Vector3.UP * 1.7
						w.cam.look_at(aim)
						if i == 10:
							press(KEY_E, true)
						if i == 16:
							press(KEY_E, false)
						hands.tick(1.0 / 120.0)
						town.tick(1.0 / 60.0, w.cam.position, [w.position])
					if absf(d.share - step[0]) > 0.01:
						fault("%s: E from side %d does not %s it, it stands at %.2f" % [called, side, step[1], d.share])
				town.leaves.want(d, 0.0)
				town.leaves.turn(d, 0.0)
			for x: float in [0.25, 0.6, 0.95, 1.3, 1.5]:  # somebody stands where the leaf wants to go
				for z: float in [-0.4, -0.75, -1.1, -1.4, 0.4]:
					var p := at * Vector3(x * d.side, 0.03, z)
					town.leaves.turn(d, 0.0)
					await physics_frame
					if not roomy(p, 0.32):
						continue
					stood += 1
					for to: float in [1.0, 0.0]:
						town.leaves.want(d, to)
						for i in 60:
							town.tick(1.0 / 30.0, p, [p])
						await physics_frame
						if not roomy(p, 0.29):
							fault("%s: the leaf stands in somebody at %.2f, %.2f" % [called, x, z])
						var ways_out := 0
						for k in 16:
							ways_out += int(roomy(p + Vector3(0.25, 0, 0).rotated(Vector3.UP, TAU * k / 16.0), 0.30))
						if ways_out == 0:
							fault("%s: somebody is shut in by the leaf at %.2f, %.2f" % [called, x, z])
					if d.share > 0.01:
						fault("%s: does not shut again after somebody stood at %.2f, %.2f" % [called, x, z])
					town.leaves.want(d, 0.0)
		town.tick(1.0 / 60.0, one.at.origin, [])
		town.look_in(one.at.origin, true)
		for d: Dictionary in one.leaves + one.shutters:
			await small(hands, w, one, ways[house], d)
	print("   %.0f s" % (Time.get_ticks_msec() / 1000.0))
	print("%d times E at a door, from outside and from inside; %d times somebody stood in the way of a leaf" % [tried, stood])
	print("   %.0f s" % (Time.get_ticks_msec() / 1000.0))
	print("E at %d doors of cupboards, lids and shutters; %d times somebody stood in the way" % [many, there])


var many := 0
var there := 0


func small(hands: Hands, w: Walker, one: Dictionary, way: Ways, d: Dictionary) -> void:  # a leaf that is not solid: can one reach it, open it and shut it from one place, and does it wait
	var called := "%s, %s (%s)" % [one.name, d.name, d.leaf]
	var found := false
	many += 1
	var places := []
	for n: int in way.reached:
		places.append(one.at * way.net.get_point_position(n))
	for i in 48:  # shutters from outside as well
		var o: Vector3 = d.at.origin + Vector3(1.0 + 0.3 * (i / 16), 0, 0).rotated(Vector3.UP, TAU * i / 16.0)
		o.y = main.ground_at(o.x, o.z)
		if d.kind == "shutter" and roomy(o, 0.32):
			places.append(o)
	places = places.filter(
		func(p: Vector3) -> bool:
			return Vector2(p.x - d.at.origin.x, p.z - d.at.origin.z).length() < 2.3 and absf(p.y + 1.0 - d.at.origin.y) < 1.7
	)
	places.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(d.at.origin) < b.distance_squared_to(d.at.origin))
	if d.get("pumps", "") == "heat":
		return  # coals
	if d.kind in ["wheel", "cradle", "bellows"]:
		await pushed(hands, w, d, called, places)
		return
	var from: float = d.share
	var opened := {}
	if d.kind == "shutter":  # its window has to stand open first, and the curtain
		for o: Dictionary in one.shutters:
			if o.kind == "casement" and o.window == d.window:
				opened[o.name] = [o, o.share]
				town.leaves.turn(o, 1.0)
	for p: Vector3 in places:
		if found:
			break
		found = true
		for to: float in [1.0 - from, from]:
			var got := false
			for aim: Vector3 in aims(d):
				w.position = p
				w.cam.global_position = p + Vector3.UP * 1.7
				town.look_in(w.cam.global_position)
				if w.cam.global_position.distance_to(aim) < 0.2:
					continue
				var hit := hands.find(w.cam.global_position, w.cam.global_position.direction_to(aim))
				if hit.is_empty() or hit.name != d.name and hit.get("partner", {}).get("name", "") != d.name:
					continue
				w.cam.look_at(aim)
				for i in 50:
					if i == 4:
						press(KEY_E, true)
					if i == 8:
						press(KEY_E, false)
					if i < 12:
						await physics_frame
					hands.tick(1.0 / 30.0)
					town.tick(1.0 / 30.0, w.cam.global_position, [w.position])
				got = absf(d.share - to) < 0.01
				if got:
					break
			found = found and got
		if not found:
			town.leaves.want(d, from)
			for i in 32:
				town.leaves.tick(1.0 / 30.0, [])
	if not found:
		fault("%s: no place where E opens and shuts it (%d tried)" % [called, places.size()])
	for p: Vector3 in places.slice(0, 24) if d.kind != "curtain" else []:  # somebody stands there
		there += 1
		for to: float in [1.0 - from, from]:
			var before: float = air(d, p)
			town.leaves.want(d, to, true)
			for i in 32:
				town.leaves.tick(1.0 / 30.0, [p] as Array[Vector3])
			if air(d, p) < minf(before, 0.17) - 0.01:
				fault("%s: the leaf goes %.2f m near to somebody at %s" % [called, air(d, p), (one.back * p).snappedf(0.1)])
		town.leaves.want(d, from)
		for i in 32:
			town.leaves.tick(1.0 / 30.0, [])
		if absf(d.share - from) > 0.01:
			fault("%s: does not go back after somebody stood in its way" % called)
	for q: Array in opened.values():
		town.leaves.turn(q[0], q[1])


func pushed(hands: Hands, w: Walker, d: Dictionary, called: String, places: Array) -> void:  # a push sets it going, and later it rests where it was
	var rest: Transform3D = d.node.transform
	for p: Vector3 in places:
		for aim: Vector3 in aims(d):
			w.position = p
			w.cam.global_position = p + Vector3.UP * 1.7
			town.look_in(w.cam.global_position)
			var hit := hands.find(w.cam.global_position, w.cam.global_position.direction_to(aim))
			if hit.is_empty() or hit.name != d.name:
				continue
			w.cam.look_at(aim)
			var far := 0.0
			for i in 60:
				if i == 4 or i == 8:
					press(KEY_E, i == 4)
				if i < 12:
					await physics_frame
				hands.tick(1.0 / 30.0)
				town.tick(1.0 / 30.0, w.cam.global_position, [w.position])
				var now: Transform3D = d.node.transform
				far = maxf(far, (now.basis.x - rest.basis.x).length() + (now.basis.y - rest.basis.y).length())
			if far < 0.05:
				continue
			for i in 400:
				town.leaves.run(1.0 / 30.0)
			if town.leaves.pushed.has(d):
				fault("%s: never comes to rest" % called)
			if d.kind == "cradle" and not d.node.transform.is_equal_approx(rest):
				fault("%s: does not rest where it stood" % called)
			return
	fault("%s: no place where E moves it (%d tried)" % [called, places.size()])


func aims(d: Dictionary) -> Array:
	var r := []
	for b: AABB in town.leaves.reaches(d):
		r.append_array([town.leaves.pose(d, d.share) * b.get_center(), d.at * b.get_center()])
	return r


func air(d: Dictionary, p: Vector3) -> float:  # from the leaf, as it stands now, to the middle line of a body: measured at its outline
	var at: Transform3D = town.leaves.pose(d, d.share)
	var box: AABB = d.box
	var r := 9.0
	for i in 11:
		for k in 5:
			var q := box.position + box.size * Vector3(i / 10.0, k / 4.0, k / 4.0)
			var o := at * q
			if o.y > p.y and o.y < p.y + 1.75:
				r = minf(r, Vector2(o.x - p.x, o.z - p.z).length())
	return r


func stand(at: Transform3D, d: Dictionary, side: float) -> Vector3:  # a free place before a door
	for far: float in [1.6, 1.4, 1.8, 1.25, 2.0, 2.2, 1.1, 0.9, 0.7, 0.55]:
		for x: float in [0.75, 0.45, 1.05, 0.0, 1.4, 1.8, -0.5]:
			if side < 0.0 and Vector2(x, far).length() < d.wide + 0.4:  # clear of the leaf, it opens to this side
				continue
			var p := at * Vector3(x * d.side, 0.03, side * far)
			if side > 0.0 and not d.indoors:  # the steps go down there
				p.y -= 0.0 if far < 1.3 else 0.35
				if not roomy(p, 0.32):
					p.y += 0.35
			if roomy(p, 0.32):
				return p
	return Vector3.INF


func roomy(p: Vector3, r: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var k := CapsuleShape3D.new()
	k.radius = r
	k.height = 1.70
	q.shape = k
	q.transform = Transform3D(Basis(), p + Vector3.UP * 0.92)
	q.collision_mask = main.ROCK
	if main.walker:
		q.exclude = [main.walker.get_rid()]
	return root.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
