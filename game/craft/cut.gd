extends Node3D
# An axe in the wood of the tree (materials/CRAFTING.md): after a few blows it turns into wood, and that is all (director, 2026-12-27: "they just turn into logs, for simplicity"). A limb: everything beyond the place one struck. The trunk: the whole tree, a low stump stays.
# As thick as the wood was there, that is what lies on the ground: logs, poles, branches. The numbers come from timber.gd, on a thread of their own. After some days, with nobody near, it has grown again.
const Goods := preload("../hom/goods.gd")
const Timber := preload("timber.gd")
const Chips := preload("chips.gd")
const SAME := 0.25  # metres along a limb: a blow so near goes on where the last one was
const DAYS := 3.0  # until it has grown again
const FAR := 90.0  # metres: nobody sees it come back
var main: Node3D
var craft: Node3D
var tree: Node3D
var wood := Timber.new()
var cut: Timber.Cut  # where the axe is at work
var from := Vector3.INF  # its first blow
var blows := 0
var left := {}  # how far it is, for tally.gd: at (in the space of the tree), blows, need, whole. The host tells the others
var todo := []  # blows and cuts that wait until the last one is worked out
var done: Array[Vector3] = []  # where it was cut, in this order
var job := -1  # on another thread
var then: Callable
var stump: Array[MeshInstance3D] = []  # bark, wood
var gone := -1.0  # the day on which something was cut last
var leaves: Chips
var fresh: ShaderMaterial
var grown := {}  # the tree as it was in the beginning


func _init(m: Node3D, c: Node3D) -> void:
	main = m
	craft = c
	name = "Cut"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	tree = main.things.tree
	fresh = Goods._skin("oak-rings")
	for m: Material in [main.mats["bark"], fresh]:
		var e := MeshInstance3D.new()
		e.material_override = m
		e.extra_cull_margin = 0.5
		e.visibility_range_end = 70.0
		tree.add_child(e)
		stump.append(e)
	leaves = Chips.new(main, "ash-planed", Vector3(0.062, 0.010, 0.040), 260, true)
	leaves.material_override = _green()
	leaves.lives = 2.6
	leaves.drag = 4.2
	leaves.custom_aabb = AABB(Vector3.ONE * -14.0, Vector3.ONE * 28.0)
	add_child(leaves)
	var stands := tree.transform
	var instead := craft.pull.instead as Array
	_beside(
		func() -> void:
			wood.read(main.things.list.tree, stands, instead, main.ground_at)
			for n: String in wood.cards:
				grown[n] = wood.cards[n].idx
			grown.far = wood.far_idx
			grown.near = wood.base
			grown.cells = {}
			for k: int in wood.cells:
				grown.cells[k] = wood.cells[k].rows
			grown.bytes = wood.corners(grown, wood.far_idx, wood.base),
		func() -> void: grown.shape = main.things.trunk.shape
	)


func _green() -> ShaderMaterial:  # single leaves in the air
	var m := ShaderMaterial.new()
	m.shader = load("res://hom/goods.gdshader")
	for q: Array in [[&"base", Color.WHITE], [&"relief", Color(0.5, 0.5, 0.8)]]:
		var i := Image.create_empty(1, 1, false, Image.FORMAT_RGB8)
		i.fill(q[1])
		m.set_shader_parameter(q[0], ImageTexture.create_from_image(i))
	m.set_shader_parameter(&"grass", 1.0)
	var c: Color = (main.mats["leaves_near"].get_shader_parameter(&"leaf") as Color).srgb_to_linear()
	m.set_shader_parameter(&"tint", Vector3(c.r, c.g, c.b) * 1.1)
	return m


# ---- another thread
func _beside(work: Callable, after: Callable) -> void:
	_wait()
	then = after
	job = WorkerThreadPool.add_task(work)


func _wait() -> void:  # until it is done
	if job < 0:
		return
	WorkerThreadPool.wait_for_task_completion(job)
	job = -1
	then.call()


func _exit_tree() -> void:
	if job >= 0:
		WorkerThreadPool.wait_for_task_completion(job)
		job = -1


func tick() -> void:
	if job >= 0 and WorkerThreadPool.is_task_completed(job):
		_wait()
	while job < 0 and not todo.is_empty():
		_next(todo.pop_front())


# ---- a blow
func strike(p: Vector3, who: int) -> void:  # p: in the space of the tree. With friends only the host counts (hom/share.gd)
	todo.append([p, who, false, false])


func falls(p: Vector3, who: int, quiet: bool) -> void:  # the host says: there it was cut. quiet: long ago
	todo.append([p, who, true, quiet])


func _next(q: Array) -> void:
	var p: Vector3 = q[0]
	if q[2]:
		_work_out(p, func() -> void: _becomes(q[1], q[3]))
	elif cut and _same(p):
		blows += 1
		if blows >= cut.need:
			main.hom.share.fell(from, q[1])
			_becomes(q[1], false)
		else:
			_counts()
	else:
		blows = 1
		left = {}
		_work_out(p, _counts)


func _counts() -> void:
	left = {"at": from, "blows": blows, "need": cut.need, "whole": cut.whole}
	main.hom.share.counts(left)


func _work_out(p: Vector3, after: Callable) -> void:
	cut = null
	from = p
	var found: Array[Timber.Cut] = [null]
	_beside(  # at the last blow everything is ready
		func() -> void:
			var c := wood.begin(p)
			if c:
				wood.part(c)
				wood.without(c)
				found[0] = c,
		func() -> void:
			cut = found[0]
			if cut and after:
				after.call()
	)


func _same(p: Vector3) -> bool:
	var off := p - cut.at
	if cut.whole:
		return Vector2(off.x, off.z).length() < maxf(cut.thick, cut.wide) * 0.75 * wood.u
	var on := off.dot(cut.along)
	return absf(on) < SAME * wood.u and (off - cut.along * on).length() < maxf(cut.thick, cut.wide) * wood.u


func _becomes(who: int, quiet: bool) -> void:  # who struck: at them the pieces fall
	var a := cut.after
	left = {} if quiet else {"at": from, "blows": cut.need, "need": cut.need, "whole": cut.whole}
	done.append(from)
	var at := tree.transform
	_show(a.bytes, a.cells, a.shape)
	stump[0].mesh = a.stumps[0]
	stump[1].mesh = a.stumps[1]
	wood.fell(cut)
	gone = main.day.days(main.time)
	for i in wood.pulls.size():
		if cut.falls[wood.pulls[i]]:
			craft.pull.with_limb(craft.pull.limbs[i])
	for i: int in a.pieces.size() if who == main.net.me and not quiet else 0:
		var q: Array = a.pieces[i]
		_lay(i, q[0], at * q[1], at.basis * q[2], at * cut.at if cut.whole else Vector3.INF)
	if not a.crown.is_empty() and not quiet:
		var some := PackedVector3Array()
		for p: Vector3 in a.crown:
			some.append(at * p)
		leaves.scatter(some, 1.6)
	if not quiet:
		craft.say("crash", at * cut.at)
	if who == main.net.me:
		craft.held.kick = 1.3 if cut.whole else 0.9
	cut = null


func _lay(i: int, kind: String, middle: Vector3, up: Vector3, foot: Vector3) -> void:  # where the wood was, but low: it is not to fall from the sky. foot: the stump, nothing lies on it
	var any := i * 2.4  # an angle, another one for each
	if foot != Vector3.INF:
		var out := (middle - foot) * Vector3(1, 0, 1)
		if out.length() < 1.0:
			out = Vector3(sin(any), 0, cos(any))
		middle = foot + out.normalized() * clampf(out.length(), 2.1 + 0.18 * (i % 5), 5.0)
	var off: Vector3 = (middle - main.walker.position) * Vector3(1, 0, 1)
	if off.length() < 1.3:  # nor onto the feet
		middle += (off.normalized() if off.length() > 0.05 else Vector3.RIGHT) * (1.3 - off.length())
	var flat := up * Vector3(1, 0, 1)
	flat = flat.normalized() if flat.length() > 0.3 * up.length() else Vector3(cos(any), 0, -sin(any))
	middle.y = main.floor_at(middle.x, middle.z) + 0.45 + 0.07 * (i % 6)
	up = (
		(
			flat
			+ (
				Vector3.UP
				* (
					main.floor_at(middle.x + flat.x * 0.5, middle.z + flat.z * 0.5)
					- main.floor_at(middle.x - flat.x * 0.5, middle.z - flat.z * 0.5)
				)
			)
		)
		. normalized()
	)
	var side := up.cross(Vector3.UP).normalized()
	var turn := Basis(side, up, side.cross(up))
	if kind == "oak_log":  # the long way of this one is x
		turn = Basis(up, side.cross(up), side)
	var t := Transform3D(turn, middle)
	t.origin -= t.basis * Goods.middle(kind)
	main.hom.goods.put(kind, t)


func _show(bytes: Dictionary, cells: Dictionary, shape: Shape3D) -> void:
	var t: Node3D = main.things
	for q: Array in [
		[t.wood[0], bytes.near], [t.wood[1], bytes.far], [t.crowns[0], bytes.crown], [t.crowns[1], bytes.small], [t.shade, bytes.shade]
	]:
		RenderingServer.mesh_surface_update_index_region(q[0].mesh.get_rid(), 0, 0, q[1])
	for k: int in cells:
		for mm: MultiMesh in t.pieces[k]:
			mm.buffer = cells[k]
	t.trunk.shape = shape


# ---- it grows again
func watch() -> void:  # several times a second
	if gone >= 0.0 and main.day.days(main.time) - gone > DAYS and main.hom.share.may_grow(tree.position, FAR):
		clear()
		main.hom.share.grown("tree")


func clear() -> void:
	_wait()
	todo.clear()
	done.clear()
	left = {}
	cut = null
	if gone < 0.0:
		return
	gone = -1.0
	wood.grown(grown)
	_show(grown.bytes, grown.cells, grown.shape)
	for e in stump:
		e.mesh = null
	for l: Object in craft.pull.limbs:
		if l.cut:
			craft.pull.grows_again(l)


func warm() -> void:  # behind the loading picture: fresh wood and leaves are drawn once
	var cam: Camera3D = main.walker.cam
	var ahead := cam.global_position - cam.global_basis.z * 1.5
	leaves.fly(ahead, Vector3.UP, 1.0)
	var e := MeshInstance3D.new()
	e.material_override = fresh
	e.mesh = Goods.meshes["log"][1]
	add_child(e)
	e.global_position = ahead
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	e.queue_free()
	leaves.visible = false
