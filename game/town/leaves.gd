extends Node3D
# Whatever turns on a hinge: doors, the doors of cupboards, lids of chests, shutters. What opens in reality opens in the game.
# A piece says it in its facts: hang: [{leaf: name, at: hinge, swing: how far, in radians, turn: how it is turned there when shut, axis: y or x, flip: upside down, rest: 1 stands open}]
# Nothing is ever pushed: a leaf that meets somebody waits, and turns on when they step aside. Only doors are solid; one walks past the open door of a cupboard.
# How things stand is kept in the house, under the name of the leaf (house.opened: name -> 0 shut, 1 open): all that saving or a message to others would need.
const Kit := preload("kit.gd")
const Knocks := preload("knocks.gd")
const SPEED := {
	"door": 1.5, "cupboard": 1.9, "lid": 1.3, "shutter": 1.4, "casement": 1.4, "curtain": 0.95, "wheel": 0.0, "cradle": 0.0, "bellows": 0.0
}  # casement: a leaf of a window, with its glass
const AIR := {
	"door": 0.36,
	"cupboard": 0.20,
	"lid": 0.24,
	"shutter": 0.30,
	"casement": 0.30,
	"curtain": 0.0,
	"wheel": 0.0,
	"cradle": 0.0,
	"bellows": 0.0
}  # metres from the middle of a body
var town: Node3D
var main: Node3D
var kit: Kit
var knocks: Knocks
var moving: Array[Dictionary] = []
var every := {}  # kind -> how all of them stand: for tests and pictures
var own := []  # materials of houses whose rooms have another light than the plan
var plain: Material


func _init(t: Node3D) -> void:
	town = t
	main = t.main
	kit = t.kit
	plain = t.plain
	knocks = Knocks.new(main)
	add_child(knocks)


func make(one: Dictionary, name_: String, leaf: String, kind: String, at: Transform3D, q: Dictionary) -> Dictionary:  # at: its hinge in the world, shut
	var flip := Transform3D(Basis(Vector3.BACK, PI)) if q.get("flip", 0) else Transform3D()
	var box := AABB()
	for s: PackedVector3Array in kit.pieces[leaf].solid:
		for v in s:
			box = AABB(flip * v, Vector3()) if box.size == Vector3.ZERO and box.position == Vector3.ZERO else box.expand(flip * v)
	if q.has("slide"):
		box = Kit.span(kit.pieces[leaf].cover)
	var left := absf(box.position.x) > absf(box.end.x)
	var rest: float = every.get(kind, float(q.get("rest", 0)))
	var share := float(one.opened.get(name_, rest))
	return {
		"name": name_,
		"leaf": leaf,
		"kind": kind,
		"house": one,
		"at": at,
		"axis": {"x": Vector3.RIGHT, "y": Vector3.UP, "z": Vector3.BACK}[q.get("axis", "y")],
		"swing": float(q.swing),
		"rolls": float(q.get("rolls", 0.0)),
		"flip": flip,
		"rest": rest,
		"share": share,
		"to": share,
		"box": box,
		"side": -1.0 if left else 1.0,
		"wide": maxf(absf(box.position.x), absf(box.end.x)),
		"hinge": null
	}


static func pose(d: Dictionary, share: float) -> Transform3D:
	return d.at * Transform3D(Basis(d.axis, smoothstep(0.0, 1.0, share) * float(d.swing)))


func door(one: Dictionary, d: Dictionary, q: Dictionary) -> void:  # stands for itself, solid
	var hinge := AnimatableBody3D.new()
	hinge.name = "door"
	hinge.sync_to_physics = false
	town.body(town.shapes(kit.pieces[d.leaf].solid), hinge)
	hinge.set_meta("of", "wood")
	add_child(hinge)
	d.hinge = hinge
	d.indoors = q.indoors
	d.index = q.index
	d.hangs = 0.0
	if not d.indoors:
		var shade: MeshInstance3D = town.node(kit.piece_mesh(d.leaf, 1), Transform3D(), plain, hinge)
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		one.shades.append(
			[
				shade,
				0,
				0,
				CASTS + ((d.at as Transform3D).origin).distance_to(one.at * (town.made[one.name].box as AABB).get_center()) * 1.3 + 1.0
			]
		)
	one.doors.append(d)
	put(d)


func shutters(one: Dictionary, list: Array) -> void:  # shutters and leaves of windows. Here only their shadow: they are drawn with the wall
	var kinds := {}
	for q: Dictionary in list:
		if not kinds.has(q.leaf):
			kinds[q.leaf] = []
		kinds[q.leaf].append(q)
	for leaf: String in kinds:
		var mine: Array = kinds[leaf]
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.mesh = kit.thing(leaf)[1]
		m.instance_count = mine.size()
		var e := MultiMeshInstance3D.new()
		e.multimesh = m
		e.transform = one.at
		e.custom_aabb = town.made[one.name].box.grow(0.5)
		e.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		e.material_override = plain
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(e)
		one.shades.append([e, 0, 0, CASTS])
		for i in mine.size():
			var q: Dictionary = mine[i]
			var d := make(one, q.name, leaf, "casement" if q.has("pane") else "shutter", one.at * (q.at as Transform3D), q)
			d.window = q.window
			d.shadow = m
			d.number = i
			d.indoors = false
			d.index = q.index
			d.hangs = float(q.get("rest", 0))
			one.shutters.append(d)
			put(d)
	for i in one.shutters.size():  # two leaves of one window belong together
		for k in one.shutters.size():
			if i != k and one.shutters[i].window == one.shutters[k].window and one.shutters[i].kind == one.shutters[k].kind:
				one.shutters[i].partner = one.shutters[k]


# A leaf that stands as the plan says is part of the wall (kit.gd, with_leaves). As soon as somebody moves it, it is hidden there and drawn for itself, until it is back
func loose(d: Dictionary, now: Transform3D) -> void:
	var one: Dictionary = d.house
	var away := not is_equal_approx(d.share, d.hangs)
	if away and not one.loose.has(d.index):
		var node := Node3D.new()
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(node)
		for l in 2 if d.indoors else Kit.LEVELS:
			var m := kit.piece_mesh(d.leaf, l, [Kit.OUT, Kit.IN] if l < 2 else [Kit.OUT, Kit.IN, Kit.PANES])
			if m:
				var e: Node3D = town.named(town.node(m, Transform3D(), one.look, node), "loose%d" % l)
				town.lit_as(one, e)
				town.dress(one, e, 10 + l if d.indoors else l, 11 + l if d.indoors else l + 1, d.at.origin)
		var panes := kit.piece_mesh(d.leaf, 0, [Kit.PANES])
		if panes:  # from near one looks through them, as through every window
			town.dress(one, town.node(panes, Transform3D(), town.glass, node), 0, 5, d.at.origin)
			var far: Node3D = town.named(town.node(kit.piece_mesh(d.leaf, 1, [Kit.PANES]), Transform3D(), one.look, node), "loose")
			town.lit_as(one, far)
			town.dress(one, far, 5, 2, d.at.origin)
		node.visible = not d.indoors or one.get("shown", false)
		one.loose[d.index] = [node, d]
		mask(one, d.index, true)
	elif not away and one.loose.has(d.index):
		one.loose[d.index][0].queue_free()
		one.loose.erase(d.index)
		mask(one, d.index, false)
	if one.loose.has(d.index):
		one.loose[d.index][0].transform = now * d.flip
	casts(one)


# From 30 m on a house throws the shadow of its far shape, and that has all leaves in it as the plan says (town.gd, erect). Their own shadows go on beyond that only while one of them stands otherwise
const CASTS := 30.0


func casts(one: Dictionary) -> void:
	for s: Array in one.shades:
		if s.size() > 3:
			s[2] = s[3] if one.loose.is_empty() else 60.0
			s[0].visibility_range_end = s[2] * town.how


func mask(one: Dictionary, index: int, on: bool) -> void:
	var bit := 1 << ((index - 1) % 30)
	var part := (index - 1) / 30
	one.gone[part] = one.gone[part] | bit if on else one.gone[part] & ~bit
	for q: Array in one.parts:
		q[0].set_instance_shader_parameter("gone", one.gone)


func of_thing(one: Dictionary, n: int, thing: String, at: Transform3D, dress: Callable, window: Variant) -> Array:  # doors and lids of what stands in the room, curtains. Returns their nodes
	var r := []
	var hang: Array = kit.pieces[thing].get("hang", [])
	for i in hang.size():
		var q: Dictionary = hang[i]
		var d := make(
			one,
			"thing %d %d" % [n, i],
			q.leaf,
			(
				"curtain"
				if q.has("slide")
				else (
					"bellows"
					if q.has("pumps")
					else "wheel" if q.has("spins") else "cradle" if q.has("rolls") else "lid" if q.get("axis", "y") == "x" else "cupboard"
				)
			),
			at * Kit.hinge(q),
			q
		)
		var node := Node3D.new()
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(node)
		dress.call(node, kit.thing(q.leaf), Transform3D())
		d.node = node
		if d.kind == "curtain":
			hang_up(d, window)
		d.pumps = q.get("pumps", "")
		d.thing = n
		one.leaves.append(d)
		put(d)
		r.append(node)
	return r


func hang_up(d: Dictionary, window: Variant) -> void:  # a curtain slides: its cloth is moved by house.gdshader, a plain sheet for each half holds off the sun
	d.cloth = d.node.get_children()
	d.beside = (kit.pieces[d.leaf].beside as Array).map(func(b: Array) -> AABB: return Kit.span(b))
	d.sheets = []
	if window == null:
		return
	d.window = window
	for b: AABB in d.beside:
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		var e: MeshInstance3D = town.node(q, Transform3D(), plain, d.node)
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		e.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		e.visibility_range_end = 30.0
		d.sheets.append(e)


func slide(d: Dictionary) -> void:
	var s := smoothstep(0.0, 1.0, d.share)
	for e: GeometryInstance3D in d.cloth:
		e.set_instance_shader_parameter("slide", s)
	for i in d.sheets.size():
		var b: AABB = d.beside[i]
		var all: AABB = d.box
		var x0 := lerpf(all.position.x + all.size.x * i / d.sheets.size(), b.position.x, s)
		var x1 := lerpf(all.position.x + all.size.x * (i + 1) / d.sheets.size(), b.end.x, s)
		d.sheets[i].transform = Transform3D(
			Basis.from_scale(Vector3(x1 - x0, all.size.y, 1.0)), Vector3((x0 + x1) / 2.0, all.get_center().y, all.get_center().z)
		)


static func reaches(d: Dictionary) -> Array:  # where one takes hold of it: a gathered curtain leaves its window free
	return d.beside if d.kind == "curtain" and d.share > 0.5 else [d.box]


func put(d: Dictionary) -> void:  # everything where it belongs
	var now := pose(d, d.share)
	if d.has("index"):
		loose(d, now)
	if d.hinge:
		d.hinge.transform = now
	elif d.kind == "bellows":
		blow(d, 1.0)
	elif d.has("node"):
		d.node.transform = now * d.flip
		if d.has("cloth"):
			slide(d)
	else:
		d.shadow.set_instance_transform(d.number, d.house.back * now * d.flip)


func turn(d: Dictionary, share: float) -> void:  # at once
	d.share = share
	put(d)
	if share == d.rest:
		d.house.opened.erase(d.name)
	else:
		d.house.opened[d.name] = share
	if d.kind != "door" or d.indoors:
		return
	var one: Dictionary = d.house
	var sum := 0.0
	var many := 0
	for o: Dictionary in one.doors:
		if not o.indoors:
			sum += smoothstep(0.0, 0.6, o.share)
			many += 1
	one.ajar = sum / many
	for e: GeometryInstance3D in one.lit:
		e.set_instance_shader_parameter("ajar", one.ajar)


# ---------- what one gives a push ----------
# A spinning wheel runs on and stops slowly, a cradle rolls to and fro until it rests. Nothing of it needs to be kept
var pushed: Array[Dictionary] = []


func push(d: Dictionary) -> void:
	if d.kind == "bellows":  # board, leather and coals belong together
		for o: Dictionary in d.house.leaves:
			if o.kind == "bellows" and o.thing == d.thing and is_instance_valid(o.node):
				o.force = minf(o.get("force", 0.0) + 1.0, 1.6)
				if not pushed.has(o):
					pushed.append(o)
		return
	d.force = minf(d.get("force", 0.0) + 1.0, 1.6)
	if not pushed.has(d):
		pushed.append(d)


func run(dt: float) -> void:
	for d: Dictionary in pushed.duplicate():
		if not is_instance_valid(d.node):
			pushed.erase(d)
			continue
		d.time = d.get("time", 0.0) + dt
		if d.kind == "bellows":
			d.force = move_toward(d.force, 0.0, dt * 0.24)
			blow(d, 1.0 - (0.5 - 0.5 * cos(d.time * 3.6)) * minf(d.force * 3.0, 1.0))
		elif d.kind == "wheel":
			d.force = move_toward(d.force, 0.0, dt * 0.16)
			d.angle = fposmod(d.get("angle", 0.0) - dt * 5.0 * sqrt(d.force), TAU)
			d.node.transform = d.at * Transform3D(Basis(d.axis, d.angle))
		else:
			d.force = move_toward(d.force, 0.0, dt * 0.12)
			var a: float = d.swing * smoothstep(0.0, 1.0, d.force) * sin(d.time * 3.4)
			var up := Vector3(0, d.rolls, 0)  # its rockers are arcs round this point: they roll and never sink into the floor
			d.node.transform = (
				d.at * Transform3D(Basis(), Vector3(-d.rolls * a, 0, 0) + up) * Transform3D(Basis(d.axis, a), Basis(d.axis, a) * -up)
			)
		if d.force == 0.0:
			d.time = 0.0
			pushed.erase(d)


func blow(d: Dictionary, up: float) -> void:  # up: 1 the board is lifted, 0 it lies on the folds
	if d.pumps == "turn":
		d.node.transform = d.at * Transform3D(Basis(d.axis, d.swing * lerpf(0.14, 0.93, up)))
	elif d.pumps == "fold":
		d.node.transform = d.at * Transform3D(Basis.from_scale(Vector3(1.0, lerpf(0.14, 0.93, up), 1.0)))
	else:  # each time the board goes down the coals flare up, between they fall back slowly
		d.node.transform = d.at
		var was: float = d.get("up", 1.0)
		var wind := maxf(was - up, 0.0) * 0.9
		d.up = up
		d.heat = 1.0 if d.get("force", 0.0) == 0.0 else lerpf(d.get("heat", 1.0), 1.0, 0.02) + wind
		for e: GeometryInstance3D in d.node.get_children():
			e.set_instance_shader_parameter("heat", d.heat)


func want(d: Dictionary, to: float, alone := false) -> void:  # from here on it turns by itself
	if d.kind in ["wheel", "cradle", "bellows"]:
		push(d)
		return
	if d.to != to:
		knocks.begins(d, to)
	d.to = to
	if d.share != to and not moving.has(d):
		moving.append(d)
	if d.has("partner") and not alone:
		want(d.partner, to, true)


func open(share: float, kinds := ["door"]) -> void:  # all at once: for tests and pictures
	for k: String in kinds:
		every[k] = share
	for one: Dictionary in town.standing:
		for d: Dictionary in one.doors + one.leaves + one.shutters:
			if d.kind in kinds:
				d.to = share
				d.rest = share
				turn(d, share)
		if "shutter" in kinds or "curtain" in kinds:
			relight(one, true)
	moving.clear()


func tick(dt: float, bodies: Array[Vector3]) -> void:  # bodies: the feet of those a leaf must not push
	knocks.tick(dt)
	for d: Dictionary in moving.duplicate():
		if d.has("node") and not is_instance_valid(d.node):  # far away by now
			d.house.opened[d.name] = d.to
			moving.erase(d)
			continue
		var next := move_toward(d.share, d.to, dt * float(SPEED[d.kind]))
		if bodies.any(func(p: Vector3) -> bool: return blocks(d, next, p)):
			knocks.waits(d)
			continue
		turn(d, next)
		knocks.turns(d)
		if d.share == d.to:
			moving.erase(d)
			knocks.ends(d)
			if d.kind == "shutter" or d.has("cloth") and d.has("window"):
				relight(d.house)
	run(dt)
	brighten(dt)


static func blocks(d: Dictionary, share: float, p: Vector3) -> bool:  # somebody stands where the leaf wants to go. Away from somebody it may always turn
	if d.kind == "curtain":
		return false
	var o: Vector3 = (d.at as Transform3D).affine_inverse() * p
	var next := gap(d, share, o)
	var air: float = AIR[d.kind]
	return next < air and next < gap(d, d.share, o)


static func gap(d: Dictionary, share: float, o: Vector3) -> float:  # from the leaf to the middle line of a body whose feet are at o, seen from the hinge
	var a := smoothstep(0.0, 1.0, share) * float(d.swing)
	var box: AABB = d.box
	if d.axis == Vector3.UP:
		if o.y > box.end.y or o.y + 1.8 < box.position.y:
			return 9.0
		var flat := Vector2(o.x, o.z)
		var way: Vector2 = Vector2(d.side, 0).rotated(-a)
		return flat.distance_to(way * clampf(flat.dot(way), 0.0, d.wide))
	var near := 9.0
	var turned := Basis(d.axis, a)
	for z: float in [0.3, 0.65, 1.0]:  # a lid: along its middle and its front edge
		var q := turned * Vector3(0, box.get_center().y, box.end.z * z)
		if q.y > o.y and q.y < o.y + 1.8:
			near = minf(near, Vector2(maxf(absf(o.x) - box.end.x, 0.0), o.z - q.z).length())
	return near


# ---------- the light in the rooms, when shutters are shut ----------
var jobs := []  # [number of the thread, house, what it brings]


func relight(one: Dictionary, wait := false) -> void:
	var dark := {}
	for d: Dictionary in one.shutters.filter(func(o: Dictionary) -> bool: return o.kind == "shutter"):
		dark[d.window] = dark.get(d.window, 0.0) + 0.5 * (1.0 - d.share)
	for d: Dictionary in one.leaves.filter(func(o: Dictionary) -> bool: return o.kind == "curtain" and o.has("window")):
		dark[d.window] = 1.0 - (1.0 - dark.get(d.window, 0.0)) * (1.0 - 0.70 * (1.0 - d.share))  # through cloth some of it still comes
	if dark == one.get("dark", town.made[one.name].dark):
		return
	one.dark = dark
	var h: Dictionary = town.plan(one.name)
	var brings := {}
	var id := WorkerThreadPool.add_task(func() -> void: brings.rooms = kit.rooms_of(h, dark))
	jobs.append([id, one, brings, dark])
	if wait:
		WorkerThreadPool.wait_for_task_completion(id)
		jobs.pop_back()
		shine(one, brings.rooms, 1.0)


func brighten(dt: float) -> void:
	for j: Array in jobs.duplicate():
		if WorkerThreadPool.is_task_completed(j[0]):
			WorkerThreadPool.wait_for_task_completion(j[0])
			jobs.erase(j)
			if j[1].dark == j[3]:  # nothing has changed since
				shine(j[1], j[2].rooms, 0.0)
	for look: ShaderMaterial in own:
		var fresh: float = look.get_meta("fresh")
		if fresh < 1.0:
			fresh = minf(fresh + dt * 2.0, 1.0)
			look.set_meta("fresh", fresh)
			look.set_shader_parameter("fresh", fresh)


func shine(one: Dictionary, rooms: Kit.Rooms, fresh: float) -> void:
	if rooms.glow.is_empty():
		return
	if one.look == town.made[one.name].look:  # from now on this house has a material of its own
		var look: ShaderMaterial = one.look.duplicate()
		for e: GeometryInstance3D in one.lit:
			if e.material_override == one.look:
				e.material_override = look
		one.look = look
		own.append(look)
		main.mats["town_own%d" % own.size()] = look
	for k: String in town.LIGHTS:
		one.look.set_shader_parameter(k + "_was", one.look.get_shader_parameter(k))
		one.look.set_shader_parameter(k, town.light_in(rooms, k))
	one.look.set_shader_parameter("fresh", fresh)
	one.look.set_meta("fresh", fresh)


func _exit_tree() -> void:
	for j: Array in jobs:
		WorkerThreadPool.wait_for_task_completion(j[0])
	jobs.clear()
