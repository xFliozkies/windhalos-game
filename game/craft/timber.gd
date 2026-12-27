extends RefCounted
# The lone tree as numbers: what hangs on what (assets/tree/limbs.bin, made by ../tools/craft/limbs.py), and what is left of it when an axe has cut it somewhere. Works beside the game, never in a picture; cut.gd shows what comes out.
# Places are those of the tree's own meshes. u: one metre there. Around a cut: x away from the trunk, s and t across the wood, in metres.
const Things := preload("../things.gd")
const TREE := "res://assets/tree/"
const TRUNK := 0.6  # metres: whoever strikes wood as thick as that cuts the whole tree
const FOOT := 0.45  # metres over the ground: so high its stump is
const GRID := 0.013  # metres between two points of fresh wood; on thick wood more
const EDGE := 0.017  # and of the bark round it
# The layers of wood: one picture with the stump of the lone tree and a round slice (../tools/craft/rings.py has the same numbers)
const RINGS := 2048.0
const METRE := 728.0
const MIDDLE := Vector2(1024, 744)
const OUTLINE := Vector2(-0.0463, 0.17321)  # metres from the foot of the tree: there lies the middle
const SLICE := Vector2(300, 1768)
const ROUND := 262.0


class Net:  # a skin: bark, or fresh wood (that one has a color and no bark tiles)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var t := PackedFloat32Array()
	var u2 := PackedVector2Array()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	var col := PackedColorArray()
	var tag := PackedInt32Array()  # the node each point hangs on
	var idx := PackedInt32Array()

	func fresh() -> bool:
		return not col.is_empty()

	func take(o: Net, i: int) -> int:  # one point of another skin
		v.append(o.v[i])
		n.append(o.n[i])
		uv.append(o.uv[i])
		tag.append(o.tag[i])
		if o.fresh():
			col.append(o.col[i])
		else:
			u2.append(o.u2[i])
			for k in 4:
				t.append(o.t[i * 4 + k])
				c0.append(o.c0[i * 4 + k])
			for k in 3:
				c1.append(o.c1[i * 3 + k])
		return v.size() - 1

	func between(a: int, b: int, w: float) -> int:  # a new point on an edge
		v.append(v[a].lerp(v[b], w))
		n.append(n[a].lerp(n[b], w).normalized())
		uv.append(uv[a].lerp(uv[b], w))
		tag.append(tag[a] if w < 0.5 else tag[b])
		if fresh():
			col.append(col[a].lerp(col[b], w))
		else:
			u2.append(u2[a].lerp(u2[b], w))
			for k in 4:
				t.append(lerpf(t[a * 4 + k], t[b * 4 + k], w) if k < 3 else t[a * 4 + 3])
				c0.append(lerpf(c0[a * 4 + k], c0[b * 4 + k], w))
			for k in 3:
				c1.append(lerpf(c1[a * 3 + k], c1[b * 3 + k], w))
		return v.size() - 1

	func only(corners: PackedInt32Array) -> Net:  # these triangles, with no point too many
		var out := Net.new()
		var to := {}
		for i in corners:
			if not to.has(i):
				to[i] = out.take(self, i)
			out.idx.append(to[i])
		return out

	func add(o: Net) -> void:
		var from := v.size()
		v.append_array(o.v)
		n.append_array(o.n)
		uv.append_array(o.uv)
		t.append_array(o.t)
		u2.append_array(o.u2)
		c0.append_array(o.c0)
		c1.append_array(o.c1)
		col.append_array(o.col)
		tag.append_array(o.tag)
		for i in o.idx:
			idx.append(from + i)

	func mesh() -> ArrayMesh:
		var m := ArrayMesh.new()
		if idx.is_empty():
			return m
		var s := []
		s.resize(Mesh.ARRAY_MAX)
		s[Mesh.ARRAY_VERTEX] = v
		s[Mesh.ARRAY_NORMAL] = n
		s[Mesh.ARRAY_TEX_UV] = uv
		s[Mesh.ARRAY_INDEX] = idx
		if fresh():
			s[Mesh.ARRAY_COLOR] = col
		else:
			s[Mesh.ARRAY_TANGENT] = t
			s[Mesh.ARRAY_TEX_UV2] = u2
			s[Mesh.ARRAY_CUSTOM0] = c0
			s[Mesh.ARRAY_CUSTOM1] = c1
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s, [], {}, 0 if fresh() else Things.FLOATS)
		return m


class Cut:
	var at: Vector3  # the middle of the wood, where it is cut
	var along: Vector3  # away from the roots
	var side: Vector3
	var deep: Vector3
	var thick := 0.0
	var wide := 0.0
	var node := 0
	var whole := false  # not a limb, the tree
	var coarse := 1.0  # so much farther apart lie the points on thick wood
	var falls := PackedByteArray()  # for every node: does it hang beyond the cut?
	var need := 0  # blows
	var open: Array[Net] = []  # the skin round the cut, bark and wood
	var stays: Array[Net] = []  # stumps of earlier cuts, and then this one
	var base := PackedInt32Array()  # the corners of the tree that are left
	var rag := FastNoiseLite.new()
	var after := {}  # for cut.gd: the tree without it, and what it becomes


var u := 1.0
var tall := 1.0
var ready := false
var middle := PackedVector3Array()
var thick := PackedFloat32Array()  # metres
var parent := PackedInt32Array()
var last := PackedInt32Array()
var piece := PackedInt32Array()
var bark := Net.new()  # the wood as it grew; `base` are its corners that are still there
var base := PackedInt32Array()
var rest: Array[Net] = [Net.new(), Net.new()]  # stumps: bark, fresh wood
var far_v := PackedVector3Array()  # the wood from far away, which is also what one bumps into
var far_idx := PackedInt32Array()
var far_tag := PackedInt32Array()
var cards := {}  # crown, small, shade: {idx, tag}, one tag for each point (shade) or each card of four (the others)
var cells := {}  # number in back0.json: {what, kind, mid, n, rows, tags}
var pulls := PackedInt32Array()
var at := Transform3D.IDENTITY  # where the tree stands


func read(p: Dictionary, stands: Transform3D, instead: Array, ground: Callable) -> void:  # instead: sprays that gave way to a branch for bare hands (pull.gd)
	at = stands
	u = 1.0 / float(p.size)
	tall = p.get("tall", 1.0)
	var told: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TREE + "limbs.json"))
	var raw := FileAccess.get_file_as_bytes(TREE + "limbs.bin")
	var some := func(n: String, size := 4) -> PackedByteArray:
		return raw.slice(int(told.at[n][0]), int(told.at[n][0]) + int(told.at[n][1]) * size)
	middle = some.call("middle").to_vector3_array()
	thick = some.call("thick").to_float32_array()
	parent = some.call("parent").to_int32_array()
	last = some.call("last").to_int32_array()
	piece = some.call("piece").to_int32_array()
	var s := Things.rows("bg0.bin", 21, tall)
	bark.v = s[Mesh.ARRAY_VERTEX]
	bark.n = s[Mesh.ARRAY_NORMAL]
	bark.t = s[Mesh.ARRAY_TANGENT]
	bark.uv = s[Mesh.ARRAY_TEX_UV]
	bark.u2 = s[Mesh.ARRAY_TEX_UV2]
	bark.c0 = s[Mesh.ARRAY_CUSTOM0]
	bark.c1 = s[Mesh.ARRAY_CUSTOM1]
	bark.idx = s[Mesh.ARRAY_INDEX]
	bark.tag = some.call("wood").to_int32_array()
	base = bark.idx.duplicate()
	var back := at.affine_inverse()
	for i in bark.v.size():  # low wood follows the ground, as in shaders/bark.gdshader; what is cut keeps that place
		var over := bark.c0[i * 4 + 3] / u
		if over < 1.6:
			var w := at * bark.v[i]
			w.y += (float(ground.call(w.x, w.z)) - (w.y - over)) * (1.0 - smoothstep(0.0, 1.6, over))
			bark.v[i] = back * w
		bark.c0[i * 4 + 3] = 99.0
	s = Things.rows("bg1.bin", 21, tall)
	far_v = s[Mesh.ARRAY_VERTEX]
	far_idx = s[Mesh.ARRAY_INDEX]
	far_tag = some.call("wood_far").to_int32_array()
	for n: String in ["crown", "small", "shade"]:
		var f := FileAccess.open(
			"res://data/crown.bin" if n == "small" else TREE + "back0_%s0.bin" % {"crown": "leaves", "shade": "shade"}[n], FileAccess.READ
		)
		var many := f.get_32()
		var corners := f.get_32()
		f.seek_end(-corners * 4)
		cards[n] = {"points": many, "idx": f.get_buffer(corners * 4).to_int32_array(), "tag": some.call(n).to_int32_array()}
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TREE + "back0.json"))
	var all := FileAccess.get_file_as_bytes(TREE + "back0.bin")
	var hangs: PackedInt32Array = some.call("hangs").to_int32_array()
	for k: String in told.cells:
		var q: Dictionary = plan.cells[int(k)]
		var n := int(q.n)
		var b := all.slice(int(q.at), int(q.at) + n * 64).to_float32_array()
		for i in n:
			b[i * 16 + 7] *= tall
		var from := int(told.cells[k])
		cells[int(k)] = {
			"what": q.what,
			"kind": str(int(q.kind)) if q.what == "spray" else q.kind,
			"mid": Vector3(q.mid[0], q.mid[1] * tall, q.mid[2]),
			"rows": b,
			"tags": hangs.slice(from, from + n)
		}
	for q: Array in instead:
		_nothing(cells[int(q[0])].rows, int(q[1]))
	pulls = PackedInt32Array(told.pulls)
	ready = true


static func _nothing(rows: PackedFloat32Array, i: int) -> void:  # an instance without a size
	for k in 12:
		rows[i * 16 + k] = 1e-4 if k % 5 == 0 else 0.0


# ---- where is it to be cut?
func begin(hit: Vector3) -> Cut:  # a place on the tree's own meshes. -> null: nothing there
	var best := INF
	var node := -1
	for net: Net in [bark, rest[0]]:
		var idx := base if net == bark else net.idx
		for i in range(0, idx.size(), 3):
			var x := net.v[idx[i]]
			if x.distance_squared_to(hit) > pow(0.6 * u, 2):
				continue
			var y := net.v[idx[i + 1]]
			var z := net.v[idx[i + 2]]
			var n := net.tag[idx[i]]
			var d := _off(hit, x, y, z) / u - minf(thick[n], 0.3) * 0.2  # a twig beside a limb is not meant
			if d < best:
				best = d
				node = n
	if node <= 0 or best > 0.15:
		return null
	var c := Cut.new()
	if thick[node] > TRUNK:
		return _foot(c)
	var a := node
	var b := node
	for i in 2:
		if parent[a] > 0 and piece[parent[a]] == piece[node]:
			a = parent[a]
		if b < last[b] and parent[b + 1] == b and piece[b + 1] == piece[node]:
			b += 1
	if a == b:
		return null
	c.along = (middle[b] - middle[a]).normalized()
	c.at = middle[node] + c.along * (hit - middle[node]).dot(c.along)
	var net_ := _round(node, c, 0.55)
	var ring := _ring(net_, c.at, c.along, hit)
	if ring.is_empty():
		return null
	c.at = ring.middle
	var up := _ring(net_, c.at - c.along * 0.07 * u, c.along, c.at - c.along * 0.07 * u)
	var down := _ring(net_, c.at + c.along * 0.07 * u, c.along, c.at + c.along * 0.07 * u)
	if not up.is_empty() and not down.is_empty():
		var way: Vector3 = (down.middle - up.middle).normalized()
		if way.dot(c.along) > 0.9:
			c.along = way
	c.at += c.along * (hit - c.at).dot(c.along)
	ring = _ring(net_, c.at, c.along, hit)
	if ring.is_empty():
		return null
	c.at = ring.middle
	return _measure(c, ring, node)


func _foot(c: Cut) -> Cut:  # the tree itself: level, close over the ground
	c.whole = true
	c.along = Vector3.UP
	c.at = Vector3(0, FOOT * u, 0)
	var ring := _ring(bark.only(base), c.at, c.along, c.at)
	return null if ring.is_empty() else _measure(c, ring, 1)


func _measure(c: Cut, ring: Dictionary, node: int) -> Cut:
	c.at = ring.middle
	c.side = c.along.cross(Vector3.UP if absf(c.along.y) < 0.8 else Vector3.RIGHT).normalized()
	c.deep = c.side.cross(c.along).normalized()
	var low := Vector2(INF, INF)
	var high := -low
	for p: Vector3 in ring.points:
		var q := Vector2((p - c.at).dot(c.side), (p - c.at).dot(c.deep)) / u
		low = low.min(q)
		high = high.max(q)
	c.thick = high.y - low.y
	c.wide = high.x - low.x
	c.node = node
	c.need = 10 if c.whole else clampi(roundi(sqrt(c.thick * c.wide) / 0.05), 2, 8)
	c.coarse = clampf(maxf(c.thick, c.wide) / 0.16, 0.8, 4.0)
	c.rag.seed = 7 + node
	c.rag.frequency = 1.0
	return c


static func _off(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:  # from a point to a triangle
	var n := (b - a).cross(c - a)
	if n.length_squared() > 1e-14:
		n = n.normalized()
		var q := p - n * (p - a).dot(n)
		if (b - a).cross(q - a).dot(n) >= 0.0 and (c - b).cross(q - b).dot(n) >= 0.0 and (a - c).cross(q - c).dot(n) >= 0.0:
			return p.distance_to(q)
	return minf(
		p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, b)),
		minf(
			p.distance_to(Geometry3D.get_closest_point_to_segment(p, b, c)), p.distance_to(Geometry3D.get_closest_point_to_segment(p, c, a))
		)
	)


func _round(node: int, c: Cut, far: float) -> Net:  # the skin of this limb near a place
	var out := Net.new()
	for net: Net in [bark, rest[0]]:
		var corners := PackedInt32Array()
		var idx := base if net == bark else net.idx
		for i in range(0, idx.size(), 3):
			var j := idx[i]
			if piece[net.tag[j]] == piece[node] and net.v[j].distance_to(c.at) < far * u:
				corners.append(j)
				corners.append(idx[i + 1])
				corners.append(idx[i + 2])
		out.add(net.only(corners))
	return out


func _ring(net: Net, p: Vector3, way: Vector3, near: Vector3) -> Dictionary:  # where a plane cuts the bark: the one ring that belongs to this place
	var ends := {}  # each end of a piece of line knows its ring
	var lines := []
	var find := func(k: Vector3i) -> Vector3i:
		while ends[k] != k:
			ends[k] = ends[ends[k]]
			k = ends[k]
		return k
	for i in range(0, net.idx.size(), 3):
		var got := []
		for e in 3:
			var a := net.v[net.idx[i + e]]
			var b := net.v[net.idx[i + (e + 1) % 3]]
			var x := (a - p).dot(way)
			var y := (b - p).dot(way)
			if (x < 0.0) != (y < 0.0):
				got.append(a.lerp(b, x / (x - y)))
		if got.size() != 2:
			continue
		var keys := []
		for q: Vector3 in got:
			var k := Vector3i((q / u * 2000.0).round())
			if not ends.has(k):
				ends[k] = k
			keys.append(find.call(k))
		ends[keys[0]] = keys[1]
		lines.append([got[0], got[1], Vector3i((got[0] / u * 2000.0).round())])
	var rings := {}
	for l: Array in lines:
		var r: Dictionary = rings.get_or_add(find.call(l[2]), {"points": [], "long": 0.0, "middle": Vector3.ZERO, "off": INF})
		var long: float = l[0].distance_to(l[1])
		r.points.append(l[0])
		r.points.append(l[1])
		r.long += long
		r.middle += (l[0] + l[1]) * 0.5 * long
		r.off = minf(r.off, minf(near.distance_to(l[0]), near.distance_to(l[1])))
	var best := {}
	for r: Dictionary in rings.values():
		r.middle /= maxf(r.long, 1e-6)
		if r.long < 0.05 * u:
			continue
		if best.is_empty() or r.off - r.long * 0.1 < best.off - best.long * 0.1:
			best = r
	return best


# ---- what stays, and the end of it
func part(c: Cut) -> void:
	var many := middle.size()
	var kind := PackedByteArray()  # 0 stays, 1 round the cut, 2 beyond
	kind.resize(many)
	c.falls.resize(many)
	var far := 0.40 if c.whole else 0.10 + 0.3 * c.thick
	if c.whole:
		for i in range(1, many):
			var y := (middle[i] - c.at).y / u
			kind[i] = 1 if absf(y) < far else 2 if y > 0.0 else 0
			c.falls[i] = 1 if y > 0.0 else 0
	for i in range(c.node, last[c.node] + 1 if not c.whole else 0):
		var x := (middle[i] - c.at).dot(c.along) / u
		var off := ((middle[i] - c.at) - c.along * x * u).length() / u
		var near: bool = piece[i] == piece[c.node] and absf(x) < far and off < maxf(c.wide, c.thick)
		kind[i] = 1 if near else 2
		c.falls[i] = 1 if x > 0.0 or not near else 0
	var a := parent[c.node]
	while not c.whole and a > 0 and piece[a] == piece[c.node]:
		var x := (middle[a] - c.at).dot(c.along) / u
		if absf(x) > far:
			break
		kind[a] = 1
		c.falls[a] = 1 if x > 0.0 else 0
		a = parent[a]
	var most := INF if c.whole else maxf(c.wide, c.thick) * 0.95 + 0.05  # farther from the middle of the limb nothing is cut
	for net: Net in [bark, rest[0], rest[1]]:
		var idx := base if net == bark else net.idx
		var stay := PackedInt32Array()
		var round_ := PackedInt32Array()
		for i in range(0, idx.size(), 3):
			var x := kind[net.tag[idx[i]]]
			var y := kind[net.tag[idx[i + 1]]]
			var z := kind[net.tag[idx[i + 2]]]
			var to := stay
			if x == 2 and y == 2 and z == 2:
				continue
			elif x > 0 or y > 0 or z > 0:
				var p := (net.v[idx[i]] + net.v[idx[i + 1]] + net.v[idx[i + 2]]) / 3.0 - c.at
				var on := p.dot(c.along) / u
				if absf(on) < far + 0.12 and (p - c.along * on * u).length() / u < most:
					to = round_
				else:
					if on > 0.0:
						continue
			to.append(idx[i])
			to.append(idx[i + 1])
			to.append(idx[i + 2])
		if net == bark:
			c.base = stay
		else:
			c.stays.append(net.only(stay))
		c.open.append(_finer(net.only(round_), c, far))
	_close(c)


func _finer(net: Net, c: Cut, far: float) -> Net:  # small triangles, so that the notch has a clean rim
	if net.idx.is_empty():
		return net
	var most := EDGE * c.coarse * u
	var near := minf(0.05, far * 0.8) * u
	var cut := {}
	var todo := []
	for i in range(0, net.idx.size(), 3):
		todo.append(Vector3i(net.idx[i], net.idx[i + 1], net.idx[i + 2]))
	var out := PackedInt32Array()
	while not todo.is_empty():
		var q: Vector3i = todo.pop_back()
		var k := -1
		var long := most
		for e in 3:
			var a := net.v[q[e]]
			var b := net.v[q[(e + 1) % 3]]
			var d := a.distance_to(b)
			if d > long and minf(absf((a - c.at).dot(c.along)), absf((b - c.at).dot(c.along))) < near:
				long = d
				k = e
		var area := (net.v[q.y] - net.v[q.x]).cross(net.v[q.z] - net.v[q.x]).length()
		if k >= 0 and area < long * 0.0004 * u:  # a line between two others: it would only become more and more lines
			continue
		if k < 0:
			out.append(q.x)
			out.append(q.y)
			out.append(q.z)
			continue
		var x := q[k]
		var y := q[(k + 1) % 3]
		var z := q[(k + 2) % 3]
		var key := Vector2i(mini(x, y), maxi(x, y))
		if not cut.has(key):
			cut[key] = net.between(key.x, key.y, 0.5)
		todo.append(Vector3i(x, cut[key], z))
		todo.append(Vector3i(cut[key], y, z))
	net.idx = out
	return net


func _rough(c: Cut, s: float, t: float) -> float:  # an axe leaves no even end
	return c.rag.get_noise_2d(s * 13.0 / c.coarse, t * 13.0 / c.coarse) * (0.010 if c.whole else 0.022)


func _close(c: Cut) -> void:
	var lines := []  # the rim of the fresh wood
	for k in c.open.size():
		var net := c.open[k]
		var place := PackedVector3Array()
		var off := PackedFloat32Array()  # before the cut, or beyond it
		for p in net.v:
			var q := Vector3((p - c.at).dot(c.along), (p - c.at).dot(c.side), (p - c.at).dot(c.deep)) / u
			place.append(q)
			off.append(q.x - _rough(c, q.y, q.z))
		var made := {}
		var left := PackedInt32Array()
		for i in range(0, net.idx.size(), 3):
			var poly := PackedInt32Array()
			var rim := []
			for e in 3:
				var a := net.idx[i + e]
				var b := net.idx[i + (e + 1) % 3]
				if off[a] <= 0.0:
					poly.append(a)
				if (off[a] <= 0.0) == (off[b] <= 0.0):
					continue
				var key := Vector2i(mini(a, b), maxi(a, b))
				if not made.has(key):
					var w := absf(off[key.x]) / maxf(absf(off[key.x]) + absf(off[key.y]), 1e-9)
					made[key] = net.between(key.x, key.y, w)
					place.append(place[key.x].lerp(place[key.y], w))
					off.append(0.0)
				poly.append(made[key])
				if off[a] <= 0.0:  # always the same way round: from where it leaves this side to where it comes back
					rim.push_front(place[made[key]])
				else:
					rim.append(place[made[key]])
			for j in range(1, poly.size() - 1):
				left.append_array(PackedInt32Array([poly[0], poly[j], poly[j + 1]]))
			if rim.size() == 2:
				lines.append(rim)
		c.stays[1 if k == 2 else 0].add(net.only(left))
	var node := c.node
	while parent[node] > 0 and c.falls[node]:
		node = parent[node]
	c.stays[1].add(_wood(c, lines, node))


static func _reach(lines: Array, core: Vector2) -> PackedFloat32Array:  # how far it is from the middle to the bark, all round
	var out := PackedFloat32Array()
	out.resize(48)
	for l: Array in lines:
		for k in 5:
			var p: Vector3 = l[0].lerp(l[1], k * 0.25)
			var off := Vector2(p.y, p.z) - core
			var i := roundi(fposmod(off.angle() / TAU, 1.0) * out.size()) % out.size()
			out[i] = maxf(out[i], off.length())
	for k in 2:  # where no line is, its neighbors tell
		for i in out.size():
			if out[i] == 0.0:
				out[i] = maxf(out[i - 1], out[(i + 1) % out.size()])
	return out


static func _longer(lines: Array) -> Array:  # four short pieces of the rim in one: enough to know what is inside
	var from := {}
	for i in lines.size():
		from[Vector2i((lines[i][0] * 1500.0).round())] = i
	var used := PackedByteArray()
	used.resize(lines.size())
	var out := []
	for i in lines.size():
		if used[i]:
			continue
		used[i] = 1
		var one := [lines[i][0], lines[i][1]]
		for k in 3:
			var next: int = from.get(Vector2i((one[1] * 1500.0).round()), -1)
			if next < 0 or used[next]:
				break
			used[next] = 1
			one[1] = lines[next][1]
		out.append(one)
	return out


static func _inside(q: Vector2, lines: Array) -> bool:  # how far the rim goes round this point: so a small gap in it does no harm
	var all := 0.0
	for l: Array in lines:
		all += (l[0] - q).angle_to(l[1] - q)
	return absf(all) > PI


func _wood(c: Cut, lines: Array, node: int) -> Net:  # the fresh wood inside the rim
	var out := Net.new()
	if lines.size() < 3:
		return out
	var points := PackedVector2Array()
	var place := PackedVector3Array()
	var known := {}
	var flat := []
	var low := Vector2(INF, INF)
	var high := -low
	for l: Array in lines:
		if Vector2(l[0].y, l[0].z).length() < minf(c.thick, c.wide) * 0.25:  # a hollow inside the wood: it is closed
			continue
		var two := []
		for p: Vector3 in l:
			var q := Vector2(p.y, p.z)
			two.append(q)
			low = low.min(q)
			high = high.max(q)
			var key := Vector2i((q * 1500.0).round())
			if not known.has(key):
				known[key] = true
				points.append(q)
				place.append(p)
		flat.append(two)
	var rims := points.size()
	flat = _longer(flat)
	var grid := GRID * c.coarse
	var ends := {}  # rim points by squares, to find the nearest one quickly
	for q in points:
		ends.get_or_add(Vector2i((q / grid).floor()), []).append(q)
	var row := 0
	var y := low.y + grid * 0.5
	while y < high.y:
		var x: float = low.x + (0.25 + 0.5 * (row % 2)) * grid
		while x < high.x:
			var q := Vector2(x, y)
			x += grid
			var near := grid * grid
			var cell := Vector2i((q / grid).floor())
			for i in range(-1, 2):
				for j in range(-1, 2):
					for e: Vector2 in ends.get(cell + Vector2i(i, j), []):
						near = minf(near, e.distance_squared_to(q))
			near = sqrt(near)
			if near > grid * 0.45 and _inside(q, flat):
				points.append(q)
				place.append(Vector3(_rough(c, q.x, q.y), q.x, q.y))
		y += grid * 0.87
		row += 1
	var tris := Geometry2D.triangulate_delaunay(points)
	var core := (low + high) * 0.5
	var reach := _reach(lines, core)
	for i in range(0, tris.size(), 3):
		if tris[i] < rims and tris[i + 1] < rims and tris[i + 2] < rims:  # between points of the rim there may be nothing
			if not _inside((points[tris[i]] + points[tris[i + 1]] + points[tris[i + 2]]) / 3.0, flat):
				continue
		var p := [place[tris[i]], place[tris[i + 1]], place[tris[i + 2]]]
		var k := [0, 2, 1]  # x, s, t are a left hand
		var nn: Vector3 = (p[2] - p[0]).cross(p[1] - p[0])
		if nn.x < 0.0:
			k = [0, 1, 2]
			nn = -nn
		if nn.length_squared() < 1e-16:
			continue
		nn = nn.normalized()
		for j: int in k:
			var q: Vector3 = p[j]
			out.idx.append(out.v.size())
			out.v.append(c.at + (c.along * q.x + c.side * q.y + c.deep * q.z) * u)
			var bends := (
				Vector2(_rough(c, q.y + 0.01, q.z) - _rough(c, q.y - 0.01, q.z), _rough(c, q.y, q.z + 0.01) - _rough(c, q.y, q.z - 0.01))
				/ 0.02
			)
			out.n.append((c.along - c.side * bends.x - c.deep * bends.y).normalized())
			if c.whole:
				var foot := out.v[-1] / u
				out.uv.append((MIDDLE + (Vector2(foot.x, foot.z) - OUTLINE) * METRE) / RINGS)
			else:
				var off := Vector2(q.y, q.z) - core
				var turn := fposmod(off.angle() / TAU, 1.0) * reach.size()
				var rim := lerpf(reach[int(turn) % reach.size()], reach[(int(turn) + 1) % reach.size()], turn - int(turn))
				out.uv.append((SLICE + (off / maxf(rim, 1e-4)).limit_length(1.0) * ROUND) / RINGS)
			out.col.append(Color.WHITE)
			out.tag.append(node)
	return out


# ---- the tree without it
func without(c: Cut) -> void:
	var out := c.after
	var crown := PackedVector3Array()  # where its leaves were
	var left := {}
	for k: int in cells:
		var q: Dictionary = cells[k]
		var rows: PackedFloat32Array = q.rows
		var fresh := PackedFloat32Array()
		for i in q.tags.size():
			if not c.falls[q.tags[i]] or absf(rows[i * 16]) + absf(rows[i * 16 + 1]) + absf(rows[i * 16 + 2]) < 0.001:
				continue
			if fresh.is_empty():
				fresh = rows.duplicate()
			if q.what == "spray":
				crown.append(Vector3(rows[i * 16 + 3], rows[i * 16 + 7], rows[i * 16 + 11]) + q.mid)
			_nothing(fresh, i)
		if not fresh.is_empty():
			left[k] = fresh
	out.crown = crown
	out.cells = left
	out.cards = {}
	for n: String in cards:
		out.cards[n] = _less(cards[n], c.falls, 1 if n == "shade" else 4)
	out.far = _less({"idx": far_idx, "tag": far_tag}, c.falls, 1)
	var faces := PackedVector3Array()
	var f: PackedInt32Array = out.far
	for i in range(0, f.size(), 3):
		if f[i] != f[i + 1]:
			for k in 3:
				faces.append(at * far_v[f[i + k]])
	out.shape = ConcavePolygonShape3D.new()
	out.shape.set_faces(faces)
	out.pieces = _pieces(c)
	out.bytes = corners(out.cards, out.far, c.base)
	out.stumps = [c.stays[0].mesh(), c.stays[1].mesh()]


func _less(q: Dictionary, falls: PackedByteArray, each: int) -> PackedInt32Array:  # triangles of what falls shrink to nothing: so the mesh stays the same
	var idx: PackedInt32Array = q.idx.duplicate()
	var tag: PackedInt32Array = q.tag
	for i in range(0, idx.size(), 3):
		if falls[tag[idx[i] / each]]:
			idx[i + 1] = idx[i]
			idx[i + 2] = idx[i]
	return idx


static func bytes(idx: PackedInt32Array, points: int) -> PackedByteArray:  # as the graphics card keeps them
	if points > 65535:
		return idx.to_byte_array()
	var b := PackedByteArray()
	b.resize(idx.size() * 2)
	for i in idx.size():
		b.encode_u16(i * 2, idx[i])
	return b


func corners(idx: Dictionary, far: PackedInt32Array, near: PackedInt32Array) -> Dictionary:
	var out := {"far": bytes(far, far_v.size())}
	for n: String in cards:
		out[n] = bytes(idx[n], cards[n].points)
	var b := near.duplicate()
	b.resize(bark.idx.size())  # the rest are zeros: triangles without a size
	out.near = bytes(b, bark.v.size())
	return out


func fell(c: Cut) -> void:  # from now on the tree is like this
	base = c.base
	rest = [c.stays[0], c.stays[1]]
	for k: int in c.after.cells:
		cells[k].rows = c.after.cells[k]
	for n: String in cards:
		cards[n].idx = c.after.cards[n]
	far_idx = c.after.far


func grown(g: Dictionary) -> void:  # everything is there again
	base = g.near
	rest = [Net.new(), Net.new()]
	for n: String in cards:
		cards[n].idx = g[n]
	far_idx = g.far
	for k: int in cells:
		cells[k].rows = g.cells[k]


# ---- what it becomes
const KINDS := [["oak_log", 0.40, 2.00, 8], ["log", 0.15, 1.00, 8], ["pole", 0.06, 1.60, 8], ["branch", 0.017, 0.78, 8]]  # metres thick at least, metres long, how many at most


func _lines(c: Cut) -> Array:  # every arm: nodes from its beginning to its end
	var out := []
	for i in range(1, middle.size()):
		if not c.falls[i]:
			continue
		if parent[i] == i - 1 and c.falls[i - 1] and not out.is_empty():
			out[-1].append(i)
		else:
			out.append([i])
	return out


func _pieces(c: Cut) -> Array:  # [name, middle, way]: logs, poles, branches, where they were
	var out := []
	var many := {}
	for line: Array in _lines(c):
		var i := 0
		while i < line.size() - 1:
			var to := i + 1
			for k: Array in KINDS:
				var e := i
				var long := 0.0
				while e < line.size() - 1 and long < k[2]:
					long += middle[line[e]].distance_to(middle[line[e + 1]]) / u
					e += 1
				if thick[line[(i + e) / 2]] < k[1] or long < k[2] * 0.62:
					continue
				to = e
				if many.get(k[0], 0) < k[3]:
					many[k[0]] = many.get(k[0], 0) + 1
					out.append([k[0], (middle[line[i]] + middle[line[e]]) * 0.5, (middle[line[e]] - middle[line[i]]).normalized()])
				break
			i = to
	if out.is_empty():  # never for nothing
		out.append(["branch", c.at + c.along * 0.4 * u, c.along])
	return out
