extends Node3D
# Making things by hand (materials/CRAFTING.md). In the void (hom/) what one knows how to make floats as a drawing of light. A click on it, and one kneels down, the things for it come out of the void onto the ground,
# and as long as the left button is held the hands work. Let go, and they rest; walk away, and everything goes back into the void and waits there, as far as it has come.
# The movement of the hands and of the things is worked out beforehand (tools/craft/): NAME.json what belongs to it, NAME.bin every moment, NAME_props.bin the things as they change.
const Goods := preload("../hom/goods.gd")
const Quality := preload("../quality.gd")
const FOLDER := "res://craft/"
const KNEELS := 0.85  # seconds down, and up again
const FLOWS := 1.0  # seconds until everything lies there
const PACE := 1.3  # so much faster than it was worked out
const WIDE := 50.0  # field of view at work: that of the hands
const STEEP := 0.42  # tangent: on steeper land nobody can work
const LOOK := Vector2(0.30, 0.22)  # how far one can look round meanwhile
const LEAVES := [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE, KEY_F]
enum { HEAD = 0, HAFT = 7, HAM = 14, PINCH = 21, BLOWS = 24, GROUND, BARE, BARE2, GAP, JOINED, CORD, INHAND, LEAN, COIL }  # columns of a moment
var main: Node3D
var book := {}  # name of the thing: what belongs to it
var begun := {}  # name: seconds of work already done. Its things are put aside
var now := ""  # what is being made
var s := 0.0  # seconds of it
var near := 0.0  # 0 one stands, 1 one kneels
var flow := 0.0  # 0 everything is in the void, 1 it lies there
var pace := 0.0
var held := false
var leaving := false
var idle := 0.0
var look := Vector2.ZERO
var foot := Transform3D.IDENTITY  # where one kneels: y is upright on the land
var parts: Array[MeshInstance3D] = []  # head, handle, cord, coil, stone to strike with
var skins: Array[ShaderMaterial] = []
var moments := PackedFloat32Array()
var wide := 0  # numbers of a moment
var lines := []  # the middle of the cord on the axe, and of the coil
var rope := MeshInstance3D.new()
var strand := ImmediateMesh.new()
var chips := CPUParticles3D.new()
var bark := CPUParticles3D.new()
var gate: Node3D
var voices := {}
var says := Label.new()
var small := Label.new()


func _init(m: Node3D) -> void:
	main = m
	name = "Craft"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	Goods.read()
	for n: String in ["stone_axe"]:
		_read(n)
	rope.mesh = strand
	rope.material_override = Goods._skin("cord")
	rope.top_level = true
	rope.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	add_child(rope)
	_scatter(chips, "fieldstone", Vector3(0.007, 0.0022, 0.005), 14, 0.9)
	_scatter(bark, "young-bark", Vector3(0.012, 0.0014, 0.004), 22, 0.5)
	bark.one_shot = false
	bark.explosiveness = 0.0
	var layer := CanvasLayer.new()
	layer.layer = 41
	add_child(layer)
	for l: Label in [says, small]:
		l.add_theme_font_override("font", main.menu.font)
		l.add_theme_font_size_override("font_size", 30 if l == says else 21)
		l.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0, 0.96))
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size = Vector2(900, 40)
		l.modulate.a = 0.0
		layer.add_child(l)
	says.text = "Hold the left mouse button"
	small.text = "W A S D   stop, and go on later"


func _read(n: String) -> void:
	var told: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + n + ".json"))
	book[n] = told
	var many := int(told.moments)
	var all := FileAccess.get_file_as_bytes(FOLDER + n + ".bin").to_float32_array()
	main.me.hands.gestures.works[n] = all.slice(0, many * 62)
	moments = all.slice(many * 62)
	wide = int(told.columns)
	var f := FileAccess.open(FOLDER + n + "_props.bin", FileAccess.READ)
	for i in 4:
		var points := f.get_32()
		var corners := f.get_32()
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(points * 12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(points * 12).to_vector3_array()
		a[Mesh.ARRAY_TEX_UV] = f.get_buffer(points * 8).to_vector2_array()
		a[Mesh.ARRAY_COLOR] = f.get_buffer(points * 16).to_color_array()
		for k: int in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
			a[k] = f.get_buffer(points * 16).to_float32_array()
		a[Mesh.ARRAY_INDEX] = f.get_buffer(corners * 4).to_int32_array()
		var form := 0
		for k: int in [
			Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT,
			Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT,
			Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT,
			Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT
		]:
			form |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << k
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, form)
		var skin := ShaderMaterial.new()
		skin.shader = load("res://craft/work.gdshader")
		skin.set_shader_parameter(&"part", i)
		skin.set_shader_parameter(&"split", told.split)
		skin.set_shader_parameter(&"large", told.large)
		skin.set_shader_parameter(&"sides", Vector2(told.sides[0], told.sides[1]))
		for q: Array in [
			["", ["trades-and-tools2", "ash-planed", "cord", "cord"][i]], ["raw_", ["fieldstone", "young-bark", "cord", "cord"][i]]
		]:
			var from := Goods._skin(q[1])
			skin.set_shader_parameter(q[0] + "base", from.get_shader_parameter(&"base"))
			skin.set_shader_parameter(q[0] + "relief", from.get_shader_parameter(&"relief"))
		skins.append(skin)
		_part(mesh, skin)
	for i in 2:
		lines.append(f.get_buffer(f.get_32() * 16).to_vector4_array())
	_part(Goods.meshes[told.with.keys()[0]][0], null)


func _part(mesh: Mesh, skin: Material) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = skin
	m.top_level = true
	m.visible = false
	m.extra_cull_margin = 2.0
	add_child(m)
	parts.append(m)


func _scatter(p: CPUParticles3D, skin: String, half_: Vector3, many: int, fast: float) -> void:  # small flat splinters that fly and fall
	var b := SurfaceTool.new()
	b.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := [Vector3(-1, 0.2, -0.7), Vector3(1, 0, -0.4), Vector3(0.3, 0.3, 1), Vector3(-0.1, 1, 0), Vector3(0, -1, 0.1)]
	for t: Array in [[0, 3, 1], [1, 3, 2], [2, 3, 0], [0, 1, 4], [1, 2, 4], [2, 0, 4]]:
		for i: int in t:
			b.set_color(Color.WHITE)
			b.set_uv(Vector2(c[i].x, c[i].z) * 0.03)
			b.add_vertex(c[i] * half_)
	b.generate_normals()
	p.mesh = b.commit()
	p.material_override = Goods._skin(skin)
	p.amount = many
	p.lifetime = 0.8
	p.one_shot = true
	p.explosiveness = 0.95
	p.emitting = false
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = fast * 0.4
	p.initial_velocity_max = fast * 1.3
	p.angular_velocity_min = -500.0
	p.angular_velocity_max = 500.0
	p.particle_flag_rotate_y = false
	p.scale_amount_min = 0.35
	p.scale_amount_max = 1.2
	p.top_level = true
	add_child(p)


# ---- what the void asks
func on() -> bool:
	return now != ""


func closer() -> float:  # degrees the field of view is narrower
	return (main.hom.space.FOV - WIDE) * smoothstep(0.0, 1.0, near)


func lacks(n: String, inside: Dictionary) -> Array[String]:  # what is still missing for it
	var out: Array[String] = []
	if begun.has(n):
		return out
	for group: Dictionary in [book[n].needs, book[n].with]:
		for kind: String in group:
			if inside.get(kind, 0) < group[kind]:
				out.append(Goods.list[kind].says)
	return out


func wants(n: String, kind: String) -> bool:
	return book[n].needs.has(kind) or book[n].with.has(kind)


func tells(n: String, inside: Dictionary) -> String:
	var miss := lacks(n, inside)
	if miss.is_empty():
		return "%s   %s" % [book[n].says, "go on" if begun.has(n) else "make it"]
	return "%s   needs %s" % [book[n].says, ", ".join(miss)]


func drawing(n: String) -> MeshInstance3D:
	var m := Goods.seen(n)
	m.material_override = ShaderMaterial.new()
	(m.material_override as ShaderMaterial).shader = load("res://craft/drawing.gdshader")
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


# ---- kneeling down
func _floor(x: float, z: float) -> float:  # the land, or a floor over it
	var y: float = main.walker.position.y
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, y + 0.8, z), Vector3(x, y - 1.2, z), 1 | main.ROCK, [main.walker.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else main.ground_at(x, z)


func _place() -> String:  # finds the ground to kneel on. -> why not, or nothing
	var w: CharacterBody3D = main.walker
	if not w.is_on_floor() or main.depth_at(w.position.x, w.position.z) > 0.05:
		return "Not here"
	var b := Basis(Vector3.UP, w.turn)
	var at := func(x: float, ahead: float) -> Vector3:
		var p: Vector3 = w.position + b * Vector3(x, 0, -ahead)
		return Vector3(p.x, _floor(p.x, p.z), p.z)
	var l: Vector3 = (at.call(-0.3, 0.45) + at.call(-0.3, 0.75)) * 0.5
	var r: Vector3 = (at.call(0.3, 0.45) + at.call(0.3, 0.75)) * 0.5
	var far: Vector3 = (at.call(-0.25, 0.85) + at.call(0.25, 0.85)) * 0.5
	var by: Vector3 = (at.call(-0.25, 0.35) + at.call(0.25, 0.35)) * 0.5
	var up := (r - l).cross(far - by).normalized()
	if up.y < 0.0:
		up = -up
	if Vector2(up.x, up.z).length() / up.y > STEEP:
		return "Too steep here"
	var eye: Vector3 = w.position + Vector3.UP * 0.75
	for x: float in [-0.35, 0.0, 0.35]:
		var q := PhysicsRayQueryParameters3D.create(eye, eye + b * Vector3(x, 0.0, -1.0), 1 | main.ROCK | Goods.LAYER, [w.get_rid()])
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return "No room here"
	var middle := (l + r) * 0.5
	var ahead := (b * Vector3.FORWARD).slide(up).normalized()
	foot = Transform3D(Basis(ahead.cross(up), up, -ahead), middle - ahead * 0.6)
	return ""


func begin(n: String, inside: Dictionary) -> void:
	var why := _place()
	if why != "":
		main.hom.refuse(why)
		return
	if not begun.has(n):
		for group: Dictionary in [book[n].needs, book[n].with]:
			for kind: String in group:
				inside[kind] -= group[kind]
				if inside[kind] <= 0:
					inside.erase(kind)
		begun[n] = 0.0
	now = n
	s = begun[n]
	near = 0.0
	flow = 0.0
	pace = 0.0
	idle = 0.0
	held = false
	leaving = false
	look = Vector2.ZERO
	gate = main.hom._tear()
	gate.age = 0.0


func _input(e: InputEvent) -> void:
	if now == "" or main.menu.open or main.menu.typing or main.hom.open > 0.0:
		return
	var mine: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or main.menu.testing
	if e is InputEventMouseMotion and mine:
		look = (look - e.relative * 0.0012).clamp(Vector2(-LOOK.x, -0.03), LOOK)  # not lower: there the arms end
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and mine:
		if e.button_index == MOUSE_BUTTON_LEFT:
			held = e.pressed
		get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in LEAVES:
		if e.physical_keycode != KEY_F or near == 1.0:
			leaving = true
		get_viewport().set_input_as_handled()


# ---- every picture, after the walker has moved its eyes and before the body follows them
func tick(dt: float) -> void:
	if now == "":
		return
	dt = minf(dt, 0.05)
	var hom: Node3D = main.hom
	if hom.open > 0.0 and near == 0.0:
		return  # first back out of the void
	if main.menu.open or main.menu.typing:
		held = false
	if main.life and main.life.dead() or main.net.state != "alone":
		leaving = true
	var ends: float = (book[now].moments - 1) / book[now].rate
	var done := s >= ends
	near = move_toward(near, 0.0 if (leaving and flow == 0.0) or done else 1.0, dt / KNEELS)
	if not done:
		flow = move_toward(flow, 0.0 if leaving else (1.0 if near > 0.45 else 0.0), dt / FLOWS)
	pace = move_toward(pace, PACE if held and flow == 1.0 and near == 1.0 and not leaving else 0.0, dt * 9.0)
	idle = 0.0 if held else idle + dt
	var was := s
	s = minf(s + pace * dt, ends)
	begun[now] = s
	_hear(was)
	var m := _moment()
	var eye := _eyes(m[LEAN])
	var cam: Camera3D = main.walker.cam
	var u := smoothstep(0.0, 1.0, near)
	var turned := Basis(Vector3.UP, look.x * u) * Basis(Vector3.RIGHT, look.y * u)
	var stood := cam.position.y
	cam.global_transform = Transform3D(
		Basis(cam.global_basis.get_rotation_quaternion().slerp((eye.basis * turned).get_rotation_quaternion(), u)),
		cam.global_position.lerp(eye.origin, u)
	)
	main.me.sunk = maxf(stood - cam.position.y, 0.0)
	main.me.hands.transform = cam.global_transform.affine_inverse() * eye if near == 1.0 else Transform3D.IDENTITY
	main.me.hands.whole(near > 0.5)
	main.me.pose = now if flow > 0.55 and not done and not leaving else "away"
	main.me.seals = s
	_press(u)
	_light(u)
	_show(m, eye, done)
	_tear(dt, eye)
	_tell(dt)
	if s >= ends and not done:
		_finish(m, eye)
	if near == 0.0 and (leaving or done):
		_end(done)


func _moment() -> PackedFloat32Array:
	var at := clampf(s * float(book[now].rate), 0.0, book[now].moments - 1.001)
	var k := int(at)
	var u := at - k
	var out := moments.slice(k * wide, (k + 1) * wide)
	for i in wide:
		out[i] = lerpf(out[i], moments[(k + 1) * wide + i], u)
	return out


func _eyes(lean: float) -> Transform3D:  # while one kneels. The same as ground() in tools/craft/stone_axe.py
	var h: float = book[now].eye
	return foot * Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(book[now].tilt)), Vector3(0, h - 0.75 * lean, -lean))


func _lies(m: PackedFloat32Array, o: int) -> Transform3D:
	return Transform3D(Basis(Quaternion(m[o + 3], m[o + 4], m[o + 5], m[o + 6]).normalized()), Vector3(m[o], m[o + 1], m[o + 2]))


func _coil(m: PackedFloat32Array) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(book[now].tilt)), Vector3(m[COIL], m[COIL + 1], m[COIL + 2]))


func _show(m: PackedFloat32Array, eye: Transform3D, done: bool) -> void:
	var haft := eye * _lies(m, HAFT)
	var all := [eye * _lies(m, HEAD), haft, haft, eye * _coil(m), eye * _lies(m, HAM)]
	var left := 0.998 if m[INHAND] > 0.5 or m[CORD] > 0.0 else 1.0
	var length: float = lines[0][-1].w
	left = minf(left, 1.0 - m[CORD] / length)
	var from := _spring(eye)
	for i in parts.size():
		var p := parts[i]
		var much := 1.0 - smoothstep(0.10 + i * 0.09, 0.60 + i * 0.09, flow)
		p.global_transform = all[i]
		p.visible = not done and much < 0.97 and (i != 2 or m[CORD] > 0.0) and (i != 3 or left > 0.005)
		p.set_instance_shader_parameter(&"pull", Vector4(from.x, from.y, from.z, much))
		p.set_instance_shader_parameter(&"axis", Vector4(0, 1, 0, 0.3))
	skins[0].set_shader_parameter(&"blows", m[BLOWS])
	skins[0].set_shader_parameter(&"ground", m[GROUND])
	skins[1].set_shader_parameter(&"bare", Vector2(m[BARE], m[BARE2]))
	skins[1].set_shader_parameter(&"gap", m[GAP])
	skins[2].set_shader_parameter(&"cord", m[CORD])
	skins[3].set_shader_parameter(&"cord", left)
	for i in 2:
		skins[i].set_shader_parameter(&"joined", m[JOINED])
	strand.clear_surfaces()
	if m[INHAND] > 0.5 and not done and flow == 1.0:
		var pinch := eye * Vector3(m[PINCH], m[PINCH + 1], m[PINCH + 2])
		var end := all[3] * _along(lines[1], left) as Vector3
		end = end.lerp(pinch, smoothstep(0.16, 0.0, left) * 0.97)
		var way := PackedVector3Array()
		if m[CORD] > 0.0:
			var a := haft * _along(lines[0], m[CORD])
			for i in 5:
				way.append(a.lerp(pinch, i / 5.0))
		var low := (pinch + end) * 0.5 + foot.basis.y * -0.10 + (end - pinch).slide(foot.basis.y) * 0.15
		for i in 15:
			var u := i / 14.0
			way.append(pinch.lerp(low, u).lerp(low.lerp(end, u), u))
		_draw_rope(way, eye.origin)
	var edge := skins[0]
	var tip: Vector3 = all[0] * Vector3(0, 0, book[now].edge)
	var strokes: Array = book[now].scrapes
	bark.global_position = tip
	bark.emitting = (
		edge != null and pace > 0.1 and s > strokes[0] and s < strokes[1] and fposmod(s - strokes[0], strokes[2]) < strokes[2] * 0.6
	)


static func _along(line: PackedVector4Array, at: float) -> Vector3:  # the point of a line at so many metres
	var lo := 0
	var hi := line.size() - 1
	while hi - lo > 1:
		@warning_ignore("integer_division")
		var k := (lo + hi) / 2
		if line[k].w <= at:
			lo = k
		else:
			hi = k
	var a := line[lo]
	var b := line[hi]
	var u := clampf((at - a.w) / maxf(b.w - a.w, 1e-6), 0.0, 1.0)
	return Vector3(a.x, a.y, a.z).lerp(Vector3(b.x, b.y, b.z), u)


const THICK := 0.0039  # metres, half as thick as the cord


func _draw_rope(way: PackedVector3Array, eye: Vector3) -> void:
	strand.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var long := 0.0
	var ring := []
	for i in way.size():
		var d := (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]).normalized()
		var x := d.cross(eye - way[i]).normalized()
		var y := x.cross(d)
		if i:
			long += way[i].distance_to(way[i - 1])
		var here := []
		for k in 7:
			var a := k * TAU / 6.0
			var n := x * cos(a) + y * sin(a)
			here.append([way[i] + n * THICK, n, Vector2(k / 24.0, long * 6.1)])
		if i:
			for k in 6:
				for q: Array in [ring[k], here[k], ring[k + 1], ring[k + 1], here[k], here[k + 1]]:
					strand.surface_set_color(Color(0.74, 0.74, 0.73))
					strand.surface_set_normal(q[1])
					strand.surface_set_uv(q[2])
					strand.surface_add_vertex(q[0])
		ring = here
	strand.surface_end()


func _press(much: float) -> void:  # grass and heather lie down where one works
	var c := foot * Vector3(0, 0, -0.50)
	RenderingServer.global_shader_parameter_set(&"kneels", Vector4(c.x, c.z, much, 1.15))


var sun_was := []
var finer := false  # the edge of the shadows is smoothed with more samples


func _light(much: float) -> void:  # so near the eyes soft shadows are a cloud of dots: the first picture of the sun covers less land and is finer
	var sun: DirectionalLight3D = main.sun
	if sun_was.is_empty():
		sun_was = [sun.directional_shadow_split_1, sun.shadow_blur, sun.directional_shadow_max_distance]
	sun.directional_shadow_split_1 = lerpf(sun_was[0], 2.2 / sun_was[2], much)
	sun.shadow_blur = lerpf(sun_was[1], 0.9, much)
	var fine := much > 0.5
	if fine != finer:  # in the middle of kneeling down, when everything in the picture moves
		finer = fine
		RenderingServer.directional_soft_shadow_filter_set_quality((3 if fine else Quality.soft) as RenderingServer.ShadowQuality)
	if much == 0.0:
		sun_was = []


func _spring(eye: Transform3D) -> Vector3:  # where space opens for the things
	return foot * Vector3(0.05, 0.30, -0.92) if eye else foot.origin


func _tear(dt: float, eye: Transform3D) -> void:
	if gate == null:
		return
	var was: float = gate.gape
	gate.put(_spring(eye), main.walker.cam.global_position, Vector2(0.24, 0.17), 5.0)
	gate.gape = smoothstep(0.0, 0.16, flow) * (1.0 - smoothstep(0.88, 1.0, flow))
	gate.flash = 0.5 * exp(-absf(flow - 0.05) * 20.0) if flow > 0.0 and flow < 1.0 else 0.0
	if was == 0.0 and gate.gape > 0.0:
		gate.say("opens", -4.0, 1.15)
	if was > 0.0 and gate.gape == 0.0:
		gate.say("shuts", -8.0, 1.2)
	gate.show_now(dt)


func _finish(m: PackedFloat32Array, eye: Transform3D) -> void:  # what lay under the hands is a thing of the world from now on
	var goods: Node3D = main.hom.goods
	goods.put(now, eye * _lies(m, HAFT)).sleeping = true
	for kind: String in book[now].with:
		goods.put(kind, eye * _lies(m, HAM)).sleeping = true
	for p in parts:
		p.visible = false
	begun.erase(now)


func _end(done: bool) -> void:
	if done:
		begun.erase(now)
	now = ""
	for p in parts:
		p.visible = false
	strand.clear_surfaces()
	bark.emitting = false
	main.me.sunk = 0.0
	main.me.hands.transform = Transform3D.IDENTITY
	main.me.hands.whole(false)
	main.me.pose = "away"
	main.me.seals = 0.0
	_press(0.0)
	_light(0.0)
	gate.gape = 0.0
	gate.show_now(0.0)
	main.hom.spare.append(gate)
	gate = null
	for l: Label in [says, small]:
		l.modulate.a = 0.0


func _tell(dt: float) -> void:
	var wide_: Vector2 = says.get_viewport_rect().size
	says.position = Vector2(wide_.x * 0.5 - 450, wide_.y - 150.0)
	small.position = says.position + Vector2(0, 40)
	var show_ := flow == 1.0 and idle > (0.3 if s == 0.0 else 1.6) and not leaving
	for l: Label in [says, small]:
		l.modulate.a = move_toward(l.modulate.a, 1.0 if show_ else 0.0, dt * 5.0)


func _hear(was: float) -> void:  # the sounds of the work, at their moments
	for q: Array in book[now].sounds:
		if was < q[1] and s >= q[1]:
			_say(q[0])
	for n: String in ["grind", "scrape", "wind"]:  # they stop when the hands stop
		if voices.has(n):
			voices[n].stream_paused = pace < 0.2
	for q: Array in book[now].chips:
		if was < q[0] and s >= q[0]:
			var m := _moment()
			chips.global_position = _eyes(m[LEAN]) * _lies(m, HEAD) * Vector3(q[1], q[2], q[3])
			chips.restart()


func _say(n: String) -> void:
	if not voices.has(n):
		var p := AudioStreamPlayer3D.new()
		var some := AudioStreamRandomizer.new()  # stone never sounds twice alike
		some.random_pitch = 1.07
		for tail: String in ["", "_1", "_2", "_3"]:
			var file := "res://sound/craft/%s%s.wav" % [n, tail]
			if FileAccess.file_exists(file):
				some.add_stream(-1, AudioStreamWAV.load_from_file(file))
		p.stream = some
		p.unit_size = 4.0
		p.max_distance = 60.0
		p.bus = &"Sounds" if AudioServer.get_bus_index(&"Sounds") >= 0 else &"Master"
		add_child(p)
		voices[n] = p
	var v: AudioStreamPlayer3D = voices[n]
	v.global_position = foot * Vector3(0, 0.4, -0.5)
	v.stream_paused = false
	v.play()


func warm() -> void:  # behind the loading picture: every part of it is drawn once
	var cam: Camera3D = main.walker.cam
	var ahead: Vector3 = cam.global_position - cam.global_basis.z * 1.2
	for p in parts:
		p.visible = true
		p.global_transform = Transform3D(Basis(), ahead)
	_draw_rope(PackedVector3Array([ahead, ahead + Vector3.UP * 0.1]), cam.global_position)
	for p: CPUParticles3D in [chips, bark]:
		p.global_position = ahead
		p.restart()
	main.me.hands.whole(true)
	for i in 3:
		await RenderingServer.frame_post_draw
	main.me.hands.whole(false)
	bark.emitting = false
	strand.clear_surfaces()
	for p in parts:
		p.visible = false
