extends SceneTree
# Which triangles of a house can the sun or the moon ever reach? The others always lie behind something, so the shadow is the same without them, and there are many: the hidden sides of boards, and most of the rooms.
# uv run play.py town --reached 1 [--only cottage]: works it out for every plan and writes houses/NAME.lit; a quarter of an hour. After every change of a house; if it was forgotten, the house throws its shadow with all it has, which is only slower
const Kit := preload("kit.gd")
const WAYS := 120  # directions, spread over the sky from the horizon up
const STEP := 0.04  # metres between two rays from there
const BACK := 96  # and from each triangle that none of them has met so many ways back to the sky, from several places on it


static func file(n: String) -> String:
	return "res://town/houses/%s.lit" % n


static func mark(a: Array) -> PackedFloat32Array:  # by this one sees whether a list still belongs to its house. No exact sum: another computer may round otherwise
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var sum := Vector3()
	for p in v:
		sum += p
	sum /= maxi(v.size(), 1)
	return PackedFloat32Array([a[Mesh.ARRAY_INDEX].size(), v.size(), sum.x, sum.y, sum.z])


static func only(n: String, b: Dictionary) -> bool:  # leaves out what is never reached. false: there is no list for this shape
	var f := FileAccess.open_compressed(file(n), FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if not f:
		return false
	for k: String in ["shade", "inside_shade"]:
		for x in mark(b[k]):
			if absf(f.get_float() - x) > 0.002:
				return false
	for k: String in ["shade", "inside_shade"]:
		var ix: PackedInt32Array = b[k][Mesh.ARRAY_INDEX]
		var bits := f.get_buffer((ix.size() / 3 + 7) / 8)
		var r := PackedInt32Array()
		for i in ix.size() / 3:
			if bits[i >> 3] >> (i & 7) & 1:
				r.append(ix[i * 3])
				r.append(ix[i * 3 + 1])
				r.append(ix[i * 3 + 2])
		b[k][Mesh.ARRAY_INDEX] = r
	return true


static func faces(a: Array) -> PackedVector3Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var r := PackedVector3Array()
	for i: int in a[Mesh.ARRAY_INDEX]:
		r.append(v[i])
	return r


static func ways(many: int) -> PackedVector3Array:
	var r := PackedVector3Array()
	for i in many:
		var y := (i + 0.5) / many
		r.append(Vector3(cos(i * 2.399963) * sqrt(1.0 - y * y), y, sin(i * 2.399963) * sqrt(1.0 - y * y)))
	return r


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var wanted := a[a.find("--only") + 1] if "--only" in a else ""
	var kit := Kit.new()
	for j in DirAccess.get_files_at("res://town/houses"):
		if j.ends_with(".json") and (wanted == "" or j == wanted + ".json"):
			work(kit, j.get_basename())
	quit()


func work(kit: Kit, n: String) -> void:
	var t := Time.get_ticks_msec()
	var b := kit.build(JSON.parse_string(FileAccess.get_file_as_string("res://town/houses/%s.json" % n)))
	# the outer shape is also drawn without the rooms, so only it may hide itself
	var out := faces(b.shade)
	var lit_out := reached(out, out.size() / 3)
	var all := faces(b.inside_shade) + out
	var lit_in := reached(all, b.inside_shade[Mesh.ARRAY_INDEX].size() / 3)
	var f := FileAccess.open_compressed(file(n), FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	for k: String in ["shade", "inside_shade"]:
		for x in mark(b[k]):
			f.store_float(x)
	for lit: PackedByteArray in [lit_out, lit_in]:
		var bits := PackedByteArray()
		bits.resize((lit.size() + 7) / 8)
		for i in lit.size():
			bits[i >> 3] |= lit[i] << (i & 7)
		f.store_buffer(bits)
	print(
		(
			"%s: %d of %d triangles outside are reached, %d of %d in the rooms (%d s)"
			% [n, lit_out.count(1), lit_out.size(), lit_in.count(1), lit_in.size(), (Time.get_ticks_msec() - t) / 1000]
		)
	)


func reached(all: PackedVector3Array, many: int) -> PackedByteArray:  # of the first many triangles; every one can stand in the way
	var shape := TriangleMesh.new()
	shape.create_from_faces(all)
	var box := AABB(all[0], Vector3())
	for p in all:
		box = box.expand(p)
	var middle := box.get_center()
	var r := box.size.length() / 2.0
	var from := ways(WAYS)
	var met: Array[PackedByteArray] = []
	met.resize(WAYS)
	var down := func(w: int) -> void:  # as the shadow map sees the house
		var mine := PackedByteArray()
		mine.resize(many)
		var d := from[w]
		var x := d.cross(Vector3.UP if d.y < 0.9 else Vector3.RIGHT).normalized()
		var y := d.cross(x)
		var random := RandomNumberGenerator.new()
		random.seed = w
		var half := Vector2(box.size.dot(x.abs()), box.size.dot(y.abs())) / 2.0
		for i in ceili(half.x * 2.0 / STEP):
			for k in ceili(half.y * 2.0 / STEP):
				var hit := shape.intersect_ray(
					middle + d * (r + 1.0) + x * ((i + random.randf()) * STEP - half.x) + y * ((k + random.randf()) * STEP - half.y), -d
				)
				if not hit.is_empty() and hit.face_index < many:
					mine[hit.face_index] = 1
		met[w] = mine
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(down, WAYS))
	var lit := PackedByteArray()
	lit.resize(many)
	for m in met:
		for i in many:
			lit[i] |= m[i]
	var up := ways(BACK)
	var parts := 256
	var found: Array[PackedInt32Array] = []
	found.resize(parts)
	var back := func(part: int) -> void:
		var mine := PackedInt32Array()
		for i in range(part, many, parts):
			if not lit[i] and seen_from(shape, all[i * 3], all[i * 3 + 1], all[i * 3 + 2], up):
				mine.append(i)
		found[part] = mine
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(back, parts))
	for m in found:
		for i in m:
			lit[i] = 1
	return lit


static func seen_from(shape: TriangleMesh, a: Vector3, b: Vector3, c: Vector3, up: PackedVector3Array) -> bool:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-16:
		return false
	n = n.normalized() * 0.0008
	for w: Vector2 in [Vector2(0.333, 0.333), Vector2(0.04, 0.04), Vector2(0.92, 0.04), Vector2(0.04, 0.92)]:
		var p := a + (b - a) * w.x + (c - a) * w.y
		for d in up:
			if shape.intersect_ray(p + (n if n.dot(d) > 0.0 else -n), d).is_empty():
				return true
	return false
