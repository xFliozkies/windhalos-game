extends RefCounted
# Where one can walk in a house, found out from its pieces: floors, minus everything one bumps into, joined by doors and stairs. A net of points 0.25 m apart.
# Walkers in the test use it; inhabitants can use the same one. If a piece comes or goes, the net is made anew.
const Kit := preload("kit.gd")
const STEP := 0.25
const WIDE := 0.335  # half of a body, and a little air
var net := AStar3D.new()
var points := {}  # quarter metres -> number
var spots := []  # {do, piece, stand, at, look, reached}: what one can do here, and where


func _init(kit: Kit, h: Dictionary, yard: Array) -> void:
	var things: Array = h.things.map(func(q: Array) -> Array: return Kit.meant(q, h.get("home", {})))
	var bodies: Array[Array] = []  # lowest, highest, corners
	var ways := []
	var floors := []
	for q: Array in h.pieces + things + yard:
		var e: Dictionary = kit.pieces[q[0]]
		var t := Kit.place(q)
		for s: PackedVector3Array in e.solid:
			var v := t * s
			var low := v[0]
			var high := v[0]
			for p in v:
				low = low.min(p)
				high = high.max(p)
			bodies.append([low, high, v])
		for f: Array in e.get("walk", {}).get("floor", []):
			floors.append([t, f])
	var doors: Array = h.doors.map(func(q: Array) -> Array: return [q[0], Kit.place(q), q[5] if q.size() > 5 else Kit.SWING])
	for q: Array in h.pieces:
		for l: Dictionary in kit.pieces[q[0]].get("hang", []) if kit.pieces[q[0]].has("gate") else []:
			doors.append([l.leaf, Kit.place(q) * Kit.hinge(l), l.swing])
	for q: Array in doors:  # an open leaf stands in the way as well
		var t: Transform3D = q[1] * Transform3D(Basis(Vector3.UP, q[2]), Vector3())
		for s: PackedVector3Array in kit.pieces[q[0]].solid:
			var v := t * s
			var box := AABB(v[0], Vector3())
			for p in v:
				box = box.expand(p)
			bodies.append([box.position, box.end, v])
	for q: Array in h.pieces + h.doors + yard:
		var t := Kit.place(q)
		if kit.pieces[q[0]].has("gate"):
			ways.append([t * Vector3(0, 0, -0.60), t * Vector3(0, 0, 0.75)])
		for w: Array in kit.pieces[q[0]].get("walk", {}).get("ways", []):
			ways.append([t * Vector3(w[0][0], w[0][1], w[0][2]), t * Vector3(w[1][0], w[1][1], w[1][2])])
	solid = bodies
	for f: Array in floors:
		var a: Vector3 = f[0] * Vector3(f[1][0], 0, f[1][2])
		var b: Vector3 = f[0] * Vector3(f[1][1], 0, f[1][3])
		for i in range(ceili(minf(a.x, b.x) / STEP), floori(maxf(a.x, b.x) / STEP) + 1):
			for k in range(ceili(minf(a.z, b.z) / STEP), floori(maxf(a.z, b.z) / STEP) + 1):
				var p := Vector3(i * STEP, a.y, k * STEP)
				var n := key(p)
				if not points.has(n) and fits(p, bodies):
					points[n] = net.get_available_point_id()
					net.add_point(points[n], p)
	for n: Vector3i in points:
		for d: Vector3i in [Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(1, 0, 1), Vector3i(1, 0, -1)]:
			if points.has(n + d) and (d.x == 0 or d.z == 0 or points.has(n + Vector3i(d.x, 0, 0)) and points.has(n + Vector3i(0, 0, d.z))):
				net.connect_points(points[n], points[n + d])
	for w: Array in ways:
		var ends := []
		for p: Vector3 in w:
			ends.append(net.get_available_point_id())
			net.add_point(ends[-1], p)
			for n in net.get_point_ids():
				var o := net.get_point_position(n)
				if n != ends[-1] and absf(o.y - p.y) < 0.3 and o.distance_to(p) < 0.5:
					net.connect_points(ends[-1], n)
		net.connect_points(ends[0], ends[1])
	for q: Array in h.pieces + things:
		for u: Dictionary in kit.pieces[q[0]].get("use", []):
			if u.do == "take":
				continue  # whatever lies there: a hand finds it
			var t := Kit.place(q)
			var stand := t * Vector3(u.stand[0], u.stand[1], u.stand[2])
			stand.y = floor_below(Vector3(0, minf(stand.y, t.origin.y + u.at[1]), 0))  # what hangs from a beam belongs to the floor below it
			spots.append(
				{
					"do": u.do,
					"piece": q[0],
					"at": t * Vector3(u.at[0], u.at[1], u.at[2]),
					"stand": stand,
					"look": float(q[4]) * 90.0 + u.look
				}
			)


static func key(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x / STEP), roundi(p.y * 10.0), roundi(p.z / STEP))


func floor_below(p: Vector3) -> float:
	var storey := Kit.storey
	return floorf((p.y + 0.3) / storey) * storey


static func fits(p: Vector3, bodies: Array, body := [[0.14, 0.44, WIDE - 0.02], [0.44, 1.46, WIDE], [1.46, 1.76, 0.22]]) -> bool:
	for part: Array in body:  # feet, shoulders, head
		var y0: float = p.y + part[0]
		var y1: float = p.y + part[1]
		var r: float = part[2]
		for b: Array in bodies:
			var low: Vector3 = b[0]
			var high: Vector3 = b[1]
			if high.y < y0 or low.y > y1 or p.x < low.x - r or p.x > high.x + r or p.z < low.z - r or p.z > high.z + r:
				continue
			var cut := PackedVector2Array()  # what of it lies at this height
			var v: PackedVector3Array = b[2]
			for i in v.size():
				if v[i].y >= y0 and v[i].y <= y1:
					cut.append(Vector2(v[i].x, v[i].z))
				for j in i:
					for y: float in [y0, y1]:
						if (v[i].y - y) * (v[j].y - y) < 0.0:
							var o := v[i].lerp(v[j], (y - v[i].y) / (v[j].y - v[i].y))
							cut.append(Vector2(o.x, o.z))
			if cut.size() < 3:
				continue
			var ring := Geometry2D.convex_hull(cut)
			var me := Vector2(p.x, p.z)
			if Geometry2D.is_point_in_polygon(me, ring):
				return false
			for i in ring.size() - 1:
				if Geometry2D.get_closest_point_to_segment(me, ring[i], ring[i + 1]).distance_to(me) < r:
					return false
	return true


func settle(gate: Vector3) -> void:  # where one stands for each place: as the piece says, or where there is room within reach of the hand
	var start := nearest(gate, 1.2)
	var there := {}
	var todo := [start]
	while not todo.is_empty():
		var n: int = todo.pop_back()
		if n < 0 or there.has(n):
			continue
		there[n] = true
		todo.append_array(net.get_point_connections(n))
	for s: Dictionary in spots:
		var best := -1
		var far := 1e6
		for n: int in there:
			var o := net.get_point_position(n)
			if absf(o.y - s.stand.y) > 0.4:
				continue
			var hand := Vector2(o.x - s.at.x, o.z - s.at.z).length()
			var d := o.distance_to(s.stand)
			if d < far and (d < 0.70 or hand < 1.05):
				far = d
				best = n
		s.reached = best >= 0
		if best >= 0:
			s.stand = net.get_point_position(best)
	reached = there


var reached := {}
var solid: Array[Array] = []  # everything one bumps into: lowest, highest, corners


func rooms(gates: Array) -> Array:  # rooms by themselves: places next to each other, without doors and stairs. [numbers of the points], the largest first
	var r := []
	var had := {}
	for n: Vector3i in points:
		if had.has(n) or not reached.has(points[n]):
			continue
		var mine := []
		var todo := [n]
		while not todo.is_empty():
			var a: Vector3i = todo.pop_back()
			if had.has(a) or not points.has(a) or not reached.has(points[a]):
				continue
			var p := net.get_point_position(points[a])
			if gates.any(func(g: Vector3) -> bool: return absf(g.y - p.y) < 0.5 and Vector2(g.x - p.x, g.z - p.z).length() < 0.40):
				continue  # in an opening
			had[a] = true
			mine.append(points[a])
			for d: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
				todo.append(a + d)
		r.append(mine)
	r.sort_custom(func(a: Array, b: Array) -> bool: return a.size() > b.size())
	return r


func air(p: Vector3) -> float:  # how far it is to the nearest thing between knee and head
	var a := 0.0
	var b := 1.5
	for i in 7:
		var r := (a + b) / 2.0
		var free := true
		for q: Array in solid:
			if q[0].y > p.y + 1.7 or q[1].y < p.y + 0.3:
				continue
			if not fits(p, [q], [[0.3, 1.7, r]]):
				free = false
				break
		if free:
			a = r
		else:
			b = r
	return a


func narrowest(mine: Array) -> Array:  # the tightest place one must pass to get from the middle of a room to a place where one does something there: [how wide, where, for what]
	var wide := {}
	for n: int in mine:
		wide[n] = air(net.get_point_position(n)) * 2.0
	var start: int = mine[0]
	for n: int in mine:
		if wide[n] > wide[start]:
			start = n
	var best := {start: [wide[start], start]}
	var todo := {start: true}
	while not todo.is_empty():
		var n := -1
		for k: int in todo:
			if n < 0 or best[k][0] > best[n][0]:
				n = k
		todo.erase(n)
		for k in net.get_point_connections(n):
			if wide.has(k):
				var w: float = minf(best[n][0], wide[k])
				if not best.has(k) or w > best[k][0]:
					best[k] = [w, k if wide[k] < best[n][0] else best[n][1]]
					todo[k] = true
	var r := [9.0, Vector3(), ""]
	for s: Dictionary in spots:  # the last metre before a thing is always tight: what counts is the way until there
		var mine_ := [0.0, 0]
		for k: int in best:
			if net.get_point_position(k).distance_to(s.stand) < 1.0 and best[k][0] > mine_[0]:
				mine_ = best[k]
		if mine_[0] > 0.0 and mine_[0] < r[0]:
			r = [mine_[0], net.get_point_position(mine_[1]), s.piece]
	return r


func map(y: float) -> String:  # a floor as letters: . one can be there, o free but shut off, a blank: something stands there
	var r := ""
	var a := Vector3i(1000, 0, 1000)
	var b := -a
	for n: Vector3i in points:
		a = a.min(n)
		b = b.max(n)
	for k in range(a.z, b.z + 1):
		var line := "%6.2f  " % (k * STEP)
		for i in range(a.x, b.x + 1):
			var n: int = points.get(Vector3i(i, roundi(y * 10.0), k), -1)
			line += "  " if n < 0 else ". " if reached.has(n) else "o "
		r += line + "\n"
	return r + "x from %.2f to %.2f" % [a.x * STEP, b.x * STEP]


func nearest(p: Vector3, far := 0.55) -> int:
	var best := -1
	for n in net.get_point_ids():
		var o := net.get_point_position(n)
		if absf(o.y - p.y) < 0.4 and o.distance_to(p) < far:
			far = o.distance_to(p)
			best = n
	return best


func route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := nearest(from, 1.2)
	var b := nearest(to)
	return net.get_point_path(a, b) if a >= 0 and b >= 0 else PackedVector3Array()
