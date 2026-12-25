extends SceneTree


# One time after the makers have run: turns data/ground.bin into meshes with coarser levels (make/mesh.py says how far each level is off).
func _init() -> void:
	var t := Time.get_ticks_msec()
	var f := FileAccess.open("res://data/ground.bin", FileAccess.READ)
	var jobs := []
	for k in 2:
		var n := f.get_32()
		var many := f.get_32()
		var full := f.get_buffer(f.get_32() * 4).to_int32_array()
		var points := (n + 1) * (n + 1) + 4 * n
		for i in many:
			var job := [f.get_buffer(points * 12), f.get_buffer(points * 12), full, {}]
			for l in f.get_32():
				var off := f.get_float()
				job[3][off] = f.get_buffer(f.get_32() * 4).to_int32_array()
			jobs.append(job)
	var out := []
	out.resize(jobs.size())
	var one := func(i: int) -> void:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = (jobs[i][0] as PackedByteArray).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = (jobs[i][1] as PackedByteArray).to_vector3_array()
		a[Mesh.ARRAY_INDEX] = jobs[i][2]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], jobs[i][3])
		out[i] = m
	for i in jobs.size():
		one.call(i)
	var res := Resource.new()
	var list: Array[ArrayMesh] = []
	for m: ArrayMesh in out:
		list.append(m)
	res.set_meta("pieces", list)
	ResourceSaver.save(res, "res://data/ground.res", ResourceSaver.FLAG_COMPRESS)
	print("ground: %d pieces, %.1f s" % [list.size(), (Time.get_ticks_msec() - t) / 1000.0])
	quit()
