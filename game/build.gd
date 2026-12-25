extends SceneTree

# One time after the makers have run: turns ground.bin, isle.bin and range.bin of data/NAME/ into meshes with coarser levels.
var at := ""


func _init() -> void:
	var which := OS.get_cmdline_user_args()
	for land in which if not which.is_empty() else PackedStringArray(["highland", "red"]):
		at = "res://data/%s/" % land
		ground()
		if land == "red":
			stone("isle")
			stone("range")
			buildings()
			flora()
	quit()


# land/mesh.py says how far each level is off
func ground() -> void:
	var t := Time.get_ticks_msec()
	var f := FileAccess.open(at + "ground.bin", FileAccess.READ)
	var list: Array[ArrayMesh] = []
	var spaces := PackedInt32Array()
	for k in 2:
		var n := f.get_32()
		var points := (n + 1) * (n + 1) + 4 * n
		for i in f.get_32():
			spaces.append(f.get_32())
			var full := f.get_buffer(f.get_32() * 4).to_int32_array()
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = f.get_buffer(points * 12).to_vector3_array()
			a[Mesh.ARRAY_NORMAL] = f.get_buffer(points * 12).to_vector3_array()
			a[Mesh.ARRAY_INDEX] = full
			var levels := {}
			for l in f.get_32():
				var off := f.get_float()
				levels[off] = f.get_buffer(f.get_32() * 4).to_int32_array()
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], levels)
			list.append(m)
	var res := Resource.new()
	res.set_meta("pieces", list)
	res.set_meta("spaces", spaces)
	ResourceSaver.save(res, at + "ground.res", ResourceSaver.FLAG_COMPRESS)
	print("ground: %d pieces, %.1f s" % [list.size(), (Time.get_ticks_msec() - t) / 1000.0])


# The sculpted rock. The engine makes the coarser levels; the edges of the pieces stay as they are, so that no gaps open.
# What one walks on is one of these levels, at most a hand's breadth off.
func stone(what: String) -> void:
	var t := Time.get_ticks_msec()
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
	var work := WorkerThreadPool.add_group_task(func(i: int) -> void: piece(jobs[i]), jobs.size())
	WorkerThreadPool.wait_for_group_task_completion(work)
	var res := Resource.new()
	res.set_meta("names", jobs.map(func(j: Dictionary) -> String: return j.name))
	res.set_meta("pieces", jobs.map(func(j: Dictionary) -> ArrayMesh: return j.mesh))
	res.set_meta("solid", jobs.map(func(j: Dictionary) -> PackedVector3Array: return j.solid))
	ResourceSaver.save(res, at + "%s.res" % what, ResourceSaver.FLAG_COMPRESS)
	var all := 0
	for j: Dictionary in jobs:
		all += j.solid.size() / 3
	print("%s: %d pieces, solid %d triangles, %.1f s" % [what, jobs.size(), all, (Time.get_ticks_msec() - t) / 1000.0])


func piece(job: Dictionary) -> void:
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
	var m := ImporterMesh.new()
	m.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	m.generate_lods(40, 60, [])
	job.mesh = m.get_mesh()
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
