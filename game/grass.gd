extends Node3D
# The meadow. Every frame the graphics card sows the blades that are in view (shaders/sow.glsl) into four sets, near ones with many joints, far ones with few, and then draws exactly those.
# most blades of each set
const JOINTS := [[0.0, 0.22, 0.45, 0.68, 0.87, 1.0], [0.0, 0.38, 0.75, 1.0], [0.0, 0.55, 1.0], [0.0, 1.0]]
# How many blades of each kind there is room for, at least twice as many as any view has shown (main.gd, --measure 1). It costs: the engine holds each four times, 256 bytes together
const ROOM := [40000, 80000, 130000, 300000]
var room: Array = []
var camera: Camera3D
var player := Vector2(1e6, 1e6)
var rd: RenderingDevice
var material: ShaderMaterial
var pipes: Array[RID] = []
var shaders: Array[RID] = []
var sets: Array[RID] = []
var look_buffer: RID
var tiles: RID
var go: RID
var counts := []
var owned: Array[RID] = []
var multi: Array[RID] = []
var shown: Array[RID] = []
var meshes := []
var dense := Vector3(900, 4.2, 1.55)
var ends := Vector2(120, 168)
var ready_ := false
var stones: Array[Vector4] = []
var tufts: Array[Vector4] = []  # clumps of long grass near the player, 24 at most: x, z, how tall, radius (craft/pick.gd)
var map: Dictionary
var sun: Vector3
var tall := 1.0
var joints := [4.5, 13.0, 34.0]
var pond: Dictionary
var sway := 1.0
var arc := 90.0


func setup(m: ShaderMaterial, place: Dictionary, noise: Texture2D, sheets: Array) -> void:  # sheets: main.sheets, the maps of the land outside and of the island
	material = m
	map = place.fine
	pond = place.pond
	sun = Vector3(place.sun[0], place.sun[1], place.sun[2])
	rd = RenderingServer.get_rendering_device()
	for k in 4:
		var j: Array = JOINTS[k]
		var v := PackedVector3Array()
		var ix := PackedInt32Array()
		var n := j.size() - 1
		for i in n:
			v.append(Vector3(-1, j[i], 0))
			v.append(Vector3(1, j[i], 0))
		v.append(Vector3(0, 1, 0))
		for i in n - 1:
			var a := i * 2
			ix.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
		ix.append_array([2 * n - 2, 2 * n - 1, 2 * n])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_INDEX] = ix
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		meshes.append(mesh)
	inputs = sheets.map(func(d: Dictionary) -> Array: return [d.fine_height, d.fine_grows, d.fine_more, d.fine_light, noise, d.fine_sun])
	RenderingServer.call_on_render_thread(prepare)
	plant(1.0)
	RenderingServer.frame_pre_draw.connect(sow)


var inputs := []  # the maps of the land outside and of the island


func plant(part: float) -> void:  # room for the blades; part: how much of ROOM
	var wants := ROOM.map(func(n: int) -> int: return int(n * part))
	if wants == room:
		return
	room = wants
	ready_ = false
	uproot()
	for k in 4:
		var mm := RenderingServer.multimesh_create()
		RenderingServer.multimesh_allocate_data(mm, room[k], RenderingServer.MULTIMESH_TRANSFORM_3D, false, true, true)
		RenderingServer.multimesh_set_mesh(mm, meshes[k].get_rid())
		RenderingServer.multimesh_set_custom_aabb(mm, AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5))
		multi.append(mm)
		var i := RenderingServer.instance_create2(mm, get_world_3d().scenario)
		RenderingServer.instance_geometry_set_material_override(i, material.get_rid())
		RenderingServer.instance_geometry_set_cast_shadows_setting(i, RenderingServer.SHADOW_CASTING_SETTING_OFF)
		RenderingServer.instance_set_custom_aabb(i, AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5))
		shown.append(i)
		RenderingServer.instance_set_visible(i, visible)
	RenderingServer.call_on_render_thread(join)


func uproot() -> void:
	for i in shown:
		RenderingServer.free_rid(i)
	for m in multi:
		RenderingServer.free_rid(m)  # the set of inputs goes with its buffers
	shown.clear()
	multi.clear()


var side := 0  # 0: sows the land outside, 1: the island


func enter(to: int, fine: Dictionary) -> void:  # 0 outside, 1 on the island, 2 in the desert, where no grass is sown
	visible = to < 2
	for i in shown:
		RenderingServer.instance_set_visible(i, visible)
	if not visible:
		return
	side = to
	map = fine
	changed()


func prepare() -> void:  # on the render thread
	for part: String in ["#define FIND\n", ""]:  # the first program finds the tiles in view, the second sows them
		var src := RDShaderSource.new()
		src.source_compute = "#version 450\n" + part + FileAccess.get_file_as_string("res://shaders/sow.glsl")
		var code := rd.shader_compile_spirv_from_source(src)
		if code.compile_error_compute != "":
			push_error("sow.glsl: " + code.compile_error_compute)
			return
		shaders.append(rd.shader_create_from_spirv(code))
		pipes.append(rd.compute_pipeline_create(shaders[-1]))
	var clamped := RDSamplerState.new()
	clamped.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	clamped.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	clamped.mip_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	var cs := rd.sampler_create(clamped)
	clamped.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	clamped.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	var rs := rd.sampler_create(clamped)
	look_buffer = rd.uniform_buffer_create(96 + 512 + 128 + 384)
	tiles = rd.storage_buffer_create(60000 * 16)
	go = rd.storage_buffer_create(16, PackedByteArray(), RenderingDevice.STORAGE_BUFFER_USAGE_DISPATCH_INDIRECT)
	owned = [cs, rs, look_buffer, tiles, go]


func join() -> void:  # on the render thread: the two programs, the maps, and the room for the blades
	if pipes.size() < 2:
		return
	var u: Array[RDUniform] = []
	var one := func(b: int, type: int, ids: Array, into: Array[RDUniform] = u) -> void:
		var x := RDUniform.new()
		x.binding = b
		x.uniform_type = type
		for id: RID in ids:
			x.add_id(id)
		into.append(x)
	for i in 4:
		one.call(5 + i, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, [RenderingServer.multimesh_get_buffer_rd_rid(multi[i])])
		one.call(9 + i, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, [RenderingServer.multimesh_get_command_buffer_rd_rid(multi[i])])
	one.call(13, RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER, [look_buffer])
	one.call(14, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, [tiles])
	one.call(15, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, [go])
	sets.clear()
	for textures: Array in inputs:  # everything but the maps is the same for both
		var v: Array[RDUniform] = u.duplicate()
		for i in 6:
			var sheet := RenderingServer.texture_get_rd_texture((textures[i] as Texture2D).get_rid())
			one.call(16 if i == 5 else i, RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, [owned[1] if i == 4 else owned[0], sheet], v)
		sets.append(
			rd.uniform_set_create(
				v.filter(func(x: RDUniform) -> bool: return x.binding == 0 or x.binding >= 9 and x.binding < 16), shaders[0], 0
			)
		)
		sets.append(rd.uniform_set_create(v.filter(func(x: RDUniform) -> bool: return x.binding != 15), shaders[1], 0))
	ready_ = sets.all(func(x: RID) -> bool: return x.is_valid())
	tell()


var hills := 1.0  # 1: blades behind a hill are not sown. 0 only to compare
var combed := Vector3.ZERO  # x, z of a place from which the blades lean away, and how strongly


func tell() -> void:  # hands over everything that does not change from picture to picture
	var f := (
		PackedFloat32Array(
			[
				map.x,
				map.z,
				map.s,
				map.nx,
				sun.x,
				sun.y,
				sun.z,
				pond.level,
				dense.x,
				dense.y,
				dense.z,
				0.0014,
				ends.x,
				ends.y,
				tall,
				sway,
				joints[0],
				joints[1],
				joints[2],
				map.nz
			]
		)
		. to_byte_array()
	)
	f.append_array(PackedInt32Array(room).to_byte_array())
	var k := PackedFloat32Array()
	k.resize(128)
	for i in mini(stones.size(), 32):
		for c in 4:
			k[i * 4 + c] = stones[i][c]
	f.append_array(k.to_byte_array())
	var r := PackedFloat32Array()
	r.resize(32)
	for l in rings.size():
		r[l * 4] = rings[l].x
		r[l * 4 + 1] = rings[l].y
	r[2] = pond.x
	r[3] = pond.z
	r[6] = pond.rx * 1.3
	r[7] = pond.rz * 1.3
	r[28] = combed.x
	r[29] = combed.y
	r[30] = combed.z
	f.append_array(r.to_byte_array())
	var c := PackedFloat32Array()
	c.resize(96)
	for i in mini(tufts.size(), 24):
		for j in 4:
			c[i * 4 + j] = tufts[i][j]
	f.append_array(c.to_byte_array())
	if look_buffer.is_valid():
		rd.buffer_update(look_buffer, 0, f.size(), f)


func changed() -> void:
	if ready_:
		RenderingServer.call_on_render_thread(tell)


var rings: Array[Vector2] = []  # from, to of each level: every next one has a quarter of the places


func rings_() -> void:
	rings.clear()
	var from := 0.0
	for l in 8:
		var to := maxf(from, minf(pow(maxf(1.3 * dense.x / (900.0 / pow(4.0, l + 1)) - 1.0, 0.0), 1.0 / dense.z) * dense.y, ends.y))
		rings.append(Vector2(from, to))
		from = to


func quality(q: Dictionary) -> void:  # quality.gd: how many blades, how far, with how many joints
	dense = Vector3(q.dense[0], q.dense[1], q.dense[2])
	ends = Vector2(q.ends[0], q.ends[1])
	joints = q.joints
	material.set_shader_parameter("bold", q.bold)
	rings_()
	plant(q.room)
	if ready_:
		RenderingServer.call_on_render_thread(tell)


func sow() -> void:  # just before a picture is drawn, when the camera stands where it will stand
	if camera == null or not is_visible_in_tree():
		return
	# no blade gets thinner than one pixel
	var v := camera.get_viewport()
	material.set_shader_parameter(
		"pixel", 2.16 * tan(deg_to_rad(camera.fov) * 0.5) / maxf(v.get_visible_rect().size.y * v.scaling_3d_scale, 100.0)
	)
	var eye := camera.global_position
	var fr := camera.get_frustum()
	var w := wind
	var base := PackedFloat32Array()
	# left, right, top, bottom; they look outwards
	for i in [2, 4, 3, 5]:
		var n: Vector3 = fr[i].normal
		base.append_array([n.x, n.y, n.z, 0])
	base.append_array([eye.x, eye.y, eye.z, 0, w.x, w.y, w.z, w.w])
	var jobs := []
	for l in rings.size():
		if rings[l].y <= rings[l].x:
			continue
		var box := reach(eye, rings[l].y)
		var tile := 8.0 * pow(2.0, l) / 30.0
		var a := Vector2i((box.position / tile).floor()) - Vector2i.ONE
		jobs.append([a, l, Vector2i((box.end / tile).ceil()) + Vector2i.ONE - a])
	RenderingServer.call_on_render_thread(dispatch.bind(base, jobs, player, arc, side * 2))


var wind := Vector4(1, 0, 1, 0)


# the part of the ground that can be in view within r metres: a wedge as wide as the widest ray on the edge of the picture
func reach(eye: Vector3, r: float) -> Rect2:
	var e := Vector2(eye.x, eye.z)
	var all := Rect2(e - Vector2.ONE * r, Vector2.ONE * 2 * r).grow(1.5)
	var b := camera.global_basis
	var ahead := Vector2(-b.z.x, -b.z.z).normalized()
	var ty := tan(deg_to_rad(camera.fov) * 0.5)
	var size := camera.get_viewport().get_visible_rect().size
	var tx := ty * size.x / size.y
	var wide := 0.0
	for k: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(1, 0), Vector2(0, 1), Vector2(0, -1)]:
		# looks at the own feet
		var d := b * Vector3(k.x * tx, k.y * ty, -1)
		var f := Vector2(d.x, d.z)
		if f.dot(ahead) < 0.08 * d.length():
			return all
		wide = maxf(wide, absf(ahead.angle_to(f)))
	var box := Rect2(e, Vector2.ZERO)
	for i in 25:
		box = box.expand(e + ahead.rotated(lerpf(-wide, wide, i / 24.0) * 1.03) * r * 1.01)
	return box.grow(1.5).intersection(all)


func dispatch(base: PackedFloat32Array, jobs: Array, p: Vector2, turned: float, which: int) -> void:
	if not ready_:
		return
	rd.capture_timestamp("sow a")
	var tell_ := func(list: int, at: Array) -> void:
		var b := base.to_byte_array()
		b.append_array(PackedInt32Array(at).to_byte_array())
		b.append_array(PackedFloat32Array([p.x, p.y, turned, hills]).to_byte_array())
		rd.compute_list_set_push_constant(list, b, b.size())
	var list := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(list, pipes[0])
	rd.compute_list_bind_uniform_set(list, sets[which], 0)
	tell_.call(list, [0, 0, 0, 1])
	rd.compute_list_dispatch(list, 1, 1, 1)
	rd.compute_list_add_barrier(list)
	for j: Array in jobs:
		tell_.call(list, [j[0].x, j[0].y, j[1], 3])
		rd.compute_list_dispatch(list, ceili(j[2].x / 8.0), ceili(j[2].y / 8.0), 1)
	# two lists: only between lists does the engine wait for the number of tiles
	rd.compute_list_end()
	list = rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(list, pipes[1])
	rd.compute_list_bind_uniform_set(list, sets[which + 1], 0)
	tell_.call(list, [0, 0, 0, 0])
	rd.compute_list_dispatch_indirect(list, go, 0)
	rd.compute_list_add_barrier(list)
	tell_.call(list, [0, 0, 0, 2])
	rd.compute_list_dispatch(list, 1, 1, 1)
	rd.compute_list_end()
	rd.capture_timestamp("sow b")


func count() -> Array:
	return multi.map(
		func(m: RID) -> int: return rd.buffer_get_data(RenderingServer.multimesh_get_command_buffer_rd_rid(m), 4, 4).to_int32_array()[0]
	)


func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(sow)
	uproot()
	for r in pipes + shaders + owned:
		if r.is_valid():
			rd.free_rid(r)
