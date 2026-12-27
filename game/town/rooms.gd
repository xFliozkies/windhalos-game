extends RefCounted
# The rooms of a house, found out from its list of pieces alone: where it is indoors, what stops light, how much sky and fire reaches each place.
# Everything in small cells of 0.6 m. The light goes into small pictures with three sides that house.gdshader reads, so whatever is put into a room is lit rightly at once.
# What comes straight in through a window keeps its direction: a wall across from it is bright, the back of a chair is not.
# Touches nothing but its own arrays: runs beside the game.
static var measure: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://town/measure.json"))  # the sizes of everything, read by ../tools/town as well
static var half: float = measure.cell / 2.0
static var storey: float = measure.storey
static var small: float = measure.light
static var CELL := Vector3(small, small, small)  # walls and floors of the grid lie on the sides of these cells: cell and storey are a multiple of this
const BOUNCE := 0.62  # how much of the light goes on from cell to cell
const FAR := 8.0
var from := Vector3i()  # the first cell, counted from the middle of the house
var size := Vector3i()
var open := PackedByteArray()  # 1: indoors
var stop := PackedByteArray()  # bits: 1, 2, 4: something stands between this cell and the one before it along x, y, z
var glow: Array[Image] = []  # red: sky that walls and floors have given back, green: the same through open doors, blue: the hearth, alpha: candles
var windows: Array[Image] = []  # straight from the windows: towards them, as long as the light is strong; alpha: all of it, whatever its direction
var doors: Array[Image] = []  # the same for the doors, if they stand open


func _init(pieces: Dictionary, list: Array, dark := {}) -> void:  # dark: windows whose shutters are shut (kit.gd, shut_windows)
	var floors: Array[Array] = []  # corner to corner, height
	var low := Vector3(1e6, 0, 1e6)
	var high := Vector3(-1e6, 0, -1e6)
	for q: Array in list:
		var p: Dictionary = pieces[q[0]]
		var t := at(q)
		for f: Array in p.get("walk", {}).get("floor", []) if not p.has("yard") else []:
			var a := t * Vector3(f[0], 0, f[2])
			var b := t * Vector3(f[1], 0, f[3])
			floors.append([Vector2(minf(a.x, b.x), minf(a.z, b.z)), Vector2(maxf(a.x, b.x), maxf(a.z, b.z)), a.y])
			low = low.min(Vector3(minf(a.x, b.x), a.y, minf(a.z, b.z)))
			high = high.max(Vector3(maxf(a.x, b.x), a.y, maxf(a.z, b.z)))
		if p.has("roof"):
			high.y = maxf(high.y, t.origin.y + float(p.roof.high))
		elif p.has("wall"):
			high.y = maxf(high.y, t.origin.y + float(p.wall.high))
	if floors.is_empty():
		return
	var many := roundi(2.0 * half / small)  # cells along a wall
	from = Vector3i((low / CELL).round()) - Vector3i.ONE
	size = Vector3i((high / CELL).ceil()) + Vector3i.ONE - from
	open.resize(size.x * size.y * size.z)
	stop.resize(open.size())
	var lid := PackedFloat32Array()  # how high the room above each column goes
	lid.resize(size.x * size.z)
	var under := PackedByteArray()
	under.resize(lid.size())
	for q: Array in list:
		var p: Dictionary = pieces[q[0]]
		var t := at(q)
		if p.has("roof"):
			for i in many:
				for k in roundi(float(p.roof.deep) / small):
					var d := small * (k + 0.5)
					var c := cell(t * Vector3(small * (i + 0.5) - half, 0.1, d))
					if holds(c):
						var n := c.x + size.x * c.z
						lid[n] = maxf(lid[n], t.origin.y + float(p.roof.high) - float(p.roof.fall) * d)
		elif p.has("wall") and not p.wall.has("gable") and p.wall.high <= storey:  # without a roof a room ends at the top of its walls
			for i in many:
				var c := cell(t * Vector3(small * (i + 0.5) - half, 0.1, -small / 2.0))
				if holds(c) and lid[c.x + size.x * c.z] == 0.0:
					lid[c.x + size.x * c.z] = -t.origin.y - storey
	for f in floors:
		var y := roundi(f[2] / CELL.y) - from.y
		for i in range(roundi(f[0].x / small), roundi(f[1].x / small)):
			for k in range(roundi(f[0].y / small), roundi(f[1].y / small)):
				var c := Vector3i(i, y + from.y, k) - from
				if not holds(c):
					continue
				under[c.x + size.x * c.z] = 1
				stop[index(c)] |= 2
	for i in size.x:
		for k in size.z:
			var n := i + size.x * k
			var top := absf(lid[n]) if lid[n] != 0.0 else storey
			for j in size.y if under[n] else 0:
				var y := (from.y + j + 0.5) * CELL.y
				if y > low.y and y < top + 0.05:
					open[index(Vector3i(i, j, k))] = 1
	for q: Array in list:
		var p: Dictionary = pieces[q[0]]
		if not p.has("wall"):
			continue
		var t := at(q)
		var gap: Array = p.wall.get("gap", [0, 0, 0, 0])
		var side: float = p.wall.get("half", p.wall.high - 0.3 if p.wall.has("gable") else half)  # how far it reaches from its middle
		for i in roundi(2.0 * side / small):
			for j in ceili(float(p.wall.high) / CELL.y - 0.01):
				var x := small * (i + 0.5) - side
				var y := (j + 0.5) * CELL.y
				if x > gap[0] and x < gap[1] and y > gap[2] and y < gap[3]:
					continue
				var a := cell(t * Vector3(x, y, -small / 2.0))
				var b := cell(t * Vector3(x, y, small / 2.0))
				var c := a.max(b)
				if holds(c):
					stop[index(c)] |= 1 if a.x != b.x else 4
	shine(pieces, list, dark)


static func at(q: Array) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(q[4]) * PI / 2.0), Vector3(q[1], q[2], q[3]))


func cell(p: Vector3) -> Vector3i:
	return Vector3i((p / CELL).floor()) - from


func holds(c: Vector3i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.z >= 0 and c.x < size.x and c.y < size.y and c.z < size.z


func index(c: Vector3i) -> int:
	return c.x + size.x * (c.y + size.y * c.z)


func indoors(p: Vector3) -> bool:
	var c := cell(p)
	return holds(c) and open[index(c)] == 1


func daylight(p: Vector3) -> float:  # how much of the day reaches the room round this place, as house.gdshader counts it. Below zero: not in a room
	if glow.is_empty() or not indoors(p):
		return -1.0
	var sum := 0.0
	var many := 0
	var o := cell(p)
	for i in range(-4, 5, 2):
		for j in range(-2, 3, 2):
			for k in range(-4, 5, 2):
				var c := o + Vector3i(i, j, k)
				if holds(c) and open[index(c)] and sees(p, (Vector3(c + from) + Vector3(0.5, 0.5, 0.5)) * CELL):
					sum += windows[c.z].get_pixel(c.x, c.y).a * 0.95 + glow[c.z].get_pixel(c.x, c.y).r * 0.85
					many += 1
	return sum / many if many else -1.0


func sees(a: Vector3, b: Vector3) -> bool:  # nothing of the house stands between
	var n := maxi(ceili(a.distance_to(b) / 0.2), 1)
	var was := cell(a)
	for i in range(1, n + 1):
		var c := cell(a.lerp(b, float(i) / n))
		if c == was:
			continue
		for axis in 3:
			if c[axis] != was[axis]:
				var d := was
				d[axis] = maxi(c[axis], was[axis])
				if holds(d) and stop[index(d)] & (1 << axis):
					return false
		was = c
	return true


func shine(pieces: Dictionary, list: Array, dark: Dictionary) -> void:
	var lamps: Array[Array] = []  # place, which way, area or strength, which part of the color
	for q: Array in list:
		var p: Dictionary = pieces[q[0]]
		var t := at(q)
		if p.has("light"):
			var l: Dictionary = p.light
			var to := t.basis * Vector3(l.to[0], l.to[1], l.to[2])
			var o := t * Vector3(l.at[0], l.at[1], l.at[2])
			var shut: float = dark.get(Vector3i((Vector3(q[1], q[2], q[3]) * 4.0).round()), 0.0)  # a little comes through the gaps
			var deep := 0.4
			while deep < 2.0 and l.get("door", 0) == 0 and not indoors(o + to * deep):
				deep += 0.2  # the window of a dormer lies before the roof: its light begins where the room begins
			if indoors(o + to * deep):
				o += to * (deep - 0.4)
				lamps.append([o + to * 0.26, to, float(l.area) * (1.0 - 0.95 * shut), 1 if l.has("door") else 0])
				if l.has("pane"):  # a small window in the door
					lamps.append([o + to * 0.26 + Vector3(0.0, 0.5, 0.0), to, float(l.pane), 0])
			if q[0].begins_with("door") and indoors(o - to * 0.4):  # between house and shed the light comes from both sides
				lamps.append([o - to * 0.26, -to, 0.0, 1])
		for f: Array in p.get("flames", []).filter(func(e: Array) -> bool: return e[3] > 0.0):
			lamps.append([t * Vector3(f[0], f[1] + 0.06, f[2]), Vector3(), float(f[3]), 2 if f[3] > 0.5 else 3])
	var first := PackedVector4Array()
	first.resize(open.size())
	var straight := [first.duplicate(), first.duplicate()]
	for i in size.x:
		for j in size.y:
			for k in size.z:
				var c := Vector3i(i, j, k)
				if open[index(c)] == 0:
					continue
				var o := (Vector3(c + from) + Vector3(0.5, 0.5, 0.5)) * CELL
				var sum := Vector4()
				var came := [Vector4(), Vector4()]
				for l in lamps:
					var d: Vector3 = o - l[0]
					var r2 := d.length_squared()
					if r2 > FAR * FAR:
						continue
					var e := 0.0
					if l[3] < 2:
						var front: float = d.normalized().dot(l[1])
						if front < 0.03:
							continue
						e = l[2] * front / (PI * r2 + l[2])
					else:
						e = l[2] * 0.42 / (r2 + 0.35)
					if e > 0.002 and sees(l[0], o):
						sum[l[3]] += e
						if l[3] < 2:
							var to := -d.normalized() * e
							came[l[3]] += Vector4(to.x, to.y, to.z, e)
				first[index(c)] = sum
				straight[0][index(c)] = came[0]
				straight[1][index(c)] = came[1]
	var now := first.duplicate()
	var step := [Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)]
	for turn in 7:  # what the walls give back
		var next := first.duplicate()
		for i in size.x:
			for j in size.y:
				for k in size.z:
					var c := Vector3i(i, j, k)
					var n := index(c)
					if open[n] == 0:
						continue
					var sum := Vector4()
					for axis in 3:
						var a: Vector3i = c - step[axis]
						if holds(a) and open[index(a)] and not stop[n] & (1 << axis):
							sum += now[index(a)]
						var b: Vector3i = c + step[axis]
						if holds(b) and open[index(b)] and not stop[index(b)] & (1 << axis):
							sum += now[index(b)]
					next[n] = first[n] + sum * (BOUNCE / 6.0)
		now = next
	for n in open.size():
		now[n].x -= first[n].x
		now[n].y -= first[n].y
	glow = picture(now)
	windows = picture(softer(straight[0]))
	doors = picture(softer(straight[1]))


func softer(now: PackedVector4Array) -> PackedVector4Array:  # each cell takes a little from those it is open to, or one would see the cells on a white wall
	var next := now.duplicate()
	var ways := [1, size.x, size.x * size.y]
	for n in open.size():
		if open[n] == 0:
			continue
		var sum := now[n] * 2.0
		var many := 2.0
		for axis in 3:
			var a: int = n - ways[axis]
			if a >= 0 and open[a] and not stop[n] & (1 << axis):
				sum += now[a]
				many += 1.0
			var b: int = n + ways[axis]
			if b < open.size() and open[b] and not stop[b] & (1 << axis):
				sum += now[b]
				many += 1.0
		next[n] = sum / many
	return next


func picture(now: PackedVector4Array) -> Array[Image]:
	var step := [Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)]
	var known := open.duplicate()
	for turn in 3:  # the cells in the walls take what lies beside them, or the picture would get dark there
		var had := known.duplicate()
		for n in open.size():
			if had[n]:
				continue
			var c := Vector3i(n % size.x, (n / size.x) % size.y, n / (size.x * size.y))
			var sum := Vector4()
			var many := 0
			for axis in 3:
				for s: int in [-1, 1]:
					var a: Vector3i = c + step[axis] * s
					if holds(a) and had[index(a)]:
						sum += now[index(a)]
						many += 1
			if many:
				now[n] = sum / many
				known[n] = 1
	var all: Array[Image] = []
	for k in size.z:
		var part := PackedFloat32Array()
		for j in size.y:
			for i in size.x:
				var v := now[index(Vector3i(i, j, k))]
				part.append_array([v.x, v.y, v.z, v.w])
		var im := Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBAF, part.to_byte_array())
		im.convert(Image.FORMAT_RGBAH)
		all.append(im)
	return all
