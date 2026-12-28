extends Node3D
# The other players: the figure in the black coat (figure/figure.gd), the name above, and beside it the microphone: crossed out while it is off, white while it is on, golden with waves while the player speaks.
const STEEP := 0.6  # radians: more a body does not lean with the hillside (_leans)
const HEAD := 1.62
const SIZE := 48
var main: Node3D
var net: Node
var all := {}
static var signs := {}


func _init(m: Node3D, n: Node) -> void:
	main = m
	net = n
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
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
	var b: Node3D = main.pattern.copy()
	b.rotation.y = PI  # it looks to +z, a player to -z
	n.add_child(b)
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
	return {
		"node": n,
		"label": l,
		"mic": s,
		"rows": [],
		"shift": 0.0,
		"gap": 60.0,
		"last": 0,
		"flags": 0,
		"figure": b,
		"rite": null,
		"now": Vector3.ZERO,
		"word": 0.0,
		"life": 100.0,  # health, 0: their shard shatters (life/life.gd)
		"casts": false,
		"tool": Vector3.ZERO
	}


func moved(
	id: int, stamp: int, at: Vector3, turn: float, _speed: float, flags: int, rite: Vector3, word := 0.0, life := 100, tool := Vector3.ZERO
) -> void:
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
	f.life = float(life)
	f.rows.append([stamp, at, turn, flags, rite, word, tool])
	if f.rows.size() > 24:
		f.rows.pop_front()


func names() -> void:
	for id: int in all:
		if net.players.has(id):
			all[id].label.text = net.players[id].name


func head(id: int) -> Vector3:  # where the voice comes from. Whoever cannot be seen because of another space or run is far away: too far to be heard
	if not all.has(id):
		return Vector3.INF
	return all[id].node.position + Vector3.UP * (HEAD if all[id].node.visible else 1e4)


func flags_of(id: int) -> int:
	return all[id].flags if all.has(id) else 0


func drop(id: int) -> void:
	if all.has(id):
		all[id].node.queue_free()
		if all[id].rite:
			all[id].rite.queue_free()
		if main.words:
			main.words.drop(id)
		all.erase(id)


func rite_of(id: int) -> Vector3:  # seconds of the ritual, how far the own God Shard is out, how many shards that is made of
	return all[id].now if all.has(id) else Vector3.ZERO


func _process(dt: float) -> void:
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
		var jump: bool = a[1].distance_to(b[1]) > 100.0  # through the crack or the arch into another space
		n.position = b[1] if jump else a[1].lerp(b[1], k)
		n.rotation.y = lerp_angle(a[2], b[2], k)
		var x: Vector3 = a[4]
		var y: Vector3 = b[4]
		f.now = Vector3(lerpf(x.x, y.x, k) if absf(x.x - y.x) < 1.0 else y.x, lerpf(x.y, y.y, k) if absf(x.y - y.y) < 1.0 else y.y, y.z)
		var calls: bool = a[5] >= 10.0 and b[5] >= 10.0 and absf(a[5] - b[5]) < 0.6  # the numbers of figure/gestures.gd
		var same: bool = ceili(minf(a[5], 5.0)) == ceili(minf(b[5], 5.0)) and a[5] > 0.0 and maxf(a[5], b[5]) < 10.0
		f.word = lerpf(a[5], b[5], k) if calls or same else b[5]
		var at_: Vector3 = a[6]
		var to_: Vector3 = b[6]
		f.tool = to_
		if at_.x == to_.x and absf(to_.y - at_.y) < 0.35:  # else it bit, and the movement goes on elsewhere
			f.tool.y = lerpf(at_.y, to_.y, k)
			f.tool.z = lerpf(at_.z, to_.z, k)
		var way: Vector3 = (
			(b[1] - a[1]) / maxf((b[0] - a[0]) / 1000.0, 0.001) if b[0] > a[0] and t < b[0] + 250.0 and not jump else Vector3.ZERO
		)
		f.way = (f.get("way", Vector3.ZERO) as Vector3).lerp(way, 1.0 - exp(-dt * 12.0))
		n.visible = main.meets(id, n.position, cam.global_position)
		acts(id, f, b[3] & 4 != 0, dt)
		# nobody sees into the other space
		if not n.visible:
			continue
		var d := cam.global_position.distance_to(n.position + Vector3.UP * 2.0)
		var l: Label3D = f.label
		var s: Sprite3D = f.mic
		var near: bool = d < 130.0 and f.life > 0.0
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


func _floor(p: Vector3, foot: float) -> float:
	return main.craft._floor(p.x, p.z, foot) if main.craft else main.ground_at(p.x, p.z)


# A body that throws goes down in a movement made for even ground. The lower it is, the more all of it leans with the hillside, or knee and hands would hang in the air
func _leans(f: Dictionary) -> Basis:
	var b: Node3D = f.figure
	var w: float = smoothstep(0.08, 0.40, -b.arms.casts.row[1]) * b.arms.stands
	var at: Vector3 = f.node.global_position
	if w <= 0.0 or absf(_floor(at, at.y) - main.ground_at(at.x, at.z)) > 0.05:  # the floor of a house is even
		return Basis.IDENTITY
	var up := Vector3(
		main.ground_at(at.x - 0.4, at.z) - main.ground_at(at.x + 0.4, at.z),
		0.8,
		main.ground_at(at.x, at.z - 0.4) - main.ground_at(at.x, at.z + 0.4)
	)
	up = (f.node.global_basis.orthonormalized().inverse() * up).normalized()
	var turns := minf(Vector3.UP.angle_to(up), STEEP) * w
	return Basis(Vector3.UP.cross(up).normalized(), turns) if turns > 0.002 else Basis.IDENTITY


func acts(id: int, f: Dictionary, air: bool, dt: float) -> void:  # walks, jumps, and makes the gestures of the ritual with the arms
	var b: Node3D = f.figure
	b.move(f.way.rotated(Vector3.UP, -f.node.rotation.y - PI), air, dt)
	if main.ritual == null:
		return
	var now: Vector3 = f.now
	var busy: bool = now.x > 0.0 or now.y > 0.0
	var body: float = f.word
	if busy:  # the ritual; when it is over, only the hands bring the own God Shard to the heart
		body = b.arms.Gestures.SLEEPS + now.x if now.x > 0.0 else 0.0
		if now.x > main.ritual.LIGHT and now.z > 0.5:  # a further shard: everything after this comes SKIPS earlier
			body += b.arms.Gestures.SKIPS * smoothstep(0.0, 0.35, now.x - main.ritual.LIGHT)
	b.throws(0.0 if f.tool.x > 0.0 else body, dt)
	var leans := Basis.IDENTITY
	if b.arms.casts:
		leans = _leans(f)
		b.basis = leans * Basis(Vector3.UP, PI) * Basis.from_scale(b.scale)
		if b.arms.casts.row[25] > 0.0:  # palms on the ground, as it lies there
			for k in 2:
				var p: Vector3 = b.skeleton.global_transform * (b.arms.casts.palm(k).origin * Vector3(1, 0, 1))
				var off: float = _floor(p, f.node.global_position.y) - p.y
				b.arms.casts.low[k] = off / b.skeleton.global_basis.get_scale().y if absf(off) < 0.35 else 0.0  # at a ledge the arms do not reach
	if main.words and (main.words.wake.tired.has(id) or f.has("stony")):
		f.stony = true
		b.turn_to_stone(main.words.wake.stone_of(id))
	if main.craft and main.craft.held.at_work(id, f, busy or f.word > 0.0, dt):
		return
	if main.craft:
		var arm: bool = main.craft.held.theirs(id, f, busy or f.word > 0.0)
		if arm:
			b.gesture(b.global_transform, f.tool.y > 0.0, dt)
			return
	if main.words and not busy and (f.word > 0.0 or f.casts):
		f.casts = f.word > 0.0 or b.arms.much > 0.0
		b.arms.gestures.follow("cast" if f.word > 0.0 else "away", f.word)
		var sees := Transform3D(
			f.node.global_basis * leans.scaled_local(b.scale),
			f.node.global_position + f.node.global_basis * leans * Vector3(0, 1.46, -0.07)
		)
		b.gesture(sees, f.word > 0.0, dt)
		var hollows: Array[Vector3] = [b.skeleton.global_transform * b.arms.hollow(-1), b.skeleton.global_transform * b.arms.hollow(1)]
		for k in 5:
			hollows.append(b.skeleton.global_transform * b.arms.tip(k))
		var lit: Array = main.words.hold(id, f.word, 0.0, hollows, sees.origin, dt)
		b.shine(lit[0], lit[1], main.ritual.WRATH.glow_color)
		return
	if not busy and (f.rite == null or not f.rite.light.visible) and b.arms.much == 0.0:
		return
	var pose := "away"
	if now.y > 0.0 and now.y < 0.95:
		pose = "heart" if now.y > 0.5 else "away"
	elif now.x > 0.0 and now.x < main.ritual.LIGHT:
		pose = "seals"
	elif busy:
		pose = "draw"
	b.arms.gestures.follow(pose, now.x, int(now.z))
	# their eyes, only a little lower: held as high as the player sees them, the hands would hide the face
	var eyes := Transform3D(
		f.node.global_basis.scaled_local(b.scale), f.node.global_position + f.node.global_basis * Vector3(0, 1.46, -0.07)
	)
	b.gesture(eyes, pose != "away", dt)
	if f.rite == null:
		f.rite = main.ritual.rite()
	var palms: Array[Vector3] = [b.skeleton.global_transform * b.arms.hollow(-1), b.skeleton.global_transform * b.arms.hollow(1)]
	f.rite.visible = f.node.visible
	f.rite.follow(dt, main.time, now, main.storm.shard, eyes.origin, palms)
	var l: Array = f.rite.shine()
	b.shine(l[0], l[1], main.ritual.WRATH.glow_color)
