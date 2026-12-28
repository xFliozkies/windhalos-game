extends RefCounted
# What lies on the graphics card: meshes and pictures of the nodes, added up by the place where they hang. --memory 1 prints it when the game is ready.
# Screens, shadow maps and what the engine keeps for itself are only in the first line.
var sums := {}  # place -> bytes
var parts := {}  # points, attributes, triangles, pictures -> bytes
var known := {}
var pictures := []
var big := {}  # large surfaces: how many, most points, bytes


func tell(root: Node, many := 45) -> void:
	var rd := RenderingServer.get_rendering_device()
	print(
		(
			"CARD textures %.0f MB, buffers %.0f MB, together %.0f MB"
			% [
				rd.get_memory_usage(RenderingDevice.MEMORY_TEXTURES) / 1e6,
				rd.get_memory_usage(RenderingDevice.MEMORY_BUFFERS) / 1e6,
				rd.get_memory_usage(RenderingDevice.MEMORY_TOTAL) / 1e6
			]
		)
	)
	walk(root, "")
	for k: String in parts:
		print("CARD %7.1f MB  %s" % [parts[k] / 1e6, k])
	var order := sums.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return sums[a] > sums[b])
	for k: String in order.slice(0, many):
		print("CARD %7.1f MB  %s" % [sums[k] / 1e6, k])
	for k: String in big:
		print("CARD %s: %d, at most %d points, %.1f MB, coarser %.1f MB" % [k, big[k][0], big[k][1], big[k][2] / 1e6, big[k][3] / 1e6])
	pictures.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for p: Array in pictures.slice(0, many):
		print("CARD %7.1f MB  picture %s" % [p[0] / 1e6, p[1]])


func add(at: String, kind: String, bytes: int) -> void:
	sums[at] = sums.get(at, 0) + bytes
	parts[kind] = parts.get(kind, 0) + bytes


func walk(n: Node, at: String) -> void:
	var here := at
	if at.count("/") < 3:
		var s: Script = n.get_script()
		var called := s.resource_path.trim_prefix("res://") if s else str(n.name).rstrip("0123456789").get_slice("_", 0)
		if s == null and n.get_parent():  # better the name under which the script above knows it
			for q in n.get_parent().get_property_list():
				if q.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and q.type == TYPE_OBJECT and is_same(n.get_parent().get(q.name), n):
					called = q.name
		here = at + "/" + (called if not called.begins_with("@") else called.get_slice("@", 1))
	if n is MeshInstance3D and n.mesh:
		mesh(n.mesh, here)
		for i in n.get_surface_override_material_count():
			look(n.get_surface_override_material(i), here)
	elif n is MultiMeshInstance3D and n.multimesh:
		if not known.has(n.multimesh):
			known[n.multimesh] = true
			var m: MultiMesh = n.multimesh
			add(here, "copies of a mesh", m.instance_count * (48 + (8 if m.use_colors else 0) + (8 if m.use_custom_data else 0)))
			if m.mesh:
				mesh(m.mesh, here)
	if n is GeometryInstance3D:
		look(n.material_override, here)
		look(n.material_overlay, here)
	for c in n.get_children(true):
		walk(c, here)


func mesh(m: Mesh, at: String) -> void:
	if known.has(m):
		return
	known[m] = true
	for i in m.get_surface_count():
		look(m.surface_get_material(i), at)
	if not m is ArrayMesh:
		return
	for i in m.get_surface_count():
		var s := RenderingServer.mesh_get_surface(m.get_rid(), i)
		add(at, "points and normals", s.vertex_data.size())
		add(at, "colors, places on pictures", s.get("attribute_data", PackedByteArray()).size())
		add(at, "bones", s.get("skin_data", PackedByteArray()).size())
		var index: int = s.get("index_data", PackedByteArray()).size()
		add(at, "triangles", index)
		if index > 200000:
			var wide := index / maxi(s.index_count, 1)
			var k := "%s: surfaces with %d bytes an index, %d bytes a point" % [at, wide, s.vertex_data.size() / s.vertex_count]
			var g: Array = big.get(k, [0, 0, 0, 0])
			for l: Dictionary in s.get("lods", []):
				g[3] += l.index_data.size()
			big[k] = [g[0] + 1, maxi(g[1], s.vertex_count), g[2] + index, g[3]]
		for l: Dictionary in s.get("lods", []):
			add(at, "triangles of coarser levels", l.index_data.size())


func look(m: Material, at: String) -> void:
	while m:
		if known.has(m):
			return
		known[m] = true
		for p in m.get_property_list():
			if p.type == TYPE_OBJECT or p.name.begins_with("shader_parameter/"):
				var v: Variant = m.get(p.name)
				if v is Texture:
					picture(v, at, p.name.get_file())
		m = m.next_pass


func picture(t: Texture, at: String, called: String) -> void:
	if known.has(t):
		return
	known[t] = true
	var rd := RenderingServer.get_rendering_device()
	var id := RenderingServer.texture_get_rd_texture(t.get_rid())
	if not id.is_valid():
		return
	var f := rd.texture_get_format(id)
	var bits := 32
	var name_: String = str(f.format)
	if f.format >= RenderingDevice.DATA_FORMAT_BC1_RGB_UNORM_BLOCK and f.format <= RenderingDevice.DATA_FORMAT_BC1_RGBA_SRGB_BLOCK:
		bits = 4
	elif f.format in [RenderingDevice.DATA_FORMAT_BC4_UNORM_BLOCK, RenderingDevice.DATA_FORMAT_BC4_SNORM_BLOCK]:
		bits = 4
	elif f.format > RenderingDevice.DATA_FORMAT_BC1_RGBA_SRGB_BLOCK and f.format <= RenderingDevice.DATA_FORMAT_BC7_SRGB_BLOCK:
		bits = 8
	elif f.format in [RenderingDevice.DATA_FORMAT_R8_UNORM]:
		bits = 8
	elif f.format in [RenderingDevice.DATA_FORMAT_R8G8_UNORM, RenderingDevice.DATA_FORMAT_R16_SFLOAT]:
		bits = 16
	elif f.format == RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT:
		bits = 64
	var bytes := int(f.width * f.height * maxi(f.depth, 1) * maxi(f.array_layers, 1) * bits / 8.0 * (4.0 / 3.0 if f.mipmaps > 1 else 1.0))
	add(at, "pictures of materials", bytes)
	pictures.append(
		[bytes, "%s %d x %d x %d, format %s, %d levels, %s" % [called, f.width, f.height, f.array_layers, name_, f.mipmaps, at]]
	)
