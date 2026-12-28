extends "work.gd"
# The stone axe under the hands: pebble, branch, cord and the stone one strikes with (../tools/craft/stone_axe.py). The only thing with a movement of its own (director, 2026-12-27).
const Chips := preload("chips.gd")
enum { HEAD = 0, HAFT = 7, HAM = 14, PINCH = 21, BLOWS = 24, GROUND, BARE, BARE2, GAP, JOINED, CORD, INHAND, LEAN, COIL }  # columns of a moment
var skins: Array[ShaderMaterial] = []
var lines := []  # the middle of the cord on the axe, and of the coil
var chips := CPUParticles3D.new()
var bark := CPUParticles3D.new()
var dust := CPUParticles3D.new()  # blown off the ground edge
var flakes: Array[Chips] = []  # the larger pieces of each blow. They stay on the ground for a while


func _starts() -> void:
	lean = LEAN
	rope.material_override = Goods._skin("cord")
	var told := book
	var f := FileAccess.open(FOLDER + what + "_props.bin", FileAccess.READ)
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
	add_child(chips)
	add_child(bark)
	scatter(chips, "fieldstone", Vector3(0.007, 0.0022, 0.005), 14, 0.9)
	add_child(dust)
	scatter(dust, "fieldstone", Vector3(0.0016, 0.0010, 0.0014), 60, 1.1)
	dust.explosiveness = 0.5
	dust.spread = 14.0
	dust.gravity = Vector3(0, -2.0, 0)
	for i in 6:
		var f_ := Chips.new(craft.main, "fieldstone", Vector3(0.017, 0.0036, 0.011), 5)
		f_.lives = 14.0
		add_child(f_)
		flakes.append(f_)
	scatter(bark, "young-bark", Vector3(0.012, 0.0014, 0.004), 22, 0.5)
	bark.one_shot = false
	bark.explosiveness = 0.0


func _coil(m: PackedFloat32Array) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(book.tilt)), Vector3(m[COIL], m[COIL + 1], m[COIL + 2]))


func wanted(m: PackedFloat32Array, eye: Transform3D) -> Array[Transform3D]:  # where the hands have or want them: head, handle, cord, coil, stone
	var haft := eye * _lies(m, HAFT)
	return [eye * _lies(m, HEAD), haft, haft, eye * _coil(m), eye * _lies(m, HAM)]


func show_(m: PackedFloat32Array, eye: Transform3D, done: bool) -> void:
	var all := wanted(m, eye)
	var there := smoothstep(0.0, 1.0, craft.flow)
	var pinched: Vector3 = craft.gaps[0]
	var l: Vector3 = craft.gaps[0] * _in_hand(book.holds.head)
	var r: Vector3 = craft.gaps[1] * _in_hand(book.holds.haft)
	var goes := [l + r * float(craft.s >= book.holds.head[1]), r, r, Vector3.ZERO, craft.gaps[1] * _in_hand(book.holds.ham)]
	for i in all.size():
		all[i].origin += goes[i]
		all[i] = craft.from[i].interpolate_with(all[i], there)
		if not craft.leaving:
			all[i].origin += craft.foot.basis.y * 0.05 * sin(PI * there)
	var striker: String = book.with.keys()[0]
	parts[4].mesh = Goods.meshes[craft.stands.get(striker, striker)][0]
	all[4] = all[4].scaled_local(Vector3.ONE.lerp(_small(), there))
	var haft := all[1]
	var left := 0.998 if m[INHAND] > 0.5 or m[CORD] > 0.0 else 1.0
	var length: float = lines[0][-1].w
	left = minf(left, 1.0 - m[CORD] / length)
	for i in parts.size():
		var p := parts[i]
		p.global_transform = all[i]
		p.visible = not done and craft.begun.has(what) and (i != 2 or m[CORD] > 0.0) and (i != 3 or left > 0.005)
	skins[0].set_shader_parameter(&"blows", m[BLOWS])
	skins[0].set_shader_parameter(&"ground", m[GROUND])
	skins[1].set_shader_parameter(&"bare", Vector2(m[BARE], m[BARE2]))
	skins[1].set_shader_parameter(&"gap", m[GAP])
	skins[2].set_shader_parameter(&"cord", m[CORD])
	skins[3].set_shader_parameter(&"cord", left)
	for i in 2:
		skins[i].set_shader_parameter(&"joined", m[JOINED])
	strand.clear_surfaces()
	if m[INHAND] > 0.5 and not done:
		var pinch: Vector3 = (craft.foot * Vector3(-0.12, 0.015, -0.55)).lerp(
			eye * Vector3(m[PINCH], m[PINCH + 1], m[PINCH + 2]) + pinched, there
		)
		var end := all[3] * _along(lines[1], left) as Vector3
		end = end.lerp(pinch, smoothstep(0.16, 0.0, left) * 0.97)
		var way := PackedVector3Array()
		if m[CORD] > 0.0:
			var a := haft * _along(lines[0], m[CORD])
			for i in 5:
				way.append(a.lerp(pinch, i / 5.0))
		var low: Vector3 = (pinch + end) * 0.5 + craft.foot.basis.y * -0.10 * there + (end - pinch).slide(craft.foot.basis.y) * 0.15
		for i in 15:
			var u := i / 14.0
			way.append(pinch.lerp(low, u).lerp(low.lerp(end, u), u))
		_draw_rope(way, eye.origin)
	var edge := skins[0]
	var tip: Vector3 = all[0] * Vector3(0, 0, book.edge)
	var strokes: Array = book.scrapes
	bark.global_position = tip
	bark.emitting = (edge != null and craft.pace > 0.1 and _peels(strokes))


func _in_hand(when: Array) -> float:  # from, to
	return smoothstep(when[0], when[0] + 0.2, craft.s) * (1.0 - smoothstep(when[1] - 0.2, when[1], craft.s))


func _peels(when: Array) -> bool:  # the stone runs along the wood, not back
	for i in when.size() - 1:
		if craft.s > when[i] and craft.s < lerpf(when[i], when[i + 1], 0.6):
			return true
	return false


func _small() -> Vector3:  # a big stone that strikes: the small one has the same shape, so under the hands it is only drawn smaller
	var kind: String = book.with.keys()[0]
	return Goods.size(kind) / Goods.size(craft.stands.get(kind, kind))


func finish(m: PackedFloat32Array, eye: Transform3D) -> void:
	var goods: Node3D = craft.main.hom.goods
	goods.put(what, eye * _lies(m, HAFT)).sleeping = true
	for kind: String in book.with:
		var g: Goods.Good = goods.put(craft.stands.get(kind, kind), eye * _lies(m, HAM))
		g.sleeping = true
		if craft.stands.has(kind):  # while one gets up it has its own size again
			var grow := g.create_tween()
			for p in g.parts:
				p.scale = _small()
				grow.parallel().tween_property(p, ^"scale", Vector3.ONE, craft.KNEELS).set_trans(Tween.TRANS_SINE)


func rests(at: Array[Transform3D], m: PackedFloat32Array) -> void:  # what holds together stays together
	if m[JOINED] > 0.0:
		craft.from[0] = craft.from[1] * at[1].affine_inverse() * at[0]


func quiet() -> void:
	bark.emitting = false


func hears(was: float) -> void:
	if was < book.puff and craft.s >= book.puff:
		var eye: Transform3D = craft._eyes(craft._moment()[LEAN])
		dust.global_position = eye * _lies(craft._moment(), HEAD) * Vector3(0, 0, book.edge)
		dust.direction = (-eye.basis.z + craft.foot.basis.y * 0.2).normalized()
		dust.restart()
	for i: int in book.chips.size():
		var q: Array = book.chips[i]
		if was < q[0] and craft.s >= q[0]:
			var m: PackedFloat32Array = craft._moment()
			chips.global_position = craft._eyes(m[LEAN]) * _lies(m, HEAD) * Vector3(q[1], q[2], q[3])
			chips.restart()
			flakes[i].fly(chips.global_position, craft.foot.basis * Vector3(0.35, 0.10, -0.35), 1.1)


func warm(ahead: Vector3) -> void:
	super(ahead)
	flakes[0].fly(ahead, Vector3.UP, 0.5)
	for p: CPUParticles3D in [chips, bark, dust]:
		p.global_position = ahead
		p.restart()


func scatter(p: CPUParticles3D, skin: String, half_: Vector3, many: int, fast: float) -> void:  # small flat splinters that fly and fall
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
