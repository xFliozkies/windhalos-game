extends RefCounted
# What somebody sees who stands in a house: only what belongs to the rooms. Used by check.gd, town --check.
# From every place one can stand, on every floor and on every stair, rays go out in all directions, half of them close past the corners of what they meet: there the slits are.
# All doors are shut, the furniture is left out. The first thing a ray meets must be a side that belongs to the rooms, or a window.
# A fault: a slate or a stone of the outside, the back of something, or nothing at all, the sky.
const Kit := preload("kit.gd")
const RAYS := 110  # from each place
const AT_WORK := 6
const NEAR := 0.02  # metres past a corner
const SLIT := [Vector3(0.002, 0.001, -0.001), Vector3(-0.001, -0.002, 0.002)]  # a ray may slip through where two triangles meet: then its neighbours do not. Narrower than this no eye sees a slit
const PANE := Vector3(0.10, 0.10, 0.32)  # what lies so near to a pane of glass is the frame of a window
const OPENINGS := ["window", "door", "shed", "lean"]  # what sits in the depth of a wall shows its outer half too
var kit: Kit
var net: TriangleMesh
var whose := PackedInt32Array()  # triangle -> its piece in the list
var inner := PackedByteArray()  # triangle -> 1: belongs to the rooms, 2: glass
var corners := PackedVector3Array()
var list: Array
var glass: Array[AABB] = []
var holes: Array[AABB] = []  # windows without glass
var slits: Array[AABB] = []  # the openings of the other windows, as far as their leaves go: between two leaves one may see the sky
var recess: Array[AABB] = []  # the same with the timbers round them
var places := PackedVector3Array()
var found := []  # for each thread: piece, what, where from, where


func _init(k: Kit, h: Dictionary, ways: RefCounted, airy: Dictionary, rooms: RefCounted) -> void:
	kit = k
	var none: Dictionary = {"settle": h.settle, "luck": h.luck}
	var bend := Kit.Bend.new(none)
	list = h.pieces + h.doors
	var lines := Kit.Lines.new(kit.pieces, h.pieces)
	var faces := PackedVector3Array()
	for n in list.size():
		var q: Array = list[n]
		if q[0].begins_with("window_"):
			var w: Array = Kit.measure.window
			var box := AABB(Vector3(w[0], w[2], -0.1), Vector3(w[1] - w[0], w[3] - w[2], 0.3))
			(holes if q[0] == "window_hole" else slits).append(Kit.place(q) * box)
			recess.append(Kit.place(q) * box.grow(0.15))
		if q[0].begins_with("dormer"):  # the same round its panes
			slits.append(Kit.place(q) * AABB(Vector3(-0.66, 1.58, 3.62), Vector3(1.32, 0.94, 0.34)))
			glass.append(Kit.place(q) * AABB(Vector3(-0.80, 1.38, 3.62), Vector3(1.60, 1.34, 0.34)))  # its sill has a few holes as small as a nail
			glass.append(Kit.place(q) * AABB(Vector3(-0.80, 2.50, 2.44), Vector3(1.60, 0.16, 0.14)))  # the ends of the slates over the opening
		var shut := [q]
		for l: Dictionary in kit.pieces[q[0]].get("hang", []):
			if not kit.pieces[q[0]].has("gate") and not l.has("pane"):
				continue
			var t := Kit.place(q) * Kit.hinge(l)
			shut.append([l.leaf, t.origin.x, t.origin.y, t.origin.z, q[4]])
		for one: Array in shut:
			for g: int in [Kit.OUT, Kit.IN, Kit.PANES]:
				var a := kit.join([one], 0, [g], bend, rooms, lines)
				var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				var kind: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
				var leaf: bool = one[0].begins_with("door_")
				for i in ix.size():
					faces.append(v[ix[i]])
					if i % 3 == 0:
						whose.append(n)
						inner.append(2 if g == Kit.PANES or leaf else 1 if kind[ix[i]].y >= Kit.INDOORS else 0)
				if g == Kit.PANES and not v.is_empty():
					var b := AABB(v[0], Vector3.ZERO)
					for p in v:
						b = b.expand(p)
					var room := PANE if b.size.z < b.size.x else Vector3(PANE.z, PANE.y, PANE.x)
					glass.append(AABB(b.position - room, b.size + room * 2.0))
				if g == Kit.IN:
					for i in range(0, v.size(), 7):
						corners.append(v[i])
	net = TriangleMesh.new()
	net.create_from_faces(faces)
	for n: int in ways.reached:
		var p: Vector3 = ways.net.get_point_position(n)
		if not airy.has(rooms.cell(p + Vector3(0, 0.3, 0))) and rooms.indoors(p + Vector3(0, 0.3, 0)):
			places.append(p)
	for q: Array in h.pieces:
		if q[0].begins_with("stair"):
			var w: Array = kit.pieces[q[0]].walk.ways[0]
			for i in 20:
				places.append(Kit.place(q) * Vector3(w[0][0], w[0][1], w[0][2]).lerp(Vector3(w[1][0], w[1][1], w[1][2]), (i + 1) / 21.0))


func look() -> Array:  # [piece, what, how often, eye, place]: the worst first
	for i in AT_WORK:
		found.append({})
	var all := WorkerThreadPool.add_group_task(some, AT_WORK, AT_WORK)
	WorkerThreadPool.wait_for_group_task_completion(all)
	var sum := {}
	for f: Dictionary in found:
		for k: String in f:
			if sum.has(k):
				sum[k][2] += f[k][2]
			else:
				sum[k] = f[k]
	var r := sum.values()
	r.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	return r


func some(part: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 7 + part
	for i in range(part, places.size(), AT_WORK):
		for k in RAYS:
			var eye := places[i] + Vector3(r.randf_range(-0.12, 0.12), [1.70, 1.70, 1.25, 0.70][k % 4], r.randf_range(-0.12, 0.12))
			if not net.intersect_segment(places[i] + Vector3(0, 0.6, 0), eye).is_empty():
				continue  # the head would be in a beam
			var way: Vector3
			if k % 2:
				var c := corners[r.randi() % corners.size()]
				way = c + Vector3(r.randf_range(-NEAR, NEAR), r.randf_range(-NEAR, NEAR), r.randf_range(-NEAR, NEAR)) - eye
				if way.length() > 14.0:
					continue
			else:
				way = Vector3(r.randfn(), r.randfn(), r.randfn())
			way = way.normalized()
			var met := meets(eye, way)
			if met.is_empty() or SLIT.any(func(o: Vector3) -> bool: return meets(eye + o, way).is_empty()):
				continue
			var what: String = met[0]
			var n: int = met[1]
			var to: Vector3 = met[2]
			var key := "%s %s %s" % [what, list[n][0] if n >= 0 else "", (to if n >= 0 else eye).snappedf(0.8)]
			var f: Dictionary = found[part]
			if f.has(key):
				f[key][2] += 1
			else:
				f[key] = [list[n][0] if n >= 0 else "-", what, 1, eye, to]


func meets(eye: Vector3, way: Vector3) -> Array:  # [what is wrong, number of the piece, where], or nothing if all is well
	var hit := net.intersect_ray(eye, way)
	var to: Vector3 = hit.position if hit else eye + way * 30.0
	var through := func(b: AABB) -> bool: return b.intersects_segment(eye, to) != null
	if holes.any(through):
		return []
	if hit.is_empty():
		return [] if slits.any(through) else ["the sky", -1, to]
	var n := whose[hit.face_index]
	var side := inner[hit.face_index]
	if side == 2:
		return []
	if side == 1:
		return ["the back", n, to] if (hit.normal as Vector3).dot(way) > 0.02 else []
	var name_: String = list[n][0]
	var here := func(b: AABB) -> bool: return b.has_point(to)
	if in_wall(n, to):
		if recess.any(here) if name_.begins_with("gable") else OPENINGS.any(func(o: String) -> bool: return o in name_):
			return []
	return [] if glass.any(here) else ["the outside", n, to]


func in_wall(n: int, p: Vector3) -> bool:  # between the two faces of a wall
	var o := Kit.place(list[n]).affine_inverse() * p
	return o.z < Kit.frame + 0.02
