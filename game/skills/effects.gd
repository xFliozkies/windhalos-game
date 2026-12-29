extends Node3D
# One per world. Positions are world coordinates. All lifetimes belong to cast tokens.
const Assets := preload("assets.gd")
const LIMIT := 256
signal loaded
var cache := Assets.new()
var terrain: Callable
var darkens: Callable  # does this place lie in a desert of the skills? There the light is another
var projected := {}
var active := []
var idle: Array[MeshInstance3D] = []
var quad := QuadMesh.new()  # only for hot air, of which one sees nothing but how it trembles
var luck := RandomNumberGenerator.new()
var looks := 5  # how often the storm of a desert is asked along one way of the eye (show.gd, by the graphics level)
var fallback := {}


func _ready() -> void:
	quad.size = Vector2.ONE
	for key: String in Assets.RINGS:
		fallback[key] = cache._lies(key, null)
	cache.begin()


func _exit_tree() -> void:
	cache.finish()
	clear()


func _track(node: Node3D, token: int, seconds: float, pooled := false, velocity := Vector3.ZERO, fades := false) -> void:
	active.append({"node": node, "token": token, "life": seconds, "left": seconds, "pooled": pooled, "velocity": velocity, "fades": fades})


func _retire(i: int) -> void:
	var item: Dictionary = active[i]
	active.remove_at(i)
	var node: Node3D = item.node
	if item.pooled and idle.size() < LIMIT:
		node.hide()
		idle.append(node)
	else:
		node.queue_free()


func cancel(token: int) -> void:
	for i in range(active.size() - 1, -1, -1):
		if active[i].token == token:
			_retire(i)


func clear() -> void:
	for i in range(active.size() - 1, -1, -1):
		_retire(i)
	for node in idle:
		node.queue_free()
	idle.clear()


func _process(dt: float) -> void:
	if not cache.loaded and cache.poll():
		projected.clear()
		loaded.emit()
	for i in range(active.size() - 1, -1, -1):
		var item: Dictionary = active[i]
		item.left -= dt
		if item.left <= 0:
			_retire(i)
			continue
		if item.velocity != Vector3.ZERO:
			item.node.position += item.velocity * dt
		if item.fades:
			item.node.set_instance_shader_parameter(&"opacity", item.left / item.life)


func sees(often: int) -> void:  # another graphics level
	looks = often
	for variants: Dictionary in projected.values():
		if variants.has("desert"):
			variants.desert.set_shader_parameter("looks", looks)


func model(token: int, key: String, at: Vector3, seconds: float) -> Node3D:
	var node := cache.make(key)
	if node:
		add_child(node)
		node.global_position = at
		_track(node, token, seconds)
	return node


func _node(what: Array) -> MeshInstance3D:
	var node: MeshInstance3D
	if idle.is_empty():
		node = MeshInstance3D.new()
		add_child(node)
	else:
		node = idle.pop_back()
	node.mesh = what[0]
	node.material_override = what[1]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 0.0
	node.set_instance_shader_parameter(&"opacity", 1.0)
	node.set_instance_shader_parameter(&"seed", luck.randf())
	node.show()
	return node


func _dusk(node: MeshInstance3D, at: Vector3) -> void:
	node.set_instance_shader_parameter(&"dusk", float(darkens.is_valid() and darkens.call(at)))


# Something with a body (THINGS in solids.gd). fades: it grows old in its shader, 1 at its beginning and 0 at its end; else whoever has asked for it says how much of it one sees
func solid(token: int, key: String, at: Vector3, size: Vector3, seconds: float, velocity := Vector3.ZERO, fades := true) -> MeshInstance3D:
	if not cache.loaded or not cache.things.has(key):
		return null
	var node := _node(cache.things[key])
	node.global_transform = Transform3D(Basis.from_scale(size), at)
	_dusk(node, at)
	_track(node, token, seconds, true, velocity, fades)
	return node


# Something that lies on the land and follows it (LANDS in assets.gd), so many metres wide to each side
func project(token: int, key: String, center: Vector3, radius: float, seconds: float, fades := true) -> MeshInstance3D:
	if radius <= 0 or not terrain.is_valid():
		return null
	var what: Array = cache.surfaces.get(key, []) if cache.loaded else fallback.get(key, [])
	if what.is_empty():
		return null
	var sheet: Dictionary = terrain.call(center)
	if sheet.is_empty():
		return null
	var variants: Dictionary = projected.get_or_add(sheet.texture, {})
	if not variants.has(key):
		var surface: ShaderMaterial = what[1].duplicate()
		surface.set_shader_parameter("heights", sheet.texture)
		surface.set_shader_parameter("map_bounds", sheet.bounds)
		if key == "desert":
			surface.set_shader_parameter("looks", looks)
		variants[key] = surface
	var node := _node([what[0], variants[key]])
	node.global_transform = Transform3D(Basis.from_scale(Vector3(radius, 1, radius)), center)
	_dusk(node, center)
	node.extra_cull_margin = 20.0  # its points lie where the land lies
	_track(node, token, seconds, true, Vector3.ZERO, fades)
	return node
