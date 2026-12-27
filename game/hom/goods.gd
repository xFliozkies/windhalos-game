extends Node3D
# Things that lie in the world, fall, roll, get kicked, and can be stored in the void (hom.gd). Models: assets/goods (tools/goods/pack.py). Physics: the Jolt of the engine; whatever lies still costs next to nothing.
const FOLDER := "res://assets/goods/"
const LAYER := 4  # collision: 1 the ground, 2 rock (main.ROCK), 4 things
const LIGHT := 3.0  # kg: what is lighter does not stop anybody, it is kicked away
const RUBS := 0.8  # friction
const SLIP := 0.2  # seconds it slides on easily after the last touch
const SLIDES := 12.0  # kg: and what is lighter than this slides along before whoever walks against it; the heavier, the slower
const SMALLER := 14.0  # metres: from here on the smaller model
const JUMP := 1.0  # metres in one step: nobody walks or falls that fast
static var list := {}
static var meshes := {}  # name: [near, far]
static var skins := {}
static var hulls := {}  # name: its shape for the physics, worked out once
var main: Node3D
var loose: Array[Good] = []
var stood := Vector3.INF  # where the player was one step ago


class Good:
	extends RigidBody3D
	var kind := ""
	var slid := 0.0  # seconds: it was just pushed along
	var laid := false  # laid down with care: it is held (freeze) until somebody touches it, or it would fall over on a slope
	var parts: Array[MeshInstance3D] = []
	var taken := false  # it is on its way into the void or out of it, or under somebody's hands: nobody else gets it
	# with friends (share.gd)
	var nr := 0  # the same for everybody. 0: nobody else knows of it
	var owner_ := 1  # at this player it falls and rolls
	var claimed := 0  # when they touched it
	var find := -1  # a stone that still lies on the path as it always did (craft/finds.gd): which one
	var from := []  # what of the land it was
	var comes := Vector3.ZERO  # it comes out of a tear and will lie so far from here
	var under := 0  # the friend who makes something out of it (craft/seen.gd)
	var given := 0  # was it given to whoever asked for it? 1 yes, -1 no
	var goal := Transform3D.IDENTITY  # where its owner has it
	var moves := false  # it is not there yet
	var rested := false  # the others know where it lies still

	func lend(to: bool) -> void:  # somebody makes something out of it
		taken = to
		visible = true
		under = 0

	func center() -> Vector3:
		return get_global_transform_interpolated() * center_of_mass

	func tell(what: StringName, value: Variant) -> void:
		for m in parts:
			m.set_instance_shader_parameter(what, value)


static func size(kind: String) -> Vector3:
	return _v(list[kind].high) - _v(list[kind].low)


static func middle(kind: String) -> Vector3:
	return (_v(list[kind].high) + _v(list[kind].low)) * 0.5


static func room(kind: String) -> float:  # cubic metres it takes in the void
	var s := size(kind)
	return s.x * s.y * s.z


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func read() -> void:  # may run beside the game
	if not list.is_empty():
		return
	var told: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "goods.json"))
	var f := FileAccess.open(FOLDER + "goods.bin", FileAccess.READ)
	for kind: String in told:
		var both := []
		for level: Array in told[kind].levels:
			both.append(net(f, level))
		meshes[kind] = both
	list = told


static func net(f: FileAccess, level: Array) -> ArrayMesh:  # one model out of a file, with all its surfaces
	var m := ArrayMesh.new()
	for p: Dictionary in level:
		var n := int(p.points)
		f.seek(int(p.at))
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array()
		var c := f.get_buffer(n * 4)
		var colors := PackedColorArray()
		colors.resize(n)
		for i in n:
			colors[i] = Color8(c[i * 4], c[i * 4 + 1], c[i * 4 + 2], c[i * 4 + 3])
		a[Mesh.ARRAY_COLOR] = colors
		a[Mesh.ARRAY_INDEX] = f.get_buffer(int(p.corners) * 4).to_int32_array()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(m.get_surface_count() - 1, _skin(p.surface))
	return m


static func _skin(n: String) -> ShaderMaterial:
	if not skins.has(n):
		var m := ShaderMaterial.new()
		m.shader = load("res://hom/goods.gdshader")
		for k: String in ["base", "relief"]:
			var i := Image.load_from_file(ProjectSettings.globalize_path(FOLDER + "%s_%s.jpg" % [n, k]))
			i.generate_mipmaps()
			m.set_shader_parameter(k, ImageTexture.create_from_image(i))
		m.set_shader_parameter(&"metal", 1.0 if n == "iron-forged" else 0.0)
		m.set_shader_parameter(&"grass", 1.0 if n == "long-grass" else 0.0)
		skins[n] = m
	return skins[n]


static func seen(kind: String, level := 0) -> MeshInstance3D:  # only the picture of it
	var m := MeshInstance3D.new()
	m.mesh = meshes[kind][level]
	return m


var caught := {}  # which things, and how often each, had slipped through the land and was put back


func _init(m: Node3D) -> void:
	main = m
	name = "Goods"
	process_physics_priority = 10  # after the walker has moved


func put(kind: String, at: Transform3D, quiet := false) -> Good:  # at: where its foot is. quiet: the others are not told
	var g := Good.new()
	g.kind = kind
	g.mass = list[kind].heavy
	g.collision_layer = LAYER
	g.collision_mask = 1 | main.ROCK | LAYER
	g.can_sleep = true
	g.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC  # a friend moves it, and it does not jump
	g.continuous_cd = true
	g.angular_damp = 0.8
	g.linear_damp = 0.05
	var stuff := PhysicsMaterial.new()
	stuff.friction = RUBS
	stuff.bounce = 0.12
	g.physics_material_override = stuff
	var c := CollisionShape3D.new()
	var wide := size(kind)
	if wide.y > 6.0 * maxf(wide.x, wide.z):  # a hull so thin slips through the land, one branch of nine did; and a round rod would roll down every slope
		var rod := BoxShape3D.new()
		rod.size = wide * Vector3(0.85, 1.0, 0.85)
		c.shape = rod
		c.position = middle(kind)
	else:
		if not hulls.has(kind):
			hulls[kind] = (meshes[kind][1] as ArrayMesh).create_convex_shape(true, true)
		c.shape = hulls[kind]
	g.add_child(c)
	g.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	g.center_of_mass = middle(kind)
	for level in 2:
		var e := seen(kind, level)
		e.visibility_range_begin = SMALLER * level
		e.visibility_range_end = SMALLER if level == 0 else 160.0
		g.add_child(e)
		g.parts.append(e)
	add_child(g)
	g.global_transform = at
	g.reset_physics_interpolation()
	loose.append(g)
	if not quiet and main.hom and main.hom.share:
		main.hom.share.put(g)
	return g


func stir(by: Good) -> void:  # it is touched or taken away: what was laid down on it or beside it is no longer held
	for g in loose:
		if (
			g.laid
			and not g.taken
			and _own(g)
			and g.center().distance_to(by.center()) < (size(g.kind).length() + size(by.kind).length()) * 0.5 + 0.1
		):
			g.laid = false
			g.freeze = false


func _own(g: Good) -> bool:  # it falls here, and not at a friend
	var s: Node = main.hom.share if main.hom else null
	return s == null or not s.on() or g.owner_ == s.net.me and g.find < 0


func drop(g: Good) -> void:  # it is no longer in the world
	loose.erase(g)
	stir(g)
	g.queue_free()


func clear() -> void:
	for g in loose:
		g.collision_layer = 0  # it is there until the end of this picture, and would push what comes in its place
		g.queue_free()
	loose.clear()


func _physics_process(dt: float) -> void:
	var w: CharacterBody3D = main.walker
	if w == null:
		return
	if stood != Vector3.INF and w.position.distance_to(stood) > JUMP:
		_jumped(w)
	stood = w.position
	for i in w.get_slide_collision_count():  # what is heavy gives way slowly
		var hit := w.get_slide_collision(i)
		var g := hit.get_collider() as Good
		if g and hit.get_normal().y < 0.6:
			if not main.hom.share.mine(g):
				continue
			var way := -hit.get_normal() * Vector3(1, 0, 1)
			if g.laid:
				stir(g)
			if g.mass < SLIDES:
				_slides(g, way.normalized(), w)
			else:
				g.apply_impulse(way * minf(g.mass * 0.35, 4.0), hit.get_position() - g.global_position)
	for g in loose:
		if not g.sleeping and not g.freeze:
			_net(g)
			if g.slid > 0.0:
				_stays_up(g, dt)
		if g.mass >= LIGHT or g.taken:
			continue
		var off := g.global_transform * g.center_of_mass - w.position
		var flat := Vector3(off.x, 0, off.z)
		var speed := Vector2(w.velocity.x, w.velocity.z).length()
		if (
			off.y > -0.2
			and off.y < 0.8
			and flat.length() < 0.42
			and speed > 0.5
			and g.linear_velocity.length() < speed
			and main.hom.share.mine(g)
		):
			if g.laid:
				stir(g)
			var way := (flat.normalized() * 0.5 + Vector3(w.velocity.x, 0, w.velocity.z) / speed).normalized()
			g.apply_impulse((way * speed * 0.9 + Vector3.UP * 0.9) * g.mass, Vector3.UP * 0.04)


# It goes where the feet go, a little slower for its weight, stays before them and on its own legs. Meanwhile it hardly rubs on the ground, or its legs would stay behind and it would fall over
func _slides(g: Good, way: Vector3, w: CharacterBody3D) -> void:
	if w.wants.dot(way) < 0.5 * w.wants.length() or w.wants.length() < 0.5:
		return
	var to: Vector3 = w.wants * lerpf(1.0, 0.5, g.mass / SLIDES)
	var ahead := to.normalized()
	var goes := g.linear_velocity.dot(ahead)
	if goes > to.length() * 0.3:  # it does go, and the feet are not stopped anew by each touch
		w.velocity += ahead * maxf(minf(goes, to.length()) - w.velocity.dot(ahead), 0.0)
	g.linear_velocity = Vector3(to.x, g.linear_velocity.y, to.z)
	g.slid = SLIP
	g.physics_material_override.friction = 0.1


func _stays_up(g: Good, dt: float) -> void:
	g.slid -= dt
	if g.slid <= 0.0:
		g.physics_material_override.friction = RUBS
		return
	var up: Vector3 = main.hom._slope(g.center(), 0.3)
	if g.global_basis.y.dot(up) > 0.6:  # what lies on its side slides on its side
		var back := g.global_basis.y.cross(up) * 9.0
		g.angular_velocity = Vector3(back.x, g.angular_velocity.y * 0.9, back.z)


func _jumped(w: CharacterBody3D) -> void:  # The player was set down somewhere else. For the engine they flew there within one step, and a log that they touch would fly on with 400 m/s
	var body := w.get_rid()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM, w.global_transform)
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_KINEMATIC)


func _net(g: Good) -> void:  # The safety net, as for the player (walker.gd): the land is a skin without thickness, and what has slipped through it would be lost
	var c := g.global_transform * g.center_of_mass
	var low: float = main.floor_at(c.x, c.z)
	if c.y > low - 0.3 or c.y < low - 12.0:  # deeper: it fell off the rim of the island and drifts in under it
		return
	if main.remembrance and main.remembrance.below(c):  # the stair under the sand has no land over it
		return
	var q := PhysicsRayQueryParameters3D.create(c, c + Vector3.DOWN * 60.0, 1 | main.ROCK)
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return  # under an overhang the map knows only the land above
	var to := Vector3(c.x, main.ground_at(c.x, c.z) + size(g.kind).length() * 0.5 + 0.05, c.z)
	g.global_position += to - c
	g.linear_velocity = Vector3.ZERO
	g.angular_velocity = Vector3.ZERO
	g.reset_physics_interpolation()
	caught[g.kind] = caught.get(g.kind, 0) + 1
