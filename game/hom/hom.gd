extends Node3D
# "hom", the void: everybody carries this word on the back of the right hand, therefore it needs no seals. It is the bag of every player.
# F, short: what one looks at is stored. Space tears open behind it, a little larger than the thing, draws it in and claps shut.
# F, held: one flies into the void, and everything stored floats round one (space.gd). Look at a thing and click: it is laid down where one looked before, beside what lies there. As often as one likes, until F is let go.
# How much fits: START, and more with every God Shard that was absorbed (holds in ritual/ritual.gd).
# With friends everybody sees the same things, and the tears of the others as well (share.gd).
const Goods := preload("goods.gd")
const Tear := preload("tear.gd")
const Space := preload("space.gd")
const Share := preload("share.gd")
const START := 20.0  # cubic metres, a small room
const HOLD := 0.26  # seconds: longer than that is held
const REACH := 3.8  # metres
const IN := 1.05  # seconds until one is inside
const BACK := 0.50  # and back again
const RISE := 0.22  # metres above its place, there it comes out and sinks down
const FAR := 2.8  # metres: as far away it can be laid down
const FLAT := ["cobble", "hammer_stone", "branch", "stone_axe", "log", "pole"]  # they have no foot: they lie on their flat side
const COLOR := Color(0.62, 0.80, 1.0)
var main: Node3D
var goods: Goods
var share: Share
var inside := {}  # name of the thing: how many
var acts: Array[Act] = []
var target: Goods.Good
var glow := 0.0  # of the word on the hand
var since := 99.0  # seconds since the hand was last needed
var down := -1.0  # seconds since F went down; below 0: it is up
var open := 0.0  # 0 to 1: how far one is inside
var gate := Tear.new()
var space: Space
var chosen := ""
var clicked := false
var spare: Array[Tear] = []
var stored := 0  # how often, for the hint
var looked := false
var no := ""  # why something cannot be done, and how long it is still written there
var no_for := 0.0
var says := Label.new()
var count := Label.new()
var luck := RandomNumberGenerator.new()


class Act:  # something goes in, comes out, or is refused
	var what := ""
	var good: Goods.Good
	var tear: Tear
	var age := 0.0
	var long := 1.0
	var at := Vector3.ZERO
	var fly := Vector3.ZERO
	var sunk := 0.0
	var told := 0
	var mine := true  # not the tear of a friend


# The more God Shards, the larger: 1.3 times the first size after one, 1.4 after two, 1.5 after three ... (director, 2026-12-26)
static func holds_up_to(shards: int) -> float:
	return START * (1.0 if shards == 0 else 1.0 + (shards + 2) * 0.1)


func _init(m: Node3D) -> void:
	main = m
	name = "Hom"
	luck.seed = 88
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	Goods.read()
	Tear.prepare(main)
	gate.material_override = Tear.look
	goods = Goods.new(main)
	goods.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	add_child(goods)
	share = Share.new(main)
	add_child(share)
	add_child(gate)
	space = Space.new(main, throw_out)
	add_child(space)
	var layer := CanvasLayer.new()
	layer.layer = 41
	add_child(layer)
	for l: Label in [says, count]:
		l.add_theme_font_override("font", main.menu.font)
		l.add_theme_font_size_override("font_size", 30 if l == says else 21)
		l.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0, 0.96))
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size = Vector2(700, 40)
		l.modulate.a = 0.0
		layer.add_child(l)


# Things to try it with. They stand where the path parts, behind the starting place: turn round, 9 m
func lay(first := true) -> void:  # first: with those. A guest gets the things of the host, and keeps what they carry
	main.craft.clear()
	if first:
		main.craft.held.clear()
	main.craft.cut.clear()
	goods.clear()
	share.again()
	for a in acts:
		a.tear.gape = 0.0
		a.tear.show_now(0.0)
		spare.append(a.tear)
	acts.clear()
	if first:
		inside.clear()
	main.craft.press(Vector3(-2.85, main.ground_at(-2.85, 7.0), 7.0))
	for q: Array in (
		[
			["wardrobe_a", -3.0, 8.6, 3.0, 1.0],
			["chest_a", -2.3, 10.7, 2.8, 0.7],
			["oak_log", -5.9, 8.3, 1.5, 1.0],
			["stool_a", -4.1, 10.6, 0.4, 1.0],
			["basket_a", -4.2, 8.9, 2.0, 1.0],
			["jug_a", -1.6, 8.5, 1.0, 1.0],
			["firewood", -1.3, 9.6, 0.2, 1.0],
			["firewood", -0.9, 9.9, 1.5, 1.0],
			["firewood", -1.5, 10.0, 2.4, 1.0],
			["cobble", -3.0, 6.9, 0.5, 1.0],
			["hammer_stone", -2.6, 7.1, 2.0, 1.0],
			["branch", -3.5, 7.2, 0.3, 1.0],
			["cord_coil", -2.2, 6.8, 1.2, 1.0]
		]
		if first
		else []
	):  # name, place, turned, how far it leans with the slope
		var s := Goods.size(q[0]) * 0.45
		var h := func(x: float, z: float) -> float: return main.ground_at(q[1] + x, q[2] + z)
		var r := maxf(s.x, s.z)
		var up := Vector3(h.call(-r, 0.0) - h.call(r, 0.0), 2.0 * r, h.call(0.0, -r) - h.call(0.0, r)).normalized()
		var b := Basis(Quaternion(Vector3.UP, Vector3.UP.slerp(up, q[4]))) * Basis(Vector3.UP, q[3])
		var y: float = (h.call(-r, 0.0) + h.call(r, 0.0) + h.call(0.0, -r) + h.call(0.0, r)) * 0.25
		if q[0] in FLAT:
			b = b * Basis(Vector3.BACK, PI * 0.5)
			y -= Goods.list[q[0]].low[0]
		goods.put(q[0], Transform3D(b, Vector3(q[1], y, q[2]))).sleeping = true  # until somebody touches it
	main.craft.finds.clear()


func full() -> float:  # cubic metres
	var sum := 0.0
	for kind: String in inside:
		sum += inside[kind] * Goods.room(kind)
	for a in acts:
		if a.what == "in" and a.mine:
			sum += Goods.room(a.good.kind)
	sum += main.craft.held.room()  # what is in the hand keeps its place
	return sum


func size() -> float:
	return holds_up_to(main.ritual.holds)


func may() -> bool:
	var r: Node3D = main.ritual
	var rite: bool = r.s > 0.0 or r.t > 0.0 and r.t != r.Gestures.SEALS
	return (
		not main.walker.held
		and main.walker.rides == null
		and not main.menu.open
		and not main.menu.typing
		and not rite
		and not main.craft.on()
	)


func busy() -> bool:  # the hand belongs to the void: no word is thrown meanwhile
	return down >= HOLD or open > 0.0 or main.craft.on()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.physical_keycode == KEY_F and not e.echo:
		if e.pressed and may():
			down = 0.0
		elif not e.pressed and down >= 0.0:
			if down < HOLD and may():
				store()
			down = -1.0


func _input(e: InputEvent) -> void:  # inside, the mouse turns the eyes there, not the body
	if open == 0.0 or not may():
		return
	if e is InputEventMouseMotion and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or main.menu.testing):
		space.turn(e.relative)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or main.menu.testing):
		clicked = clicked or e.button_index == MOUSE_BUTTON_LEFT and e.pressed
		get_viewport().set_input_as_handled()


func tick(dt: float) -> void:  # after the walker, the body, the ritual and the words
	var cam: Camera3D = main.walker.cam
	if down >= 0.0:
		down += minf(dt, 0.05)  # a picture that hangs makes no long press out of a short one
		if not may():
			down = -1.0
	var before := open
	open = move_toward(open, 1.0 if down >= HOLD else 0.0, minf(dt, 0.05) / (IN if down >= HOLD else BACK))
	if before == 0.0 and open > 0.0:
		gate.say("opens", -5.0, 0.86)
		gate.say("hums")
		looked = looked or not inside.is_empty()
	if before == 1.0 and open < 1.0:
		gate.say("shuts", -7.0, 1.1)
	if open == 0.0 and before > 0.0:
		gate.voices["hums"].stop()
	since += dt
	_find()
	_look_in(cam, dt)
	main.walker.rooted = main.walker.rooted or open > 0.0 or main.craft.on()
	for a: Act in acts.duplicate():
		_go(a, dt)
	if open > 0.0:
		since = 0.0
	glow = move_toward(glow, 1.0 if since < 0.55 else 0.0, dt * (7.0 if since < 0.55 else 1.6))
	var me: Node3D = main.me
	if since < 0.62:
		me.pose = "void"
		me.seals = 0.0
	me.word(glow)
	if glow > 0.0:
		me.shine(me.palms()[1] + cam.global_basis.y * 0.03, glow * 0.7, COLOR)
	_tell(cam, dt)


func _find() -> void:  # the thing the eyes rest on
	var was := target
	target = null
	if open == 0.0 and down < HOLD and may():
		var cam: Camera3D = main.walker.cam
		var from := cam.global_position
		var ahead := -cam.global_basis.z
		var best := 1.0
		var q := PhysicsRayQueryParameters3D.create(from, from + ahead * REACH, 1 | main.ROCK | Goods.LAYER, [main.walker.get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit and hit.collider is Goods.Good and not hit.collider.taken:
			target = hit.collider
		for g in goods.loose if target == null else ([] as Array[Goods.Good]):  # none exactly there: the nearest to the middle of the picture
			var to := g.center() - from
			var away := to.length()
			var half_ := Goods.size(g.kind).length() * 0.5
			if away - half_ > REACH or g.taken:
				continue
			var off := ahead.angle_to(to) / (atan(half_ * 0.62 / maxf(away, 0.3)) + 0.05)
			if off < best and _free(from, g):
				best = off
				target = g
	if was != target:
		if is_instance_valid(was):
			was.tell(&"chosen", 0.0)
		if target:
			target.tell(&"chosen", 1.0)


func _free(from: Vector3, g: Goods.Good) -> bool:  # nothing solid between
	var q := PhysicsRayQueryParameters3D.create(from, from.lerp(g.center(), 0.9), 1 | main.ROCK, [main.walker.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _tear() -> Tear:
	if not spare.is_empty():
		return spare.pop_back()
	var t := Tear.new()
	add_child(t)
	return t


func store() -> void:
	if target == null and main.craft.held.on():
		main.craft.held.leave()
		return
	since = 0.0
	if target == null or target.taken:  # taken: a friend was faster by a blink
		return
	var g := target
	var s := Goods.size(g.kind)
	var eye: Vector3 = main.walker.cam.global_position
	var fits := full() + Goods.room(g.kind) <= size()
	if not fits and not share.mine(g):
		return
	var a := Act.new()
	a.good = g
	a.what = "in" if fits else "full"
	if fits:
		share.take(g)
	_draws_in(a, eye)
	target = null


func _draws_in(a: Act, eye: Vector3) -> void:  # eye: of whoever stores it
	var g := a.good
	var s := Goods.size(g.kind)
	g.laid = false
	goods.stir(g)
	a.tear = _tear()
	a.long = clampf(0.95 + 0.30 * s.length(), 1.0, 1.6)
	var c := g.center()
	var back := (c - eye) * Vector3(1, 0.35, 1)
	back = back.normalized() * (minf(s.x, s.z) * 0.5 + 0.12)
	a.at = c + back
	var half_ := _wound(g.global_basis, s, eye - c)
	a.at.y = maxf(a.at.y, main.ground_at(a.at.x, a.at.z) + half_.y * 0.82)
	a.tear.put(a.at, eye, half_, luck.randf() * 40.0)
	a.tear.age = 0.0
	g.freeze = true
	g.taken = true
	g.collision_layer = 0
	g.tell(&"chosen", 0.0)
	acts.append(a)
	var deep := clampf(1.25 - 0.22 * s.length(), 0.72, 1.2)
	if a.what == "in":
		a.tear.say("opens", 0.0, deep)
	else:
		a.tear.say("refuses", 0.0, deep)


func sees_in(g: Goods.Good, eye: Vector3) -> void:  # a friend stores it
	for a in acts:
		if a.good == g:  # I was a blink too late, and it is already on its way
			return
	var a := Act.new()
	a.good = g
	a.what = "in"
	a.mine = false
	_draws_in(a, eye)


func lost(g: Goods.Good) -> void:  # it is no longer in the world of the host
	if not acts.any(func(a: Act) -> bool: return a.good == g):
		goods.drop(g)


# A little more than the thing needs, as the eye sees it: half its width and half its height
func _wound(b: Basis, s: Vector3, to_eye: Vector3) -> Vector2:
	var side := Vector3.UP.cross(to_eye).normalized()
	var wide := absf(side.dot(b.x)) * s.x + absf(side.dot(b.y)) * s.y + absf(side.dot(b.z)) * s.z
	var high := absf(b.x.y) * s.x + absf(b.y.y) * s.y + absf(b.z.y) * s.z
	return Vector2(maxf(wide, 0.16), maxf(high, 0.24)) * Vector2(0.62, 0.74)


func _pull(a: Act, much: float) -> void:
	var s := Goods.size(a.good.kind)
	var form: Basis = a.tear.global_basis
	var lies := s.x > s.y * 1.6
	var along := form.x.normalized() if lies else form.y.normalized()
	for m in a.good.parts:
		m.set_instance_shader_parameter(&"pull", Vector4(a.at.x, a.at.y, a.at.z, much))
		m.set_instance_shader_parameter(&"axis", Vector4(along.x, along.y, along.z, s.length() * 0.5))


func _go(a: Act, dt: float) -> void:
	a.age += dt
	var u := a.age / a.long
	var t := a.tear
	t.flash = 0.0
	if a.what == "in":
		since = 0.0 if u < 0.8 and a.mine else since
		t.gape = smoothstep(0.0, 0.26, u) * (1.0 - smoothstep(0.80, 0.94, u))
		t.flash = exp(-maxf(u - 0.86, 0.0) * 18.0) * smoothstep(0.76, 0.86, u) + 0.5 * exp(-u * 16.0)
		_pull(a, pow(clampf((u - 0.16) / 0.68, 0.0, 1.0), 1.25))
		if a.told == 0 and a.age > 0.82 * a.long - 0.67:
			a.told = 1
			t.say("swallows")
		if a.told == 1 and a.age > 0.92 * a.long - 0.05:
			a.told = 2
			t.say("shuts")
		if u >= 0.84:
			a.good.visible = false
		if u >= 1.0 and (not a.mine or a.good.given != 0):
			if a.mine and a.good.given == 1:
				inside[a.good.kind] = inside.get(a.good.kind, 0) + 1
				stored += 1
			elif a.mine:
				refuse("Somebody else has it")
			goods.drop(a.good)
			_end(a)
	elif a.what == "full":
		since = 0.0
		var there := smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(0.42, 0.6, u))
		t.gape = 0.42 * there * (0.9 + 0.1 * sin(a.age * 70.0))
		_pull(a, 0.24 * there)
		if u >= 0.62:
			_pull(a, 0.0)
			_let_go(a.good, (main.walker.cam.global_position - a.at).normalized() * 1.2 + Vector3.UP * 1.4)
			_end(a)
	else:
		since = 0.0 if u < 0.5 and a.mine else since
		t.gape = smoothstep(0.0, 0.22, u) * (1.0 - smoothstep(0.62, 0.86, u))
		t.flash = 0.6 * exp(-u * 14.0) + exp(-maxf(u - 0.80, 0.0) * 18.0) * smoothstep(0.7, 0.80, u)
		if a.sunk < 1.0:
			var out := smoothstep(0.12, 0.46, u)
			_pull(a, 1.0 - out)
			a.good.visible = u > 0.13
			var sunk := smoothstep(0.30, 0.72, u)
			a.good.global_position += a.fly * (sunk - a.sunk)
			a.sunk = sunk
			if u >= 0.72:
				_pull(a, 0.0)
				a.good.collision_layer = Goods.LAYER
				a.good.laid = true
				a.good.taken = false
				a.good.reset_physics_interpolation()
		if a.told == 0 and a.age > 0.80 * a.long - 0.05:
			a.told = 1
			t.say("shuts", -4.0, 1.1)
		if u >= 1.0:
			_end(a)
	t.show_now(dt)


func _let_go(g: Goods.Good, fly: Vector3) -> void:
	g.collision_layer = Goods.LAYER
	g.taken = false
	g.freeze = false
	g.reset_physics_interpolation()
	g.linear_velocity = fly
	g.angular_velocity = (
		Vector3(luck.randf_range(-1, 1), luck.randf_range(-1, 1), luck.randf_range(-1, 1)) * clampf(6.0 / g.mass, 0.3, 2.2)
	)


func _end(a: Act) -> void:
	a.tear.gape = 0.0
	a.tear.show_now(0.0)
	acts.erase(a)
	spare.append(a.tear)


func refuse(why: String) -> void:  # and says why
	gate.say("refuses", -4.0, 1.2)
	no = why
	no_for = 2.0


func throw_out(kind: String) -> void:  # it comes out a little above the place where one looked, and sinks down on it. A tool comes into the hand
	if kind in main.craft.held.KINDS:
		main.craft.held.take(kind)
		return
	var s := Goods.size(kind)
	var flat := kind in FLAT
	var b := Basis(Vector3.UP, main.walker.turn + luck.randf_range(-0.25, 0.25)) * (Basis(Vector3.BACK, PI * 0.5) if flat else Basis())
	var high := s.x if flat else s.y
	var eye: Vector3 = main.walker.cam.global_position
	var half_ := maxf(s.y if flat else s.x, s.z) * 0.5
	var at := _spot(half_)
	var b_up := _slope(at, half_)
	b = Basis(Quaternion(Vector3.UP, b_up)) * b  # it stands as the ground does, or a wardrobe would fall over
	at += b_up * high * 0.5  # exactly there it will lie
	var rest := at
	at += Vector3.UP * RISE
	var a := Act.new()
	a.what = "out"
	a.at = at
	a.fly = rest - at
	main.craft.press(at)
	a.good = goods.put(kind, Transform3D(b, at - b * Goods.middle(kind)))
	a.good.comes = a.fly
	_brings_out(a, space.eye.global_position if space.out else eye)


func sees_out(g: Goods.Good, eye: Vector3) -> void:  # a friend lays it down: it lies where it will lie
	var a := Act.new()
	a.what = "out"
	a.mine = false
	a.good = g
	a.fly = Vector3.DOWN * RISE
	g.global_position -= a.fly
	g.reset_physics_interpolation()
	a.at = g.global_transform * Goods.middle(g.kind)
	_brings_out(a, eye)


func _brings_out(a: Act, from: Vector3) -> void:
	var s := Goods.size(a.good.kind)
	a.tear = _tear()
	a.long = clampf(0.85 + 0.2 * s.length(), 0.9, 1.3)
	a.good.freeze = true
	a.good.taken = true
	a.good.collision_layer = 0
	a.good.visible = false
	a.tear.put(a.at, from, _wound(a.good.global_basis, s, from - a.at), luck.randf() * 40.0)
	a.tear.age = 0.0
	_pull(a, 1.0)
	a.tear.say("opens", -2.0, clampf(1.35 - 0.22 * s.length(), 0.8, 1.3))
	acts.append(a)


func _spot(half_: float) -> Vector3:  # where one looks, or the nearest free place beside it
	var w: CharacterBody3D = main.walker
	var space_ := get_world_3d().direct_space_state
	var eye := w.position + Vector3.UP * 1.6
	var way := Basis(Vector3.UP, w.turn) * (Basis(Vector3.RIGHT, w.tilt) * Vector3.FORWARD)
	var near := 0.75 + half_
	var q := PhysicsRayQueryParameters3D.create(eye, eye + way * 4.0, 1 | main.ROCK, [w.get_rid()])
	var hit := space_.intersect_ray(q)
	var to: Vector3 = (hit.position - w.position if hit else way * 9.0) * Vector3(1, 0, 1)
	var ahead := Basis(Vector3.UP, w.turn) * Vector3.FORWARD
	to = to.normalized() * clampf(to.length(), near, FAR + half_) if to.length() > 0.2 else ahead * near
	if not hit:  # they look at the sky or far away
		to = ahead * (near + 0.6)
	var best := w.position + ahead * near
	for k in 90:
		var a := k * 2.39996
		var p := w.position + to + Vector3(cos(a), 0, sin(a)) * 0.13 * sqrt(float(k))
		if Vector2(p.x - w.position.x, p.z - w.position.z).length() < near - 0.15:
			continue
		var top := eye.y - 0.1
		q = PhysicsRayQueryParameters3D.create(Vector3(p.x, top, p.z), Vector3(p.x, top - 4.0, p.z), 1 | main.ROCK, [w.get_rid()])
		var under := space_.intersect_ray(q)
		if under.is_empty() or under.normal.y < 0.7:
			continue
		p = under.position
		if goods.loose.any(func(g: Goods.Good) -> bool: return _touches(g, p, half_)):
			continue
		q = PhysicsRayQueryParameters3D.create(eye, p + Vector3.UP * 0.15, 1 | main.ROCK, [w.get_rid()])
		if space_.intersect_ray(q).is_empty():  # not behind a wall
			return p
		best = w.position + ahead * near
	return Vector3(best.x, main.craft._floor(best.x, best.z), best.z)


func _slope(p: Vector3, half_: float) -> Vector3:
	var r := maxf(half_, 0.1)
	var h := func(x: float, z: float) -> float: return main.craft._floor(p.x + x, p.z + z)
	var up := Vector3(h.call(-r, 0.0) - h.call(r, 0.0), 2.0 * r, h.call(0.0, -r) - h.call(0.0, r)).normalized()
	return up if up.y > 0.85 else Vector3.UP  # an edge is no slope


func _touches(g: Goods.Good, p: Vector3, half_: float) -> bool:
	var c := g.center()
	var s := Goods.size(g.kind)
	var b := g.global_basis
	var x := absf(b.x.x) * s.x + absf(b.y.x) * s.y + absf(b.z.x) * s.z
	var z := absf(b.x.z) * s.x + absf(b.y.z) * s.y + absf(b.z.z) * s.z
	var off := Vector2(maxf(absf(c.x - p.x) - x * 0.5, 0.0), maxf(absf(c.z - p.z) - z * 0.5, 0.0))
	return off.length() < half_ + 0.03 and absf(c.y - p.y) < 1.5


func _look_in(cam: Camera3D, dt: float) -> void:
	space.tick(dt, open, inside)
	# whoever looks from outside sees the player stand before a tear of their own
	gate.gape = smoothstep(0.55, 0.75, open)
	gate.flash = 0.0
	if gate.gape > 0.0:
		var ahead := -Basis(Vector3.UP, main.walker.turn).z
		gate.put(cam.global_position + ahead * 0.95 + Vector3.DOWN * 0.12, cam.global_position, Vector2(0.30, 0.46), 3.0)
	gate.show_now(dt)
	var was := chosen
	chosen = space.chosen.kind if space.chosen else ""
	if chosen != was and chosen != "" and was != "" and open == 1.0:
		gate.say("swallows", -22.0, 2.4)
	if clicked and open > 0.8 and space.chosen:
		clicked = false
		space.take(space.chosen)
		gate.say("swallows", -4.0, 1.25)
		inside[chosen] -= 1
		if inside[chosen] == 0:
			inside.erase(chosen)
	if open == 0.0:
		clicked = false


func _number(x: float) -> String:
	return "%.2f" % x if x < 1.0 else "%.1f" % x


func _tell(cam: Camera3D, dt: float) -> void:
	var wide: Vector2 = says.get_viewport_rect().size
	var on := 0.0
	if open > 0.0:
		on = smoothstep(0.8, 1.0, open)
		says.text = "The void is empty" if inside.is_empty() and space.chosen == null else ""
		says.position = Vector2(wide.x * 0.5 - 350, wide.y * 0.62)
		if space.chosen:
			var many: int = inside.get(chosen, 0)
			says.text = Goods.list[chosen].says + ("   x %d" % many if many > 1 else "")
			var p := space.under(space.chosen)
			says.position = Vector2(clampf(p.x, 200.0, wide.x - 200.0) - 350, clampf(p.y, 60.0, wide.y - 130.0))
		count.text = "%s of %d m³" % [_number(full()), roundi(size())]
	elif no_for > 0.0:
		no_for -= dt
		says.text = no
		count.text = ""
		says.position = Vector2(wide.x * 0.5 - 350, wide.y * 0.62)
		on = 1.0
	elif not main.craft.on():
		var refused := acts.any(func(a: Act) -> bool: return a.what == "full")
		if refused:
			says.text = "The void is full"
			count.text = "%s of %d m³" % [_number(full()), roundi(size())]
			on = 1.0
		elif target and stored < 3:
			says.text = "F   store"
			count.text = Goods.list[target.kind].says
			on = 1.0
		elif stored > 0 and not looked and acts.is_empty():
			says.text = "Hold F   look into the void"
			count.text = ""
			on = 1.0
		says.position = Vector2(wide.x * 0.5 - 350, wide.y * 0.62)
	count.position = says.position + Vector2(0, 38) if open == 0.0 else Vector2(wide.x * 0.5 - 350, wide.y - 74.0)
	for l: Label in [says, count]:
		l.modulate.a = move_toward(l.modulate.a, on, dt * 6.0)


func warm() -> void:  # behind the loading picture: every part of it is drawn once, or the first time would stop the game for a moment
	var cam: Camera3D = main.walker.cam
	var ahead: Vector3 = cam.global_position - cam.global_basis.z * 3.0
	gate.put(ahead, cam.global_position, Vector2(0.3, 0.46), 3.0)
	gate.gape = 1.0
	gate.show_now(0.0)
	var some: Array[Goods.Good] = []
	for kind: String in Goods.list:
		var g := goods.put(kind, Transform3D(Basis(), ahead), true)
		g.freeze = true
		some.append(g)
	var all := {}
	for kind: String in Goods.list:
		all[kind] = 1
	for deep: float in [0.3, 0.8, 0.9, 1.0]:
		space.tick(0.02, deep, all)
		if deep == 0.8:
			for t in space.things:
				t.gone = true
				space.take(t)
		await RenderingServer.frame_post_draw
	space.tick(0.02, 0.0, all)
	for g in some:
		goods.drop(g)
	gate.gape = 0.0
	gate.show_now(0.0)
