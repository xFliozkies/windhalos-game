extends RefCounted
# The church of Azhara: a wooden house with one bell tower round the plaster walls that desert.gd sets up, and white vaults over its columns.
#     for part in Church.new().build():    # on a thread: name, mesh, and in "made" the surface of the kit for each surface of the mesh
# Everything counts from the middle of its floor; the door looks to +z. Only what stands here is new: walls, columns, benches and shelves are models of the kit.
const Kingdom := preload("kingdom.gd")
const Threads := preload("threads.gd")


func build() -> Array:
	var cutter := Cutter.new()
	cutter.build()
	return cutter.done


class Cutter:
	extends Kingdom.Mason
	# the plaster walls: inside x 7.76 and z 9.76, outside 8.24 and 10.24, 6 m high. The wood stands before them, so deep that a window can lie in it
	const SIDE := 8.47
	const END := 10.47
	const IN := Vector2(7.76, 9.76)
	const RIDGE := 13.55  # the vaults below reach 11.6
	const PITCH := 0.85
	const EAVE := 8.95
	const LONG := 11.0  # half of the roof
	const ROW := 0.2  # one board of the walls
	const FOOT := 0.4  # here the boards begin
	const SPRING := 6.0  # on the columns
	const NAVE := 3.6  # x of the inner side of the arcade
	const AISLE := 4.4
	const BAYS := [[-8.0, 2.0], [-3.0, 3.0], [3.0, 3.0], [8.0, 2.0]]  # z of the middle, half its length: from column to column
	const MORE := {"Oiled": 1.2, "Walnut": 1.2, "Mirror": 1.0, "Oxide": 2.4, "Terracotta": 0.7, "Plaster": 4.0}  # plaster as large as on the walls beside it
	const LEVER := 0.32  # so far from z 0 there are no tiles on the side walls: there a lever hangs
	const BEND := 12  # pieces in half of a pointed arch
	const DOOR := {"x": 0.0, "half": 2.0, "sill": 0.0, "spring": 4.0, "rise": 2.0}
	const PORCH := {"x": 0.0, "half": 2.1, "sill": 0.0, "spring": 3.6, "rise": 2.5}
	const PORCH_TOP := 7.85
	const PORCH_END := 13.4
	const PORCH_SIDE := 3.3
	const TOWER_Z := 8.6
	const TOWER := 1.2  # half of its room for the bell
	const BELFRY := 14.7
	var grain := Vector3.ZERO  # which way the wood runs; zero: level
	var shift := Vector2.ZERO  # so that no two boards are the same

	func build() -> void:
		r.seed = 326
		for part: Callable in [walls, roof, tower, porch, vault, trims, altar]:
			if Threads.over:
				return
			part.call()
		for name_: String in chunks:
			var mesh := ArrayMesh.new()
			for k: Cut in chunks[name_].values():
				var a := []
				a.resize(Mesh.ARRAY_MAX)
				a[Mesh.ARRAY_VERTEX] = k.v
				a[Mesh.ARRAY_NORMAL] = k.n
				a[Mesh.ARRAY_TANGENT] = k.t
				a[Mesh.ARRAY_TEX_UV] = k.u
				a[Mesh.ARRAY_TEX_UV2] = k.w
				a[Mesh.ARRAY_INDEX] = k.x
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			done.append({"name": name_, "mesh": mesh, "made": chunks[name_].keys()})
		chunks.clear()

	# ---- the tools
	func metres(surface: String) -> float:
		return MORE[surface] if MORE.has(surface) else METRES[surface]

	func face(surface: String, p: Array, out: Vector3) -> void:  # like that of Mason, but the picture follows the grain
		var n := Vector3.ZERO
		for i in range(1, p.size() - 1):
			n += (p[i] - p[0]).cross(p[i + 1] - p[0])
		if n.length() < 1e-7:
			return
		n = n.normalized()
		if n.dot(out) < 0.0:
			p = p.duplicate()
			p.reverse()
			n = -n
		var side := grain - n * n.dot(grain)
		if side.length() < 0.1:
			side = Vector3.RIGHT if absf(n.y) > 0.9 else Vector3.UP.cross(n)
			side -= n * n.dot(side)
		side = side.normalized()
		var up := n.cross(side)
		var k := skin(surface)
		var m := metres(surface)
		var o := k.v.size()
		for q: Vector3 in p:
			k.v.append(q)
			k.n.append(n)
			k.t.append_array([side.x, side.y, side.z, 1.0])
			k.u.append(Vector2(q.dot(side), -q.dot(up)) / m + shift)
			k.w.append(Vector2.ZERO)
		for i in range(1, p.size() - 1):
			k.x.append_array([o, o + i + 1, o + i])

	func plank(surface: String, on: Transform3D, a: Vector3, b: Vector3, c := 0.012) -> void:  # a piece of wood from corner to corner, closed also below
		var lo := a.min(b)
		var hi := a.max(b)
		grain = on.basis[(hi - lo).max_axis_index()]
		shift = Vector2(r.randf(), r.randf())
		slab_on(surface, on, lo, hi, c)
		var d := c * Vector3(1, 0, 1)
		var p := [lo + d, Vector3(hi.x - c, lo.y, lo.z + c), Vector3(hi.x, lo.y, hi.z) - d, Vector3(lo.x + c, lo.y, hi.z - c)]
		face(surface, p.map(func(q: Vector3) -> Vector3: return on * q), -on.basis.y)
		grain = Vector3.ZERO
		shift = Vector2.ZERO

	# something bent, from rows of points. It looks to the point "to", or away from it. level: the picture lies on it from above
	func sheet(surface: String, rows: Array, to: Vector3, away := false, level := false) -> void:
		var k := skin(surface)
		var m := metres(surface)
		var o := k.v.size()
		var many: int = rows[0].size()
		var down := PackedFloat32Array()
		down.resize(many)
		var along_j := func(i: int, j: int) -> Vector3: return rows[i][mini(j + 1, many - 1)] - rows[i][maxi(j - 1, 0)]
		var along_i := func(i: int, j: int) -> Vector3: return rows[mini(i + 1, rows.size() - 1)][j] - rows[maxi(i - 1, 0)][j]
		var a_ := rows.size() / 2  # its middle says for all of it which side is seen
		var b_ := many / 2
		var turn := 1.0 if (along_j.call(a_, b_).cross(along_i.call(a_, b_)).dot(to - rows[a_][b_]) > 0.0) != away else -1.0
		for i in rows.size():
			var along := 0.0
			for j in many:
				var q: Vector3 = rows[i][j]
				var dj: Vector3 = along_j.call(i, j)
				var di: Vector3 = along_i.call(i, j)
				var n := dj.cross(di).normalized() * turn
				if j > 0:
					along += q.distance_to(rows[i][j - 1])
				if i > 0:
					down[j] += q.distance_to(rows[i - 1][j])
				var way := Vector3.RIGHT if level else dj
				way = (way - n * n.dot(way)).normalized()
				var fall := Vector3.BACK if level else di
				k.v.append(q)
				k.n.append(n)
				k.t.append_array([way.x, way.y, way.z, 1.0 if n.cross(way).dot(fall) < 0.0 else -1.0])
				k.u.append((Vector2(q.x, q.z) if level else Vector2(along, down[j])) / m + shift)
				k.w.append(Vector2.ZERO)
		for i in rows.size() - 1:
			for j in many - 1:
				var a := o + i * many + j
				var d := a + many
				k.x.append_array([a, d, a + 1, a + 1, d, d + 1] if turn > 0.0 else [a, a + 1, d, a + 1, d + 1, d])

	# the outline of an opening from its left foot over the point to the right one: two pieces of a circle. more: so much wider
	func outline(h: Dictionary, more := 0.0) -> Array:
		var c: float = (h.rise * h.rise - h.half * h.half) / (2.0 * h.half)
		var radius: float = c + h.half + more
		var stop := acos(-c / radius)
		var left := [Vector2(h.x - h.half - more, h.sill)] if h.sill < h.spring else []
		for i in BEND + 1:
			var a := lerpf(PI, stop, float(i) / BEND)
			left.append(Vector2(h.x + c + radius * cos(a), h.spring + radius * sin(a)))
		var out := left.duplicate()
		for i in range(left.size() - 2, -1, -1):
			out.append(Vector2(2.0 * h.x - left[i].x, left[i].y))
		return out

	func wide(h: Dictionary, y: float) -> float:  # half of an opening at this height
		if y <= h.spring:
			return h.half
		var c: float = (h.rise * h.rise - h.half * h.half) / (2.0 * h.half)
		return maxf(sqrt(maxf(pow(c + h.half, 2.0) - pow(y - h.spring, 2.0), 0.0)) - c, 0.0)

	func arc(across: float, high: float, many := 24) -> Array:
		var out := []
		for i in many + 1:
			var a := PI - i * PI / many
			out.append(Vector2(cos(a) * across, sin(a) * high))
		return out

	func circle(x: float, y: float, radius: float, many := 24) -> Array:
		var out := []
		for i in many + 1:
			out.append(Vector2(x + sin(i * TAU / many) * radius, y + cos(i * TAU / many) * radius))
		return out

	func at(on: Transform3D, line: Array, z: float) -> Array:
		return line.map(func(q: Vector2) -> Vector3: return on * Vector3(q.x, q.y, z))

	func band(surface: String, on: Transform3D, inner: Array, outer: Array, z0: float, z1: float, both := false) -> void:  # what lies between two lines, from z0 to z1
		var a := at(on, inner, z1)
		var b := at(on, outer, z1)
		var a0 := at(on, inner, z0)
		var b0 := at(on, outer, z0)
		var mid := Vector3.ZERO
		for q: Vector3 in a + a0:
			mid += q / (2.0 * a.size())
		for i in a.size() - 1:
			face(surface, [a[i], a[i + 1], b[i + 1], b[i]], on.basis.z)
			if both:
				face(surface, [a0[i], a0[i + 1], b0[i + 1], b0[i]], -on.basis.z)
		sheet(surface, [a, a0], mid)
		sheet(surface, [b, b0], mid, true)

	func disc(surface: String, on: Transform3D, line: Array, z: float) -> void:  # a flat field inside a line
		face(surface, at(on, line, z), on.basis.z)

	func wood() -> String:
		return "Cedar" if r.randf() < 0.68 else "Oiled"

	func siding(on: Transform3D, base: float, top: float, limit: Callable, holes: Array) -> void:  # board over board, each a little over the one below. limit: half the width at a height
		for i in ceili((top - base) / ROW - 0.01):
			var y0 := base + i * ROW
			var y1 := minf(y0 + ROW, top)
			var from := Vector2(-limit.call(y0), -limit.call(y1))  # x at the lower and at the upper edge
			for h: Dictionary in holes:
				var peak: float = h.spring + h.rise
				if y1 < h.sill + 0.01 or y0 > peak - 0.01:
					continue
				var half := Vector2(wide(h, y0), wide(h, minf(y1, peak)))
				boards(on, from, Vector2.ONE * h.x - half, y0, y1)
				from = Vector2.ONE * h.x + half
			boards(on, from, Vector2(limit.call(y0), limit.call(y1)), y0, y1)

	func boards(on: Transform3D, from: Vector2, to: Vector2, y0: float, y1: float) -> void:
		while from.x < to.x - 0.01 or from.y < to.y - 0.01:
			var end := to
			var cut := maxf(from.x, from.y) + r.randf_range(1.6, 4.6)
			if cut < minf(to.x, to.y) - 0.7:
				end = Vector2(cut, cut)
			var low := 0.048 + r.randf_range(-0.004, 0.004)
			var surface := wood()
			grain = on.basis.x
			shift = Vector2(r.randf(), r.randf())
			var a := on * Vector3(from.x, y0, low)
			var b := on * Vector3(end.x, y0, low)
			face(surface, [a, b, on * Vector3(end.y, y1, 0.012), on * Vector3(from.y, y1, 0.012)], on.basis.z)
			face(surface, [on * Vector3(from.x, y0, 0), on * Vector3(end.x, y0, 0), b, a], -on.basis.y)
			from = end
		grain = Vector3.ZERO
		shift = Vector2.ZERO

	func pierced(surface: String, on: Transform3D, half: float, base: float, top: Callable, h: Dictionary, z: float, to: Vector3) -> void:  # a smooth wall with an opening in it. top: its height at x
		var p := func(x: float, y: float) -> Vector3: return on * Vector3(x, y, z)
		var line := outline(h)
		for s: Array in [[-half, h.x - h.half], [h.x + h.half, half]]:
			if s[1] - s[0] > 0.001:
				face(surface, [p.call(s[0], base), p.call(s[1], base), p.call(s[1], top.call(s[1])), p.call(s[0], top.call(s[0]))], to)
		if h.sill > base:
			var x: float = h.half
			face(surface, [p.call(h.x - x, base), p.call(h.x + x, base), p.call(h.x + x, h.sill), p.call(h.x - x, h.sill)], to)
		for i in range(1, line.size() - 2):
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			face(surface, [p.call(a.x, a.y), p.call(b.x, b.y), p.call(b.x, top.call(b.x)), p.call(a.x, top.call(a.x))], to)

	func glazed(on: Transform3D, h: Dictionary, back: float, casing: String, out: float) -> void:  # a window: panes so far back in the wall, bars before them, a frame round it
		band(casing, on, outline(h), outline(h, 0.17), back, out)
		disc("Mirror", on, outline(h), back)
		var peak: float = h.spring + h.rise
		plank("Plaster", on, Vector3(h.x - 0.022, h.sill, back), Vector3(h.x + 0.022, peak - 0.02, back + 0.05), 0.0)
		var many := maxi(roundi((h.spring - h.sill) / 0.48), 1)
		for i in range(1, many + 1):
			var y: float = lerpf(h.sill, h.spring, float(i) / many)
			plank("Plaster", on, Vector3(h.x - h.half, y - 0.02, back), Vector3(h.x + h.half, y + 0.02, back + 0.04), 0.0)
		for s: float in [-1.0, 1.0]:  # in the head two small points under the large one
			var small := {
				"x": h.x + s * h.half * 0.5, "half": h.half * 0.5 - 0.02, "sill": h.spring, "spring": h.spring, "rise": h.rise * 0.52
			}
			band("Plaster", on, outline(small, -0.02), outline(small, 0.02), back, back + 0.04)
		plank(casing, on, Vector3(h.x - h.half - 0.24, h.sill - 0.11, back), Vector3(h.x + h.half + 0.24, h.sill, out + 0.09))

	func slope(on: Transform3D, run: float, half0: float, half1: float) -> void:  # shingles. on: the middle of the lower edge, y up the slope, z out of it
		grain = on.basis.y
		var many := ceili(run / 0.29)
		var high := run / many
		for i in many:
			var s0 := i * high - (0.05 if i == 0 else 0.0)
			var s1 := (i + 1) * high
			var e0 := lerpf(half0, half1, s0 / run)
			var e1 := lerpf(half0, half1, s1 / run)
			var x := -e0
			while x < e0 - 0.01:
				var w := r.randf_range(0.2, 0.42)
				if x + w > e0 - 0.12:
					w = e0 - x
				var end := x + w
				var low := s0 + r.randf_range(-0.022, 0.022)
				var lift := r.randf_range(0.045, 0.065)
				var dice := r.randf()
				var surface := "Oiled" if dice < 0.62 else "Cedar" if dice < 0.88 else "Walnut"
				shift = Vector2(r.randf(), r.randf())
				var a := on * Vector3(x, low, lift)
				var b := on * Vector3(end - 0.008, low, lift)
				face(
					surface,
					[a, b, on * Vector3(clampf(end - 0.008, -e1, e1), s1, 0.02), on * Vector3(clampf(x, -e1, e1), s1, 0.02)],
					on.basis.z
				)
				face(surface, [on * Vector3(x, low, 0), on * Vector3(end - 0.008, low, 0), b, a], -on.basis.y)
				x = end
		grain = Vector3.ZERO
		shift = Vector2.ZERO

	func leaning(edge: Vector3, top: Vector3, out: Vector3) -> Transform3D:  # the frame of a slope
		var up := (top - edge).normalized()
		var n := (out - up * up.dot(out)).normalized()
		return Transform3D(Basis(up.cross(n), up, n), edge)

	func rosette(on: Transform3D, radius: float) -> void:  # a halo in a ring of eight small ones
		disc("Walnut", on, circle(0, 0, radius).slice(0, 24), 0.06)
		band("Oiled", on, circle(0, 0, radius), circle(0, 0, radius + 0.17), 0.0, 0.17)
		band("Cedar", on, circle(0, 0, radius - 0.07), circle(0, 0, radius), 0.0, 0.13)
		for i in 8:
			var a := i * TAU / 8.0
			var x := sin(a) * radius * 0.62
			var y := cos(a) * radius * 0.62
			disc("Mirror", on, circle(x, y, radius * 0.2, 16).slice(0, 16), 0.075)
			band("Cedar", on, circle(x, y, radius * 0.19, 16), circle(x, y, radius * 0.27, 16), 0.05, 0.12)
		disc("Mirror", on, circle(0, 0, radius * 0.24, 16).slice(0, 16), 0.075)
		band("Gold", on, circle(0, 0, radius * 0.22), circle(0, 0, radius * 0.31), 0.05, 0.14)

	# ---- the house
	func roof_at(x: float) -> float:
		return RIDGE - PITCH * absf(x)

	func gable(y: float) -> float:
		return clampf((RIDGE - 0.12 - y) / PITCH, 0.0, SIDE)

	func walls() -> void:
		chunk = "church_walls"
		var full := func(_y: float) -> float: return END
		for s: float in [-1.0, 1.0]:
			var on := Transform3D(Basis(Vector3.UP, s * PI / 2.0), Vector3(s * SIDE, 0, 0))
			var holes := []
			for x: float in [-7.5, -2.5, 2.5, 7.5]:
				holes.append({"x": x, "half": 0.55, "sill": 1.4, "spring": 3.7, "rise": 0.98})
			siding(on, FOOT, 6.2, full, holes)
			for h: Dictionary in holes:
				glazed(on, h, -0.2, "Oiled", 0.10)
			footing(on, -END - 0.1, END + 0.1)
			plank("Oiled", on, Vector3(-END, 5.92, 0), Vector3(END, 6.24, 0.075))
			for x: float in [-1.0, 1.0]:
				plank("Oiled", on, Vector3(x * (END + 0.08), FOOT, -0.02), Vector3(x * (END - 0.2), 6.0, 0.08))
		for s: float in [-1.0, 1.0]:
			var on := Transform3D(Basis(Vector3.UP, 0.0 if s > 0.0 else PI), Vector3(0, 0, s * END))
			var holes := []
			for x: float in [-5.6, 5.6]:
				holes.append({"x": x, "half": 0.5, "sill": 1.4, "spring": 3.7, "rise": 0.9})
			if s > 0.0:
				holes.insert(1, DOOR)
			siding(on, FOOT, RIDGE - 0.12, gable, holes)
			var peak := RIDGE - 0.15
			face("Walnut", [on * Vector3(-SIDE, 6.15, 0), on * Vector3(SIDE, 6.15, 0), on * Vector3(0, peak, 0)], on.basis.z)
			for h: Dictionary in holes:
				if h != DOOR:
					glazed(on, h, -0.2, "Oiled", 0.10)
			for x: float in [-1.0, 1.0]:
				plank("Oiled", on, Vector3(x * (SIDE + 0.08), FOOT, -0.02), Vector3(x * (SIDE - 0.2), 6.1, 0.08))
				if s > 0.0:
					footing(on, x * 2.25, x * (SIDE + 0.1))
			if s < 0.0:
				footing(on, -SIDE - 0.1, SIDE + 0.1)
			rosette(on * Transform3D(Basis(), Vector3(0, 9.75, 0.03)), 0.95)
		var front := Transform3D(Basis(), Vector3(0, 0, END))
		band("Oiled", front, outline(DOOR), outline(DOOR, 0.24), -0.24, 0.12)
		plank("Oiled", front, Vector3(-2.0, 4.0, -0.7), Vector3(2.0, 4.18, 0.08))
		var fan := outline(DOOR).slice(1, 2 * BEND + 2)  # the light over the door
		disc("Mirror", front, fan, -0.3)
		face("Mirror", at(front, fan, -0.36), Vector3.FORWARD)
		for z: float in [-0.3, -0.42]:
			for i in range(1, 8):
				var turn := Basis(Vector3.BACK, PI / 2.0 - i * PI / 8.0)
				plank(
					"Plaster", front * Transform3D(turn, Vector3(0, 4.1, 0)), Vector3(-0.022, 0.5, z), Vector3(0.022, 1.92, z + 0.06), 0.0
				)
			for q: float in [0.5, 1.25]:
				var a := arc(q, q).map(func(v: Vector2) -> Vector2: return v + Vector2(0, 4.1))
				var b := arc(q + 0.05, q + 0.05).map(func(v: Vector2) -> Vector2: return v + Vector2(0, 4.1))
				band("Plaster", front, a, b, z, z + 0.06, true)

	func footing(on: Transform3D, from: float, to: float) -> void:  # stones under the wood; they go down into the sand
		var many := maxi(roundi(absf(to - from) / 0.95), 1)
		for i in many:
			var a := lerpf(from, to, float(i) / many)
			var b := lerpf(from, to, (i + 1.0) / many)
			slab_on(
				"Limestone",
				on,
				Vector3(minf(a, b) + 0.006, -0.5, -0.1),
				Vector3(maxf(a, b) - 0.006, FOOT + 0.02, 0.09 + r.randf_range(0.0, 0.02)),
				0.02
			)

	func roof() -> void:
		chunk = "church_roof"
		for s: float in [-1.0, 1.0]:
			var on := leaning(Vector3(s * EAVE, roof_at(EAVE), 0), Vector3(0, RIDGE, 0), Vector3(s, 1, 0))
			var run := Vector2(EAVE, EAVE * PITCH).length()
			slope(on, run, LONG, LONG)
			plank("Oiled", on, Vector3(-LONG + 0.03, 0.0, -0.06), Vector3(LONG - 0.03, run, 0.0), 0.0)
			for i in 23:  # the ends of the rafters
				var x := -LONG + 0.35 + i * (2.0 * LONG - 0.7) / 22.0
				plank("Cedar", on, Vector3(x - 0.045, 0.06, -0.2), Vector3(x + 0.045, 0.75, -0.06), 0.0)
			for e: float in [-1.0, 1.0]:
				plank("Oiled", on, Vector3(e * (LONG + 0.05), -0.06, -0.3), Vector3(e * (LONG - 0.02), run + 0.02, 0.05))
				plank("Cedar", on, Vector3(e * (LONG + 0.08), -0.08, -0.02), Vector3(e * (LONG - 0.02), run + 0.02, 0.08))
			plank("Cedar", on, Vector3(-LONG - 0.06, run - 0.2, 0.05), Vector3(LONG + 0.06, run + 0.05, 0.085))

	func tower() -> void:
		chunk = "church_tower"
		var middle := Vector3(0, 0, TOWER_Z)
		var hole := {"x": 0.0, "half": 0.52, "sill": BELFRY + 0.6, "spring": BELFRY + 1.35, "rise": 0.72}
		var top := BELFRY + 2.5
		for i in 4:
			var turn := Basis(Vector3.UP, i * PI / 2.0)
			var on := Transform3D(turn, middle + turn * Vector3(0, 0, TOWER))
			var skirt := [Vector2(1.62, 11.9), Vector2(1.62, 12.6), Vector2(1.42, 13.3), Vector2(1.29, 14.0), Vector2(1.24, BELFRY)]
			for k in 4:  # its foot is clad with metal
				var a: Vector2 = skirt[k]
				var b: Vector2 = skirt[k + 1]
				var p := [Vector3(-a.x, a.y, a.x), Vector3(a.x, a.y, a.x), Vector3(b.x, b.y, b.x), Vector3(-b.x, b.y, b.x)]
				face("Oxide", p.map(func(q: Vector3) -> Vector3: return middle + turn * q), turn * Vector3(0, 0.2, 1))
			siding(on, BELFRY, top, func(_y: float) -> float: return TOWER, [hole])
			pierced("Walnut", on, TOWER - 0.12, BELFRY, func(_x: float) -> float: return top, hole, -0.12, -on.basis.z)
			band("Oiled", on, outline(hole), outline(hole, 0.13), -0.13, 0.1)
			plank("Oiled", on, Vector3(-0.72, hole.sill - 0.09, -0.14), Vector3(0.72, hole.sill, 0.17))
			for k in 5:  # a low railing in the opening
				plank("Cedar", on, Vector3(-0.42 + k * 0.2, hole.sill, -0.06), Vector3(-0.38 + k * 0.2, hole.sill + 0.34, -0.02), 0.0)
			plank("Cedar", on, Vector3(-0.52, hole.sill + 0.34, -0.08), Vector3(0.52, hole.sill + 0.39, 0.0), 0.0)
			for s: float in [-1.0, 1.0]:
				plank("Oiled", on, Vector3(s * (TOWER + 0.09), BELFRY, -0.1), Vector3(s * (TOWER - 0.15), top, 0.09))
			plank("Oiled", on, Vector3(-1.34, BELFRY - 0.08, -0.1), Vector3(1.34, BELFRY + 0.12, 0.15))
			plank("Oiled", on, Vector3(-1.32, top - 0.22, -0.1), Vector3(1.32, top, 0.13))
			plank("Cedar", on, Vector3(-1.5, top, -0.2), Vector3(1.5, top + 0.1, 0.3))
			for k in 6:
				plank("Cedar", on, Vector3(-1.1 + k * 0.42, top - 0.36, 0.1), Vector3(-1.0 + k * 0.42, top, 0.24), 0.0)
			var line := [Vector2(1.72, top + 0.06), Vector2(1.08, top + 0.95), Vector2(0.55, top + 2.2), Vector2(0.09, top + 3.9)]
			for k in 3:
				var a: Vector2 = line[k]
				var b: Vector2 = line[k + 1]
				var from := middle + turn * Vector3(0, a.y, a.x)
				var frame := leaning(from, middle + turn * Vector3(0, b.y, b.x), turn.z + Vector3.UP * 0.2)
				var run := a.distance_to(b)
				slope(frame, run, a.x, b.x)
				face(
					"Walnut",
					[frame * Vector3(-a.x, 0, 0), frame * Vector3(a.x, 0, 0), frame * Vector3(b.x, run, 0), frame * Vector3(-b.x, run, 0)],
					frame.basis.z
				)
				var hip := leaning(
					middle + turn * Vector3(a.x, a.y, a.x), middle + turn * Vector3(b.x, b.y, b.x), turn * Vector3(1, 0.2, 1)
				)
				plank(
					"Oiled",
					hip,
					Vector3(-0.055, -0.04, -0.03),
					Vector3(0.055, Vector3(a.x - b.x, b.y - a.y, a.x - b.x).length() + 0.02, 0.055),
					0.0
				)
		face(
			"Oiled",
			[
				Vector3(-1.72, top + 0.05, TOWER_Z - 1.72),
				Vector3(1.72, top + 0.05, TOWER_Z - 1.72),
				Vector3(1.72, top + 0.05, TOWER_Z + 1.72),
				Vector3(-1.72, top + 0.05, TOWER_Z + 1.72)
			],
			Vector3.DOWN
		)
		slab("Walnut", Vector3(-TOWER, BELFRY - 0.1, TOWER_Z - TOWER), Vector3(TOWER, BELFRY + 0.02, TOWER_Z + TOWER), 0.0)
		# the bell on its beam
		plank("Oiled", plain(0, 0, TOWER_Z), Vector3(-1.1, top - 0.42, -0.08), Vector3(1.1, top - 0.24, 0.08))
		var bell := middle + Vector3.UP * (BELFRY + 0.95)
		turned(
			"Bronze",
			bell,
			[
				Vector2(0.38, 0.0),
				Vector2(0.44, 0.02),
				Vector2(0.41, 0.12),
				Vector2(0.31, 0.34),
				Vector2(0.27, 0.62),
				Vector2(0.23, 0.78),
				Vector2(0.1, 0.86),
				Vector2(0.06, 0.9),
				Vector2(0.06, 1.15)
			],
			24
		)
		turned("Bronze", bell, [Vector2(0.18, 0.78), Vector2(0.24, 0.5), Vector2(0.36, 0.0)], 24)
		turned("Bronze", bell, [Vector2(0.0, -0.14), Vector2(0.07, -0.08), Vector2(0.02, 0.02), Vector2(0.02, 0.75)], 8)
		# a halo on the point, with a splinter in it
		var tip := middle + Vector3.UP * (top + 3.8)
		turned(
			"Gold",
			tip,
			[Vector2(0.16, 0), Vector2(0.18, 0.08), Vector2(0.07, 0.18), Vector2(0.11, 0.3), Vector2(0.05, 0.4), Vector2(0.04, 0.62)],
			12
		)
		band("Gold", Transform3D(Basis(), tip + Vector3.UP * 0.98), circle(0, 0, 0.31), circle(0, 0, 0.38), -0.03, 0.03, true)
		splinter("Gold", tip + Vector3.UP * 0.98, 0.09, 0.25)

	func splinter(surface: String, mid: Vector3, across: float, high: float) -> void:
		for i in 4:
			var a := Vector3(sin(i * TAU / 4.0), 0, cos(i * TAU / 4.0)) * across
			var b := Vector3(sin((i + 1) * TAU / 4.0), 0, cos((i + 1) * TAU / 4.0)) * across
			for s: float in [-1.0, 1.0]:
				face(surface, [mid + a, mid + b, mid + Vector3.UP * high * s], a + b)

	func porch() -> void:
		chunk = "church_porch"
		var on := Transform3D(Basis(), Vector3(0, 0, PORCH_END))
		var top := func(x: float) -> float: return PORCH_TOP - 0.1 - absf(x)
		var limit := func(y: float) -> float: return clampf(PORCH_TOP - 0.1 - y, 0.0, PORCH_SIDE)
		var low := PORCH_TOP - 0.1 - PORCH_SIDE
		siding(on, 0.2, PORCH_TOP - 0.1, limit, [PORCH])
		pierced("Oiled", on, PORCH_SIDE, 0.0, top, PORCH, -0.2, Vector3.FORWARD)
		band("Oiled", on, outline(PORCH), outline(PORCH, 0.2), -0.24, 0.13)
		band("Cedar", on, outline(PORCH, 0.2), outline(PORCH, 0.27), 0.0, 0.18)
		var deep := PORCH_END - END
		for s: float in [-1.0, 1.0]:
			var side := Transform3D(Basis(Vector3.UP, s * PI / 2.0), Vector3(s * PORCH_SIDE, 0, END + deep / 2.0))
			siding(side, 0.2, low, func(_y: float) -> float: return deep / 2.0, [])
			var x := s * (PORCH_SIDE - 0.2)
			face(
				"Oiled",
				[Vector3(x, 0, END), Vector3(x, 0, PORCH_END - 0.2), Vector3(x, low + 0.2, PORCH_END - 0.2), Vector3(x, low + 0.2, END)],
				Vector3(-s, 0, 0)
			)
			footing(on, s * 2.36, s * (PORCH_SIDE + 0.09))
			plank("Limestone", side, Vector3(-deep / 2.0, -0.4, -0.1), Vector3(deep / 2.0 + 0.09, 0.22, 0.09))
			plank("Oiled", on, Vector3(s * (PORCH_SIDE + 0.08), 0.2, -0.1), Vector3(s * (PORCH_SIDE - 0.14), low, 0.08))
			plank("Oiled", side, Vector3(deep / 2.0 + 0.07, 0.2, -0.1), Vector3(deep / 2.0 - 0.14, low, 0.08))
			var edge := PORCH_SIDE + 0.38
			var frame := leaning(
				Vector3(s * edge, PORCH_TOP - edge, END + deep / 2.0 + 0.24),
				Vector3(0, PORCH_TOP, END + deep / 2.0 + 0.24),
				Vector3(s, 1, 0)
			)
			var run := edge * sqrt(2.0)
			var half := deep / 2.0 + 0.22
			slope(frame, run, half, half)
			plank("Oiled", frame, Vector3(-half + 0.02, 0, -0.06), Vector3(half - 0.02, run, 0), 0.0)
			var front := -s * half  # x of a slope runs along the church, the other way on each side
			if (frame * Vector3(front, 0, 0)).z < END + 1.0:
				front = -front
			plank("Oiled", frame, Vector3(front, -0.05, -0.26), Vector3(front * 0.96, run + 0.02, 0.05))
			plank("Cedar", frame, Vector3(front * 1.02, -0.07, -0.02), Vector3(front * 0.96, run + 0.02, 0.08))
			plank("Cedar", frame, Vector3(-half, run - 0.16, 0.05), Vector3(half, run + 0.04, 0.085))
			for i in 4:
				var z := END + 0.4 + i * 0.75
				var rafter := leaning(Vector3(s * PORCH_SIDE, low + 0.05, z), Vector3(0, PORCH_TOP - 0.05, z), Vector3(s, 1, 0))
				plank("Cedar", rafter, Vector3(-0.05, 0, -0.17), Vector3(0.05, PORCH_SIDE * sqrt(2.0) - 0.1, -0.03), 0.0)
		for i in 8:  # a floor of slabs, level with the sand
			slab(
				"Limestone",
				Vector3(-2.06 + i % 4 * 1.03 + 0.008, -0.2, 10.3 + floori(i / 4.0) * 1.6 + 0.008),
				Vector3(-2.06 + i % 4 * 1.03 + 1.02, 0.022, 11.9 + floori(i / 4.0) * 1.6),
				0.008
			)
		splinter("Gold", Vector3(0, PORCH_TOP - 0.95, PORCH_END + 0.12), 0.07, 0.22)

	# ---- the vaults
	func ceiling(x: float) -> float:  # over the end walls
		x = absf(x)
		if x < NAVE:
			return SPRING + sqrt(20.0 - pow(IN.y - 8.0, 2.0) - x * x)
		return SPRING + 2.2 * sin(clampf((IN.x - x) / (IN.x - AISLE), 0.0, 1.0) * PI / 2.0)

	func vault() -> void:
		chunk = "church_vault"
		for bay_: Array in BAYS:
			shift = Vector2(r.randf(), r.randf())  # or one would see the same stain in every bay
			sail(bay_[0], bay_[1])
		for z: float in [-6.0, 0.0, 6.0]:
			var on := Transform3D(Basis(), Vector3(0, SPRING, z))
			band("Plaster", on, arc(3.5, 3.5, 40), arc(4.3, 4.3, 40), -0.45, 0.45, true)
		for s: float in [-1.0, 1.0]:
			for bay_: Array in BAYS:  # the arcade between nave and aisle
				var z: float = bay_[0]
				var half: float = bay_[1] - 0.5
				var on := Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(s * (NAVE + AISLE) / 2.0, SPRING, z))
				var over := sqrt(16.0 + bay_[1] * bay_[1] - NAVE * NAVE)
				var outer := arc(over, over).map(func(q: Vector2) -> Vector2: return Vector2(clampf(q.x, z - 9.9, z + 9.9), q.y))
				var deep := (AISLE - NAVE) / 2.0
				band("Plaster", on, arc(half, minf(half, 1.9)), outer, -deep, deep, true)
			shift = Vector2(r.randf(), r.randf())
			var rows := []
			for i in 13:
				var x := lerpf(IN.x + 0.04, AISLE - 0.05, i / 12.0)
				var row := []
				for j in 21:
					row.append(Vector3(s * x, ceiling(x), -9.9 + j * 0.99))
				rows.append(row)
			sheet("Plaster", rows, Vector3(s * 5.0, 3.0, 0))
			for z: float in [-6.0, 0.0, 6.0]:  # half an arch from each column to the wall
				var under := []
				var above := []
				for i in 13:
					var x := lerpf(IN.x, AISLE - 0.1, i / 12.0)
					above.append(Vector2(s * x, ceiling(x) + 0.03))
					under.append(Vector2(s * x, ceiling(x) - 0.5))
				band("Plaster", plain(0, 0, z), under, above, -0.35, 0.35, true)
		shift = Vector2.ZERO
		for s: float in [-1.0, 1.0]:  # the ends over the plaster walls
			for i in 48:
				var a := lerpf(-IN.x, IN.x, i / 48.0)
				var b := lerpf(-IN.x, IN.x, (i + 1) / 48.0)
				var z := s * IN.y
				face(
					"Plaster",
					[Vector3(a, SPRING, z), Vector3(b, SPRING, z), Vector3(b, ceiling(b) + 0.04, z), Vector3(a, ceiling(a) + 0.04, z)],
					Vector3(0, 0, -s)
				)
		pierced("Plaster", plain(0, 0, 0), 2.0, 4.0, func(_x: float) -> float: return SPRING, DOOR, IN.y, Vector3.FORWARD)
		var line := outline(DOOR).slice(1, 2 * BEND + 2)
		sheet("Plaster", [at(plain(0, 0, 0), line, IN.y), at(plain(0, 0, 0), line, END - 0.24)], Vector3(0, 4, 10))

	func sail(z: float, half: float) -> void:  # a piece of a ball over one bay: it meets the arches on all four sides. In the two large ones a shell opens in it
		var size := sqrt(16.0 + half * half)
		var from := 2.85 if half > 2.5 else 0.004
		var turns := []
		var corner := atan2(half, 4.0)
		for q: float in [corner, PI - corner, PI + corner, TAU - corner]:
			turns.append(q)
		for i in 48:
			turns.append(i * TAU / 48.0)
		turns.sort()
		turns.append(turns[0] + TAU)
		var rows := []
		for i in 11:
			var row := []
			for a: float in turns:
				var far := minf(4.0 / maxf(absf(cos(a)), 1e-6), half / maxf(absf(sin(a)), 1e-6))
				var d := lerpf(from, far, i / 10.0)
				row.append(Vector3(cos(a) * d, SPRING + sqrt(maxf(size * size - d * d, 0.0)), z + sin(a) * d))
			rows.append(row)
		sheet("Plaster", rows, Vector3(0, SPRING, z), false, true)
		if half < 2.5:
			return
		var y := SPRING + sqrt(size * size - from * from)
		for i in 24:  # the lobes of the shell
			var lobe := []
			for j in 11:
				var d := lerpf(0.0015, 1.0, j / 10.0)
				var row := []
				for q in 7:
					var a := (i + q / 6.0) * TAU / 24.0
					var up := 1.42 * sqrt(1.0 - d * d * 0.999) + 0.19 * d * sin(q / 6.0 * PI)
					row.append(Vector3(cos(a) * d * from, y + up, z + sin(a) * d * from))
				lobe.append(row)
			sheet("Limestone", lobe, Vector3(0, y - 2.0, z))
		var ring_ := Vector3(0, y, z)
		turned(
			"Limestone",
			ring_,
			[
				Vector2(from + 0.03, 0.3),
				Vector2(from - 0.06, 0.1),
				Vector2(from - 0.1, -0.02),
				Vector2(from - 0.02, -0.12),
				Vector2(from + 0.12, -0.1)
			],
			48
		)
		turned("Gold", ring_, [Vector2(from + 0.12, -0.13), Vector2(from + 0.2, -0.13)], 48)

	# ---- tiles, cornices, windows from inside
	func trims() -> void:
		chunk = "church_trims"
		for s: float in [-1.0, 1.0]:
			var on := Transform3D(Basis(Vector3.UP, -s * PI / 2.0), Vector3(s * IN.x, 0, 0))
			tiles(on, -9.7, -LEVER)
			tiles(on, LEVER, 9.7)
			cornice(on, -IN.y, IN.y)
			for x: float in [-7.5, -2.5, 2.5, 7.5]:
				glazed(on, {"x": x, "half": 0.55, "sill": 2.3, "spring": 3.7, "rise": 0.98}, 0.015, "Limestone", 0.09)
			for x: float in [-6.0, 0.0, 6.0]:
				corbel(on * Transform3D(Basis(), Vector3(x, 5.5, 0)), 0.42, 0.36)
			var front := plain(0, 0, IN.y, PI)
			tiles(front, s * 2.3 if s > 0.0 else -IN.x, IN.x if s > 0.0 else -2.3)
			cornice(front, s * 2.3 if s > 0.0 else -IN.x, IN.x if s > 0.0 else -2.3)
			var back := plain(0, 0, -IN.y)
			cornice(back, 3.2 if s > 0.0 else -IN.x, IN.x if s > 0.0 else -3.2)
			for end: Transform3D in [front, back]:
				corbel(end * Transform3D(Basis(), Vector3(s * 4.0, 5.5, 0)), 0.5, 0.36)
			var picture := back * Transform3D(Basis(), Vector3(s * 5.0, 2.5, 0))
			for q: Array in [[1.4, 1.52, 0.29, "Gold"], [1.52, 1.62, 0.24, "Oiled"]]:  # a frame round the painting
				for i in 4:
					var turn := picture * Transform3D(Basis(Vector3.BACK, i * PI / 2.0), Vector3.ZERO)
					plank(q[3], turn, Vector3(-q[1], q[0], 0.0), Vector3(q[0], q[1], q[2]))
		var door := plain(0, 0, IN.y, PI)
		band("Limestone", door, outline(DOOR, 0.02), outline(DOOR, 0.2), 0.0, 0.07)
		band("Lapis", door, outline(DOOR, 0.2), outline(DOOR, 0.44), 0.0, 0.04)
		band("Gold", door, outline(DOOR, 0.44), outline(DOOR, 0.49), 0.0, 0.06)
		for z: float in [-6.0, 0.0, 6.0]:  # painted lines on the arches
			for s: float in [-1.0, 1.0]:
				var on := plain(0, SPRING, z + s * 0.45, 0.0 if s > 0.0 else PI)
				band("Terracotta", on, arc(3.54, 3.54, 40), arc(3.6, 3.6, 40), 0.0, 0.012)
				band("Lapis", on, arc(3.66, 3.66, 40), arc(3.9, 3.9, 40), 0.0, 0.012)
				band("Gold", on, arc(3.96, 3.96, 40), arc(4.0, 4.0, 40), 0.0, 0.02)
			for s: float in [-1.0, 1.0]:  # a small halo where each arch is highest
				var on := plain(0, SPRING + 3.78, z + s * 0.46, 0.0 if s > 0.0 else PI)
				disc("Terracotta", on, circle(0, 0, 0.26, 16).slice(0, 16), 0.03)
				band("Gold", on, circle(0, 0, 0.24), circle(0, 0, 0.31), 0.0, 0.06)

	func tiles(on: Transform3D, from: float, to: float) -> void:  # rows of small tiles in a zigzag, as high as one's chest
		var size := 0.2
		var many := roundi((to - from) / size)
		var one := (to - from) / many
		var colors := ["Terracotta", "Plaster", "Turquoise"]
		for i in many:
			var x := from + i * one
			for j in 5:
				var y := 0.86 + j * size
				var p := [Vector3(x, y, 0.015), Vector3(x + one, y, 0.015), Vector3(x + one, y + size, 0.015), Vector3(x, y + size, 0.015)]
				face(colors[(i + absi(j - 2)) % 3], p.map(func(q: Vector3) -> Vector3: return on * q), on.basis.z)
		plank("Limestone", on, Vector3(from, 0.80, 0), Vector3(to, 0.86, 0.03), 0.0)
		plank("Limestone", on, Vector3(from, 1.86, 0), Vector3(to, 1.94, 0.05))
		for x: float in [from, to - 0.05]:
			plank("Limestone", on, Vector3(x, 0.86, 0), Vector3(x + 0.05, 1.86, 0.03), 0.0)

	func cornice(on: Transform3D, from: float, to: float) -> void:
		plank("Limestone", on, Vector3(from, 5.40, 0), Vector3(to, 5.48, 0.07))
		face(
			"Lapis",
			[on * Vector3(from, 5.48, 0.03), on * Vector3(to, 5.48, 0.03), on * Vector3(to, 5.74, 0.03), on * Vector3(from, 5.74, 0.03)],
			on.basis.z
		)
		plank("Terracotta", on, Vector3(from, 5.74, 0), Vector3(to, 5.80, 0.09), 0.0)
		plank("Limestone", on, Vector3(from, 5.88, 0), Vector3(to, 6.0, 0.24))
		for i in int((to - from) / 0.24):
			plank("Limestone", on, Vector3(from + 0.06 + i * 0.24, 5.80, 0), Vector3(from + 0.18 + i * 0.24, 5.88, 0.17), 0.0)

	func corbel(on: Transform3D, half: float, deep: float) -> void:  # what an arch stands on where there is no column
		for i in 4:
			var k := (i + 1) / 4.0
			plank(
				"Limestone",
				on,
				Vector3(-half * (0.4 + 0.6 * k), -0.55 + i * 0.26, 0),
				Vector3(half * (0.4 + 0.6 * k), -0.29 + i * 0.26, deep * k),
				0.02
			)

	# ---- the golden wall behind the tablet
	func altar() -> void:
		chunk = "church_altar"
		var on := plain(0, 0, -IN.y)
		# below it is quiet: there the tablet stands
		slab_on("Limestone", on, Vector3(-2.3, 0, 0), Vector3(2.3, 0.25, 0.3))
		slab_on("Limestone", on, Vector3(-2.24, 0.25, 0), Vector3(2.24, 1.9, 0.2))
		for x: float in [-1.44, 0.0, 1.44]:
			face(
				"Lapis",
				at(on, [Vector2(x - 0.6, 0.45), Vector2(x + 0.6, 0.45), Vector2(x + 0.6, 1.65), Vector2(x - 0.6, 1.65)], 0.205),
				Vector3.BACK
			)
			for q: Array in [[-0.66, 0.39, 0.66, 0.45], [-0.66, 1.65, 0.66, 1.71], [-0.66, 0.45, -0.6, 1.65], [0.6, 0.45, 0.66, 1.65]]:
				plank("Gold", on, Vector3(x + q[0], q[1], 0.19), Vector3(x + q[2], q[3], 0.24), 0.0)
		tier(on, 1.9, 2.45, 2.25, 3)
		tier(on, 4.35, 2.3, 3.0, 5)
		# the crown: a halo that sends out its rays, and the splinter of the God in it
		var sun := on * Transform3D(Basis(), Vector3(0, 6.65, 0))
		var rim := 2.75
		disc("Walnut", sun, arc(rim, rim), 0.16)
		band("Gold", sun, arc(rim, rim), arc(rim + 0.22, rim + 0.22), 0.0, 0.4)
		band("Gold", sun, arc(rim - 0.22, rim - 0.22), arc(rim - 0.12, rim - 0.12), 0.14, 0.24)
		for i in 15:  # leaves on its edge
			var a := (i + 0.5) * PI / 15.0
			var out := Vector3(cos(a), sin(a), 0)
			splinter("Gold", sun * (out * (rim + 0.28) + Vector3.BACK * 0.2), 0.09, 0.2)
		var heart := sun * Transform3D(Basis(), Vector3(0, 1.15, 0))
		for i in 32:
			var a := i * TAU / 32.0
			var out := Vector2(sin(a), cos(a))
			var side := Vector2(out.y, -out.x)
			var far := 1.0 if i % 2 == 0 else 0.82  # as far as the rim lets it
			var room := -1.15 * out.y + sqrt(pow(1.15 * out.y, 2.0) + pow(rim - 0.3, 2.0) - 1.15 * 1.15)
			if out.y < -0.01:
				room = minf(room, -1.1 / out.y)
			var tip := heart * Vector3(out.x * room * far, out.y * room * far, 0.2)
			var a0 := out * 0.6 + side * 0.055
			var b0 := out * 0.6 - side * 0.055
			var ridge := heart * Vector3(out.x * 0.6, out.y * 0.6, 0.29)
			face("Gold", [heart * Vector3(a0.x, a0.y, 0.17), ridge, tip], Vector3(side.x, side.y, 1))
			face("Gold", [heart * Vector3(b0.x, b0.y, 0.17), ridge, tip], Vector3(-side.x, -side.y, 1))
		disc("Lapis", heart, circle(0, 0, 0.5).slice(0, 24), 0.2)
		band("Gold", heart, circle(0, 0, 0.48), circle(0, 0, 0.64), 0.1, 0.36)
		band("Gold", heart, circle(0, 0, 0.7), circle(0, 0, 0.74), 0.1, 0.3)
		splinter("Gold", heart * Vector3(0.02, 0.0, 0.34), 0.13, 0.36)

	func tier(on: Transform3D, y: float, high: float, half: float, many: int) -> void:  # one storey: niches between columns, and what they carry
		var top := y + high
		slab_on("Walnut", on, Vector3(-half, y, 0), Vector3(half, top, 0.12), 0.0)
		plank("Gold", on, Vector3(-half - 0.06, y, 0), Vector3(half + 0.06, y + 0.1, 0.56))
		plank("Gold", on, Vector3(-half, y + 0.1, 0), Vector3(half, y + 0.3, 0.46))
		plank("Gold", on, Vector3(-half - 0.02, top - 0.4, 0), Vector3(half + 0.02, top - 0.26, 0.46))
		plank("Terracotta", on, Vector3(-half, top - 0.26, 0), Vector3(half, top - 0.13, 0.42), 0.0)
		plank("Gold", on, Vector3(-half - 0.1, top - 0.13, 0), Vector3(half + 0.1, top, 0.6))
		for i in int(half * 2.0 / 0.16):
			plank("Gold", on, Vector3(-half + 0.04 + i * 0.16, top - 0.2, 0.42), Vector3(-half + 0.12 + i * 0.16, top - 0.13, 0.52), 0.0)
		var one := (half * 2.0 - 0.3) / many
		var tall := high - 0.7
		for i in many + 1:
			var foot := on * Vector3(-half + 0.15 + i * one, y + 0.3, 0.32)
			wound(foot, 0.085, tall)
			for q: Array in [[0.0, 0.1], [tall - 0.12, 0.13]]:
				turned(
					"Gold",
					foot + Vector3.UP * q[0],
					[Vector2(q[1], 0), Vector2(q[1] + 0.02, 0.04), Vector2(q[1] - 0.02, 0.09), Vector2(q[1] + 0.03, 0.12)],
					12
				)
		for i in many:
			var x := -half + 0.15 + (i + 0.5) * one
			var w := one / 2.0 - 0.17
			var niche := {"x": x, "half": w, "sill": y + 0.3, "spring": top - 0.5 - w * 1.05, "rise": w}
			disc("Lapis" if (i + many / 2) % 2 == 0 else "Terracotta", on, outline(niche), 0.13)
			band("Gold", on, outline(niche), outline(niche, 0.055), 0.12, 0.25)
			for k in 9:  # a shell in its head
				var a := (k + 0.5) * PI / 9.0
				var tip := Vector2(cos(a), sin(a)) * w * 0.94
				var side := Vector2(-sin(a), cos(a)) * w * 0.13
				var from: Vector3 = on * Vector3(x, niche.spring, 0.15)
				var mid: Vector3 = on * Vector3(x + tip.x, niche.spring + tip.y, 0.24)
				for s: float in [-1.0, 1.0]:
					var edge: Vector3 = on * Vector3(x + tip.x * 0.93 + side.x * s, niche.spring + tip.y * 0.93 + side.y * s, 0.14)
					face("Gold", [from, mid, edge], Vector3(side.x * s, side.y * s, 0.3))
			var stand: Vector3 = on * Vector3(x, y + 0.3, 0.29)
			var m := w * 0.5  # what stands in it: an urn, or a halo on a foot
			if (i + many / 2) % 2 == 0:
				turned(
					"Gold",
					stand,
					[
						Vector2(m * 0.7, 0),
						Vector2(m * 0.6, m * 0.2),
						Vector2(m * 0.16, m * 0.5),
						Vector2(m * 0.12, m * 1.1),
						Vector2(m * 0.3, m * 1.2),
						Vector2(0, m * 1.35)
					],
					12
				)
				var ring_ := Transform3D(Basis(), stand + Vector3.UP * m * 2.05)
				band("Gold", ring_, circle(0, 0, m * 0.6), circle(0, 0, m * 0.8), -0.025, 0.025)
				splinter("Turquoise", ring_.origin, m * 0.2, m * 0.5)
			else:
				turned(
					"Gold",
					stand,
					[
						Vector2(m * 0.6, 0),
						Vector2(m * 0.5, m * 0.2),
						Vector2(m * 0.2, m * 0.4),
						Vector2(m * 0.75, m * 1.3),
						Vector2(m * 0.7, m * 1.8),
						Vector2(m * 0.3, m * 2.3),
						Vector2(m * 0.45, m * 2.6),
						Vector2(0, m * 2.6)
					],
					14
				)

	func wound(foot: Vector3, thick: float, tall: float) -> void:  # a column turned like a rope
		var rows := []
		var steps := ceili(tall / 0.075)
		for i in steps + 1:
			var a := i * 0.075 * 9.0
			var mid := foot + Vector3(sin(a) * thick * 0.42, tall * i / steps, cos(a) * thick * 0.42)
			var row := []
			for j in 9:
				row.append(mid + Vector3(sin(j * TAU / 8.0), 0, cos(j * TAU / 8.0)) * thick)
			rows.append(row)
		sheet("Gold", rows, foot + Vector3.UP * tall / 2.0, true)
