extends Node3D
# One per world. Positions are world coordinates. All lifetimes belong to cast tokens.
const Assets := preload("assets.gd")
const LIMIT := 128
signal loaded
var cache := Assets.new()
var terrain: Callable
var projected := {}
var active := []
var idle: Array[MeshInstance3D] = []
var quad := QuadMesh.new()
var grid := PlaneMesh.new()
var fallback := {}


func _ready() -> void:
	quad.size = Vector2.ONE
	grid.size = Vector2(2, 2)
	grid.subdivide_width = 23
	grid.subdivide_depth = 23
	for key: String in Assets.RINGS:
		fallback[key] = cache._material(key, null)
	cache.begin()


func _exit_tree() -> void:
	cache.finish()
	clear()


func _track(node: Node3D, token: int, seconds: float, pooled := false, velocity := Vector3.ZERO) -> void:
	active.append({"node": node, "token": token, "life": seconds, "left": seconds, "pooled": pooled, "velocity": velocity})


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
		elif item.pooled:
			var sprite: MeshInstance3D = item.node
			sprite.position += item.velocity * dt
			sprite.set_instance_shader_parameter("opacity", smoothstep(0.0, 0.35, item.left / item.life))


func model(token: int, key: String, at: Vector3, seconds: float) -> Node3D:
	var node := cache.make(key)
	if node:
		add_child(node)
		node.global_position = at
		_track(node, token, seconds)
	return node


func sprite(token: int, key: String, at: Vector3, size: Vector2, seconds: float, velocity := Vector3.ZERO) -> MeshInstance3D:
	if not cache.loaded or not cache.surfaces.has(key) or key in Assets.RINGS:
		return null
	var node: MeshInstance3D
	if idle.is_empty():
		node = MeshInstance3D.new()
		node.mesh = quad
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	else:
		node = idle.pop_back()
	node.material_override = cache.surfaces[key]
	node.global_transform = Transform3D(Basis.from_scale(Vector3(size.x, size.y, 1)), at)
	node.set_instance_shader_parameter("face_camera", not key in ["beam", "rune", "solar-circle"])
	node.set_instance_shader_parameter("opacity", 1.0)
	node.show()
	_track(node, token, seconds, true, velocity)
	return node


func beam(token: int, foot: Vector3, height: float, width: float, seconds: float) -> void:
	for side in 2:
		var node := sprite(token, "beam", foot + Vector3.UP * height * 0.5, Vector2(width, height), seconds)
		if node:
			node.rotate_y(PI * 0.5 * side)


func project(token: int, key: String, center: Vector3, radius: float, seconds: float) -> MeshInstance3D:
	if radius <= 0 or not terrain.is_valid():
		return null
	var material: ShaderMaterial = cache.surfaces.get(key) if cache.loaded else fallback.get(key)
	if not material:
		return null
	var sheet: Dictionary = terrain.call(center)
	if sheet.is_empty():
		return null
	var variants: Dictionary = projected.get_or_add(sheet.texture, {})
	if not variants.has(key):
		var surface: ShaderMaterial = material.duplicate()
		surface.set_shader_parameter("heights", sheet.texture)
		surface.set_shader_parameter("map_bounds", sheet.bounds)
		if key not in Assets.RINGS:
			surface.set_shader_parameter("projected", true)
		variants[key] = surface
	var node := MeshInstance3D.new()
	node.mesh = grid
	node.material_override = variants[key]
	node.scale = Vector3(radius, 1, radius)
	node.extra_cull_margin = radius * 2.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.global_position = center
	_track(node, token, seconds)
	return node
