extends "reach.gd"
# Long grass, pulled out of the meadow by the handful (materials/CRAFTING.md): look at a clump, hold the left button. One crouches, the fist closes round it, turns and tears it out. Three handfuls make a cord (twist.gd).
# The clumps are the meadow itself, taller in these places (`tufts` in grass.gd and shaders/sow.glsl), so they have its color and its wind. Where they stand comes from a fixed seed, so for everybody alike.
# The movement is worked out beforehand: ../tools/craft/pick.py, the handful: ../tools/craft/grass.py.
const REACH := 2.4  # metres from the eyes to its middle
const DAYS := 2.0  # until it has grown again
const FAR := 70.0  # metres: nobody sees it come back
const SEEN := Vector2(40.0, 58.0)  # metres: from there on they grow smaller, and from there on there are none
const WIDE := 0.30  # metres, half as wide as a clump
const MOST := 24  # so many the meadow can carry at once
const SAYS := "Long grass"
const MIDDLE := Vector3(0, 0.55, 0)  # the words stand there
const KIND := "long_grass"
var tufts: Array[Tuft] = []
var shown: Array[Tuft] = []
var was := Vector3(1e6, 0.0, 0.0)  # where the player stood when they were chosen
var bunch: MeshInstance3D  # what is in the fist
var skin := ShaderMaterial.new()


class Tuft:
	extends Spot
	var tall := 1.0  # 1 it stands there, -1 only stubble


func _ready() -> void:
	_read()
	skin.shader = load("res://craft/thin.gdshader")
	for k: StringName in [&"base", &"relief", &"grass"]:
		skin.set_shader_parameter(k, Goods._skin("long-grass").get_shader_parameter(k))
	bunch = Goods.seen(KIND)
	bunch.material_override = skin
	bunch.top_level = true
	bunch.visible = false
	add_child(bunch)
	var luck := RandomNumberGenerator.new()
	luck.seed = 7051
	for way: Array in [main.place.path, main.place.way]:
		var next := 9.0  # metres along the path to the next group
		for i in range(1, way.size()):
			var a := Vector2(way[i - 1][0], way[i - 1][1])
			var b := Vector2(way[i][0], way[i][1])
			var long := a.distance_to(b)
			while next < long:
				var side := (b - a).normalized().orthogonal() * (1.0 if luck.randf() < 0.5 else -1.0)
				_group(luck, a.lerp(b, next / long) + side * luck.randf_range(2.6, 6.5))
				next += luck.randf_range(22.0, 40.0)
			next -= long


func _group(luck: RandomNumberGenerator, middle: Vector2) -> void:
	var some: Array[Vector2] = []
	for i in luck.randi_range(3, 5):
		var p := middle + Vector2.from_angle(luck.randf() * TAU) * sqrt(luck.randf()) * 1.5
		var turned := luck.randf()
		if some.all(func(q: Vector2) -> bool: return q.distance_to(p) > 0.55) and _grows(p):
			some.append(p)
			var t := Tuft.new()
			t.foot = Transform3D(Basis(Vector3.UP, turned * TAU), Vector3(p.x, main.ground_at(p.x, p.y), p.y))
			t.eyes = t.foot
			tufts.append(t)


func _grows(p: Vector2) -> bool:  # only where the meadow is a meadow
	if main.share_at(p.x, p.y) > 0.02 or main.depth_at(p.x, p.y) > 0.0:
		return false
	var u: Dictionary = main.under(p.x, p.y)
	if u.path > 0.1 or u.turf > 0.4 or u.heather > 0.25 or u.stone > 0.2:
		return false
	var h: float = main.ground_at(p.x, p.y)
	return absf(main.ground_at(p.x + 0.5, p.y) - h) < 0.2 and absf(main.ground_at(p.x, p.y + 0.5) - h) < 0.2


func clear() -> void:  # a new beginning: they all stand there again
	if on():
		_end()
	for t in tufts:
		t.gone = -1.0
		t.tall = 1.0
	was.x = 1e6
	watch()


func watch() -> void:  # several times a second: which are near, and which have grown again
	var me: Vector3 = main.walker.position
	for t in tufts:
		if not t.there() and main.day.days(main.time) - t.gone > DAYS and main.hom.share.may_grow(t.foot.origin, FAR):
			t.gone = -1.0
			t.tall = 1.0
			main.hom.share.grown("pick", tufts.find(t))
	if me.distance_to(was) > 0.5:
		was = me
		shown = tufts.filter(func(t: Tuft) -> bool: return t.foot.origin.distance_squared_to(me) < SEEN.y * SEEN.y)
		if shown.size() > MOST:
			shown.sort_custom(
				func(a: Tuft, b: Tuft) -> bool: return a.foot.origin.distance_squared_to(me) < b.foot.origin.distance_squared_to(me)
			)
			shown.resize(MOST)
		_tell()


func _tell() -> void:  # to the meadow
	var out: Array[Vector4] = []
	var last := SEEN.y
	if shown.size() == MOST:  # the farthest one always ends at nothing, or the next would jump up
		last = minf(last, shown[-1].foot.origin.distance_to(was))
	for t in shown:
		var p := t.foot.origin
		out.append(Vector4(p.x, p.z, t.tall * smoothstep(last, last * SEEN.x / SEEN.y, p.distance_to(was)), WIDE))
	if out != main.meadow.tufts:
		main.meadow.tufts = out
		main.meadow.changed()


func find() -> Tuft:  # the clump one looks at
	var cam: Camera3D = main.walker.cam
	var best: Tuft
	var most := 0.16  # radians
	for t in shown:
		var from := cam.global_position
		if not t.there() or from.distance_to(t.foot * MIDDLE) > REACH:
			continue
		var ahead := from - cam.global_basis.z * 4.0
		var both := Geometry3D.get_closest_points_between_segments(from, ahead, t.foot * Vector3(0, 0.15, 0), t.foot * Vector3(0, 0.95, 0))
		var off := (both[0] - from).angle_to(both[1] - from)
		if off < most and _free(from, t.foot * Vector3(0, 0.6, 0)):
			most = off
			best = t
	return best


func _starts() -> void:  # one crouches on that side of it where one stands
	var foot := now.foot.origin
	var way: Vector3 = (foot - main.walker.position) * Vector3(1, 0, 1)
	var b := Basis(Vector3.UP, atan2(-way.x, -way.z))
	var at := _v(book.place)
	now.eyes = Transform3D(b, foot - b * Vector3(at.x, -book.eye, at.z))
	craft.press(foot + b * Vector3(0.0, 0.0, 0.35))


func _show() -> void:
	var t := now as Tuft
	var at := clampf(s * float(book.rate), 0.0, book.moments - 1.001)
	var k := int(at)
	var a := moments.slice(k * wide, (k + 1) * wide)
	var b := moments.slice((k + 1) * wide, (k + 2) * wide)
	bunch.transform = now.eyes * _lies(a).interpolate_with(_lies(b), at - k)
	var comes := smoothstep(book.holds - 0.22, book.holds + 0.05, s)  # among the blades of the clump: nobody sees it come
	bunch.visible = not put and comes > 0.0
	skin.set_shader_parameter(&"high", comes)
	var tall := 1.0 - 0.75 * smoothstep(book.holds - 0.05, book.holds + 0.30, s)
	if s > book.snap - 0.05:
		tall = lerpf(tall, -1.0, smoothstep(book.snap - 0.05, book.snap + 0.12, s))
	if tall != t.tall:
		t.tall = tall
		_tell()
	if s >= book.lets and not put:  # from now on it is a thing of the world
		put = true
		bunch.visible = false
		lies = main.hom.goods.put(KIND, bunch.transform)
		lies.from = ["pick", tufts.find(now)]
		lies.linear_velocity = _ahead() * 0.5


func _breaks() -> void:
	now.gone = main.day.days(main.time)
	main.hom.share.land("pick", tufts.find(now))
	kick = 0.55


func taken(i: int, quiet := false) -> void:  # by a friend
	var t := tufts[i]
	t.gone = main.day.days(main.time)
	t.tall = -1.0
	if t == now:  # both had their hands on it
		held = false
		s = 0.0
	if not quiet:
		craft.say("rip", t.foot.origin)
	_tell()


func back(i: int) -> void:
	tufts[i].gone = -1.0
	tufts[i].tall = 1.0
	_tell()


func _ends() -> void:
	bunch.visible = false
	if now.there() and (now as Tuft).tall != 1.0:
		(now as Tuft).tall = 1.0
		_tell()


func warm() -> void:  # behind the loading picture: it is drawn once
	var cam: Camera3D = main.walker.cam
	bunch.transform = Transform3D(Basis(), cam.global_position - cam.global_basis.z * 1.4)
	bunch.visible = true
	await RenderingServer.frame_post_draw
	bunch.visible = false
