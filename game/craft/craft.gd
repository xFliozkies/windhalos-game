extends Node3D
# Making things by hand (materials/CRAFTING.md). Whatever lies together on the ground and can become something says so when one looks at it: "stone axe, E". Nothing happens by itself.
# E, and one kneels down before it; as long as the left button is held the hands work. Let go, and they rest; walk away, and it stays lying there as far as it has come, until one goes on.
# The movement of the hands and of the things is worked out beforehand (tools/craft/): NAME.json what belongs to it, NAME.bin every moment, NAME_props.bin the things as they change.
const Goods := preload("../hom/goods.gd")
const Quality := preload("../quality.gd")
const Axe := preload("axe.gd")
const Twist := preload("twist.gd")
const Pull := preload("pull.gd")
const Pick := preload("pick.gd")
const Finds := preload("finds.gd")
const Held := preload("held.gd")
const Cut := preload("cut.gd")
const Tally := preload("tally.gd")
const KNEELS := 0.85  # seconds down, and up again
const FLOWS := 0.8  # seconds until everything lies where the hands need it
const TOGETHER := 1.2  # metres: what lies so near to the thing one looks at belongs together
const LOOKS := 0.1  # seconds between two looks for it
const REACH := 3.6  # metres from which one can go on with something begun
const AHEAD := 0.65  # metres before the knees the work lies
const PACE := 1.3  # so much faster than it was worked out
const WIDE := 50.0  # field of view at work: that of the hands
const STEEP := 0.42  # tangent: on steeper land nobody can work
const LOOK := Vector2(0.30, 0.22)  # how far one can look round meanwhile
const LEAVES := [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE, KEY_F, KEY_E]
var main: Node3D
var pull: Pull  # a branch of the tree
var pick: Pick  # long grass
var takes := []  # both of them: what bare hands take out of the land (reach.gd)
var finds: Finds  # stones along the path
var held: Held  # a tool in the hand
var cut: Cut  # what an axe does to the tree
var book := {}  # name of the thing: what belongs to it
var works := {}  # name: the movement that makes it (work.gd)
var begun := {}  # name: seconds of work already done. It lies there
var stands := {}  # thing the work needs: another thing that does its part. Any second stone is good enough to strike with (director, 2026-12-27)
var offer := {}  # what could be made of the things one looks at: name, have (the things), miss (what is still needed), at (where)
var since := 0.0  # seconds since the last look
var told := 0.0  # how clearly the offer is written there
var from: Array[Transform3D] = []  # where head, handle, cord, coil and stone lay before the hands took them
var now := ""  # what is being made
var s := 0.0  # seconds of it
var near := 0.0  # 0 one stands, 1 one kneels
var flow := 0.0  # 0 everything lies as it lay, 1 it is where the hands need it
var goal := Vector3.ZERO  # where one kneels, and which way
var yaw := 0.0
var pace := 0.0
var holds := false  # the button
var bed := Vector3.ZERO  # where the plants are pressed down, how much, and where they should be
var bed_to := Vector3.ZERO
var flat := 0.0
var door := false  # a door or a lid stands before the player: E belongs to it (town/hands.gd)
var leaving := false
var idle := 0.0
var look := Vector2.ZERO
var foot := Transform3D.IDENTITY  # where one kneels: y is upright on the land
var voices := {}
var says := Label.new()
var small := Label.new()


func _init(m: Node3D) -> void:
	main = m
	name = "Craft"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	Goods.read()
	for w: Node3D in [Axe.new(self, "stone_axe"), Twist.new(self, "cord_coil")]:
		add_child(w)
		works[w.what] = w
		book[w.what] = w.book
	pull = Pull.new(main, self, "pull")
	pick = Pick.new(main, self, "pick")
	takes = [pull, pick]
	for t: Node3D in takes:
		add_child(t)
	finds = Finds.new(main)
	add_child(finds)
	held = Held.new(main, self)
	add_child(held)
	cut = Cut.new(main, self)
	add_child(cut)
	var layer := CanvasLayer.new()
	layer.layer = 41
	add_child(layer)
	layer.add_child(Tally.new(main, self))
	for l: Label in [says, small]:
		l.add_theme_font_override("font", main.menu.font)
		l.add_theme_font_size_override("font_size", 30 if l == says else 21)
		l.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0, 0.96))
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size = Vector2(900, 40)
		l.modulate.a = 0.0
		layer.add_child(l)


# ---- what the void asks
func on() -> bool:
	return now != "" or taking() != null


func taking() -> Node3D:  # the one whose hands are at work
	for t: Node3D in takes:
		if t.on():
			return t
	return null


func closer() -> float:  # degrees the field of view is narrower
	return (main.hom.space.FOV - WIDE) * smoothstep(0.0, 1.0, maxf(near, maxf(pull.near, pick.near)))


func _process(dt: float) -> void:  # the offer, written over the things
	var cam: Camera3D = main.walker.cam if main.walker else null
	if cam == null or on():
		return
	var there: bool = not offer.is_empty() and main.hom.may() and main.hom.open == 0.0 and main.hom.no_for <= 0.0
	var at: Vector3 = offer.at + Vector3.UP * 0.34 if there else Vector3.ZERO
	there = there and not cam.is_position_behind(at)
	if there:
		var wide_: Vector2 = says.get_viewport_rect().size
		var p := cam.unproject_position(at).clamp(Vector2(220, 60), wide_ - Vector2(220, 160))
		says.position = Vector2(p.x - 450, p.y - 40)
		small.position = says.position + Vector2(0, 40)
		if offer.has("by"):
			says.text = offer.says
			small.text = "Hold the left mouse button"
		else:
			_name()
	told = move_toward(told, 1.0 if there else 0.0, dt * 6.0)
	says.modulate.a = told
	small.modulate.a = told


func _name() -> void:
	says.text = book[offer.name].says.left(1).to_upper() + book[offer.name].says.substr(1)
	small.text = "E   go on" if not offer.have else "E   make it"
	if offer.miss:
		small.text = "needs " + ", ".join(offer.miss)
	elif offer.get("waits", false):  # the hands have only one work at a time
		small.text = "something else is not finished yet"


func _look(dt: float) -> void:  # does what lies together there make something?
	since += dt
	if since < LOOKS:
		return
	since = 0.0
	offer = {}
	for t: Node3D in takes:
		t.watch()
	cut.watch()
	if not main.hom.may() or main.hom.busy() or main.walker.using:  # E belongs to the quest, if it offers something here
		return
	var cam: Camera3D = main.walker.cam
	for n: String in begun:  # something begun lies there
		var c := (from[0].origin + from[1] * Vector3(0, 0.3, 0)) * 0.5
		var to := c - cam.global_position
		if to.length() < REACH and (-cam.global_basis.z).angle_to(to) < 0.30:
			offer = {"name": n, "have": [], "miss": [], "at": c}
			return
	var target: Variant = main.hom.target
	if is_instance_valid(target):
		offer = find(target)
	else:
		for t: Node3D in takes:
			var l: RefCounted = t.find()
			if l:
				offer = {"by": t, "spot": l, "says": t.SAYS, "at": l.foot * t.MIDDLE}
				return


func find(target: Goods.Good) -> Dictionary:  # the thing one looks at and whatever lies beside it. Two that belong together are enough to say what is still missing
	var by := {}  # name: the things of it, the nearest first
	var middle := target.center()
	for g: Goods.Good in main.hom.goods.loose:
		if not g.taken and g.center().distance_squared_to(middle) < TOGETHER * TOGETHER:
			if not by.has(g.kind):
				by[g.kind] = []
			by[g.kind].append(g)
	for n: String in book:
		var needs: Dictionary = book[n].needs.merged(book[n].with)
		if not needs.has(target.kind):
			continue
		var have := []
		var miss := []
		var does := {}  # thing: whose part it does
		var sum := Vector3.ZERO
		for kind: String in needs:
			var some: Array = by.get(kind, [])
			some.sort_custom(
				func(a: Goods.Good, b: Goods.Good) -> bool:
					return a.center().distance_squared_to(middle) < b.center().distance_squared_to(middle)
			)
			some = some.slice(0, needs[kind])
			var other: String = book[n].get("or", {}).get(kind, "")
			for g: Goods.Good in by.get(other, []):
				if some.size() < needs[kind] and not g in have:
					some.append(g)
			for g: Goods.Good in some:
				does[g] = kind
			have.append_array(some)
			if some.size() < needs[kind]:
				var less: int = needs[kind] - some.size()
				var word := _word(n, kind, by) if needs[kind] == 1 else "%d more %s" % [less, Goods.list[kind].says]
				if not word in miss:
					miss.append(word)
		if have.size() < 2:
			continue
		for g: Goods.Good in have:
			sum += g.center()
		return {"name": n, "have": have, "does": does, "miss": miss, "at": sum / have.size(), "waits": not begun.is_empty()}
	return {}


func _word(n: String, kind: String, by: Dictionary) -> String:  # what is missing, so that one knows which one to look for
	var or_: Dictionary = book[n].get("or", {})
	if or_.has(kind):
		return Goods.list[or_[kind]].says  # only "stone", never "second stone" (director, 2026-12-27)
	if kind in or_.values() and by.has(or_.find_key(kind)):
		return "bigger " + Goods.list[kind].says
	return Goods.list[kind].says


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.physical_keycode == KEY_E and e.pressed and not e.echo and offer.has("name"):
		if on() or door or not main.hom.may():
			return
		since = LOOKS
		_look(0.0)  # as it lies there now
		if not offer.has("name"):
			return
		if offer.miss or offer.get("waits", false):
			main.hom.gate.say("refuses", -8.0, 1.2)
		else:
			begin(offer.name, offer.have)


# ---- kneeling down
func _floor(x: float, z: float, y: float = main.walker.position.y) -> float:  # the land, or a floor over it
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, y + 0.8, z), Vector3(x, y - 1.2, z), 1 | main.ROCK, [main.walker.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else main.ground_at(x, z)


func _place(p0: Vector3, turn: float, but: Array[RID]) -> String:  # finds the ground to kneel on. -> why not, or nothing
	var w: CharacterBody3D = main.walker
	if not w.is_on_floor() or main.depth_at(p0.x, p0.z) > 0.05:
		return "Not here"
	var b := Basis(Vector3.UP, turn)
	var lies := ground(p0, turn)
	var up: Vector3 = lies[1]
	if Vector2(up.x, up.z).length() / up.y > STEEP:
		return "Too steep here"
	var eye: Vector3 = p0 + Vector3.UP * 0.75
	but.append(w.get_rid())
	for x: float in [-0.35, 0.0, 0.35]:
		var q := PhysicsRayQueryParameters3D.create(eye, eye + b * Vector3(x, 0.0, -1.0), 1 | main.ROCK | Goods.LAYER, but)
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return "No room here"
	foot = lies[0]
	return ""


func ground(p0: Vector3, turn: float) -> Array:  # -> how one kneels there, and what is upright on the land
	var b := Basis(Vector3.UP, turn)
	var at := func(x: float, ahead: float) -> Vector3:
		var p: Vector3 = p0 + b * Vector3(x, 0, -ahead)
		return Vector3(p.x, _floor(p.x, p.z, p0.y), p.z)
	var l: Vector3 = (at.call(-0.3, 0.45) + at.call(-0.3, 0.75)) * 0.5
	var r: Vector3 = (at.call(0.3, 0.45) + at.call(0.3, 0.75)) * 0.5
	var far: Vector3 = (at.call(-0.25, 0.85) + at.call(0.25, 0.85)) * 0.5
	var by: Vector3 = (at.call(-0.25, 0.35) + at.call(0.25, 0.35)) * 0.5
	var up := (r - l).cross(far - by).normalized()
	if up.y < 0.0:
		up = -up
	var middle := (l + r) * 0.5
	var ahead := (b * Vector3.FORWARD).slide(up).normalized()
	return [Transform3D(Basis(ahead.cross(up), up, -ahead), middle - ahead * 0.6), up]


func begin(n: String, have: Array) -> void:  # have: the things that lie there. None: one goes on with what was begun
	var w: CharacterBody3D = main.walker
	var middle: Vector3 = offer.at
	var way := (middle - w.position) * Vector3(1, 0, 1)
	yaw = atan2(-way.x, -way.z) if way.length() > 0.25 else w.turn
	var b := Basis(Vector3.UP, yaw)
	goal = middle - b * Vector3(0, 0, -AHEAD)
	goal.y = _floor(goal.x, goal.z)
	var but: Array[RID] = []
	for g: Goods.Good in have:
		but.append(g.get_rid())
	var why := _place(goal, yaw, but)
	if why != "":
		main.hom.refuse(why)
		return
	if not begun.has(n):
		var lie := {}
		stands.clear()
		main.hom.share.work(n, have)
		for g: Goods.Good in have:
			var kind: String = offer.get("does", {}).get(g, g.kind)
			if kind != g.kind:
				stands[kind] = g.kind
			if not lie.has(kind):
				lie[kind] = []
			lie[kind].append(g.get_global_transform_interpolated())
			main.hom.goods.drop(g)
		var kinds: Array = book[n].parts
		from.clear()
		for i in kinds.size():
			from.append(lie[kinds[i]][maxi(_own(n, i), 0)])
		begun[n] = 0.0
	offer = {}
	bed_to = foot * Vector3(0, 0, -0.50)
	now = n
	s = begun[n]
	near = 0.0
	flow = 0.0
	pace = 0.0
	idle = 0.0
	holds = false
	leaving = false
	look = Vector2.ZERO


func _own(n: String, i: int) -> int:  # which of the things of its kind part i of the work is. -1: it belongs to one that was counted before, as the cord on the axe to its coil
	var kinds: Array = book[n].parts
	var k := kinds.slice(0, i).count(kinds[i])
	return k if k < int(book[n].needs.merged(book[n].with)[kinds[i]]) else -1


var gaps: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  # only the arms of others can be too short (seen.gd)
var less := []  # what a friend has taken from under the hands


func lost(kind: String) -> void:  # a friend was faster and has one of the things: the rest lies there again
	less.append(kind)
	main.hom.refuse("Somebody else has it")
	leaving = true


func clear() -> void:  # a new beginning: nothing half made is left
	if now != "":
		_end(true)
	for t: Node3D in takes:
		t.clear()
	begun.clear()
	offer = {}
	_hide()


func give(n: String) -> String:  # the developer tool: everything for it lies before the player, and the hands begin. -> why not, or nothing
	var w: CharacterBody3D = main.walker
	clear()
	var why := _place(w.position, w.turn, [])
	if why != "":
		return why
	now = n
	var m := _first()
	var at: Array[Transform3D] = works[n].wanted(m, _eyes(m[works[n].lean]))
	now = ""
	var have := []
	var kinds: Array = book[n].parts
	for i in kinds.size():
		if _own(n, i) >= 0:
			have.append(main.hom.goods.put(kinds[i], at[i]))
			have[-1].sleeping = true
	offer = {"name": n, "have": have, "miss": [], "at": foot * Vector3(0, 0, -AHEAD)}
	begin(n, have)
	return ""


func _physics_process(dt: float) -> void:  # the feet go to where one kneels
	if now == "" or near == 1.0 or leaving:
		return
	var w: CharacterBody3D = main.walker
	var step := ((goal - w.position) * Vector3(1, 0, 1)).limit_length(2.4 * dt)
	var up := Vector3.UP * 0.25
	if step.length() > 0.001 and not w.test_move(w.global_transform.translated(up), step):
		w.position += step
		w.position.y = maxf(w.position.y, _floor(w.position.x, w.position.z))


func _input(e: InputEvent) -> void:
	if now == "" or main.menu.open or main.menu.typing or main.hom.open > 0.0:
		return
	var mine: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or main.menu.testing
	if e is InputEventMouseMotion and mine:
		look = (look - e.relative * 0.0012).clamp(Vector2(-LOOK.x, -0.03), LOOK)  # not lower: there the arms end
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and mine:
		if e.button_index == MOUSE_BUTTON_LEFT:
			holds = e.pressed
		get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in LEAVES:
		if near == 1.0 and not leaving:
			_rests()
			leaving = true
		get_viewport().set_input_as_handled()


# ---- every picture, after the walker has moved its eyes and before the body follows them
func tick(dt: float) -> void:
	var w: CharacterBody3D = main.walker
	var t := taking()
	if t:
		_press(minf(dt, 0.05))
		t.tick(dt)
		return
	if now == "":
		door = w.at_hand
		_press(minf(dt, 0.05))
		_look(dt)
		w.at_hand = door or offer.has("name")  # then E does not show their God Shard
		return
	dt = minf(dt, 0.05)
	if main.menu.open or main.menu.typing:
		holds = false
	if main.life and main.life.dead():
		if not leaving:
			_rests()
		leaving = true
	var ends: float = (book[now].moments - 1) / book[now].rate
	var done := s >= ends
	near = move_toward(near, 0.0 if (leaving and flow == 0.0) or done else 1.0, dt / KNEELS)
	if not done:
		flow = move_toward(flow, 0.0 if leaving else (1.0 if near > 0.2 else 0.0), dt / FLOWS)
	pace = move_toward(pace, PACE if holds and flow == 1.0 and near == 1.0 and not leaving else 0.0, dt * 9.0)
	idle = 0.0 if holds else idle + dt
	var was := s
	s = minf(s + pace * dt, ends)
	if not leaving:
		begun[now] = s
	_hear(was)
	var m := _moment()
	var eye := _eyes(m[works[now].lean])
	var cam: Camera3D = main.walker.cam
	var u := smoothstep(0.0, 1.0, near)
	if near < 1.0 and not leaving and not done:
		w.turn = lerp_angle(w.turn, yaw, 1.0 - exp(-dt * 7.0))
		w.tilt = lerpf(w.tilt, -atan2(1.6, AHEAD + 0.1), 1.0 - exp(-dt * 7.0))  # whoever gets up still looks at it
	var turned := Basis(Vector3.UP, look.x * u) * Basis(Vector3.RIGHT, look.y * u)
	var stood := cam.position.y
	cam.global_transform = Transform3D(
		Basis(cam.global_basis.get_rotation_quaternion().slerp((eye.basis * turned).get_rotation_quaternion(), u)),
		cam.global_position.lerp(eye.origin, u)
	)
	main.me.sunk = maxf(stood - cam.position.y, 0.0)
	main.me.hands.transform = cam.global_transform.affine_inverse() * eye if near == 1.0 else Transform3D.IDENTITY
	main.me.hands.whole(near > 0.5)
	var works_: bool = flow > 0.35 and not done and not leaving
	main.me.pose = now if works_ else held.pose()
	main.me.seals = s if works_ else held.s
	_press(dt)
	_light(u)
	works[now].show_(m, eye, done)
	_tell(dt)
	if s >= ends and not done:
		works[now].finish(m, eye)
		main.hom.share.used(now)
		_hide()
		begun.erase(now)
	if leaving and flow == 0.0 and not done:
		_lay_down()
	if near == 0.0 and (leaving or done):
		_end(done)


func _first() -> PackedFloat32Array:  # how it begins
	return works[now].moments.slice(0, works[now].wide)


func _moment() -> PackedFloat32Array:
	var at := clampf(s * float(book[now].rate), 0.0, book[now].moments - 1.001)
	var k := int(at)
	var u := at - k
	var wide: int = works[now].wide
	var moments: PackedFloat32Array = works[now].moments
	var out := moments.slice(k * wide, (k + 1) * wide)
	for i in wide:
		out[i] = lerpf(out[i], moments[(k + 1) * wide + i], u)
	return out


func _eyes(lean: float) -> Transform3D:  # while one kneels. The same as ground() in tools/craft/stone_axe.py
	var h: float = book[now].eye
	return foot * Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(book[now].tilt)), Vector3(0, h - 0.75 * lean, -lean))


func _rests() -> void:  # they get up: from the hands everything goes back to the ground, and what holds together stays together
	var m := _moment()
	var w: Node3D = works[now]
	var at: Array[Transform3D] = w.wanted(m, _eyes(m[w.lean]))
	var first := _first()
	from = w.wanted(first, _eyes(first[w.lean]))
	w.rests(at, m)


func press(at: Vector3) -> void:  # grass and heather lie down where one works or lays something, and stay so until it is somewhere else
	if at.distance_to(bed_to) > 0.5:
		bed_to = at


func _press(dt: float) -> void:
	if bed.distance_to(bed_to) > 0.01:  # first those here get up
		flat = move_toward(flat, 0.0, dt * 3.0)
		if flat == 0.0:
			bed = bed_to
	else:
		flat = move_toward(flat, 1.0, dt * 1.6)
	RenderingServer.global_shader_parameter_set(&"kneels", Vector4(bed.x, bed.z, smoothstep(0.0, 1.0, flat), 1.15))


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


func _hide() -> void:
	for w: Node3D in works.values():
		w.hide_()


func _lay_down() -> void:  # nothing was done to them yet: they are things of the world again
	if s > 0.0:
		return
	var kinds: Array = book[now].parts
	for i in kinds.size():
		if begun.has(now) and _own(now, i) >= 0:
			var kind: String = stands.get(kinds[i], kinds[i])
			if kind in less:
				less.erase(kind)
				continue
			main.hom.goods.put(kind, from[i]).sleeping = true
	main.hom.share.used(now)
	less.clear()
	begun.erase(now)
	_hide()


func _end(done: bool) -> void:
	if done:
		begun.erase(now)
		_hide()
	works[now].quiet()
	now = ""
	main.me.sunk = 0.0
	main.me.hands.transform = Transform3D.IDENTITY
	main.me.hands.whole(false)
	main.me.pose = "away"
	main.me.seals = 0.0
	_light(0.0)
	told = 0.0
	since = 0.0
	for l: Label in [says, small]:
		l.modulate.a = 0.0


func _tell(dt: float) -> void:
	var wide_: Vector2 = says.get_viewport_rect().size
	says.position = Vector2(wide_.x * 0.5 - 450, wide_.y - 150.0)
	small.position = says.position + Vector2(0, 40)
	if near > 0.3:  # the offer over the things has gone
		says.text = "Hold the left mouse button"
		small.text = "W A S D   stop, and go on later"
	var show_ := flow == 1.0 and idle > (0.3 if s == 0.0 else 1.6) and not leaving
	for l: Label in [says, small]:
		l.modulate.a = move_toward(l.modulate.a, 1.0 if show_ else 0.0, dt * 5.0)


func _hear(was: float) -> void:  # the sounds of the work, at their moments
	for q: Array in book[now].sounds:
		if was < q[1] and s >= q[1]:
			say(q[0], foot * Vector3(0, 0.4, -0.5))
	for n: String in ["rub", "peel", "wrap", "wind", "twist"]:  # they stop when the hands stop
		if voices.has(n):
			voices[n].stream_paused = pace < 0.2
	works[now].hears(was)


const QUIET := {
	"grip": 8.0,
	"slide": 8.0,
	"crumbs": 15.0,
	"flakes": 15.0,
	"wrap": 15.0,
	"pick_up": 12.0,
	"put_down": 12.0,
	"cord": 15.0,
	"climb_grip": 25.0,
	"climb_step": 25.0,
	"climb_over": 25.0,
	"climb_sit": 25.0,
	"climb_let_go": 25.0
}  # metres: so far one hears them


func say(n: String, at: Vector3) -> void:
	if not voices.has(n):
		var p := AudioStreamPlayer3D.new()
		var some := AudioStreamRandomizer.new()  # stone never sounds twice alike
		some.random_pitch = 1.07
		for tail: String in ["", "_1", "_2", "_3", "_4", "_5", "_6"]:
			var file := "res://sound/craft/%s%s.wav" % [n, tail]
			if FileAccess.file_exists(file):
				some.add_stream(-1, AudioStreamWAV.load_from_file(file))
		p.stream = some
		if n in ["climb_grip", "climb_step", "rub", "wrap", "knap", "flakes"]:  # these follow each other closely
			some.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
			some.random_pitch = 1.1
			some.random_volume_offset_db = 2.0
			p.max_polyphony = 3
		p.unit_size = 4.0
		p.max_distance = QUIET.get(n, 60.0)
		p.bus = &"Sounds" if AudioServer.get_bus_index(&"Sounds") >= 0 else &"Master"
		add_child(p)
		voices[n] = p
	if (voices[n].stream as AudioStreamRandomizer).streams_count == 0:  # there is none yet
		return
	var v: AudioStreamPlayer3D = voices[n]
	v.global_position = at
	v.stream_paused = false
	v.play()


func warm() -> void:  # behind the loading picture: every part of it is drawn once
	var cam: Camera3D = main.walker.cam
	var ahead: Vector3 = cam.global_position - cam.global_basis.z * 1.2
	for w: Node3D in works.values():
		w.warm(ahead)
	for t: Node3D in takes:
		await t.warm()
	await held.warm()
	await cut.warm()
	main.me.hands.whole(true)
	for i in 3:
		await RenderingServer.frame_post_draw
	main.me.hands.whole(false)
	for w: Node3D in works.values():
		w.quiet()
		w.hide_()
