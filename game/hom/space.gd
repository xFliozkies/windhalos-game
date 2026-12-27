extends Node
# The inside of the void (hom.gd), as the player sees it while F is held (director, 2026-12-26): one flies into the distance until space is all round,
# everything stored floats in it, near and far, and above on the left a torn hole looks back at the land and at oneself, still standing there.
# A click: a black hole takes the thing, and through the hole one sees it come out beside oneself.
# The void is a small world of its own with its own picture. The large picture goes on showing the land, but its camera stands behind the player, and only the hole of it is seen: the land is never drawn twice.
const Goods := preload("goods.gd")
const SOME := 12  # as many of the same are seen, the rest only counted
const HOLE := Vector4(0.70, 0.36, 0.60, 0.56)  # the hole that looks back, in half heights of the picture: its middle from the left edge and from the middle upwards, half its size
const FOV := 70.0
const NEAR := 0.1
const SEEN := 0.72  # tangent for half the height of the large picture while one is inside
const TAKES := 0.85  # seconds until the black hole has swallowed a thing
var main: Node3D
var view := SubViewport.new()
var cam := Camera3D.new()
var ball := MeshInstance3D.new()
var sheet := ColorRect.new()
var eye := Camera3D.new()  # looks at the player from behind
var cover := MeshInstance3D.new()
var things: Array[Thing] = []
var chosen: Thing
var look := Vector2.ZERO  # turned and tilted, inside
var moment := 0.0
var flash := 0.0
var out := false  # the eyes have left the body
var wide := 0.0
var maw_look := ShaderMaterial.new()
var throws: Callable


class Thing:
	var kind := ""
	var drawing := false  # no thing, but how it is made (craft/craft.gd): a figure of light
	var place := 0
	var spot := Vector3.ZERO
	var body: MeshInstance3D
	var maw: MeshInstance3D
	var on := 0.0
	var age := -1.0  # since the black hole came for it
	var gone := false  # it has come out in the land


func _init(m: Node3D, to_throw: Callable) -> void:
	main = m
	throws = to_throw
	name = "Space"


func _ready() -> void:
	var veil: Texture2D = main.storm.shard_look.get_shader_parameter("veil_map")
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.positional_shadow_atlas_size = 0
	view.msaa_3d = Viewport.MSAA_4X
	view.size = Vector2i(64, 64)
	add_child(view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color.BLACK
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	view.add_child(env)
	cam.fov = FOV
	cam.near = 0.05
	cam.far = 200.0
	view.add_child(cam)
	cam.current = true
	var round_ := SphereMesh.new()
	round_.radius = 90.0
	round_.height = 180.0
	round_.radial_segments = 24
	round_.rings = 12
	ball.mesh = round_
	var deep := ShaderMaterial.new()
	deep.shader = load("res://hom/deep.gdshader")
	deep.set_shader_parameter(&"veil_map", veil)
	ball.material_override = deep
	view.add_child(ball)
	maw_look.shader = load("res://hom/maw.gdshader")
	maw_look.set_shader_parameter(&"veil_map", veil)
	maw_look.render_priority = -1
	var layer := CanvasLayer.new()
	layer.layer = 39
	add_child(layer)
	var window := ShaderMaterial.new()
	window.shader = load("res://hom/window.gdshader")
	window.set_shader_parameter(&"veil_map", veil)
	window.set_shader_parameter(&"void_map", view.get_texture())
	sheet.material = window
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.visible = false
	layer.add_child(sheet)
	eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	eye.top_level = true
	add_child(eye)
	cover.material_override = ShaderMaterial.new()
	(cover.material_override as ShaderMaterial).shader = load("res://hom/cover.gdshader")
	cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cover.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	cover.visible = false
	add_child(cover)


func _fit() -> void:  # the pictures are as large as the window
	var s: Vector2 = main.get_viewport().get_visible_rect().size
	var size := main.get_window().size.max(Vector2i(320, 180))
	if view.size != size:
		view.size = size
	if is_equal_approx(wide, s.x / s.y):
		return
	wide = s.x / s.y
	var at := Vector2(HOLE.x - wide, HOLE.y)
	sheet.material.set_shader_parameter(&"wide", wide)
	sheet.material.set_shader_parameter(&"hole_at", Vector4(at.x, at.y, HOLE.z, HOLE.w))
	eye.set_frustum(2.0 * NEAR * SEEN, -at * NEAR * SEEN, NEAR, 20000.0)
	eye.fov = 75.0  # only the meadow reads it: as wide as it has to grow round the hole
	# the frame: everything but the hole and its glow
	var a := (at - Vector2(HOLE.z, HOLE.w) * 1.12 - Vector2.ONE * 0.10) / Vector2(wide, 1.0)
	var b := (at + Vector2(HOLE.z, HOLE.w) * 1.12 + Vector2.ONE * 0.10) / Vector2(wide, 1.0)
	var x := [-1.0, clampf(a.x, -1, 1), clampf(b.x, -1, 1), 1.0]
	var y := [-1.0, clampf(a.y, -1, 1), clampf(b.y, -1, 1), 1.0]
	var tool_ := SurfaceTool.new()
	tool_.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		for j in 3:
			if i == 1 and j == 1:
				continue
			for q: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				tool_.add_vertex(Vector3(x[i + q[0]], y[j + q[1]], 0.0))
	cover.mesh = tool_.commit()


# deep: 0 in the land, 1 inside
func tick(dt: float, deep: float, inside: Dictionary) -> void:
	sheet.visible = deep > 0.0
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if deep > 0.0 else SubViewport.UPDATE_DISABLED
	var own: Camera3D = main.walker.cam
	if deep == 0.0:
		_leave()
		own.fov = FOV - main.craft.closer()
		if not things.is_empty():
			for t: Thing in things.duplicate():
				_drop(t)
			look = Vector2.ZERO
		chosen = null
		return
	_fit()
	moment += dt
	flash = maxf(flash - dt * 3.0, 0.0)
	var grown := clampf(deep / 0.55, 0.0, 1.0)
	var rush := 1.0 - smoothstep(0.30, 1.0, deep)
	own.fov = FOV - 26.0 * smoothstep(0.0, 0.55, deep)  # the land comes nearer, too
	if grown >= 1.0:
		_step_out()
	else:
		_leave()
	_place_eye()
	sheet.material.set_shader_parameter(&"grown", grown)
	sheet.material.set_shader_parameter(&"hole", smoothstep(0.62, 1.0, deep))
	sheet.material.set_shader_parameter(&"moment", moment)
	sheet.material.set_shader_parameter(&"flash", maxf(flash, exp(-deep * 14.0)))
	ball.material_override.set_shader_parameter(&"rush", rush)
	ball.material_override.set_shader_parameter(&"moment", moment)
	cam.fov = FOV + 40.0 * rush
	cam.position = Vector3(sin(moment * 0.31) * 0.05, sin(moment * 0.43) * 0.06, cos(moment * 0.27) * 0.05)
	cam.rotation = Vector3(look.y, look.x, 0.02 * sin(moment * 0.23))
	ball.position = cam.position
	_fill(inside)
	_float(dt, rush)


func turn(by: Vector2) -> void:
	look = Vector2(look.x - by.x * 0.0021, clampf(look.y - by.y * 0.0021, -1.5, 1.5))


func _step_out() -> void:
	if not out:
		out = true
		main.me.outside(true)
		eye.current = true
		cover.visible = true
		if main.meadow:
			main.meadow.camera = eye


func _leave() -> void:
	if out:
		out = false
		main.me.outside(false)
		main.walker.cam.current = true
		cover.visible = false
		if main.meadow:
			main.meadow.camera = main.walker.cam


func _place_eye() -> void:
	var b := Basis(Vector3.UP, main.walker.turn)
	var head: Vector3 = main.walker.cam.position + Vector3.DOWN * 0.2
	var at := head + b * Vector3(1.05, 0.50, 3.3)
	var q := PhysicsRayQueryParameters3D.create(head, at, 1 | main.ROCK, [main.walker.get_rid()])
	var hit := main.get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		at = head.lerp(hit.position, 0.85)
	at.y = maxf(at.y, main.ground_at(at.x, at.z) + 0.5)
	eye.look_at_from_position(at, head + b * Vector3(0.62, -0.62, -2.0))


# A place in space for the nth thing: the first ones before the eyes, the others farther and farther round, and none behind the hole that looks back
func _spot(n: int, kind: String) -> Vector3:
	var k := n
	var d := Vector3.FORWARD
	var left := n
	k = -1
	while left >= 0:
		k += 1
		var off := minf(0.22 + 0.34 * sqrt(float(k)), 2.95)
		var round_ := k * 2.39996 + 5.5
		d = Vector3(cos(round_) * sin(off), sin(round_) * sin(off), -cos(off))
		var seen := Vector2(d.x, d.y) / maxf(-d.z, 0.01) / tan(deg_to_rad(FOV) * 0.5)
		if absf(d.y) > 0.90 or d.z < 0.0 and seen.x < HOLE.x - wide + HOLE.z + 0.15 and seen.y > HOLE.y - HOLE.w - 0.15:
			continue
		left -= 1
	var some := fposmod(n * 0.61803, 1.0)
	return d * clampf(Goods.size(kind).length() * 2.2 + 0.9, 1.5, 9.0) * (0.92 + 0.6 * some)


func _fill(inside: Dictionary) -> void:
	var many := {}
	var taken := {}
	for t in things:
		taken[t.place] = true
		if t.age < 0.0 and not t.drawing:
			many[t.kind] = many.get(t.kind, 0) + 1
	for kind: String in inside:
		while many.get(kind, 0) < mini(inside[kind], SOME):
			many[kind] = many.get(kind, 0) + 1
			var t := Thing.new()
			t.kind = kind
			while taken.has(t.place):
				t.place += 1
			taken[t.place] = true
			t.spot = _spot(t.place, kind)
			t.body = Goods.seen(kind)
			t.body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			t.body.extra_cull_margin = 4.0
			t.body.set_instance_shader_parameter(&"inside", 1.0)
			view.add_child(t.body)
			things.append(t)
	for kind: String in main.craft.book:  # what one knows how to make stands above the things
		if things.any(func(t: Thing) -> bool: return t.drawing and t.kind == kind):
			continue
		var t := Thing.new()
		t.kind = kind
		t.drawing = true
		t.place = -1
		t.spot = Vector3(0.42, 0.40, -1.35)
		t.body = main.craft.drawing(kind)
		view.add_child(t.body)
		things.append(t)


func _float(dt: float, rush: float) -> void:
	var ahead := -cam.basis.z
	var best := 0.13
	chosen = null
	for t: Thing in things.duplicate():
		var p := t.place
		var s := Goods.size(t.kind).length()
		var at := (
			t.spot * (1.0 + 3.5 * rush * rush)
			+ Vector3(sin(moment * 0.31 + p * 2.1), sin(moment * 0.37 + p * 1.3), cos(moment * 0.29 + p)) * 0.07
		)
		var turned := Basis.from_euler(
			Vector3(
				0.45 * sin(moment * 0.13 + p * 1.9) + 0.25, moment * (0.16 + 0.05 * (p % 3)) + p * 1.7, 0.40 * sin(moment * 0.11 + p * 2.7)
			)
		)
		if t.drawing:
			turned = Basis.from_euler(Vector3(0.10 * sin(moment * 0.4), moment * 0.35, -0.42))
		t.body.transform = Transform3D(turned, at - turned * Goods.middle(t.kind))
		if t.age >= 0.0:
			_swallow(t, at, s, dt)
			continue
		var to := at - cam.position
		var off := ahead.angle_to(to) - atan(s * 0.34 / to.length())
		if off < best and rush < 0.3:
			best = off
			chosen = t
	for t in things:
		var wanted: bool = t == chosen or t.age >= 0.0 or chosen and chosen.drawing and main.craft.wants(chosen.kind, t.kind)
		t.on = move_toward(t.on, 1.0 if wanted else 0.0, dt * 8.0)
		t.body.set_instance_shader_parameter(&"chosen", t.on)
		if t.drawing:
			t.body.set_instance_shader_parameter(&"ready", 1.0 if main.craft.lacks(t.kind, main.hom.inside).is_empty() else 0.0)


func take(t: Thing) -> void:  # the black hole comes for it
	t.age = 0.0
	t.maw = MeshInstance3D.new()
	t.maw.mesh = QuadMesh.new()
	t.maw.material_override = maw_look
	t.maw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.maw.set_instance_shader_parameter(&"own", fposmod(t.place * 0.37, 1.0))
	view.add_child(t.maw)


func _swallow(t: Thing, at: Vector3, s: float, dt: float) -> void:
	t.age += dt
	var u := t.age / TAKES
	var way := (at - cam.position).normalized()
	var hole := at + way * s * 0.55
	var large := smoothstep(0.0, 0.28, u) * (1.0 - smoothstep(0.84, 1.0, u))
	t.maw.transform = Transform3D(cam.basis.scaled(Vector3.ONE * s * 2.6), hole)
	t.maw.set_instance_shader_parameter(&"wide", large)
	t.maw.set_instance_shader_parameter(&"moment", t.age * 1.6)
	t.body.set_instance_shader_parameter(&"pull", Vector4(hole.x, hole.y, hole.z, pow(clampf((u - 0.10) / 0.72, 0.0, 1.0), 1.2)))
	t.body.set_instance_shader_parameter(&"axis", Vector4(cam.basis.y.x, cam.basis.y.y, cam.basis.y.z, s * 0.5))
	t.body.visible = u < 0.84
	if u > 0.50 and not t.gone:
		t.gone = true
		throws.call(t.kind)
	if u >= 1.0:
		_drop(t)


func _drop(t: Thing) -> void:
	if t.age >= 0.0 and not t.gone:  # whoever lets go of F early still gets it
		t.gone = true
		throws.call(t.kind)
	t.body.queue_free()
	if t.maw:
		t.maw.queue_free()
	things.erase(t)


func under(t: Thing) -> Vector2:  # where its name is written
	var s := Goods.size(t.kind).length()
	return (
		cam.unproject_position(t.body.transform * Goods.middle(t.kind) - cam.basis.y * s * 0.46)
		* main.get_viewport().get_visible_rect().size
		/ Vector2(view.size)
	)
