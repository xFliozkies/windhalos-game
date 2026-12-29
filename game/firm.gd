extends Node3D
# What one cannot walk through of the land and its rock, as far as anybody can meet it. The rock of the red island alone has three million triangles,
# the ground sixteen million points. What lies far from the player waits (the rock packed, the ground as the map of heights that the game has anyway)
# and becomes solid on another core long before they come. Nothing here can be seen.
const Spots := preload("spots.gd")
const NEAR := 300.0  # metres from the player to the edge of a piece: from here on it is made solid. No word and no blow reaches as far
const LEAVE := 420.0  # and from here on it is put away again
const REACH := 100.0  # metres round a guest who holds the God Shard of Memory: the host asks there what stands in the way of a skill
const AT_ONCE := 40.0  # whoever is suddenly so close to a piece (a command, a fall) waits for it
const FIELD := 256  # metres: one piece of ground
const TURNS := 40  # each piece is looked at every so many steps, three times a second


class Piece:
	var box: AABB  # in the world
	var at: Vector3
	var shape: Shape3D
	var body: StaticBody3D
	var task := -1
	var step := 0  # 0 put away, 1 being fetched, 2 being built, 3 solid

	func fetch() -> void:  # any thread
		pass

	func form() -> void:  # only the main thread
		pass


class Rock:
	extends Piece
	var packed: PackedByteArray
	var long := 0  # bytes, unpacked
	var faces: PackedVector3Array

	func fetch() -> void:
		faces = packed.decompress(long, FileAccess.COMPRESSION_ZSTD).to_vector3_array()

	func form() -> void:
		shape = ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		faces = PackedVector3Array()


class Ground:
	extends Piece
	var map: PackedFloat32Array  # the heights of the whole land; not a copy
	var other := {}  # number of a point -> its height, where the ground one walks on is not the one of the map
	var wide := 0
	var high := 0
	var left := 0
	var top := 0
	var open_ := false  # nothing at all in the void: there one falls
	var points: PackedFloat32Array

	func fetch() -> void:
		var side := FIELD + 1  # the last row is also the first of the next piece
		var has := mini(side, wide - left)
		var none := PackedFloat32Array()  # beyond the land
		none.resize(side)
		none.fill(NAN)
		for z in side:
			if z < high - top:
				var from := (top + z) * wide + left
				points.append_array(map.slice(from, from + has))
				points.append_array(none.slice(0, side - has))
			else:
				points.append_array(none)
		if open_:
			for i in points.size():
				if points[i] < -300.0:
					points[i] = NAN
		for n: int in other:
			var x := n % wide - left
			var z := n / wide - top
			if x >= 0 and z >= 0 and x < side and z < side:
				points[z * side + x] = other[n]

	func form() -> void:
		shape = HeightMapShape3D.new()
		shape.map_width = FIELD + 1
		shape.map_depth = FIELD + 1
		shape.map_data = points
		points = PackedFloat32Array()


var main: Node3D
var pieces: Array[Piece] = []
var room: RID  # an empty space: a question asked in it makes the engine build the shape, and that may happen on any core
var asks: PhysicsDirectSpaceState3D
var turn := 0
var going: Array[Piece] = []  # pieces on their way
var last := ""  # and for which
var waited := 0  # how often the game stood still for a piece (dev/ground.gd)
var was := Vector3.INF
var lie: Array[Vector3] = []  # where loose things lie: nothing falls through a rock because the player has gone


func _init(m: Node3D) -> void:
	main = m
	process_physics_priority = -100  # before the walker
	room = PhysicsServer3D.space_create()
	asks = PhysicsServer3D.space_get_direct_state(room)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for p in pieces:
			if p.task >= 0:
				WorkerThreadPool.wait_for_task_completion(p.task)
		asks = null
		PhysicsServer3D.free_rid(room)


static func pack(faces: PackedVector3Array, box: AABB, at: Vector3) -> Rock:  # any thread
	var p := Rock.new()
	p.at = at
	p.box = AABB(box.position + at, box.size)
	var b := faces.to_byte_array()
	p.long = b.size()
	p.packed = Spots.small(b)
	return p


static func unlike(map: PackedFloat32Array, solid: PackedFloat32Array, wide: int) -> Dictionary:  # any thread. Where the two differ
	var out := {}
	for z in map.size() / wide:
		var a := map.slice(z * wide, (z + 1) * wide)
		var b := solid.slice(z * wide, (z + 1) * wide)
		if a != b:
			for x in wide:
				if a[x] != b[x]:
					out[z * wide + x] = b[x]
	return out


func ground(f: Dictionary, map: PackedFloat32Array, other: Dictionary, open_: bool) -> void:  # a land, in square pieces
	var wide := int(f.nx)
	var high := int(f.nz)
	for top in range(0, high - 1, FIELD):
		for left in range(0, wide - 1, FIELD):
			var p := Ground.new()
			p.map = map
			p.wide = wide
			p.high = high
			p.left = left
			p.top = top
			p.open_ = open_
			for n: int in other:
				if n % wide >= left and n % wide <= left + FIELD and n / wide >= top and n / wide <= top + FIELD:
					p.other[n] = other[n]
			p.at = Vector3(f.x + left + FIELD * 0.5, 0, f.z + top + FIELD * 0.5)
			p.box = AABB(p.at - Vector3(FIELD * 0.5, 3000, FIELD * 0.5), Vector3(FIELD, 6000, FIELD))
			pieces.append(p)


func build(shape: Shape3D) -> void:  # any thread, once the shape has its points
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	asks.intersect_shape(q, 1)


static func put(shape: Shape3D, body: StaticBody3D) -> void:  # not by a CollisionShape3D: that would have the engine build it a second time
	body.shape_owner_add_shape(body.create_shape_owner(body), shape)


func all() -> void:  # the checks walk everywhere at the same time
	at_once(pieces)


func _physics_process(_dt: float) -> void:
	if main.walker == null:
		return
	var here: Vector3 = main.walker.position
	var jumped := here.distance_to(was) > 15.0
	was = here
	turn = (turn + 1) % TURNS
	if turn == 0:
		look_for_things()
	if turn % 2 and not jumped:
		return
	var eyes: Array[Vector3] = [here, main.walker.cam.global_position]
	# and where the crack or an arch would lead them; for that nobody waits
	if main.within(here):
		eyes.append(here + main.OUT - main.IN)
	else:
		eyes.append(here + main.IN - main.OUT)
		for i in 2:
			if here.distance_to(gate(i)) < NEAR:
				eyes.append(gate(1 - i))
	var others: Array[Vector3] = []  # places from which only the skills of the desert reach out (skills/skills.gd)
	if main.skills:
		others = main.skills.needs_firm()
	for p: Piece in going.duplicate():
		further(p)
	var now: Array[Piece] = []
	for i in range(0 if jumped else turn / 2, pieces.size(), 1 if jumped else TURNS / 2):
		var p := pieces[i]
		var far := INF
		for e in eyes:
			far = minf(far, e.distance_to(e.clamp(p.box.position, p.box.end)))
		var close := here.distance_to(here.clamp(p.box.position, p.box.end)) < AT_ONCE
		if not close:
			for e in lie:
				far = minf(far, e.distance_to(e.clamp(p.box.position, p.box.end)) + NEAR - 60.0)
			for e in others:
				far = minf(far, e.distance_to(e.clamp(p.box.position, p.box.end)) + NEAR - REACH)
		if p.step == 3:
			if far > LEAVE:
				away(p)
		elif close:
			now.append(p)
		elif p.step == 0 and far < NEAR and going.size() < (8 if far < 120.0 else 3):
			further(p)
	if now:
		at_once(now)


func gate(i: int) -> Vector3:
	return Vector3(main.gates[i].x, main.gates[i].y, main.gates[i].z)


func look_for_things() -> void:
	lie.clear()
	if main.hom == null or main.hom.goods == null:
		return
	var seen := {}
	for g: Node3D in main.hom.goods.loose:
		if is_instance_valid(g) and g.is_inside_tree():
			var k := Vector3i(g.global_position / 16.0)
			if not seen.has(k):
				seen[k] = true
				lie.append(g.global_position)


func further(p: Piece) -> void:
	if p.step == 0:
		p.step = 1
		p.task = WorkerThreadPool.add_task(p.fetch)
		going.append(p)
	elif WorkerThreadPool.is_task_completed(p.task):
		WorkerThreadPool.wait_for_task_completion(p.task)
		p.task = -1
		if p.step == 1:
			p.form()
			p.step = 2
			p.task = WorkerThreadPool.add_task(build.bind(p.shape))
		else:
			going.erase(p)
			stand(p)


func stand(p: Piece) -> void:
	p.body = StaticBody3D.new()
	if p is Rock:
		p.body.collision_layer = main.ROCK
	else:
		p.body.set_meta("of", "earth")  # what an axe finds there (craft/held.gd)
	p.body.position = p.at
	add_child(p.body)
	put(p.shape, p.body)
	p.step = 3


func at_once(all_: Array[Piece]) -> void:  # all of them side by side
	waited += all_.size()
	last = ""
	for p in all_:
		last += (
			"%s at %s, step %d, %d on their way; " % ["rock" if p is Rock else "ground", p.box.get_center().round(), p.step, going.size()]
		)
	for p in all_:
		if p.step == 0:
			further(p)
	while not all_.all(func(p: Piece) -> bool: return p.step == 3):
		for p in all_:
			if p.step < 3:
				if not WorkerThreadPool.is_task_completed(p.task):
					OS.delay_usec(200)
				further(p)


func away(p: Piece) -> void:
	p.body.queue_free()
	p.body = null
	p.shape = null
	p.step = 0
