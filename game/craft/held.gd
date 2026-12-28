extends Node3D
# A tool in the hand (materials/CRAFTING.md). In the void click it, and it comes up in the hand. Left button: it swings. F at nothing, or a word on the wheel: back into the void. G: it drops.
# While the hands are needed for something else it sinks out of the picture and comes back by itself. For the void the left hand reaches out meanwhile.
# The movement is worked out beforehand (../tools/craft/swing.py): it comes up until `rests`; until `ready` the left hand joins at its end; it swings and is there at `hits`; at `calm` it is as at `ready`.
# What it struck: from `bites` on, it sticks and is wrenched loose, and at `ends` it is as at `ready`. Whoever holds the button strikes again from there; else the left hand lets go, the same way back to `rests`.
const Goods := preload("../hom/goods.gd")
const Chips := preload("chips.gd")
const Seen := preload("seen.gd")
const KINDS := ["stone_axe"]  # what belongs into the hand
const WORK := 100  # for the others: from here on the hands do one of WORKS, or are on the way to it
const WORKS := ["stone_axe", "cord_coil", "pull", "pick"]
const DEEP := 0.88  # metres the eyes are lower when one kneels
const REACH := 2.1  # metres from the eyes
const BENDS := 0.5  # so much farther straight down: one bends over
const PACE := 1.0
const LETS := 0.75  # so fast the left hand lets go
const SINKS := 2.6  # so many times as fast down as up
const HINTS := 2  # so often it is written there what one can do
var main: Node3D
var craft: Node3D
var book := {}
var moments := PackedFloat32Array()
var wide := 0
var kind := ""  # what is in the hand
var s := 0.0  # seconds of the movement
var drawn := 0.0  # the second that is in the picture
var leaves := false  # it goes back into the void
var down := false  # the button
var strikes := false  # it is on its way
var cuts := false  # the edge is in wood
var aside := 0.0  # 1: the left hand is stretched out to the void
var kick := 0.0
var lag := Vector2.ZERO  # it follows the eyes a little late
var turned := Vector2.ZERO
var hinted := 0
var shows := 0.0  # seconds the hint is still there
var grip := Transform3D.IDENTITY  # where the tool lies in the hand
var before := {}  # of each friend: the second of the movement in the last picture
var said := Vector3.ZERO  # what the others are told. Kept from when the hands were drawn: in between nobody has said yet what they do
var tool := MeshInstance3D.new()
var chips := {}  # stuff: splinters that fly
var says := Label.new()


func _init(m: Node3D, c: Node3D) -> void:
	main = m
	craft = c
	name = "Held"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	book = JSON.parse_string(FileAccess.get_file_as_string("res://craft/swing.json"))
	wide = int(book.columns)
	var all := FileAccess.get_file_as_bytes("res://craft/swing.bin").to_float32_array()
	main.me.hands.gestures.works["swing"] = all.slice(0, int(book.moments) * 62)
	var many := int(book.moments)
	moments = all.slice(many * 62, many * (62 + wide))
	main.me.hands.gestures.works["swing_body"] = all.slice(many * (62 + wide), many * (124 + wide))
	main.me.hands.gestures.chests["swing_body"] = all.slice(many * (124 + wide), many * (127 + wide))
	main.me.swing = book
	book.hangs = all.slice(many * (127 + wide), many * (131 + wide))
	main.me.hands.gestures.bodies["swing_body"] = all.slice(many * (131 + wide), many * (137 + wide))
	var g: Array = book.grip
	grip = Transform3D(Basis(Quaternion(g[3], g[4], g[5], g[6]).normalized()), Vector3(g[0], g[1], g[2]))
	tool.visible = false
	tool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # so near it would lie on the hand in coarse steps
	tool.custom_aabb = AABB(Vector3.ONE * -2.0, Vector3.ONE * 4.0)
	main.me.hands.add_child(tool)
	chips = {
		"wood": Chips.new(main, "ash-planed", Vector3(0.030, 0.0045, 0.013), 24),
		"stone": Chips.new(main, "fieldstone", Vector3(0.011, 0.005, 0.008), 12),
		"earth": Chips.new(main, "young-bark", Vector3(0.013, 0.008, 0.011), 18)
	}
	for n: String in chips:
		add_child(chips[n])
	var layer := CanvasLayer.new()
	layer.layer = 41
	add_child(layer)
	says.add_theme_font_override("font", main.menu.font)
	says.add_theme_font_size_override("font_size", 21)
	says.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0, 0.96))
	says.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	says.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	says.text = "Left mouse button   swing          tap F   put it away          G   drop it"
	says.size = Vector2(900, 34)
	says.modulate.a = 0.0
	layer.add_child(says)


# ---- what the others ask
func on() -> bool:  # something is in the hand
	return kind != ""


func room() -> float:  # it keeps its place in the void
	return Goods.room(kind) if on() else 0.0


func pose() -> String:  # what the hands do when nobody else needs them
	return "swing" if on() and s > 0.0 else "away"


func take(what: String) -> void:  # out of the void into the hand
	if on():
		_back()
	kind = what
	s = 0.0
	leaves = false
	strikes = false
	tool.mesh = Goods.meshes[kind][0]
	for i in tool.mesh.get_surface_count():
		tool.set_surface_override_material(i, _skin(tool.mesh.surface_get_material(i)))
	var words: Node3D = main.words
	if words.chosen != "pan":
		words.chosen = "pan"
	if hinted < HINTS:
		hinted += 1
		shows = 7.0


func leave() -> void:  # into the void again
	if on() and not leaves:
		leaves = true
		shows = 0.0
		main.hom.glow = 1.0
		main.hom.gate.say("swallows", -14.0, 1.35)


func drop() -> void:
	if not on() or s < book.rests or s > book.ready or strikes or not main.hom.may() or main.hom.open > 0.0:
		return
	var cam: Camera3D = main.walker.cam
	var at := tool.global_transform
	var middle := at * Goods.middle(kind)
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + (middle - from) * 1.35, 1 | main.ROCK | Goods.LAYER, [main.walker.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:  # not into a wall
		at.origin += (from - hit.position).normalized() * (middle.distance_to(hit.position) + 0.25)
	var g: Goods.Good = main.hom.goods.put(kind, at)
	g.linear_velocity = main.walker.velocity + cam.global_basis * Vector3(-0.15, 0.4, -1.5)
	g.angular_velocity = cam.global_basis * Vector3(-1.2, 0.5, 0.8)
	_gone()


func clear() -> void:
	_gone()


func _back() -> void:
	var inside: Dictionary = main.hom.inside
	inside[kind] = inside.get(kind, 0) + 1
	_gone()


func _gone() -> void:
	kind = ""
	s = 0.0
	leaves = false
	strikes = false
	down = false
	aside = 0.0
	shows = 0.0
	tool.visible = false
	main.me.hands.gestures.gives = 0.0
	if not craft.on():
		main.me.hands.transform = Transform3D.IDENTITY


# ---- the button and the keys
func _unhandled_input(e: InputEvent) -> void:
	if not on() or main.menu.open or main.menu.typing:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if not e.pressed:
			down = false
		elif (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or main.menu.testing) and main.hom.may():
			down = true
			shows = minf(shows, 1.5)
			get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.physical_keycode == KEY_G and e.pressed and not e.echo:
		drop()
		get_viewport().set_input_as_handled()


# ---- every picture
func show_() -> void:  # after the hands have moved, or it would hang one picture behind them
	said = _says()
	drawn = s
	tool.visible = on() and s > 0.0
	_on_body(main.me.figure, kind if tool.visible else "", main.me.out, s)
	if not on():
		return
	var at := clampf(s * float(book.rate), 0.0, book.moments - 1.001)
	var k := int(at)
	tool.transform = _lies(k).interpolate_with(_lies(k + 1), at - k)


func _lies(k: int) -> Transform3D:
	var o := k * wide
	var turn := Quaternion(moments[o + 3], moments[o + 4], moments[o + 5], moments[o + 6]).normalized()
	return Transform3D(Basis(turn), Vector3(moments[o], moments[o + 1], moments[o + 2]))


func tick(dt: float) -> void:  # after all others: whoever needs the hands has said so
	dt = minf(dt, 0.05)
	kick = move_toward(kick, 0.0, dt * 5.0)
	_tell(dt)
	if not on():
		return
	var me: Node3D = main.me
	if main.life and main.life.dead():
		_back()
		return
	if main.words.chosen != "pan":
		leave()
	var reaches: bool = me.pose == "void"
	var busy: bool = craft.on() or main.walker.rides != null or not me.pose in ["away", "swing", "void"]
	if strikes:
		_swing(dt)
	elif busy or leaves:
		s = maxf(s - dt * SINKS, 0.0)
		if s == 0.0 and leaves:
			_back()
			return
	elif s < book.rests:
		s = minf(s + dt, book.rests)
	elif down and not reaches and main.hom.may():
		strikes = true
	else:
		s = maxf(s - dt * LETS, book.rests)
	aside = move_toward(aside, 1.0 if reaches and not busy else 0.0, dt * 6.0)
	me.hands.gestures.gives = smoothstep(0.0, 1.0, aside)
	if busy:
		return
	me.pose = pose()
	me.seals = s
	_sway(dt)


func _swing(dt: float) -> void:
	var was := s
	s += dt * PACE
	_hands_say(was, s, main.walker.cam.global_position, cuts)
	if was < book.back and s >= book.back:
		craft.say("swish", main.walker.cam.global_position)
	if was < book.hits and s >= book.hits and _hit():
		s = book.bites
	elif was < book.bites and s >= book.calm or s >= book.ends:
		s = book.ready
		strikes = down


func _hands_say(was: float, is_: float, at: Vector3, wood: bool) -> void:  # they close on the handle, slide along it, and pull the edge out of the wood
	for q: Array in book.sounds:
		if was < q[1] and is_ >= q[1] and (q[0] != "free" or wood):
			craft.say(q[0], at + Vector3.DOWN * 0.4)


func _sway(dt: float) -> void:  # it goes along with the steps, and turns a little later than the eyes
	var w: CharacterBody3D = main.walker
	var now := Vector2(w.turn, w.tilt)
	if turned == Vector2.ZERO:
		turned = now
	var by := Vector2(wrapf(now.x - turned.x, -PI, PI), now.y - turned.y) / maxf(dt, 0.001)
	turned = now
	lag = lag.lerp((by * 0.010).limit_length(0.05), 1.0 - exp(-dt * 9.0))
	var calm := 1.0 - smoothstep(book.rests, book.ready, s)
	var go: float = w.swing * calm
	var at := Vector3(sin(w.bob) * 0.012, -absf(cos(w.bob)) * 0.014, 0.0) * go + Vector3(0, sin(main.time * 1.6) * 0.0022, 0) * calm
	main.me.hands.transform = Transform3D(
		Basis.from_euler(Vector3(-lag.y, -lag.x, lag.x * 0.5) * calm), at + Vector3(lag.x, -lag.y, 0.0) * 0.25 * calm
	)


# ---- what it meets
func _hit() -> bool:
	var cam: Camera3D = main.walker.cam
	var ahead := -cam.global_basis.z
	var hit := _meets(cam.global_position, ahead)
	if hit.is_empty():
		return false
	kick = {"wood": 1.0, "stone": 0.8, "earth": 0.6}[made_of(hit)]
	cuts = made_of(hit) == "wood"
	if hit.collider.has_method("shape_find_owner"):
		var shape: Object = hit.collider.shape_owner_get_owner(hit.collider.shape_find_owner(hit.shape))
		if shape == main.things.trunk:
			main.hom.share.blow(hit.position)
	if hit.collider is Goods.Good:
		var g: Goods.Good = hit.collider
		if not craft.finds.mine(g) and main.hom.share.mine(g):
			main.hom.goods.stir(g)
			g.laid = false
			g.freeze = false
			g.apply_impulse(ahead * 2.2, hit.position - g.global_position)
	return true


func _meets(from: Vector3, ahead: Vector3) -> Dictionary:  # what lies there, with its sound and its splinters
	var to := from + ahead * (REACH + BENDS * maxf(-ahead.y, 0.0))
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | main.ROCK | Goods.LAYER, [main.walker.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		var stuff := made_of(hit)
		craft.say({"wood": "chop", "stone": "knock", "earth": "thud"}[stuff], hit.position)
		chips[stuff].fly(hit.position - ahead * 0.05, (hit.normal * 0.5 - ahead * 0.4 + Vector3.UP * 0.7).normalized(), 2.3)
	return hit


# ---- with friends
func tells() -> Vector3:
	return said


func _says() -> Vector3:  # for the others: which tool, the second of its movement, how high the eyes look. Or which work, its second, how much lower the eyes are
	if craft.on():
		return Vector3(WORK + 1 + WORKS.find(main.me.pose), main.me.seals if main.me.pose in WORKS else 0.0, main.me.sunk)
	return Vector3(KINDS.find(kind) + 1, s, main.walker.tilt) if on() and s > 0.0 else Vector3.ZERO


func at_work(id: int, f: Dictionary, busy: bool, dt: float) -> bool:  # a friend kneels and makes something, or tears something out of the land. -> their arms belong to it
	var b: Node3D = f.figure
	var t: Vector3 = f.tool
	var is_: bool = t.x >= WORK and t.x <= WORK + WORKS.size() and not busy
	var what: String = WORKS[int(t.x) - WORK - 1] if is_ and t.x > WORK else ""
	b.bows(clampf(t.z / DEEP, 0.0, 1.0) if is_ else 0.0, what != "", dt)
	if not is_:
		if f.has("seen"):
			f.seen.rests()
		return false
	if not f.has("seen"):
		f.seen = Seen.new(main, id)
		add_child(f.seen)
		f.node.tree_exiting.connect(f.seen.queue_free)
	_on_body(b, "", true, 0.0)
	b.arms.swings(false)
	b.arms.gestures.follow(what if what != "" else "away", t.y)
	for k in 2:
		f.seen.gaps[k] = b.skeleton.global_basis * b.arms.gaps[k]
	b.gesture(f.seen.tick(f.node, what, t.y, t.z, dt), what != "", dt)
	var up: Vector3 = b.skeleton.global_basis.orthonormalized().inverse() * f.seen.foot.basis.y
	b.arms.slope = Vector2(-up.x, -up.z) / maxf(up.y, 0.5)
	return true


func theirs(id: int, f: Dictionary, busy: bool) -> bool:  # a friend swings a tool. -> their arm belongs to it
	var b: Node3D = f.figure
	var t: Vector3 = f.tool
	var is_: bool = t.x >= 1.0 and t.x <= KINDS.size() and not busy
	var was: float = before.get(id, 0.0)
	before[id] = t.y
	_on_body(b, KINDS[int(t.x) - 1] if is_ else "", true, t.y)
	if is_:
		var eye: Vector3 = f.node.global_position + Vector3.UP * main.walker.EYE
		if was < book.back and t.y >= book.back and t.y < book.calm:
			craft.say("swish", eye)
		if was < book.bites and was > book.rests and t.y >= book.bites:
			var hit := _meets(eye, Vector3.FORWARD.rotated(Vector3.RIGHT, t.z).rotated(Vector3.UP, f.node.rotation.y))
			f.cuts = not hit.is_empty() and made_of(hit) == "wood"
		if t.y > was and t.y - was < 0.5:
			_hands_say(was, t.y, eye, f.get("cuts", false))
	if busy:
		b.arms.swings(false)
		return false
	return b.swings(t.y if is_ else 0.0, t.z, book)


func grip_at(at: float) -> Transform3D:  # the hand slides along the handle
	var k := clampf(at * float(book.rate), 0.0, book.moments - 1.001)
	var o := int(k) * 4
	var h: PackedFloat32Array = book.hangs
	return Transform3D(grip.basis, Vector3(h[o], h[o + 1], h[o + 2]).lerp(Vector3(h[o + 4], h[o + 5], h[o + 6]), k - int(k)))


func _on_body(b: Node3D, what: String, seen: bool, at: float) -> void:  # of one's own body only the shadow
	var m: Mesh = Goods.meshes[what][0] if what != "" else null
	b.holds(
		m, grip_at(at), [], GeometryInstance3D.SHADOW_CASTING_SETTING_ON if seen else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	)


static func made_of(hit: Dictionary) -> String:  # wood, stone or earth
	var by: CollisionObject3D = hit.collider
	if by is Goods.Good:
		return "stone" if by.kind in ["cobble", "hammer_stone", "jug_a"] else "wood"
	if by.has_meta("of"):
		return by.get_meta("of")
	var shape := by.shape_owner_get_owner(by.shape_find_owner(hit.shape)) as CollisionShape3D
	if shape and shape.has_meta("of"):
		return shape.get_meta("of")
	return "earth" if shape and shape.shape is HeightMapShape3D else "stone"


# ---- how it is seen
static var skins := {}


static func _skin(from: ShaderMaterial) -> ShaderMaterial:  # the same, but with the field of view of the hands
	if not skins.has(from):
		var m := ShaderMaterial.new()
		m.shader = load("res://craft/held.gdshader")
		for k: StringName in [&"base", &"relief", &"metal", &"grass"]:
			m.set_shader_parameter(k, from.get_shader_parameter(k))
		skins[from] = m
	return skins[from]


func _tell(dt: float) -> void:
	shows = maxf(shows - dt, 0.0) if main.hom.open == 0.0 else shows
	var wide_: Vector2 = says.get_viewport_rect().size
	says.position = Vector2(wide_.x * 0.5 - 450, wide_.y - 110.0)
	says.modulate.a = move_toward(says.modulate.a, 1.0 if shows > 0.0 and s > 0.2 and not main.menu.open else 0.0, dt * 4.0)


func warm() -> void:  # behind the loading picture: it is drawn once
	take("stone_axe")
	hinted = 0
	shows = 0.0
	s = book.rests
	main.me.pose = "swing"
	main.me.seals = s
	for n: String in chips:
		chips[n].fly(main.walker.cam.global_position - main.walker.cam.global_basis.z * 1.5, Vector3.UP, 1.0)
	for i in 3:
		await RenderingServer.frame_post_draw
	_gone()
	main.me.pose = "away"
