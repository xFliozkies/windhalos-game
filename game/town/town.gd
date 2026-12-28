extends Node3D
# Houses in the land. Which houses: town/houses/*.json, where they stand: put(). Three levels, one melts into the next, dot by dot; the lists of pieces are joined beside the game.
# The rooms are shapes of their own and only drawn when somebody can see them: from near through the glass, or through an open door.
const Kit := preload("kit.gd")
const Pictures := preload("res://pictures.gd")
const Layered := preload("layered.gd")
const AHEAD := 6
const Leaves := preload("leaves.gd")
const Reached := preload("reached.gd")
const REACH := [13.0, 44.0]  # metres at which a level hands over to the next, on the highest setting: the first measured to each section of a house, the second to its heart
const ROOM := 8.0  # the same for the two levels of the rooms
const GRASS := 18.0  # and for the grass on the roof
const LOOK := 18.0  # metres from the heart: from here on one can look into the rooms
const MIDDLE := 54.0  # from here on the sections of a house are set up, one house a frame
const NEAR := 28.0  # and from here on its finest level and its rooms
const ENDS := 1500.0
const LIGHTS := {"hearth": "glow", "windows": "windows", "doors": "doors"}  # name in the shader -> in rooms.gd
var main: Node3D
var kit: Kit
var leaves: Leaves  # doors, lids, shutters
var plans := {}  # name -> lists of pieces
var made := {}  # name -> shapes, bodies, material
var standing: Array[Dictionary] = []  # name, at, number, doors, ends (where one steps onto the grass) ...
var base := {}
var grass := ShaderMaterial.new()
var glass := ShaderMaterial.new()
var spots := ShaderMaterial.new()
var fire := ShaderMaterial.new()
var plain := StandardMaterial3D.new()  # for the shadow only: both sides, or the sun would shine through the boards of the roof
var how := 1.0
var lamps: Array[Vector3] = []
var far_sheet := 0  # the picture of the far level lies behind the sheets of the sets


func _init(m: Node3D) -> void:
	main = m
	kit = Kit.new()
	plain.cull_mode = BaseMaterial3D.CULL_DISABLED
	var sets := Kit.sets()
	var sheets := 0
	for q: Array in sets.own.values():
		sheets = maxi(sheets, int(q[4]) + 1)
	for n: String in ["base", "relief"]:
		var own := func(name_: Variant) -> String: return "%s_%s" % [name_, n]
		base[n] = layers((range(Kit.LAYERS).map(func(i: int) -> String: return "kit_%d" % i) + sets.shared).map(own))
		base["sheet_" + n] = layers((range(sheets).map(func(i: int) -> String: return "sheet_%d" % i) + ["far"]).map(own))
	far_sheet = sheets
	grass.shader = load("res://town/roof_grass.gdshader")
	for k: String in ["leaf_foot", "leaf", "leaf_tip", "straw_foot", "straw", "straw_tip", "pale"]:
		grass.set_shader_parameter(k, Color(main.look.grass[k]))
	glass.shader = load("res://town/glass.gdshader")
	glass.set_shader_parameter("storey", Kit.storey)
	for n: String in ["base", "relief"]:
		glass.set_shader_parameter(n, base[n])
	spots.shader = load("res://town/shade.gdshader")
	spots.render_priority = -1
	fire.shader = load("res://shaders/flame.gdshader")
	main.mats.town = paint()
	main.mats.town_grass = grass
	leaves = Leaves.new(self)
	add_child(leaves)


func paint() -> ShaderMaterial:  # one for each plan: it holds the light of its rooms
	var look := ShaderMaterial.new()
	look.shader = load("res://town/house.gdshader")
	for n: String in base:
		look.set_shader_parameter(n, base[n])
	for k: String in ["gold", "green", "under_gold", "under_green"]:
		look.set_shader_parameter(k, Color(main.look.ground[k]))
	look.set_shader_parameter("far_sheet", float(far_sheet))
	look.set_shader_parameter("storey", Kit.storey)
	look.set_shader_parameter("moss", Color(main.look.bark.moss))
	look.set_shader_parameter("soil", Color(main.look.ground.dirt_dark))
	return look


static func layers(names: Array) -> TextureLayered:  # packed for the card by tools/town/press.py. A card that cannot read them gets them unpacked, by the engine
	var wide := FileAccess.open(Kit.FOLDER + "pictures/%s.bc7" % names[0], FileAccess.READ).get_32()
	var files := names.map(func(n: String) -> String: return Kit.FOLDER + "pictures/%s.bc7" % n)
	var some := {}  # read ahead on threads, a few at a time: all of them are 0.4 GB
	var read := func(i: int, into: Array, first: int) -> void:
		into[i] = Pictures.layer(files[first + i]).data
	var next := func(i: int) -> PackedByteArray:
		if i % AHEAD == 0:
			var into := []
			into.resize(mini(AHEAD, names.size() - i))
			WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(read.bind(into, i), into.size(), -1, true))
			some.now = into
		return some.now[i % AHEAD]
	var card := Pictures.to_card(Image.FORMAT_BPTC_RGBA, wide, wide, names.size(), next, Pictures.less)
	if card.is_valid():
		var one := Layered.new()
		one.card = card
		one.texture_rd_rid = card
		Pictures.remember(one, files)
		return one
	var all: Array[Image] = []
	for i in names.size():
		all.append(Image.create_from_data(wide, wide, true, Image.FORMAT_BPTC_RGBA, next.call(i)))
	var t := Texture2DArray.new()
	t.create_from_images(all)
	return t


func plan(n: String) -> Dictionary:
	if not plans.has(n):
		plans[n] = JSON.parse_string(FileAccess.get_file_as_string("res://town/houses/%s.json" % n))
	return plans[n]


# ---------- building, beside the game ----------
var jobs := {}  # name of a plan -> number of its thread
var results := {}
var waiting: Array[Dictionary] = []  # houses that are not up yet


func put(n: String, at: Transform3D, number := 0, wash := "", home := {}) -> Dictionary:  # home: what this household has different from the one in the plan
	var h := plan(n)
	var back := at.affine_inverse()
	var ground := func(p: Vector3) -> float:
		var q := at * p
		return main.ground_at(q.x, q.z) - at.origin.y
	var before := kit.yard(h, ground)
	var one := {
		"name": n,
		"at": at,
		"back": back,
		"number": number,
		"wash": wash,
		"home": (h.get("home", {}) as Dictionary).merged(home, true),
		"yard": before.pieces,
		"ends": before.ends,
		"floors": before.floors,
		"doors": [],
		"shutters": [],
		"leaves": [],  # of the things in it
		"opened": {},  # what does not stand as in the plan
		"ajar": 0.0,
		"set_up": 0,  # its things: 0 none, 1 those in an open shed, 2 all
		"up": false
	}
	standing.append(one)
	waiting.append(one)
	if not made.has(n) and not jobs.has(n):
		results[n] = {}
		jobs[n] = WorkerThreadPool.add_task(work.bind(n, h, results[n]))
	# A thread writes only into a box of its own. If it put something new into the house itself while the game reads the house, the game would not find what it reads
	var box := {}
	one.brings = box
	one.job = WorkerThreadPool.add_task(func() -> void: box.front = prepared(kit.build_yard(before.pieces)))
	return one


func work(n: String, h: Dictionary, box: Dictionary) -> void:
	var b := kit.build(h)
	if not main.args.has("whole-shadows") and not Reached.only(n, b):
		push_warning("%s has changed: its shadow is drawn with everything, until somebody runs play.py town --reached 1" % n)
	prepared(b)
	b.inside = b.inside.map(func(l: Array) -> Array: return l.map(func(a: Array) -> ArrayMesh: return Kit.mesh(a)))
	b.lawn = b.blades.map(func(l: Array) -> Array: return l.map(func(a: Array) -> ArrayMesh: return Kit.mesh(a, true)))
	b.middles_inside = middles(b.inside)
	b.box = b.shell[2][0].get_aabb()
	b.panes_far = Kit.mesh(b.panes_far)
	b.panes = b.panes.map(func(a: Array) -> ArrayMesh: return Kit.mesh(a))
	b.floor_shade = Kit.mesh(b.floor_shade)
	var hides := ArrayOccluder3D.new()
	hides.set_arrays(b.skin[0], b.skin[1])
	b.skin = hides
	b.inside_shade = Kit.mesh(b.inside_shade)
	b.erase("blades")
	for q: Array in b.things:
		var n_: String = Kit.meant(q, h.get("home", {}))[0]
		kit.thing(n_)
		for l: Dictionary in kit.pieces[n_].get("hang", []):
			kit.thing(l.leaf)
	for l: Dictionary in b.shutters:
		kit.thing(l.leaf, Kit.LEVELS)
	box.house = b


static func prepared(b: Dictionary) -> Dictionary:
	b.shell = b.shell.map(func(l: Array) -> Array: return l.map(func(a: Array) -> ArrayMesh: return Kit.mesh(a)))
	b.middles = middles(b.shell)
	if b.shade is Array:
		b.shade = Kit.mesh(b.shade)
	return b


static func middles(shells: Array) -> Array:  # of each section
	return range(shells[0].size()).map(
		func(i: int) -> Vector3:
			var m: Mesh = shells[0][i] if shells[0][i] else shells[1][i]
			return m.get_aabb().get_center() if m else Vector3()
	)


func finish() -> void:  # waits until all houses are up: behind the loading picture, in tests
	for n: String in jobs:
		WorkerThreadPool.wait_for_task_completion(jobs[n])
		made[n] = results[n].house
		complete(n)
	jobs.clear()
	for one in waiting:
		WorkerThreadPool.wait_for_task_completion(one.job)
		erect(one)
	waiting.clear()


func complete(n: String) -> void:
	var b: Dictionary = made[n]
	var look := paint()
	var rooms: Kit.Rooms = b.rooms
	if not rooms.glow.is_empty():
		for k: String in LIGHTS:
			look.set_shader_parameter(k, light_in(rooms, k))
		look.set_shader_parameter("hearth_from", Vector3(rooms.from) * Kit.Rooms.CELL)
		look.set_shader_parameter("hearth_size", Vector3(rooms.size) * Kit.Rooms.CELL)
	var fires: Array = b.flames.filter(func(f: Array) -> bool: return f[1] > 0.0).map(func(f: Array) -> Vector3: return f[0])
	if not fires.is_empty():
		var o: Vector3 = fires.reduce(func(s: Vector3, f: Vector3) -> Vector3: return s + f, Vector3()) / fires.size()
		look.set_shader_parameter("fire_at", Vector4(o.x, o.y + 0.12, o.z, 1.0))
	look.set_shader_parameter("shed", 1.0 if b.doors.is_empty() and not b.airy.is_empty() else 0.0)
	b.look = look
	main.mats["town_" + n] = look
	b.shapes = shapes(b.solid)


static func light_in(rooms: Kit.Rooms, k: String) -> ImageTexture3D:
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_RGBAH, rooms.size.x, rooms.size.y, rooms.size.z, false, rooms.get(LIGHTS[k]))
	return t


static func shapes(solid: Array) -> Array:
	return solid.map(
		func(s: PackedVector3Array) -> ConvexPolygonShape3D:
			var x := ConvexPolygonShape3D.new()
			x.points = s
			return x
	)


func body(all: Array, into: CollisionObject3D) -> void:
	into.collision_layer = main.ROCK
	var o := into.create_shape_owner(into)
	for x: Shape3D in all:
		into.shape_owner_add_shape(o, x)


func erect(one: Dictionary) -> void:
	one.front = one.brings.front
	var b: Dictionary = made[one.name]
	var at: Transform3D = one.at
	var look: ShaderMaterial = b.look
	var painted := Color(one.wash if one.wash != "" else plan(one.name).wash).srgb_to_linear()
	var pale := Color("#c4aa80").srgb_to_linear()
	var ratio := Vector3(painted.r / pale.r, painted.g / pale.g, painted.b / pale.b)
	one.r = (b.box as AABB).size.length() * 0.5
	one.own = fposmod(one.number * 0.381966 + 0.2, 1.0)
	one.lit = []
	one.look = look
	one.parts = []  # what changes with the distance: [node, the level it is, the next one, from where the first change is measured]
	one.gone = Vector4i()
	one.loose = {}  # leaves that stand otherwise than in the plan (leaves.gd)
	one.ratio = ratio
	for q: Array in [[b.shell[2][0], look, "shell2"], [one.front.shell[2][0], look, "front2"], [b.lawn[2][0], grass, "lawn2"]]:
		if q[0]:
			var e := named(node(q[0], at, q[1]), q[2])
			if q[1] == look:
				lit_as(one, e)
			dress(one, e, 2, 3, at.origin)
	one.middle = []  # its sections, as long as somebody is near
	one.near = []
	one.inside = []
	one.shades = []
	for q: Array in [[b.shade, 0, 30], [b.shell[2][0], 30, 220], [one.front.shade, 0, 30], [b.inside_shade, -1, 0]]:
		if q[0]:
			var e := node(q[0], at, plain)
			e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			if q[1] < 0:
				one.sun_inside = e
				e.visible = false
			else:
				one.shades.append([e, q[1], q[2]])
	var hides := OccluderInstance3D.new()  # the engine leaves out what stands behind walls and roofs: things in rooms nobody can look into, houses behind houses
	hides.occluder = b.skin
	hides.transform = at
	add_child(hides)
	var stone := StaticBody3D.new()
	stone.transform = at
	body(b.shapes + shapes(one.front.solid), stone)
	add_child(stone)
	one.body = stone
	for d: Dictionary in b.doors:
		leaves.door(one, leaves.make(one, d.name, d.leaf, "door", at * (d.at as Transform3D), d), d)
	leaves.shutters(one, b.shutters)
	one.flames = flames(b.flames, at)
	for f: Array in flames(one.front.flames, at):  # a kiln beside the house: its fire is seen from afar
		one.flames.append([f[0], f[1], true])
	one.goods = {}  # the things in it, as far as they are set up: number in the plan -> nodes
	for f: Vector3 in one.front.lamps:
		lamps.append(at * f)
	one.up = true
	reach(how)


# Functions of the town, not kept in the house: what is kept in a house and holds the house itself is never freed
func dress(one: Dictionary, e: GeometryInstance3D, from: int, to: int, middle_: Vector3) -> void:
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e.set_instance_shader_parameter("own", one.own)
	e.set_instance_shader_parameter("gone", one.gone)
	var q := [e, from, to, middle_]
	one.parts.append(q)
	e.tree_exiting.connect(func() -> void: one.parts.erase(q))
	spread(one, q)


func lit_as(one: Dictionary, e: GeometryInstance3D) -> void:
	var at: Transform3D = one.at
	e.set_instance_shader_parameter("wash", one.ratio)
	e.set_instance_shader_parameter("home", Vector4(at.origin.x, at.origin.y, at.origin.z, at.basis.get_euler().y))
	e.set_instance_shader_parameter("ajar", one.ajar)
	one.lit.append(e)
	e.tree_exiting.connect(func() -> void: one.lit.erase(e))


func put_up(one: Dictionary, list: Array, mat: Material, part: String, from: int, to: int, middles_: Array) -> Array:
	var r := []
	for i in list.size():
		if list[i]:
			var e := named(node(list[i], one.at, mat), part)
			if mat == one.look:
				lit_as(one, e)
			dress(one, e, from, to, one.at * (middles_[i] as Vector3))
			r.append(e)
	return r


func middle(one: Dictionary) -> void:  # its walls and its roof in sections (kit.gd, sections)
	var b: Dictionary = made[one.name]
	one.middle = put_up(one, b.shell[1], one.look, "shell1", 1, 2, b.middles)
	one.middle.append_array(put_up(one, b.lawn[1], grass, "lawn1", 4, 2, b.middles))
	one.middle.append_array(put_up(one, one.front.shell[1], one.look, "front1", 1, 2, one.front.middles))
	one.middle.append_array(put_up(one, [b.panes_far], one.look, "panes", 5, 2, [Vector3()]))


func near_by(one: Dictionary) -> void:  # the finest level
	var b: Dictionary = made[one.name]
	one.near = put_up(one, b.shell[0], one.look, "shell0", 0, 1, b.middles)
	one.near.append_array(put_up(one, b.lawn[0], grass, "lawn0", 0, 4, b.middles))
	one.near.append_array(put_up(one, one.front.shell[0], one.look, "front0", 0, 1, one.front.middles))


func rooms_of(one: Dictionary) -> void:  # and glass one can look through
	var b: Dictionary = made[one.name]
	for l in 2:
		one.inside.append_array(put_up(one, b.inside[l], one.look, "rooms%d" % l, 10 + l, 11 + l, b.middles_inside))
	one.inside.append_array(put_up(one, b.panes, glass, "glass", 0, 5, b.middles))
	if b.floor_shade:
		var e := node(b.floor_shade, one.at, spots)
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		one.inside.append(e)
	for e: Node3D in one.inside:
		e.visible = one.get("shown", false)


static func away(nodes: Array) -> void:
	for e: Node3D in nodes:
		e.queue_free()
	nodes.clear()


func clear_out(one: Dictionary, all := true, until := 0) -> void:  # its things, or only those one cannot see from outside. until: then it stops and goes on in the next frame, a whole house at once takes 5 ms
	one.leaving = false
	for i: int in one.goods.keys():
		if all or not made[one.name].things[i][3]:
			if until > 0 and Time.get_ticks_usec() > until:
				one.leaving = true
				break
			for e: Node3D in one.goods[i]:
				e.free()
			one.goods.erase(i)
	one.leaves = one.leaves.filter(func(d: Dictionary) -> bool: return is_instance_valid(d.node))
	one.set_up = 1 if one.leaving and not all else 0  # what stands outside is still there; whoever comes back meanwhile finds the rest set up again


func flames(list: Array, at: Transform3D) -> Array:  # [place, how large: 0 a candle].  # the hearth, and the candles that burn in the evening
	var r := []
	for big: bool in [true, false]:
		var mine := list.filter(func(f: Array) -> bool: return (f[1] > 0.0) == big)
		if mine.is_empty():
			continue
		var q := QuadMesh.new()
		q.size = Vector2(0.52, 0.62) if big else Vector2(0.045, 0.085)
		q.center_offset = Vector3(0, 0.20 if big else 0.022, 0)
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_custom_data = true
		m.mesh = q
		m.instance_count = mine.size()
		for i in mine.size():
			m.set_instance_transform(
				i, Transform3D(Basis.from_scale(Vector3.ONE * (float(mine[i][1]) if big else 1.0)), at * (mine[i][0] as Vector3))
			)
			m.set_instance_custom_data(i, Color(fposmod(i * 0.381 + 0.13, 1.0), 0, 0))
		var e := MultiMeshInstance3D.new()
		e.multimesh = m
		e.material_override = fire
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		e.visible = false
		add_child(e)
		r.append([e, big])
	return r


func node(m: Mesh, at: Transform3D, mat: Material, into: Node3D = self) -> MeshInstance3D:
	var e := MeshInstance3D.new()
	e.mesh = m
	e.transform = at
	e.material_override = mat
	into.add_child(e)
	return e


static func named(e: Node3D, part: String) -> Node3D:  # test.gd counts how much each part draws
	e.set_meta("part", part)
	return e


# ---------- distance ----------
func reach(share: float) -> void:  # 1 on the highest setting, less on the others
	quiet_for = 0.0
	if share != how:  # the things are set up anew
		for one in standing:
			if one.up:
				clear_out(one)
	how = share
	for one in standing:
		for q: Array in one.get("parts", []):
			spread(one, q)
		for s: Array in one.get("shades", []):
			s[0].visibility_range_begin = s[1] * share
			s[0].visibility_range_end = s[2] * (share if s[1] == 0 else 1.0)


func spread(one: Dictionary, q: Array) -> void:  # from where to where a part is seen
	var marks := {0: -2.0, 1: REACH[0], 2: REACH[1], 3: ENDS / how, 4: GRASS, 5: LOOK, 10: -2.0, 11: ROOM, 12: REACH[1] * 1.04}
	var e: GeometryInstance3D = q[0]
	var a: float = marks[q[1]] * how
	var b: float = marks[q[2]] * how
	var comes: Vector3 = q[3] if q[1] in [1, 4, 11] else one.at.origin
	var goes: Vector3 = q[3] if q[2] in [1, 4, 11] else one.at.origin
	e.set_instance_shader_parameter("middle", comes)
	e.set_instance_shader_parameter("heart", goes)
	if main.args.has("only") and q[1] < 3:  # a test: this level at every distance
		e.visible = q[1] == int(main.args.only)
		e.set_instance_shader_parameter("fade", Vector4(-2, -1, 9000, 9001))
		return
	e.set_instance_shader_parameter("fade", Vector4(a * 0.92, a * 1.08 if a > 0.0 else -1.0, b * 0.92, b * 1.08))
	e.visibility_range_begin = maxf(a * 0.92 - off_middle(e, comes), 0.0)
	e.visibility_range_end = b * 1.08 + off_middle(e, goes)


static func off_middle(e: GeometryInstance3D, heart: Vector3) -> float:  # the engine measures to the middle of a shape, house.gdshader to the heart: so far apart are they
	var at := e.transform
	var over := e.get_parent_node_3d()
	while over:  # not global_transform: the house may not stand in the world yet
		at = over.transform * at
		over = over.get_parent_node_3d()
	return (at * e.get_aabb().get_center()).distance_to(heart) + 0.1


# The eye gets used to a dim loft: what is indoors grows brighter there within two seconds, but never as bright as a room with two windows
const USED := [0.24, 0.55, 1.7]  # so much daylight needs nothing; how strongly the eye makes up for less; at most
var was := Vector3(1e6, 0, 0)
var used := {}  # plan -> how far
var goal := {}


func adapt(eye: Vector3, dt: float) -> void:
	if eye.distance_to(was) > 0.4 or dt < 0.0:
		was = eye
		goal.clear()
		for one: Dictionary in seen:
			var day_: float = (made[one.name].rooms as Kit.Rooms).daylight(one.back * eye)
			if day_ >= 0.0:
				goal[one.name] = clampf(pow(USED[0] / (day_ + 0.01), USED[1]), 1.0, USED[2])
	for n: String in made:
		var to: float = goal.get(n, 1.0)
		var now: float = used.get(n, 1.0)
		if now == to:
			continue
		used[n] = to if dt < 0.0 else move_toward(now, to, dt * 0.35)
		for look: ShaderMaterial in (
			[made[n].look]
			+ standing.filter(func(o: Dictionary) -> bool: return o.name == n and o.up).map(func(o: Dictionary) -> Variant: return o.look)
		):
			look.set_shader_parameter("used", used[n])


var seen := []  # houses whose rooms are drawn
const FURNISH := 54.0  # metres: from here on the things are set up, a few each frame
const CLOSE := 26.0  # the same for what stands in closed rooms: one sees it only through the windows of a house nearby, or through an open door
const BUDGET := 600  # microseconds for setting up things in one frame
const FIRES := 90.0  # metres: so far one sees a fire outside

const QUIET := 100.0  # metres: farther off nothing about a house changes any more; all distances here are shorter
var quiet_at := Vector3()  # from this place the nearest house was so far away that
var quiet_for := 0.0  # nobody needs to ask again before the eye has gone so many metres


func look_in(eye: Vector3, at_once := false) -> void:
	if quiet_for > 0.0 and not at_once and eye.distance_to(quiet_at) < quiet_for:
		return
	var evening: bool = main.day == null or main.day.light < 0.72
	var until := Time.get_ticks_usec() + BUDGET
	var free_now := true
	seen.clear()
	quiet_at = eye
	quiet_for = 1e6
	for one in standing:
		if not one.up:
			quiet_for = 0.0
			continue
		var d: float = eye.distance_to(one.at.origin)
		quiet_for = minf(quiet_for, d - QUIET)
		if d < MIDDLE * how + 2.0 and one.middle.is_empty() and (free_now or at_once):
			middle(one)
			free_now = false
		elif d > MIDDLE * how * 1.25 and not one.middle.is_empty():
			away(one.middle)
		var see: float = MIDDLE if one.ajar > 0.0 else NEAR  # through an open door one looks into the rooms from further away
		if d < see and one.near.is_empty() and (free_now or at_once):
			near_by(one)
			free_now = false
		elif d > see * 1.25 and not one.near.is_empty():
			away(one.near)
		if d < see and one.inside.is_empty() and (free_now or at_once):
			rooms_of(one)
			free_now = false
		elif d > see * 1.25 and not one.inside.is_empty():
			away(one.inside)
		var near: bool = d < LOOK * how * 1.08 + 0.5
		var on: bool = near or one.ajar > 0.0 and d < REACH[1] * how * 1.1 + one.r
		if on:
			seen.append(one)
		if on != one.get("shown", false):
			one.shown = on
			for e: Node3D in one.inside + [one.sun_inside]:
				if e:
					e.visible = on
			for q: Array in one.loose.values():
				q[0].visible = on or not q[1].indoors
			for g: Array in one.goods.values():
				for e: Node3D in g:
					e.visible = on or e.get_meta("free")
		for f: Array in one.flames:
			f[0].visible = (on or f.size() > 2 and d < FIRES) and (f[1] or evening)
		var things: Array = made[one.name].things
		var want := 0 if d > FURNISH else 2 if d < CLOSE or one.ajar > 0.0 else 1  # nothing, what stands in an open shed, everything
		if want > one.set_up:
			for i in things.size():
				if (want == 2 or things[i][3]) and not one.goods.has(i):
					set_up(one, i)
					if Time.get_ticks_usec() > until and not at_once:
						break
			if Time.get_ticks_usec() <= until or at_once:
				one.set_up = want
		elif (one.set_up == 2 or one.get("leaving", false)) and d > CLOSE * 1.3 and one.ajar == 0.0 and d <= FURNISH:
			clear_out(one, false, 0 if at_once else until)
		elif d > FURNISH * 1.4 and not one.goods.is_empty():
			clear_out(one, true, 0 if at_once else until)
	if at_once:
		adapt(eye, -1.0)


func set_up(one: Dictionary, number: int) -> void:
	var g := []
	var w: Array = made[one.name].things[number]
	var q := Kit.meant(w, one.home)
	var shapes_: Array = kit.thing(q[0])
	var whole: Mesh = shapes_[0] if shapes_[0] else kit.thing(kit.pieces[q[0]].hang[0].leaf)[0]  # a cradle moves with all it is
	var at: Transform3D = one.at * (q[1] as Transform3D)
	var big: float = (whole.get_aabb() as AABB).size.length()
	var marks := [-2.0, clampf(5.0 + 4.0 * big, 6.0, 14.0) * how, clampf(14.0 + 14.0 * big, 16.0, 46.0) * how]  # small things change and go sooner
	var dressed := func(into: Node3D, all: Array, there: Transform3D) -> Array:
		var r := []
		for l in 2 if all[0] else 0:
			var e := named(node(all[l], there, one.look, into), "things%d" % l)
			lit_as(one, e)
			e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			e.set_instance_shader_parameter("own", one.own)
			e.set_instance_shader_parameter("heart", at.origin)
			e.set_instance_shader_parameter("middle", at.origin)
			e.set_instance_shader_parameter("dye", Kit.taken(Color(q[2]) if q[2] != "" else Color(0, 0, 0, 0)))
			var a: float = marks[l]
			var b: float = marks[l + 1]
			e.set_instance_shader_parameter("fade", Vector4(a * 0.92, a * 1.08 if a > 0.0 else -1.0, b * 0.92, b * 1.08))
			var r_ := off_middle(e, at.origin)
			e.visibility_range_begin = maxf(a * 0.92 - r_, 0.0)
			e.visibility_range_end = b * 1.08 + r_
			r.append(e)
		return r
	g.append_array(dressed.call(self, shapes_, at))
	g.append_array(leaves.of_thing(one, number, q[0], at, dressed, w[4]))
	for e: Node3D in g:
		e.set_meta("free", q[3])
		e.visible = q[3] or one.get("shown", false)
	one.goods[number] = g


# ---------- each frame ----------
func tick(dt: float, eye: Vector3, bodies: Array[Vector3]) -> void:  # bodies: the feet of those a leaf must not push through a wall
	if not waiting.is_empty():
		collect()
	leaves.tick(dt, bodies)
	look_in(eye)
	adapt(eye, dt)
	if main.day:
		light(eye)


func collect() -> void:  # what the threads have finished; one house a frame
	for n: String in jobs.keys():
		if WorkerThreadPool.is_task_completed(jobs[n]):
			WorkerThreadPool.wait_for_task_completion(jobs[n])
			jobs.erase(n)
			made[n] = results[n].house
			complete(n)
			return
	for one in waiting:
		if made.has(one.name) and WorkerThreadPool.is_task_completed(one.job):
			WorkerThreadPool.wait_for_task_completion(one.job)
			waiting.erase(one)
			erect(one)
			return


var near := Vector3(1e6, 0, 0)

var lit := false  # the lamps near the eye are those of the town


func light(eye: Vector3) -> void:  # the lanterns nearest to the eye light walls and ground, as in the villages of the red land
	if lamps.is_empty():
		return
	var there := lamps.any(func(p: Vector3) -> bool: return p.distance_squared_to(eye) < 160.0 * 160.0)
	if not there and not lit:  # far from the town the lamps of the red villages have these numbers (village.gd)
		return
	lit = there
	var burns := 1.0 - smoothstep(0.35, 0.80, float(main.day.light)) if there else 0.0
	if eye.distance_to(near) > 6.0:
		near = eye
		var all := lamps.duplicate()
		all.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(eye) < b.distance_squared_to(eye))
		var v := PackedVector4Array()
		v.resize(12)
		for i in mini(all.size(), 12):
			v[i] = Vector4(all[i].x, all[i].y + 0.10, all[i].z, 0.13 + 0.07 * i)
		for b: Dictionary in made.values():
			b.look.set_shader_parameter("lamps", v)
		for look: ShaderMaterial in leaves.own:
			look.set_shader_parameter("lamps", v)
		main.mats.ground.set_shader_parameter("lamps", v)
	RenderingServer.global_shader_parameter_set("lamps_mid", Vector4(eye.x, eye.y, eye.z, burns * 0.8) if there else Vector4())


func _exit_tree() -> void:  # doors, lids and shutters know their house and the house knows them: such a circle has to be opened, or nothing of the houses is freed
	for n: String in jobs:
		WorkerThreadPool.wait_for_task_completion(jobs[n])
	jobs.clear()
	for one in waiting:
		WorkerThreadPool.wait_for_task_completion(one.job)
	waiting.clear()
	for one in standing:
		for d: Dictionary in one.doors + one.leaves + one.shutters:
			d.clear()
		one.clear()
	standing.clear()
	seen.clear()
