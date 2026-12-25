extends Node3D
# The other players: STAND-IN bodies (the director: no player asset for now), the name above, and beside it the microphone: crossed out while it is off, white while it is on, golden with waves while the player speaks.
const TINTS := ["#b0573f", "#3f6f8f", "#8a7a3c", "#5d7f55", "#7b5a86", "#a8763d", "#4c8580", "#94566a"]
const HEAD := 1.62
const SIZE := 48
var main: Node3D
var net: Node
var all := {}
var skin := ShaderMaterial.new()
static var signs := {}


func _init(m: Node3D, n: Node) -> void:
	main = m
	net = n
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	skin.shader = load("res://shaders/friend.gdshader")
	net.moved.connect(moved)
	net.left.connect(drop)
	net.changed.connect(names)


static func sign_(kind: String) -> Texture2D:  # off, on, talk
	if signs.has(kind):
		return signs[kind]
	var more: String = {
		"off":
		'<path d="M4 4 L20 20" stroke="#000" stroke-opacity=".55" stroke-width="4.6"/><path d="M4 4 L20 20" stroke="#fff" stroke-width="2"/>',
		"on": "",
		"talk": '<path d="M3.2 7.5 a7 7 0 0 0 0 7 M20.8 7.5 a7 7 0 0 1 0 7" stroke="#fff" stroke-width="1.8" fill="none"/>'
	}[kind]
	var under := (
		'<g stroke="#000" stroke-opacity=".5" fill="none" stroke-width="4.4"><rect x="9" y="3" width="6" height="11" rx="3"/><path d="M6.2 11 a5.8 5.8 0 0 0 11.6 0 M12 17 v3.4 M8.8 20.6 h6.4%s"/></g>'
		% (" M3.2 7.5 a7 7 0 0 0 0 7 M20.8 7.5 a7 7 0 0 1 0 7" if kind == "talk" else "")
	)
	var i := Image.new()
	(
		i
		. load_svg_from_string(
			(
				'<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" stroke-linecap="round">%s<rect x="9" y="3" width="6" height="11" rx="3" fill="#fff"/><path d="M6.2 11 a5.8 5.8 0 0 0 11.6 0 M12 17 v3.4 M8.8 20.6 h6.4" stroke="#fff" stroke-width="1.8" fill="none"/>%s</svg>'
				% [under, more]
			),
			4.0
		)
	)
	i.generate_mipmaps()
	signs[kind] = ImageTexture.create_from_image(i)
	return signs[kind]


static func show_sign(flags: int) -> Array:
	return ["talk", Color("#ffcf6b")] if flags & 2 else ["on", Color(1, 1, 1, 0.95)] if flags & 1 else ["off", Color(1, 1, 1, 0.55)]


func body(id: int) -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	# the bar shows where it looks
	var parts := [
		[CapsuleMesh.new(), Vector3(0, 0.72, 0)], [SphereMesh.new(), Vector3(0, HEAD, 0)], [BoxMesh.new(), Vector3(0, HEAD + 0.02, -0.13)]
	]
	parts[0][0].radius = 0.27
	parts[0][0].height = 1.44
	parts[1][0].radius = 0.165
	parts[1][0].height = 0.36
	parts[2][0].size = Vector3(0.22, 0.07, 0.12)
	for k in 3:
		var m := MeshInstance3D.new()
		m.mesh = parts[k][0]
		m.position = parts[k][1]
		m.material_override = skin
		m.set_instance_shader_parameter("tint", [Color(TINTS[id % 8]), Color(TINTS[id % 8]).lightened(0.35), Color("#22262b")][k])
		n.add_child(m)
	var l := Label3D.new()
	l.font = main.menu.font
	l.font_size = SIZE
	l.outline_size = 12
	l.outline_modulate = Color(0, 0, 0, 0.55)
	l.modulate = Color(0.98, 0.96, 0.91)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 2.12
	n.add_child(l)
	var s := Sprite3D.new()
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.position.y = 2.12
	s.texture = sign_("off")
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	n.add_child(s)
	for q: GeometryInstance3D in [l, s]:
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visible = false
	return {"node": n, "label": l, "mic": s, "rows": [], "shift": 0.0, "gap": 60.0, "last": 0, "flags": 0}


func moved(id: int, stamp: int, at: Vector3, turn: float, _speed: float, flags: int) -> void:
	if not all.has(id):
		all[id] = body(id)
		names()
	var f: Dictionary = all[id]
	var now := Time.get_ticks_msec()
	var shift := float(stamp - now)
	if f.rows.is_empty() or absf(shift - f.shift) > 700.0:
		f.shift = shift
		f.rows.clear()
	# came too late
	elif stamp <= f.rows[-1][0]:
		return
	else:
		f.shift = lerpf(f.shift, shift, 0.05)
		f.gap = lerpf(f.gap, clampf(now - f.last, 20.0, 700.0), 0.1)
	if not f.rows.is_empty() and at.distance_to(f.rows[-1][1]) > 25.0:
		f.rows.clear()
	f.last = now
	f.flags = flags
	f.rows.append([stamp, at, turn])
	if f.rows.size() > 24:
		f.rows.pop_front()


func names() -> void:
	for id: int in all:
		if net.players.has(id):
			all[id].label.text = net.players[id].name


func head(id: int) -> Vector3:
	return all[id].node.position + Vector3.UP * HEAD if all.has(id) and all[id].node.visible else Vector3.INF


func flags_of(id: int) -> int:
	return all[id].flags if all.has(id) else 0


func drop(id: int) -> void:
	if all.has(id):
		all[id].node.queue_free()
		all.erase(id)


func _process(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	# shown a little in the past, between two known places, so that everybody glides even when messages come unevenly
	for id: int in all:
		var f: Dictionary = all[id]
		var rows: Array = f.rows
		if rows.is_empty():
			continue
		var t: float = now + f.shift - clampf(f.gap * 1.7 + 20.0, 90.0, 900.0)
		while rows.size() > 2 and rows[1][0] <= t:
			rows.pop_front()
		var a: Array = rows[0]
		var b: Array = rows[mini(1, rows.size() - 1)]
		var k := clampf((t - a[0]) / maxf(b[0] - a[0], 1.0), 0.0, 1.0)
		var n: Node3D = f.node
		n.position = a[1].lerp(b[1], k)
		n.rotation.y = lerp_angle(a[2], b[2], k)
		n.visible = main.within(n.position) == main.within(cam.global_position)  # nobody sees into the other space
		if not n.visible:
			continue
		var d := cam.global_position.distance_to(n.position + Vector3.UP * 2.0)
		var l: Label3D = f.label
		var s: Sprite3D = f.mic
		var near := d < 130.0
		l.visible = near
		s.visible = near
		if not near:
			continue
		var px := 0.0044 * maxf(1.0, d / 7.0)
		var clear := 1.0 - smoothstep(95.0, 130.0, d)
		var look := show_sign(f.flags)
		var big := 1.0 + 0.10 * sin(now / 90.0) if f.flags & 2 else 1.0
		l.pixel_size = px
		l.position.y = 2.02 + px * SIZE * 0.6
		s.position.y = l.position.y
		l.modulate.a = clear
		l.outline_modulate.a = 0.55 * clear
		s.texture = sign_(look[0])
		s.modulate = look[1]
		s.modulate.a *= clear
		s.pixel_size = px * 0.80 * big
		var wide: float = l.font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
		s.offset = Vector2((wide * 0.5 + 46.0) / (0.80 * big), 0.0)
