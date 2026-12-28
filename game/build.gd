extends SceneTree

# One time after the makers have run: turns ground.bin and the other shapes of data/NAME/ into meshes with coarser levels.
var at := ""


func _init() -> void:
	var which := OS.get_cmdline_user_args()
	for land in which if not which.is_empty() else PackedStringArray(["highland", "red", "dune"]):
		at = "res://data/%s/" % land
		ground()
		if land == "highland":
			stone("range")
		elif land == "dune":
			stone("rocks")
			shapes("houses")
			shapes("plants")
		else:
			stone("isle")
			buildings()
			flora()
	quit()


# land/mesh.py says how far each level is off. 12 bytes a point instead of 20, there are twenty million of them on the card: shaders/ground.gdshader works out by itself
# which way the land leans; the sand of the desert needs it from here (its shadows do), so there place and direction are packed, true to 2 mm; the curtains hide that
func ground() -> void:
	var t := Time.get_ticks_msec()
	var sand := at.contains("dune")
	var f := FileAccess.open(at + "ground.bin", FileAccess.READ)
	var list: Array[ArrayMesh] = []
	while f.get_position() < f.get_length():
		var n := f.get_32()
		var points := (n + 1) * (n + 1) + 4 * n
		for i in f.get_32():
			var full := f.get_buffer(f.get_32() * 4).to_int32_array()
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = f.get_buffer(points * 12).to_vector3_array()
			var normals := f.get_buffer(points * 12).to_vector3_array()
			if sand:
				a[Mesh.ARRAY_NORMAL] = normals
			a[Mesh.ARRAY_INDEX] = full
			var levels := {}
			for l in f.get_32():
				var off := f.get_float()
				levels[off] = f.get_buffer(f.get_32() * 4).to_int32_array()
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], levels, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES if sand else 0)
			list.append(m)
	var res := Resource.new()
	res.set_meta("pieces", list)
	ResourceSaver.save(res, at + "ground.res", ResourceSaver.FLAG_COMPRESS)
	var where := Resource.new()  # so that a land nobody sees yet need not be read (lands.gd)
	where.set_meta("boxes", list.map(func(m: ArrayMesh) -> AABB: return m.get_aabb()))
	ResourceSaver.save(where, at + "ground_where.res", ResourceSaver.FLAG_COMPRESS)
	print("ground: %d pieces, %.1f s" % [list.size(), (Time.get_ticks_msec() - t) / 1000.0])


# The sculpted rock. The engine makes the coarser levels; the edges of the pieces stay as they are, so that no gaps open.
# What one walks on is one of these levels, at most a hand's breadth off.
func stone(what: String) -> void:
	var t := Time.get_ticks_msec()
	var jobs := jobs_of(what)
	var work := WorkerThreadPool.add_group_task(func(i: int) -> void: piece(jobs[i]), jobs.size())
	WorkerThreadPool.wait_for_group_task_completion(work)
	var res := Resource.new()
	res.set_meta("names", jobs.map(func(j: Dictionary) -> String: return j.name))
	res.set_meta("pieces", jobs.map(func(j: Dictionary) -> ArrayMesh: return j.mesh))
	var firm := res if what == "rocks" else Resource.new()  # the great rocks are read again whenever somebody comes back to them (lands.gd), but made solid only once
	firm.set_meta("solid", jobs.map(func(j: Dictionary) -> PackedVector3Array: return j.solid))
	ResourceSaver.save(res, at + "%s.res" % what, ResourceSaver.FLAG_COMPRESS)
	if firm != res:
		firm.set_meta("names", res.get_meta("names"))
		firm.set_meta("boxes", jobs.map(func(j: Dictionary) -> AABB: return j.mesh.get_aabb()))
		ResourceSaver.save(firm, at + "%s_solid.res" % what, ResourceSaver.FLAG_COMPRESS)
	var all := 0
	for j: Dictionary in jobs:
		all += j.solid.size() / 3
	print("%s: %d pieces, solid %d triangles, %.1f s" % [what, jobs.size(), all, (Time.get_ticks_msec() - t) / 1000.0])


# Houses and plants of the desert (land/dune): each level a mesh of its own, so that the shaders can melt one into the next.
# Those of the houses are cut here out of what the engine makes; the plants bring theirs along, as name_0, name_1, name_2.
const SHARES := [1.0, 0.22, 0.05]


func shapes(what: String) -> void:
	var t := Time.get_ticks_msec()
	var jobs := jobs_of(what)
	var ready := what == "plants"
	var work := WorkerThreadPool.add_group_task(
		func(i: int) -> void:
			if ready:
				var m := ArrayMesh.new()
				m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays(jobs[i]))
				jobs[i].mesh = m
			else:
				piece(jobs[i])
				jobs[i].levels = SHARES.map(func(share: float) -> ArrayMesh: return level(jobs[i].made, share)),
		jobs.size()
	)
	WorkerThreadPool.wait_for_group_task_completion(work)
	var all := {}
	for j: Dictionary in jobs:
		if ready:
			var n: String = j.name.left(-2)
			if not all.has(n):
				all[n] = {"levels": []}
			all[n].levels.append(j.mesh)
		else:
			all[j.name] = {"levels": j.levels, "solid": j.solid}
			print("   ", j.name, " ", j.levels.map(func(m: ArrayMesh) -> int: return m.surface_get_array_index_len(0) / 3), " ", j.off)
	var res := Resource.new()
	res.set_meta("pieces", all)
	ResourceSaver.save(res, at + "%s.res" % what, ResourceSaver.FLAG_COMPRESS)
	print("%s: %d pieces, %.1f s" % [what, all.size(), (Time.get_ticks_msec() - t) / 1000.0])


func level(m: ImporterMesh, share: float) -> ArrayMesh:  # the level that has about this share of the triangles, with only the points it needs
	var a := m.get_surface_arrays(0)
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var want := index.size() * share
	for l in m.get_surface_lod_count(0) if share < 1.0 else 0:
		var other := m.get_surface_lod_indices(0, l)
		if absf(other.size() - want) < absf(index.size() - want):
			index = other
	var to := {}
	var from := PackedInt32Array()
	var out := PackedInt32Array()
	for i in index:
		if not to.has(i):
			to[i] = from.size()
			from.append(i)
		out.append(to[i])
	var b := []
	b.resize(Mesh.ARRAY_MAX)
	for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV]:
		b[k] = a[k].duplicate()
		b[k].resize(from.size())
		for i in from.size():
			b[k][i] = a[k][from[i]]
	b[Mesh.ARRAY_INDEX] = out
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
	return made


func jobs_of(what: String) -> Array:
	var f := FileAccess.open(at + "%s.bin" % what, FileAccess.READ)
	var jobs := []
	for i in f.get_32():
		var job := {"name": f.get_buffer(8).get_string_from_ascii()}
		var n := f.get_32()
		var m := f.get_32()
		job.points = f.get_buffer(n * 12)
		job.normals = f.get_buffer(n * 12)
		job.light = f.get_buffer(n * 4)
		job.bed = f.get_buffer(n * 8)
		job.faces = f.get_buffer(m * 12)
		jobs.append(job)
	return jobs


func arrays(job: Dictionary) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = (job.points as PackedByteArray).to_vector3_array()
	a[Mesh.ARRAY_NORMAL] = (job.normals as PackedByteArray).to_vector3_array()
	var c := PackedColorArray()
	var b: PackedByteArray = job.light
	c.resize(b.size() / 4)
	for i in c.size():
		c[i] = Color8(b[i * 4], b[i * 4 + 1], b[i * 4 + 2], b[i * 4 + 3])
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = (job.bed as PackedByteArray).to_vector2_array()
	a[Mesh.ARRAY_INDEX] = (job.faces as PackedByteArray).to_int32_array()
	return a


func piece(job: Dictionary) -> void:
	var a := arrays(job)
	var m := ImporterMesh.new()
	m.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	m.generate_lods(40, 60, [])
	job.mesh = m.get_mesh()
	job.made = m
	var faces := PackedVector3Array()
	job.off = range(m.get_surface_lod_count(0)).map(
		func(l: int) -> String: return "%.2f:%d" % [m.get_surface_lod_size(0, l), m.get_surface_lod_indices(0, l).size() / 3]
	)
	if not job.name.begins_with("root"):
		var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		if m.get_surface_lod_count(0):  # the first coarser level: half the triangles
			index = m.get_surface_lod_indices(0, 0)
		# the levels may use points of their own
		var v: PackedVector3Array = m.get_surface_arrays(0)[Mesh.ARRAY_VERTEX]
		var low: float = 60.0 if job.name.begins_with("rang") else INF  # nobody comes up there
		for i in range(0, index.size(), 3):
			if minf(v[index[i]].y, v[index[i + 1]].y) < low:
				faces.append(v[index[i]])
				faces.append(v[index[i + 1]])
				faces.append(v[index[i + 2]])
	job.solid = faces


# The pieces of the villages and ruins: four levels each, and the closed bodies one bumps into.
func buildings() -> void:
	var t := Time.get_ticks_msec()
	var all := {}
	for file in DirAccess.get_files_at("res://assets/wrath"):
		if not file.ends_with(".glb"):
			continue
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		doc.append_from_file(ProjectSettings.globalize_path("res://assets/wrath/" + file), st)
		var levels := {}
		var solid := []
		for n: GLTFNode in st.get_nodes():
			if n.mesh < 0:
				continue
			var m: ArrayMesh = (st.get_meshes()[n.mesh].mesh as ImporterMesh).get_mesh()
			var kind := n.original_name.get_slice("_", n.original_name.count("_"))
			if kind.begins_with("solid"):
				solid.append((m.create_convex_shape(true, false) as ConvexPolygonShape3D).points)
			else:
				for i in m.get_surface_count():
					m.surface_set_material(i, null)
				levels[int(kind.trim_prefix("L"))] = m
		all[file.get_basename()] = {"levels": levels, "solid": solid}
	var res := Resource.new()
	res.set_meta("pieces", all)
	ResourceSaver.save(res, at + "buildings.res", ResourceSaver.FLAG_COMPRESS)
	print("buildings: %d pieces, %.1f s" % [all.size(), (Time.get_ticks_msec() - t) / 1000.0])


# Trees and plants of the red island: per piece its levels, each with one mesh for every material; trees also the body one bumps into.
func flora() -> void:
	var t := Time.get_ticks_msec()
	var all := {}
	for file in DirAccess.get_files_at("res://assets/flora"):
		if not file.ends_with(".glb"):
			continue
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		doc.append_from_file(ProjectSettings.globalize_path("res://assets/flora/" + file), st)
		var levels := {}
		var solid := PackedVector3Array()
		for n: GLTFNode in st.get_nodes():
			if n.mesh < 0:
				continue
			var m: ArrayMesh = (st.get_meshes()[n.mesh].mesh as ImporterMesh).get_mesh()
			if not n.original_name.begins_with("lod"):
				solid = m.get_faces()
				continue
			var names := []
			for i in m.get_surface_count():
				names.append(m.surface_get_material(i).resource_name)
				m.surface_set_material(i, null)
			levels[int(n.original_name.trim_prefix("lod"))] = {"mesh": m, "looks": names}
		all[file.get_basename().trim_prefix("wrath_")] = {"levels": levels, "solid": solid}
	var res := Resource.new()
	res.set_meta("pieces", all)
	ResourceSaver.save(res, at + "flora.res", ResourceSaver.FLAG_COMPRESS)
	print("flora: %d pieces, %.1f s" % [all.size(), (Time.get_ticks_msec() - t) / 1000.0])
