extends RefCounted
# The pieces of the houses (assets/town/, made by ../tools/town/) and how plain lists of them become a house: its shell in three levels, its rooms, its grass, what one bumps into.
# build() and yard() touch nothing but their own arrays and the pieces, so they run beside the game in a thread of its own.
# Nothing here knows an outline: what is indoors, where a corner is dark, how far something leans follows from the pieces and their places. So a house can have any shape, and grow.
const Rooms := preload("rooms.gd")
static var measure: Dictionary = Rooms.measure
static var half: float = Rooms.half  # of a cell along a wall
static var storey: float = Rooms.storey
static var foot: float = measure.foot
static var frame: float = measure.timber[1]
const FOLDER := "res://assets/town/"
const LEVELS := 3
const LAYERS := 9  # pictures of the kit itself; the shared surfaces of the sets come after them
const STEPS := Vector3(0, -0.72, 1.72)  # four steps lead so far
const PORCH := 1.8  # how deep a porch is
const SWING := 1.75  # how far a door turns
const LEAF := 256.0  # times its number is added to the layer of a leaf that hangs in the wall
const INDOORS := 16.0  # is added to the kind of whatever belongs to a room
enum { OUT, IN, PANES }
var pieces := {}  # name -> levels: [shell, rooms, panes], each [place, normal, picture, layer and kind, color, triangles]; blades, solid; facts: use, walk, light, wall, roof, flames, lamp, shade


func _init() -> void:
	var f := FileAccess.open(FOLDER + "kit.bin", FileAccess.READ)
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "kit.json"))
	var take := func(q: Array) -> PackedByteArray:
		f.seek(int(q[0]))
		return f.get_buffer(int(q[1]))
	for n: String in table.pieces:
		var e: Dictionary = table.pieces[n]
		var p := {"levels": [], "blades": [], "solid": []}
		for key: String in e:
			if key not in p:
				p[key] = e[key]
		for level: Array in e.levels:
			var groups := []
			for q: Variant in level:
				groups.append(
					(
						null
						if q == null
						else [
							take.call(q[0]).to_vector3_array(),
							take.call(q[1]).to_vector3_array(),
							take.call(q[2]).to_vector2_array(),
							take.call(q[3]).to_vector2_array(),
							take.call(q[4]),
							take.call(q[5]).to_int32_array()
						]
					)
				)
			p.levels.append(groups)
		for q: Array in e.get("blades", []):
			p.blades.append(
				[
					take.call(q[0]).to_vector3_array(),
					take.call(q[1]).to_vector3_array(),
					take.call(q[2]).to_vector2_array(),
					take.call(q[3]).to_float32_array(),
					take.call(q[4]).to_int32_array()
				]
			)
		for q: Array in e.solid:
			var v := PackedVector3Array()
			for i in range(0, q.size(), 3):
				v.append(Vector3(q[i], q[i + 1], q[i + 2]))
			p.solid.append(v)
		pieces[n] = p
	for n: String in sets().sets:
		bring(n)
	for n: String in pieces.keys():  # whatever hangs in a wall also with its hinge on the right
		if pieces[n].get("set", "") != "" and (pieces[n].has("gate") or pieces[n].has("leaf")):
			pieces[n + "_l"] = mirrored(pieces[n])
			pieces[n + "_l"].twin = n
	for n: String in table.mirror:
		pieces[n + "_l"] = mirrored(pieces[n])


static func sets() -> Dictionary:  # models made elsewhere, put in here by tools/town/bring.py: their names, the shared surfaces (layers 9, 10 ...) and where their own pictures lie on the sheets (64, 65 ...)
	var list := FOLDER + "sets/list.json"
	return JSON.parse_string(FileAccess.get_file_as_string(list)) if FileAccess.file_exists(list) else {"sets": [], "shared": [], "own": {}}


func bring(name: String) -> void:  # what a set has; its shapes stay packed until somebody wants them
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "sets/" + name + ".json"))
	var bytes := FileAccess.get_file_as_bytes(FOLDER + "sets/" + name + ".bin")
	var all: Dictionary = table.pieces.merged(table.leaves)  # what a leaf is made of is counted in its front
	for n: String in all:
		var p: Dictionary = all[n]
		p.packed = [bytes, p.levels]
		p.tucked = false
		p.levels = []
		p.blades = p.get("blades", []).map(func(q: Variant) -> Array: return leaves_of(bytes, q))
		p.solid = (p.solid as Array).map(
			func(q: Array) -> PackedVector3Array:
				var v := PackedVector3Array()
				for i in range(0, q.size(), 3):
					v.append(Vector3(q[i], q[i + 1], q[i + 2]))
				return v
		)
		pieces[n] = p  # takes the place of a stand-in of the same name


static func leaves_of(bytes: PackedByteArray, q: Variant) -> Array:  # grass on a dormer, as in _init
	if q == null:
		return [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedFloat32Array(), PackedInt32Array()]
	var raw := bytes.slice(int(q[0]), int(q[0]) + int(q[1])).decompress(int(q[2]), FileAccess.COMPRESSION_DEFLATE)
	var n := int(q[3])
	return [
		raw.slice(0, 12 * n).to_vector3_array(),
		raw.slice(12 * n, 24 * n).to_vector3_array(),
		raw.slice(24 * n, 32 * n).to_vector2_array(),
		raw.slice(32 * n, 36 * n).to_float32_array(),
		raw.slice(36 * n).to_int32_array()
	]


var unpacking := Mutex.new()


func levels(n: String) -> Array:  # any thread may ask
	var p: Dictionary = pieces[n]
	if not p.has("packed"):
		return p.levels
	unpacking.lock()
	if p.levels.is_empty() and p.has("twin"):
		p.levels = mirrored({"levels": raw(p.twin, pieces[p.twin].packed[1]), "blades": [], "solid": []}).levels
	elif p.levels.is_empty():
		p.levels = raw(n, p.packed[1])
	if not p.tucked:
		p.tucked = true
		for l in range(1, p.levels.size()):
			if p.levels[l][PANES] and not p.has("twin"):
				tuck(p.levels[l][PANES])
	var out: Array = p.levels
	unpacking.unlock()
	return out


func put_away() -> void:  # when the houses are built: whoever needs the shape of a piece later gets it unpacked again
	unpacking.lock()
	for p: Dictionary in pieces.values():
		if p.has("packed"):
			p.levels = []
			p.tucked = false
	unpacking.unlock()


const UNDER := 0.012  # metres


static func tuck(a: Array) -> void:  # from afar the leads are simpler: each pane reaches further under them, or the bright sky behind the house shines through the cracks as white dots
	var v: PackedVector3Array = a[0]
	var f: PackedInt32Array = a[5]
	var root := PackedInt32Array(range(v.size()))
	var top := func(i: int) -> int:
		while root[i] != i:
			root[i] = root[root[i]]
			i = root[i]
		return i
	for i in range(0, f.size(), 3):
		for k in [1, 2]:
			root[top.call(f[i + k])] = top.call(f[i])
	var box := {}
	for i in v.size():
		var r: int = top.call(i)
		box[r] = (box[r] as AABB).expand(v[i]) if box.has(r) else AABB(v[i], Vector3())
	for i in v.size():
		var b: AABB = box[top.call(i)]
		var off := v[i] - b.get_center()
		var thin := b.size[b.size.min_axis_index()]
		for k in 3:
			if b.size[k] > thin + 0.02:
				v[i][k] += off[k] / (b.size[k] * 0.5) * UNDER
	a[0] = v


func raw(n: String, which: Array) -> Array:
	var p: Dictionary = pieces[n]
	return which.map(
		func(level: Array) -> Array:
			return level.map(func(lumps: Variant) -> Variant: return null if lumps == null else unpacked(p.packed[0], lumps))
	)


static func unpacked(bytes: PackedByteArray, lumps: Array) -> Array:
	var all := [
		PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedVector2Array(), PackedByteArray(), PackedInt32Array()
	]
	for q: Array in lumps:  # begins, packed size, size, corners, triangles * 3, place, turned about x, y, z
		var raw := bytes.slice(int(q[0]), int(q[0]) + int(q[1])).decompress(int(q[2]), FileAccess.COMPRESSION_DEFLATE)
		var n := int(q[3])
		var t := Transform3D(Basis(Vector3.RIGHT, q[8]) * Basis(Vector3.UP, q[9]) * Basis(Vector3.BACK, q[10]), Vector3(q[5], q[6], q[7]))
		var from: int = all[0].size()
		all[0].append_array(t * raw.slice(0, 12 * n).to_vector3_array())
		all[1].append_array(Transform3D(t.basis) * raw.slice(12 * n, 24 * n).to_vector3_array())
		all[2].append_array(raw.slice(24 * n, 32 * n).to_vector2_array())
		all[3].append_array(raw.slice(32 * n, 40 * n).to_vector2_array())
		all[4].append_array(raw.slice(40 * n, 44 * n))
		var ix := raw.slice(44 * n).to_int32_array()
		if from:
			for i in ix.size():
				ix[i] += from
		all[5].append_array(ix)
	return all


func mirrored(p: Dictionary) -> Dictionary:  # the same piece for the left end
	var m := Transform3D(Basis.from_scale(Vector3(-1, 1, 1)))
	var turned := func(t: PackedInt32Array) -> PackedInt32Array:
		var r := t.duplicate()
		r.reverse()
		return r
	var r := p.duplicate()
	r.levels = p.levels.map(
		func(level: Array) -> Array:
			return level.map(
				func(q: Variant) -> Variant: return null if q == null else [m * q[0], m * q[1], q[2], q[3], q[4], turned.call(q[5])]
			)
	)
	r.blades = p.blades.map(func(q: Array) -> Array: return [m * q[0], m * q[1], q[2], q[3], turned.call(q[4])])
	r.solid = p.solid.map(func(q: PackedVector3Array) -> PackedVector3Array: return m * q)
	if p.has("use"):
		r.use = p.use.map(
			func(u: Dictionary) -> Dictionary:
				var w := u.duplicate()
				w.at = [-u.at[0], u.at[1], u.at[2]]
				w.stand = [-u.stand[0], u.stand[1], u.stand[2]]
				w.look = -u.look
				return w
		)
	if p.has("hang"):
		r.hang = p.hang.map(
			func(l: Dictionary) -> Dictionary:
				return l.merged({"leaf": l.leaf + "_l", "at": [-l.at[0], l.at[1], l.at[2]], "swing": -l.swing}, true)
		)
	if p.has("walk") and p.walk.has("ways"):
		r.walk = p.walk.duplicate()
		r.walk.ways = p.walk.ways.map(func(w: Array) -> Array: return w.map(func(e: Array) -> Array: return [-e[0], e[1], e[2]]))
	return r


func made_of(h: Dictionary) -> Dictionary:  # what a whole house takes to build, without its furniture, in the units of game/materials/materials.json
	var sum := {}
	for q: Array in h.pieces + h.doors:
		var one: Dictionary = pieces[q[0]].get("made_of", {})
		for m: String in one:
			sum[m] = sum.get(m, 0) + one[m]
	return sum


# what a household calls its own stands in a plan as a word: "=blanket", "=chair". home says what that is there: {"blanket": "blanket_woad", ...}
static func meant(q: Array, home: Dictionary) -> Array:
	var r := q.duplicate()
	for i in q.size():
		if q[i] is String and q[i].begins_with("="):
			r[i] = home[q[i].substr(1)]
	return r


static func place(q: Array) -> Transform3D:  # [name, x, y, z, quarter turns]
	return Rooms.at(q)


# A house that has stood for a long time: ridges sink here and there, walls lean a little. Everything bends together, so no joint opens.
# How far depends only on the place in the house and its own two numbers. So nothing old moves when somebody builds on
class Bend:
	var by := 0.0
	var a := 0.0

	func _init(h: Dictionary) -> void:
		by = h.settle
		a = h.luck

	func at(p: Vector3) -> Vector3:
		var up := clampf(p.y / 3.0, 0.0, 2.2)
		var high := smoothstep(1.6, 7.0, p.y) * 1.5
		p.y -= by * (high * (0.62 + 0.38 * sin(p.x * 0.62 + a) * cos(p.z * 0.50 + a * 0.7)) + 0.20 * up * sin(p.x * 0.9 + p.z * 0.7 + a))
		p.x += by * 0.35 * up * sin(p.y * 0.55 + p.z * 0.35 + a * 2.0)
		p.z += by * 0.45 * up * sin(p.x * 0.50 + p.y * 0.30 + a * 3.0)
		return p


# where walls stand, for the shade in the corners and below the eaves
class Lines:
	var ends := {}  # crossing of lines and storey -> 1: a wall along x ends or passes there, 2: along z
	var tops := {}  # side of a cell -> how high the walls go there
	var decks := []  # floors: [outline, height]

	func _init(pieces_: Dictionary, list: Array) -> void:
		for q: Array in list:
			for f: Array in pieces_[q[0]].get("walk", {}).get("floor", []):
				var a := Rooms.at(q) * Vector3(f[0], 0, f[2])
				var b := Rooms.at(q) * Vector3(f[1], 0, f[3])
				decks.append([Rect2(minf(a.x, b.x), minf(a.z, b.z), absf(a.x - b.x), absf(a.z - b.z)), a.y])
			if not pieces_[q[0]].has("wall"):
				continue
			var t := Rooms.at(q)
			var way := 1 if absf(t.basis.x.x) > 0.5 else 2
			var end: float = pieces_[q[0]].wall.get("half", Rooms.half)
			for s: float in [-end, end]:
				var k := key(t * Vector3(s, 0, 0))
				ends[k] = ends.get(k, 0) | way
			var side := edge(t.origin)
			tops[side] = maxf(tops.get(side, 0.0), t.origin.y + minf(pieces_[q[0]].wall.high, Rooms.storey))

	func floor_at(p: Vector3) -> bool:
		for d: Array in decks:
			if absf(d[1] - p.y) < 0.1 and (d[0] as Rect2).grow(0.05).has_point(Vector2(p.x, p.z)):
				return true
		return false

	static func key(p: Vector3) -> Vector3i:
		return Vector3i(roundi(p.x * 2.0), roundi(p.y / Rooms.storey), roundi(p.z * 2.0))

	static func edge(p: Vector3) -> Vector2i:
		return Vector2i(roundi(p.x * 2.0), roundi(p.z * 2.0))


func build(h: Dictionary) -> Dictionary:
	var bend := Bend.new(h)
	var things: Array = h.things.map(func(q: Array) -> Array: return meant(q, h.get("home", {})))
	var all: Array = h.pieces + things
	var dark := shut_windows(h.pieces)
	var rooms := Rooms.new(pieces, all, dark)
	var lines := Lines.new(pieces, h.pieces)
	var airy := open_air(rooms, h)
	var out := {"name": h.name, "rooms": rooms, "airy": airy, "dark": dark, "solid": [], "flames": [], "blades": [], "things": []}
	hinges(out, h, bend)
	var walls := sections(h.pieces, true)
	var floors := sections(h.pieces, false)
	var leaves := {}  # section -> its leaves
	for l: Dictionary in out.doors + out.shutters:
		var within: Array = floors if l.indoors else walls
		var o: Vector3 = l.at.origin
		var best := 0
		var least := 1e6
		for i in within.size():
			for q: Array in within[i]:
				var d := Vector3(q[1], q[2], q[3]).distance_to(o) + (9.0 if q[0].begins_with("floor") and not l.indoors else 0.0)
				if d < least:
					least = d
					best = i
		var key := [l.indoors, best]
		leaves[key] = leaves.get(key, []) + [l]
	var some := func(i: int, l: int, groups: Array, inside_ := false) -> Array:
		return with_leaves(
			join((floors if inside_ else walls)[i], l, groups, bend, rooms, lines, airy), leaves.get([inside_, i], []), l, groups
		)
	var all_walls := range(walls.size())
	out.shell = [
		all_walls.map(func(i: int) -> Array: return some.call(i, 0, [OUT])),
		all_walls.map(func(i: int) -> Array: return some.call(i, 1, [OUT])),
		[
			with_leaves(
				join(h.pieces, 2, [OUT, PANES], bend, rooms, lines, airy),
				(out.doors + out.shutters).filter(func(l: Dictionary) -> bool: return not l.indoors),
				2,
				[OUT, PANES]
			)
		]
	]
	out.shade = tight(join(h.pieces, 1, [OUT], bend, rooms, lines, airy), h.pieces, bend)
	out.skin = skin(h.pieces, bend)
	out.panes_far = with_leaves(join(h.pieces, 1, [PANES], bend, rooms, lines, airy), out.shutters + out.doors, 1, [PANES])  # by themselves: one still looks through them when the wall is already in its middle level
	out.panes = all_walls.map(func(i: int) -> Array: return some.call(i, 0, [PANES]))
	out.inside = [0, 1].map(
		func(l: int) -> Array: return range(floors.size()).map(func(i: int) -> Array: return some.call(i, l, [IN], true))
	)
	out.inside_shade = join(all, 1, [IN], bend, rooms, lines)
	out.floor_shade = floor_shade(all, bend)
	for w: Array in h.things:  # each stays a thing of its own: one can take it away, and the same shape is drawn many times
		var q := meant(w, h.get("home", {}))
		var t := place(q)
		var free := airy.has(rooms.cell(t * Vector3(0, 0.3, 0.12)))
		t = Transform3D(t.basis.orthonormalized(), bend.at(t.origin))
		var before: Variant = null  # a curtain: the window it hangs before
		if (
			pieces[q[0]].get("stands_on", "") == "wall"
			and pieces[q[0]].get("hang", []).any(func(l: Dictionary) -> bool: return l.has("slide"))
		):
			for o: Array in h.pieces:
				if o[0].begins_with("window_") and Vector3(o[1], o[2], o[3]).distance_to(Vector3(q[1], q[2], q[3])) < 0.6:
					before = window(o)
		out.things.append([w[0], t, w[5] if w.size() > 5 else pieces[q[0]].get("dye", ""), free, before])
	for l in LEVELS:
		out.blades.append((walls if l < 2 else [h.pieces]).map(func(w: Array) -> Array: return join_blades(w, l, bend, h.pieces)))
	for q: Array in all:
		var t := place(q)
		add_solid(out.solid, q, t, bend)
		for f: Array in pieces[q[0]].get("flames", []):
			out.flames.append([bend.at(t * Vector3(f[0], f[1], f[2])), f[4] if f.size() > 4 else 0.0])
	return out


func hinges(out: Dictionary, h: Dictionary, bend: Bend) -> void:  # doors, shutters, leaves of windows. Each has a number: house.gdshader hides it in the walls while it stands otherwise than in the plan
	out.doors = []
	out.shutters = []
	for q: Array in h.doors:
		var t := place(q)
		t.origin = bend.at(t.origin)
		out.doors.append({"leaf": q[0], "at": t, "swing": q[5] if q.size() > 5 else SWING, "name": called("door", q)})
	for q: Array in h.pieces:  # leaves that came with their frame, and shutters
		var hang: Array = pieces[q[0]].get("hang", [])
		for i in hang.size():
			var t := place(q) * hinge(hang[i])
			t.origin = bend.at(t.origin)
			var l: Dictionary = (hang[i] as Dictionary).merged(
				{"at": t, "window": window(q), "name": called(("casement %d" if hang[i].has("pane") else "leaf %d") % i, q)}, true
			)
			(out.doors if pieces[q[0]].has("gate") else out.shutters).append(l)
	var i := 0
	for l: Dictionary in out.doors + out.shutters:
		i += 1
		l.index = i
		l.indoors = l.leaf.begins_with("door_in")
	assert(i <= 120)


func with_leaves(a: Array, list: Array, l: int, groups: Array) -> Array:  # they hang in the wall as the plan says, and are drawn with it
	for d: Dictionary in list:
		var use: Array = groups if groups == [PANES] else [OUT, IN] if l < 2 else [OUT, IN, PANES]
		var b := join([[d.leaf, 0, 0, 0, 0]], l, use, Bend.new({"settle": 0.0, "luck": 0.0}), null, null)
		var t: Transform3D = d.at * Transform3D(Basis(Vector3.UP, float(d.get("rest", 0)) * float(d.swing)))
		if d.get("flip", 0):
			t = t * Transform3D(Basis(Vector3.BACK, PI))
		var from: int = a[Mesh.ARRAY_VERTEX].size()
		var kind: PackedVector2Array = b[Mesh.ARRAY_TEX_UV2]
		for i in kind.size():
			kind[i].x += LEAF * d.index
		var ix: PackedInt32Array = b[Mesh.ARRAY_INDEX]
		for i in ix.size():
			ix[i] += from
		a[Mesh.ARRAY_VERTEX] = a[Mesh.ARRAY_VERTEX] + t * (b[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		a[Mesh.ARRAY_NORMAL] = a[Mesh.ARRAY_NORMAL] + Transform3D(t.basis) * (b[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		a[Mesh.ARRAY_TEX_UV] = a[Mesh.ARRAY_TEX_UV] + b[Mesh.ARRAY_TEX_UV]
		a[Mesh.ARRAY_TEX_UV2] = a[Mesh.ARRAY_TEX_UV2] + kind
		a[Mesh.ARRAY_CUSTOM0] = a[Mesh.ARRAY_CUSTOM0] + b[Mesh.ARRAY_CUSTOM0]
		a[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX] + ix
	return a


# A house is drawn in sections: each side of its walls and of its roof for itself, in parts of about two cells. Each changes its level by its own distance,
# and the engine leaves out those that look away or stand behind the others. From afar it is one single shape.
func sections(list: Array, outside_: bool) -> Array:
	var all := {}  # key -> [weight, sum of the places, pieces]
	for q: Array in list:
		var weight := 0
		var here: Array = levels(q[0])[0]
		for g: int in [OUT, IN]:
			if here[g] and (g == IN) != outside_:
				weight += (here[g][5] as PackedInt32Array).size() / 3
		var e: Dictionary = pieces[q[0]]
		var up: bool = (
			e.has("roof") or e.get("stands_on", "") in ["roof", "great roof"] or q[0].begins_with("ridge") or q[0].begins_with("gable")
		)
		var wide := 4.0 * half
		var key := Vector4i(roundi(q[1] / wide), roundi(q[3] / wide), int(q[4]) % 4 if outside_ else floori(q[2] / storey + 0.1), int(up))
		if not all.has(key):
			all[key] = [0, Vector3(), []]
		all[key][0] += weight
		all[key][1] += Vector3(q[1], q[2], q[3])
		all[key][2].append(q)
	var keys := all.keys()
	keys.sort_custom(func(a: Vector4i, b: Vector4i) -> bool: return all[a][0] < all[b][0])
	for k: Vector4i in keys:  # what is small goes with the nearest one that looks the same way
		if all[k][0] > 3000:
			break
		var best: Variant = null
		var least := 1e6
		for o: Vector4i in all:
			var d: float = (
				(all[o][1] / all[o][2].size()).distance_to(all[k][1] / all[k][2].size())
				+ (0.0 if o.z == k.z else 4.0)
				+ (0.0 if o.w == k.w else 2.0)
			)
			if o != k and d < least:
				least = d
				best = o
		if best != null:
			for i in 3:
				all[best][i] += all[k][i]
			all.erase(k)
	return all.values().map(func(v: Array) -> Array: return v[2])


static func called(what: String, q: Array) -> String:  # its place is its name: it stays when somebody builds on
	return "%s %.1f %.1f %.1f" % [what, q[1], q[2], q[3]]


static func span(b: Array) -> AABB:  # [x0, x1, y0, y1, z0, z1]
	return AABB(Vector3(b[0], b[2], b[4]), Vector3(b[1] - b[0], b[3] - b[2], b[5] - b[4]))


static func hinge(l: Dictionary) -> Transform3D:  # where a leaf turns, seen from its piece
	return Transform3D(Basis(Vector3.UP, deg_to_rad(l.get("turn", 0))), Vector3(l.at[0], l.at[1], l.at[2]))


static func window(q: Array) -> Vector3i:  # shutters and their window stand at the same place in the plan
	return Vector3i((Vector3(q[1], q[2], q[3]) * 4.0).round())


func shut_windows(list: Array) -> Dictionary:  # window -> 0 light comes in, 1 its shutters are shut
	var r := {}
	for q: Array in list:
		if pieces[q[0]].has("gate"):
			continue
		var hang: Array = pieces[q[0]].get("hang", []).filter(func(l: Dictionary) -> bool: return not l.has("pane"))
		for l: Dictionary in hang:
			r[window(q)] = r.get(window(q), 0.0) + (1.0 - float(l.get("rest", 0))) / hang.size()
	return r


func rooms_of(h: Dictionary, dark: Dictionary) -> Rooms:  # the rooms once more, with other shutters shut
	return Rooms.new(pieces, h.pieces + h.things.map(func(q: Array) -> Array: return meant(q, h.get("home", {}))), dark)


func tight(a: Array, list: Array, bend: Bend) -> Array:  # for the shadow only: with the skin where two pieces meet no sun comes through
	var s := skin(list, bend)
	var from: int = a[Mesh.ARRAY_VERTEX].size()
	var r := []
	r.resize(Mesh.ARRAY_MAX)
	r[Mesh.ARRAY_VERTEX] = a[Mesh.ARRAY_VERTEX] + s[0]
	var ix: PackedInt32Array = s[1]
	for i in ix.size():
		ix[i] += from
	r[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX] + ix
	return r


func skin(list: Array, bend: Bend) -> Array:  # [corners, triangles]: a thin sheet in the middle of walls and roofs that laps over, with the holes of windows and doors. It also tells the engine what nobody can see (town.gd, erect)
	const LAP := 0.05
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	for q: Array in list:
		var e: Dictionary = pieces[q[0]]
		var t := place(q)
		var sheets := []
		if e.has("roof"):
			var r: Dictionary = e.roof
			sheets.append(
				[
					Vector3(-half - LAP, -0.1, r.deep),
					Vector3(half + LAP, -0.1, r.deep),
					Vector3(half + LAP, 0.42, r.deep),
					Vector3(-half - LAP, 0.42, r.deep)
				]
			)
			var y := func(z: float) -> float: return float(r.high) - float(r.fall) * z + 0.07
			if e.roof.has("gap"):  # the dormer stands in it
				for o: Array in [
					[-half - LAP, half + LAP, -LAP, e.roof.gap[2]],
					[-half - LAP, half + LAP, e.roof.gap[3], r.deep + 0.2],
					[-half - LAP, e.roof.gap[0], e.roof.gap[2], e.roof.gap[3]],
					[e.roof.gap[1], half + LAP, e.roof.gap[2], e.roof.gap[3]]
				]:
					sheets.append(
						[
							Vector3(o[0], y.call(o[2]), o[2]),
							Vector3(o[1], y.call(o[2]), o[2]),
							Vector3(o[1], y.call(o[3]), o[3]),
							Vector3(o[0], y.call(o[3]), o[3])
						]
					)
			else:
				sheets.append(
					[
						Vector3(-half - LAP, y.call(-LAP), -LAP),
						Vector3(half + LAP, y.call(-LAP), -LAP),
						Vector3(half + LAP, y.call(r.deep + 0.2), r.deep + 0.2),
						Vector3(-half - LAP, y.call(r.deep + 0.2), r.deep + 0.2)
					]
				)
		elif e.has("wall") and not e.wall.has("gable") and e.wall.high <= storey:
			var g: Array = e.wall.get("hole", e.wall.get("gap", [0, 0, 0, 0]))
			var x1: float = e.wall.get("half", half) + LAP
			var x0 := -x1
			var top := storey + LAP
			for o: Array in [[x0, g[0], -LAP, top], [g[1], x1, -LAP, top], [g[0], g[1], g[3], top], [g[0], g[1], -LAP, g[2]]]:
				if o[1] - o[0] > 0.01 and o[3] - o[2] > 0.06:
					sheets.append(
						[Vector3(o[0], o[2], 0.05), Vector3(o[1], o[2], 0.05), Vector3(o[1], o[3], 0.05), Vector3(o[0], o[3], 0.05)]
					)
		elif e.has("wall") and e.wall.has("gable"):
			var s: float = e.wall.high
			var top := func(x: float) -> float: return s - absf(x) + LAP
			var holes: Array = e.wall.get("holes", [e.wall.hole] if e.wall.has("hole") else [])
			var fields := []
			var x := -s
			for g: Array in holes:  # beside, below and above each window
				fields.append_array([[x, g[0], 0.0, 9.0], [g[0], g[1], -LAP, g[2]], [g[0], g[1], g[3], 9.0]])
				x = g[1]
			fields.append([x, s, 0.0, 9.0])
			for o: Array in fields.duplicate():  # its peak needs a corner in the middle
				if o[0] < 0.0 and o[1] > 0.0:
					fields.erase(o)
					fields.append_array([[o[0], 0.0, o[2], o[3]], [0.0, o[1], o[2], o[3]]])
			for o: Array in fields:
				var y0: float = o[2]
				sheets.append(
					[
						Vector3(o[0], y0, 0.05),
						Vector3(o[1], y0, 0.05),
						Vector3(o[1], minf(o[3], top.call(o[1])), 0.05),
						Vector3(o[0], minf(o[3], top.call(o[0])), 0.05)
					]
				)
		for sheet: Array in sheets:
			var from := v.size()
			for p: Vector3 in sheet:
				v.append(bend.at(t * p))
			ix.append_array([from, from + 1, from + 2, from, from + 2, from + 3])
	return [v, ix]


func add_solid(into: Array, q: Array, t: Transform3D, bend: Bend) -> void:
	for s: PackedVector3Array in pieces[q[0]].solid:
		var v := t * s
		if pieces[q[0]].has("gate"):
			v = Transform3D(Basis(), stiff(pieces[q[0]], t, bend)) * v
		else:
			for i in v.size():
				v[i] = bend.at(v[i])
		into.append(v)


static func stiff(e: Dictionary, t: Transform3D, bend: Bend) -> Vector3:  # a frame moves with the hinge of its leaf and does not bend: there are only 3 mm between them
	var o := t * hinge(e.hang[0]).origin
	return bend.at(o) - o


func open_air(rooms: Rooms, h: Dictionary) -> Dictionary:  # cells that belong to a shed with an open side: what stands there is seen from afar
	var r := {}
	var todo: Array[Vector3i] = []
	for q: Array in h.pieces:
		if q[0].begins_with("shed_open"):
			todo.append(rooms.cell(place(q) * Vector3(0.2, 0.3, -0.3)))
	while not todo.is_empty():
		var c: Vector3i = todo.pop_back()
		if r.has(c) or not rooms.holds(c) or rooms.open[rooms.index(c)] == 0:
			continue
		r[c] = true
		for axis in 3:
			var d := Vector3i.ZERO
			d[axis] = 1
			if not rooms.stop[rooms.index(c)] & (1 << axis):
				todo.append(c - d)
			if rooms.holds(c + d) and not rooms.stop[rooms.index(c + d)] & (1 << axis):
				todo.append(c + d)
	return r


func join(list: Array, l: int, groups: Array, bend: Bend, rooms: Rooms, lines: Lines, airy := {}, on_grass := false) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var u := PackedVector2Array()
	var k := PackedVector2Array()
	var c := PackedByteArray()
	var ix := PackedInt32Array()
	for q: Array in list:
		var e: Dictionary = pieces[q[0]]
		var shapes_ := levels(q[0])
		var t := place(q)
		var free: bool = not airy.is_empty() and airy.has(rooms.cell(t * Vector3(0, 0.3, 0.12)))
		for g: int in [OUT, IN, PANES]:
			if g not in groups and not (g == IN and free and OUT in groups):
				continue
			if g == IN and free and OUT not in groups:
				continue
			if shapes_.size() <= l or shapes_[l][g] == null:
				if g == IN and free and l == 2 and e.has("walk") and e.walk.has("floor"):
					plain_floor(e.walk.floor, t, v, n, u, k, c, ix, bend)
				continue
			var p: Array = shapes_[l][g]
			var from := v.size()
			var place_ := t * (p[0] as PackedVector3Array)
			var normal := Transform3D(t.basis.orthonormalized()) * (p[1] as PackedVector3Array)
			var kind: PackedVector2Array = p[3].duplicate()
			var color: PackedByteArray = p[4].duplicate()
			if on_grass:  # it stands on the grass: the sky lights it, whatever it was made for
				for i in kind.size():
					if kind[i].y >= INDOORS:
						kind[i].y -= INDOORS
			if e.has("wall") and rooms:
				corners(p, t, kind, color, g, lines, e.wall.get("half", half))
			if g == OUT and rooms and l < 2:
				outside(place_, normal, kind, color, t, e, rooms, lines)
			if e.has("gate"):
				place_ = Transform3D(Basis(), stiff(e, t, bend)) * place_
			else:
				for i in place_.size():
					place_[i] = bend.at(place_[i])
			v.append_array(place_)
			n.append_array(normal)
			u.append_array(p[2])
			k.append_array(kind)
			c.append_array(color)
			var i0 := ix.size()
			ix.append_array(p[5])
			for i in range(i0, ix.size()):
				ix[i] += from
	return surface(v, n, u, k, c, ix)


func plain_floor(
	rects: Array,
	t: Transform3D,
	v: PackedVector3Array,
	n: PackedVector3Array,
	u: PackedVector2Array,
	k: PackedVector2Array,
	c: PackedByteArray,
	ix: PackedInt32Array,
	bend: Bend
) -> void:
	for f: Array in rects:  # far away: or one would look into the foot of the house
		var from := v.size()
		for p: Vector3 in [Vector3(f[0], 0, f[2]), Vector3(f[1], 0, f[2]), Vector3(f[1], 0, f[3]), Vector3(f[0], 0, f[3])]:
			v.append(bend.at(t * p))
			n.append(Vector3.UP)
			u.append(Vector2(p.x, p.z))
			k.append(Vector2(8, INDOORS))
			c.append_array([125, 122, 116, 150])
		for i: int in [0, 1, 2, 0, 2, 3]:
			ix.append(from + i)


static func taken(color: Color) -> Vector3:  # what cloth makes of a color
	if color == Color(0, 0, 0, 0):
		return Vector3.ONE
	var c := color.srgb_to_linear()
	return Vector3(c.r, c.g, c.b) * 1.25


func corners(p: Array, t: Transform3D, kind: PackedVector2Array, color: PackedByteArray, g: int, lines: Lines, end: float) -> void:  # limewash is darker where two walls or wall and floor meet
	if g != IN:
		return
	var way := 1 if absf(t.basis.x.x) > 0.5 else 2
	var left: bool = lines.ends.get(Lines.key(t * Vector3(-end, 0, 0)), 0) & (3 - way) != 0
	var right: bool = lines.ends.get(Lines.key(t * Vector3(end, 0, 0)), 0) & (3 - way) != 0
	var at: PackedVector3Array = p[0]
	var low := 0.16 if lines.floor_at(t * Vector3(0, 0, -0.6)) else 0.0  # where a wall goes on without a floor between, it is not dirty there
	var top := 0.14 if lines.floor_at(t * Vector3(0, storey, -0.6)) else 0.0
	for i in at.size():
		if kind[i].x != 2.0:
			continue
		if low == 0.0 or at[i].y > storey - 0.2:
			kind[i].y += 0.25  # says so to house.gdshader
		var x := at[i].x
		var o := 0.94 - low * exp(-at[i].y / 0.25) - top * exp(-maxf(storey - 0.2 - at[i].y, 0.0) / 0.3)
		if left:
			o -= 0.30 * exp(-maxf(x + end - 0.2, 0.0) / 0.35)
		if right:
			o -= 0.30 * exp(-maxf(end - 0.2 - x, 0.0) / 0.35)
		color[i * 4 + 3] = int(255.0 * maxf(o, 0.3))


func outside(
	at: PackedVector3Array,
	normal: PackedVector3Array,
	kind: PackedVector2Array,
	color: PackedByteArray,
	t: Transform3D,
	e: Dictionary,
	rooms: Rooms,
	lines: Lines
) -> void:
	# the outer side of a wall can be the inner side of the next part of the house
	var shared := false
	for y: float in [0.3, storey / 2.0, storey - 0.3]:
		shared = shared or rooms.indoors(t * Vector3(0, y, 0.75))
	if shared:
		for i in at.size():
			if kind[i].y < INDOORS and rooms.indoors(at[i] + normal[i] * 0.3):
				kind[i].y += INDOORS
	if not e.has("wall"):
		return
	var top: float = lines.tops.get(Lines.edge(t.origin), 0.0)  # under the eaves less sky reaches the wall
	for i in at.size():
		if kind[i].y < INDOORS and normal[i].y < 0.7:
			color[i * 4 + 3] = int(color[i * 4 + 3] * (1.0 - 0.34 * minf(exp((at[i].y - top) / 0.55), 1.0)))


func floor_shade(list: Array, bend: Bend) -> Array:  # a soft dark spot below whatever stands on the floor
	var v := PackedVector3Array()
	var u := PackedVector2Array()
	var w := PackedVector2Array()
	var ix := PackedInt32Array()
	for q: Array in list:
		var e: Dictionary = pieces[q[0]]
		if not e.has("shade"):
			continue
		var t := place(q)
		var r: Array = e.shade
		var half_ := Vector2(r[1] - r[0], r[3] - r[2]) / 2.0
		var middle := Vector3((r[0] + r[1]) / 2.0, 0.006, (r[2] + r[3]) / 2.0)
		var from := v.size()
		for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var o := s * (half_ + Vector2(0.22, 0.22))
			v.append(bend.at(t * (middle + Vector3(o.x, 0, o.y))))
			u.append(o)
			w.append(half_)
		for i: int in [0, 1, 2, 0, 2, 3]:
			ix.append(from + i)
	if v.is_empty():
		return []
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = u
	a[Mesh.ARRAY_TEX_UV2] = w
	a[Mesh.ARRAY_INDEX] = ix
	return a


static func surface(
	v: PackedVector3Array, n: PackedVector3Array, u: PackedVector2Array, k: PackedVector2Array, c: PackedByteArray, ix: PackedInt32Array
) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = u
	a[Mesh.ARRAY_TEX_UV2] = k
	a[Mesh.ARRAY_CUSTOM0] = c
	a[Mesh.ARRAY_INDEX] = ix
	return a


func join_blades(list: Array, l: int, bend: Bend, house: Array) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var u := PackedVector2Array()
	var c := PackedFloat32Array()
	var ix := PackedInt32Array()
	var holes: Array[Transform3D] = []  # no grass where the chimney stands
	var porches: Array[Transform3D] = []
	for q: Array in house:
		if q[0].begins_with("chimney"):
			holes.append(place(q).affine_inverse())
		if q[0] == "porch_turf":  # its own turf runs up into the great roof
			porches.append(place(q).affine_inverse())
	var own_from := []  # where the blades of each piece begin
	for q: Array in list:
		if pieces[q[0]].blades.is_empty():
			continue
		var p: Array = pieces[q[0]].blades[l]
		var from := v.size()
		own_from.append([from, q[0].begins_with("porch")])
		var t := place(q)
		v.append_array(t * (p[0] as PackedVector3Array))
		n.append_array(Transform3D(t.basis) * (p[1] as PackedVector3Array))
		u.append_array(p[2])
		c.append_array(p[3])
		for i: int in p[4]:
			ix.append(i + from)
	if v.is_empty():
		return []
	var keep := PackedInt32Array()
	var next := 0
	for i in range(0, ix.size(), 3):
		var free := true
		while next + 1 < own_from.size() and ix[i] >= own_from[next + 1][0]:
			next += 1
		for o in holes:
			var p := o * v[ix[i]]
			free = free and not (absf(p.x) < 0.47 * measure.hearth and absf(p.z) < 0.41 * measure.hearth)
		for o: Transform3D in porches if not own_from[next][1] else []:
			var p := o * v[ix[i]]
			free = free and not (absf(p.x) < 1.7 and p.z > -1.0 and absf(p.x) - p.z < 1.15)
		if free:
			keep.append_array([ix[i], ix[i + 1], ix[i + 2]])
	for i in v.size():
		v[i] = bend.at(v[i])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = u
	a[Mesh.ARRAY_CUSTOM0] = c
	a[Mesh.ARRAY_INDEX] = keep
	return a


static func mesh(a: Array, floats := false) -> ArrayMesh:
	if a.is_empty() or (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		return null
	var m := ArrayMesh.new()
	var kind := Mesh.ARRAY_CUSTOM_R_FLOAT if floats else Mesh.ARRAY_CUSTOM_RGBA8_UNORM
	m.add_surface_from_arrays(
		Mesh.PRIMITIVE_TRIANGLES, a, [], {}, kind << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT if a[Mesh.ARRAY_CUSTOM0] != null else 0
	)
	return m


var shapes := {}  # name of a thing -> its levels, shared by all houses
var gate := Mutex.new()


func thing(n: String, many := 2) -> Array:  # any thread may ask
	gate.lock()
	if not shapes.has(n):
		shapes[n] = range(many).map(func(l: int) -> ArrayMesh: return cloth_mesh(n, l) if pieces[n].has("shapes") else piece_mesh(n, l))
	var out: Array = shapes[n]
	gate.unlock()
	return out


func piece_mesh(n: String, l: int, groups := [OUT, IN, PANES]) -> ArrayMesh:  # a door by itself
	var none := {"settle": 0.0, "luck": 0.0}
	return mesh(join([[n, 0, 0, 0, 0]], l, groups, Bend.new(none), null, null))


func cloth_mesh(n: String, l: int) -> ArrayMesh:  # a curtain: drawn, half and gathered are the same points. The shader goes from one to the next (slide)
	var a := join([[n, 0, 0, 0, 0]], l, [IN], Bend.new({"settle": 0.0, "luck": 0.0}), null, null)
	var flags := Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var normals := []
	for k in 2:
		var p: Array = raw(n, [pieces[n].shapes[k][l]])[0][IN]
		var v: PackedVector3Array = p[0]
		var c: PackedByteArray = p[4]
		var to := PackedFloat32Array()
		to.resize(v.size() * 4)
		for i in v.size():
			to[i * 4] = v[i].x
			to[i * 4 + 1] = v[i].y
			to[i * 4 + 2] = v[i].z
			to[i * 4 + 3] = c[i * 4 + 3] / 255.0
		a[Mesh.ARRAY_CUSTOM1 + k] = to
		flags |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << (Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT if k == 0 else Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
		normals.append(p[1])
	var both := PackedFloat32Array()
	for i in (normals[0] as PackedVector3Array).size():
		for q: PackedVector3Array in normals:
			var o := q[i].octahedron_encode()
			both.append_array([o.x, o.y])
	a[Mesh.ARRAY_CUSTOM3] = both
	flags |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
	m.custom_aabb = m.get_aabb().grow(0.15)
	return m


# ---------- what follows the ground ----------
# The same house on another slope: what stands before it and how deep its foot goes. ground: gives the height of the land at a place of the house, both measured from its floor.
# Returns {"pieces": list, "ends": [place, way] where one steps onto the grass}
func yard(h: Dictionary, ground: Callable) -> Dictionary:
	var list := []
	var ends := []
	var taken: Array[Rect2] = []
	var inside := {}  # half cells with a floor
	var cell_ := func(p: Vector3) -> Vector2i: return Vector2i(floori(p.x / half), floori(p.z / half))
	var floors := []
	for q: Array in h.pieces:
		if q[0].begins_with("floor_") and absf(q[2]) < 0.1:
			floors.append(q)
			for x: float in [-half / 2.0, half / 2.0]:
				for z: float in [-half / 2.0, half / 2.0]:
					var p := place(q) * Vector3(x, 0, z)
					inside[cell_.call(p)] = true
	for q: Array in h.pieces:  # the foot goes on down until it is in the ground
		if q[0].begins_with("foot_") or q[0] == "corner_foot":
			var t := place(q)
			var row := 1
			while row < 5 and q[2] < -1.0 and ground.call(t * Vector3(0, 0, 0.3)) < q[2] - (foot - 0.15) - foot * (row - 1):
				var o: Vector3 = t * (Vector3(0.18, -foot, 0.18) * row if q[0] == "corner_foot" else Vector3(0, -foot, 0.18) * row)
				list.append([q[0], o.x, o.y, o.z, q[4]])
				row += 1
	var gates := []  # middle of the opening, on the line of the wall, and its turn
	for q: Array in h.doors:
		if q[0].begins_with("door_") and q[0] != "door_in":
			var t := place(q)
			gates.append([t * Vector3((-0.5 if q[0].ends_with("_l") else 0.5) * measure.leaf[0], 0, -0.15), int(q[4])])
	for q: Array in h.pieces:
		if pieces[q[0]].has("gate"):
			gates.append([place(q).origin, int(q[4])])
		if q[0].begins_with("shed_open"):
			gates.append([place(q).origin, int(q[4])])
	for g: Array in gates:
		var t := Transform3D(Basis(Vector3.UP, g[1] * PI / 2.0), g[0])
		var porch: bool = h.pieces.any(func(q: Array) -> bool: return q[0].begins_with("porch") and place(q).origin.distance_to(g[0]) < 0.3)
		if porch:
			taken.append(area(t, -1.9, 1.9, 0.0, PORCH + 0.4))
			for x: float in [-0.42, 0.42]:  # the wall below its floor goes on down
				sink(list, "stoop_foot", t * Transform3D(Basis(), Vector3(x, 0.15, 0.36)), ground, foot)
			g[0] = t * Vector3(0, 0, PORCH)  # the steps begin where it ends
			t.origin = g[0]
		var before := t * Vector3(0, 0, 1.0)
		if inside.has(cell_.call(before)):
			continue  # it leads into another part of the house
		var y: float = g[0].y
		var put := func(n: String, o: Vector3, turn := 0.0) -> void:
			var p := t * o
			list.append([n, snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001), g[1] + turn])
		var level := func(o: Vector3) -> float: return ground.call(t * o)
		if porch:  # straight ahead if a few steps are enough. If not, a terrace before it, and from there along the house
			var n := 1
			while n < 4 and level.call(Vector3(0, 0, STEPS.z * n + 0.4)) < STEPS.y * n - 0.10:
				n += 1
			if level.call(Vector3(0, 0, STEPS.z * n + 0.4)) > STEPS.y * n - 0.35:
				for i in n:
					put.call("steps_narrow", STEPS * i)
					if i > 0:
						sink(list, "stoop_foot", t * Transform3D(Basis(), STEPS * i + Vector3(0, 0, 0.3)), ground, foot)
				ends.append([t * Vector3(0, 0, STEPS.z * n + 0.45), t.basis.z])
				taken.append(area(t, -half, half, 0.0, STEPS.z * n + 0.4))
				continue
		if not porch and level.call(Vector3(0, 0, 2.0)) > -0.80 or y > 1.0:
			put.call("steps_narrow", Vector3())
			ends.append([t * Vector3(0, 0, 2.2), t.basis.z])
			taken.append(area(t, -half, half, 0.0, 2.1))
			continue
		# downhill: a small terrace, and from there down along the house, to the side where the ground is nearer
		put.call("stoop", Vector3())
		sink(list, "stoop_foot", t, ground, foot)
		var best := []
		var far: float = measure.flight
		for s: float in [1.0, -1.0]:
			var n := 1
			while n < 5 and level.call(Vector3(s * (half + far * n), 0, 0.95)) < -foot * n + 0.05:
				n += 1
			var free := true
			for i in n * 4 + 3:
				for z: float in [0.45, 1.5]:
					free = free and not inside.has(cell_.call(t * Vector3(s * (half + 0.2 + 0.5 * i), 0, z)))
			var way := area(t, minf(s * half, s * (half + far * n)), maxf(s * half, s * (half + far * n)), 0.2, 1.7)
			free = free and not taken.any(func(r: Rect2) -> bool: return r.intersects(way))
			if best.is_empty() or (free and not best[2]) or free == best[2] and n < best[1]:
				best = [s, n, free, way]
		var side: float = best[0]
		for i: int in best[1]:
			put.call("flight" if side > 0.0 else "flight_l", Vector3(side * (half + far * i), -foot * i, 0))
		put.call("parapet_2", Vector3(0, 0, 0.08 + measure.terrace))
		put.call("parapet", Vector3(-side * (half - 0.10), 0, 0.86), 1.0)
		var foot := Vector3(side * (half + 0.4 + far * best[1]), 0, 0.95)
		ends.append([t * foot, t.basis.x * side])
		taken.append(area(t, -half - 0.1, half + 0.1, 0.0, 1.7))
		taken.append(best[3])
	for q: Array in h.yard:
		var t := place(q)
		if q[0] == "lantern":
			list.append(q)
			continue
		var r: Array = pieces[q[0]].get("foot", [-0.8, 0.8, 0.0, 0.5])
		var mine := area(t, r[0], r[1], r[2], r[3])
		if taken.any(func(o: Rect2) -> bool: return o.intersects(mine)):
			continue
		var y: float = ground.call(t * Vector3(0, 0, 0.3))
		list.append([q[0], q[1], minf(y, -0.05), q[3], q[4]])
	return {"pieces": list, "ends": ends, "floors": floors}


func sink(list: Array, n: String, t: Transform3D, ground: Callable, row: float) -> void:  # more of the same below, until it stands in the ground
	var low := 0.0
	for o: Vector3 in [Vector3(-half, 0, 1.6), Vector3(half, 0, 1.6), Vector3(0, 0, 0.8)]:
		low = minf(low, ground.call(t * o))
	var y := -row
	while y > low and y > -7.0:
		list.append([n, t.origin.x, t.origin.y + y, t.origin.z, roundi(t.basis.get_euler().y / (PI / 2.0))])
		y -= row


static func area(t: Transform3D, x0: float, x1: float, z0: float, z1: float) -> Rect2:
	var a := t * Vector3(x0, 0, z0)
	var b := t * Vector3(x1, 0, z1)
	return Rect2(minf(a.x, b.x), minf(a.z, b.z), absf(a.x - b.x), absf(a.z - b.z))


func build_yard(list: Array) -> Dictionary:
	var bend := Bend.new({"settle": 0.0, "luck": 0.0})
	var out := {"shell": [], "solid": [], "lamps": [], "flames": []}
	out.shade = join(list, 1, [OUT, IN, PANES], bend, null, null, {}, true)
	for l in LEVELS:
		var parts_: Array = sections(list, true) if l < 2 else [list]
		out.shell.append(parts_.map(func(w: Array) -> Array: return join(w, l, [OUT, IN, PANES], bend, null, null, {}, true)))
	for q: Array in list:
		var t := place(q)
		add_solid(out.solid, q, t, bend)
		for f: Array in pieces[q[0]].get("flames", []):
			out.flames.append([bend.at(t * Vector3(f[0], f[1], f[2])), f[4] if f.size() > 4 else 0.0])
		if pieces[q[0]].has("lamp"):
			var f: Array = pieces[q[0]].lamp
			out.lamps.append(bend.at(t * Vector3(f[0], f[1], f[2])))
	return out
