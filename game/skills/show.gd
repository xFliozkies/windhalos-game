extends Node3D
# What one sees and hears of the skills of the Desert Sorcerer, the same way for the own ones and for those of others. It follows what the host tells (judge.gd) and decides nothing.
# Warnings are drawn always and on every graphics level. Dust, stones and light are fewer on the lower levels and beyond FAR.
const Catalog := preload("catalog.gd")
const Judge := preload("judge.gd")
const Effects := preload("effects.gd")
const Form := preload("form.gd")
const Gestures := preload("../figure/gestures.gd")
const Wheel := preload("../words/wheel.gd")
const FAR := 170.0
const LOOSE := -1  # sprites that outlive their cast
const MARKS := -7
const BITS := 70  # stones that fly about at the same time
const SPOKEN := 0.42  # seconds a word of the invocation stands there
const GOLD := Color(1.0, 0.84, 0.52)
var skills: Node
var main: Node3D
var effects: Effects
var live := {}  # Vector2i(player, token): a cast
var hands := {}  # player: {id, begun, t}, what the hands do
var stacks := {}
var forms := {}  # player: Form
var orbits := {}  # player: the shards that fly round them
var bits := []  # stones that fly about: {node, speed, spin, left, long, size}
var spare := {}  # model: stones nobody needs now
var glyphs := {}  # player: {label, words, t, at}
var shown := []  # the marks of a goal: {node, key, flat}
var ears: Array[AudioStreamPlayer3D] = []
var ear := 0
var shook := 0.0
var clock := 0.0
var grew := 0
var sheet := MeshInstance3D.new()
var veil := ShaderMaterial.new()
var heat := ShaderMaterial.new()
var luck := RandomNumberGenerator.new()


func _init(s: Node) -> void:
	skills = s
	main = s.main
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	effects = Effects.new()
	effects.terrain = _terrain
	add_child(effects)
	for i in 14:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Sounds" if AudioServer.get_bus_index("Sounds") >= 0 else "Master"
		p.unit_size = 9.0
		p.max_distance = 220.0
		add_child(p)
		ears.append(p)
	var square := QuadMesh.new()
	square.size = Vector2.ONE
	sheet.mesh = square
	veil.shader = preload("veil.gdshader")
	veil.render_priority = 100  # under the rings of the warnings (120)
	veil.set_shader_parameter("grain", main.noise)
	heat.shader = preload("heat.gdshader")
	heat.render_priority = -20  # it shows the land without anything transparent, so it comes before all of that
	heat.set_shader_parameter("grain", main.noise)
	sheet.material_override = veil
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	sheet.visible = false
	add_child(sheet)


func _terrain(center: Vector3) -> Dictionary:
	var region: int = main.space_at(center)
	if region == 3 or absf(center.y - main.ground_at(center.x, center.z)) > 0.7:  # a room, a stone or a roof: flat
		return {"texture": null, "bounds": Vector4.ZERO}
	return {"texture": main.sheets[region].fine_height, "bounds": main.spread(main.grid(center.z))}


func warm() -> void:  # behind the loading picture everything is drawn once
	while not effects.cache.loaded:
		await main.breathe()
		await get_tree().process_frame
	var cam: Camera3D = main.walker.cam
	var at: Vector3 = cam.global_position - cam.global_basis.z * 5.0
	for key: String in effects.cache.surfaces:
		effects.sprite(LOOSE, key, at, Vector2.ONE, 2.0)
		effects.project(LOOSE, key, main.walker.position - cam.global_basis.z * 4.0, 1.0, 2.0)
	for key: String in effects.cache.models:
		var n := effects.model(LOOSE, key, at, 2.0)
		if n:
			n.scale = Vector3.ONE * 0.2
	var hot := _hot(LOOSE, at, Vector2.ONE, 2.0)
	sheet.visible = true
	var form := _form(main.net.me)
	form.goal = 1.0
	form.sand = 1.0
	form.tick(0.0, true)
	var decoy: Node3D = main.pattern.copy()
	add_child(decoy)
	decoy.global_position = at
	for i in 3:
		await RenderingServer.frame_post_draw
	decoy.queue_free()
	hot.hide()
	forget()


func forget() -> void:
	for k: Vector2i in live.keys():
		_ends(k, "cancelled", Vector3.ZERO)
	for who: int in forms.keys():
		_undress(who)
	for who: int in orbits.keys():
		_orbit(who, 0)
	for who: int in glyphs.keys():
		glyphs[who].label.queue_free()
	for b: Dictionary in bits:
		_give(b.key, b.node)
	for p in ears:
		p.stop()
	glyphs.clear()
	bits.clear()
	hands.clear()
	stacks.clear()
	marks([])
	effects.clear()
	shook = 0.0
	veil.set_shader_parameter("much", 0.0)
	sheet.visible = false


func drop(who: int) -> void:  # has left
	for k: Vector2i in live.keys():
		if k.x == who:
			_ends(k, "cancelled", Vector3.ZERO)
	_undress(who)
	_orbit(who, 0)
	stacks.erase(who)
	hands.erase(who)
	if glyphs.has(who):
		glyphs[who].label.queue_free()
		glyphs.erase(who)


# ---- small things
func has(who: int, id: int) -> bool:
	return live.values().any(func(c: Dictionary) -> bool: return c.who == who and c.id == id and c.begun)


func hidden(who: int) -> bool:  # sand on the wind, or under the ground
	return live.values().any(func(c: Dictionary) -> bool: return c.who == who and c.begun and (c.id == 2 or c.id == 9 and not c.has("out")))


func shakes() -> Vector3:
	return Vector3(sin(clock * 83.0), sin(clock * 97.0 + 1.0), 0.6 * sin(clock * 71.0)) * 0.09 * shook * shook


func much() -> float:
	return {"low": 0.45, "medium": 0.75}.get(main.level, 1.0)


func near(p: Vector3) -> bool:
	var eye: Vector3 = main.walker.cam.global_position
	return main.space_at(p) == main.space_at(eye) and p.distance_to(eye) < FAR


func _feet(who: int) -> Vector3:
	if who == main.net.me:
		return Vector3(main.walker.cam.position.x, main.walker.step_y, main.walker.cam.position.z)
	return main.friends.all[who].node.global_position if main.friends.all.has(who) else Vector3.INF


func _figure(who: int) -> Node3D:
	if who == main.net.me:
		return main.me.figure
	return main.friends.all[who].figure if main.friends.all.has(who) else null


func _palm(who: int) -> Vector3:  # between the hands
	if who == main.net.me:
		var p: Array[Vector3] = main.me.palms()
		return (p[0] + p[1]) * 0.5
	var b := _figure(who)
	if b == null or b.arms.much == 0.0:
		return _feet(who) + Vector3.UP * 1.2
	return b.skeleton.global_transform * ((b.arms.hollow(-1) + b.arms.hollow(1)) * 0.5)


func _say(key: String, at: Vector3, db := 0.0, pitch := 1.0) -> void:
	if not effects.cache.sounds.has(key) or not near(at):
		return
	var p := ears[ear]
	ear = (ear + 1) % ears.size()
	p.stream = effects.cache.sounds[key]
	p.global_position = at
	p.volume_db = db
	p.pitch_scale = pitch * luck.randf_range(0.95, 1.05)
	p.play()


func _shake(at: Vector3, power: float) -> void:
	shook = maxf(shook, power * (1.0 - smoothstep(4.0, 45.0, at.distance_to(main.walker.position))))


func _around(wide: float) -> Vector3:
	return Vector3(1, 0, 0).rotated(Vector3.UP, luck.randf() * TAU) * wide * sqrt(luck.randf())


func _often(c: Dictionary, n: String, each: float, dt: float) -> int:  # so many of them are due now
	c[n] = c.get(n, 0.0) + dt * much()
	var many := mini(floori(c[n] / each), 6)
	c[n] = fmod(c[n], each)
	return many if near(c.at) else 0


func _dust(at: Vector3, many: int, wide: float, size: float, up := 0.8, key := "dust", secs := 0.9) -> void:
	if not near(at):
		return
	for i in ceili(many * much()):
		var off := _around(wide)
		var s := size * luck.randf_range(0.7, 1.3)
		effects.sprite(
			LOOSE,
			key,
			at + off + Vector3.UP * s * 0.3,
			Vector2(s, s),
			secs * luck.randf_range(0.7, 1.2),
			off * 1.1 + Vector3.UP * up * luck.randf_range(0.5, 1.4)
		)


func _hot(token: int, at: Vector3, size: Vector2, secs: float) -> Node3D:
	var n := MeshInstance3D.new()
	n.mesh = effects.quad
	n.material_override = heat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	effects.add_child(n)
	n.global_transform = Transform3D(Basis.from_scale(Vector3(size.x, size.y, 1.0)), at)
	effects._track(n, token, secs)
	return n


func _take(key: String) -> Node3D:  # a stone out of the store
	var all: Array = spare.get_or_add(key, [])
	var n: Node3D = all.pop_back() if all else effects.cache.make(key)
	if n and n.get_parent() == null:
		add_child(n)
	if n:
		n.show()
	return n


func _give(key: String, n: Node3D) -> void:
	if n:
		n.hide()
		spare.get_or_add(key, []).append(n)


func _burst(at: Vector3, many: int, speed: float, size: float, up := 1.0) -> void:  # stones fly off and fall
	if not near(at):
		return
	for i in ceili(many * much()):
		if bits.size() >= BITS:
			return
		var key: String = ["shard-a", "shard-b", "shard-c"][luck.randi() % 3]
		var n := _take(key)
		if n == null:
			return
		var way := (_around(1.0) + Vector3.UP * up * luck.randf_range(0.4, 1.2)) * speed
		n.global_position = at
		var s := size * luck.randf_range(0.5, 1.2)
		n.scale = Vector3.ONE * s
		var spin := Vector3(luck.randf(), luck.randf(), luck.randf()) * 9.0
		bits.append({"node": n, "key": key, "speed": way, "spin": spin, "left": 1.3, "size": s, "floor": at.y})


func ring(c: Dictionary, at: Vector3, wide: float, secs: float, red := false) -> MeshInstance3D:  # a warning: red and broken where it hurts this player, whole and blue-green where it is the own one
	var key := "warning" if red or c.who != main.net.me and main.net.fights else "target"
	return effects.project(c.key, key, at, wide, secs)


func marks(all: Array) -> void:  # the goal one is looking for, moved along every picture: [which ring, where, how wide]
	for i in maxi(all.size(), shown.size()):
		if i >= shown.size():
			shown.append({"node": null, "key": "", "sheet": null})
		var m: Dictionary = shown[i]
		var on := i < all.size()
		if m.node and (not on or m.key != all[i][0] or m.sheet != _terrain(all[i][1]).texture):
			m.node.queue_free()
			m.node = null
		if not on:
			continue
		if m.node == null:
			m.node = effects.project(MARKS, all[i][0], all[i][1], all[i][2], 1.0)
			if m.node == null:
				continue
			effects.active.pop_back()  # it lives as long as one aims
			m.key = all[i][0]
			m.sheet = _terrain(all[i][1]).texture
		m.node.global_position = all[i][1]
		m.node.scale = Vector3(all[i][2], 1.0, all[i][2])


# ---- what the host tells
func hears(v: Array) -> void:
	var late: float = maxf(main.net.players.get(main.net.me, {}).get("ping", 0), 0.0) / 2000.0 if main.net.state == "visiting" else 0.0
	match v[0]:
		Judge.CAST:
			_casts(v, late)
		Judge.BEAT:
			var c: Dictionary = live.get(Vector2i(v[1], v[2]), {})
			if not c.is_empty():
				_beat(c, v[3], v[4], v[5], v[6], v[7] + late)
		Judge.END:
			_ends(Vector2i(v[1], v[2]), v[3], v[4])
		Judge.HIT:
			var at := _feet(v[3])
			if at.is_finite():
				_dust(
					at + Vector3.UP * 0.9,
					1 if v[8] else 4,
					0.25,
					0.7 if v[8] else 1.1,
					0.6,
					"embers" if v[2] in [11, 15] else "grains",
					0.5
				)
				if not v[8]:
					_say("stone", at + Vector3.UP, -7.0)
		Judge.STACKS:
			var before: int = stacks.get(v[1], 0)
			stacks[v[1]] = v[2]
			if v[2] == Catalog.STACKS and before < v[2]:
				_say("ready", _feet(v[1]) + Vector3.UP, -10.0)
				if not hands.has(v[1]):
					hands[v[1]] = {"id": 17, "begun": true, "t": 0.0}
					_speaks(v[1], 17)
		Judge.BEAM:
			var c: Dictionary = live.get(Vector2i(v[1], v[2]), {})
			if not c.is_empty():
				c.goal = v[3]
		Judge.ARMOR:
			if forms.has(v[1]):
				forms[v[1]].share = v[2]
				_burst(_feet(v[1]) + Vector3.UP * 1.2, 2, 1.6, 0.25)
				_say("stone", _feet(v[1]) + Vector3.UP, -10.0, 1.3)


func _casts(v: Array, late: float) -> void:
	var k := Vector2i(v[1], v[2])
	var c: Dictionary = live.get(k, {})
	if c.is_empty():
		grew += 1
		c = {"who": v[1], "token": v[2], "id": v[3], "d": Catalog.definition(v[3]), "key": grew, "begun": false, "parts": []}
		live[k] = c
		_speaks(c.who, c.id)
	c.from = v[5]
	c.at = v[6]
	c.goal = v[6]
	c.t = v[7] + late
	c.charge = v[8]
	c.dominion = v[9]
	c.strong = v[10]
	hands[c.who] = {"id": c.id, "begun": v[4], "t": c.t}
	if v[4]:
		c.begun = true
		_begins(c)
	else:
		_lifts(c)


func _part(c: Dictionary, key: String, at: Vector3, size := 1.0) -> Node3D:  # a model that belongs to this cast
	var n := _take(key)
	if n:
		n.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * size), at)
		c.parts.append([key, n])
	return n


func _drops(c: Dictionary, n: Node3D) -> void:
	for p: Array in c.parts:
		if p[1] == n:
			c.parts.erase(p)
			_give(p[0], n)
			return


func _wide(c: Dictionary) -> float:
	return c.d.radius * (Catalog.WIDER if c.id == 5 and c.dominion else 1.0)


func _lifts(c: Dictionary) -> void:  # the hands begin
	match c.id:
		4:
			c.stone = _part(c, "boulder", _feet(c.who), 0.01)
			var ground: Vector3 = skills.floor_(_ahead(c, 1.7))
			effects.project(c.key, "cracks", ground, 1.1, 60.0)
			c.root = ground
			_dust(ground, 6, 0.6, 1.0)
			_say("lifts", ground, -4.0)
		5:
			ring(c, c.at, _wide(c), Catalog.FALLS - c.t)
			_say("rumbles", c.at, -8.0)
		15:
			c.rings = []
			for i in 2:
				var n := effects.sprite(
					c.key, ["solar-circle", "rune"][i], _feet(c.who) + Vector3.UP * 3.4, Vector2.ONE * (3.4 - 1.2 * i), 60.0
				)
				c.rings.append(n)
			_say("sun", _feet(c.who) + Vector3.UP * 2.0, -4.0)
		16:
			_say("changes", _feet(c.who) + Vector3.UP, -2.0)


func _ahead(c: Dictionary, far: float) -> Vector3:
	var f := _feet(c.who)
	var turn: float = (
		main.walker.turn if c.who == main.net.me else (main.friends.all[c.who].node.rotation.y if main.friends.all.has(c.who) else 0.0)
	)
	return f + Vector3(-sin(turn), 0, -cos(turn)) * far


func _begins(c: Dictionary) -> void:  # it is let go
	var from := _feet(c.who)
	if not from.is_finite():
		from = c.from
	match c.id:
		1:
			ring(c, c.at, c.d.radius, c.d.duration - c.t)
			_say("wind", c.at + Vector3.UP * 2.0, 2.0)
			for i in ceili(7 * much()):
				_part(c, ["shard-a", "shard-b", "shard-c"][i % 3], c.at, 0.8)
		2:
			c.decoy = main.pattern.copy()
			add_child(c.decoy)
			var body := _figure(c.who)
			if body:
				c.decoy.global_transform = body.global_transform
			c.decoy.global_position = c.from
			if c.who == main.net.me:
				c.decoy.rotation.y = main.walker.turn + PI
			c.decoy.scale = Vector3.ONE * 0.93 if c.who == main.net.me else body.scale if body else Vector3.ONE
			_dust(c.from, 6, 0.5, 1.2)
			_say("rush", c.from + Vector3.UP, -3.0)
		3:
			c.funnel = effects.sprite(c.key, "tornado", c.at + Vector3.UP * 2.0, Vector2(4.4, 5.2), 60.0)
			ring(c, c.at, c.d.radius, 60.0)
			c.mark = effects.active.back().node if effects.active else null
			for i in 3:
				_part(c, ["shard-a", "shard-b", "shard-c"][i], c.at, 0.9)
			_say("wind", c.at + Vector3.UP * 2.0, -1.0, 1.3)
		4:
			c.way = c.from.direction_to(c.at)
			if not c.has("stone"):
				c.stone = _part(c, "boulder", c.from, 0.5)
			c.hung = c.stone.global_position if c.stone else c.from
			_say("flies", c.from, 2.0, 0.6)
		6:
			c.fan = []
			for i: int in Catalog.SHOTS[int(c.dominion)]:
				c.fan.append(_part(c, "boulder", from + Vector3.UP * 1.9, 0.01))
			c.fly = []
			_say("lifts", from + Vector3.UP, -6.0, 1.4)
		7:
			c.pool = effects.project(c.key, "quicksand", c.at, c.d.radius, 60.0)
			ring(c, c.at, c.d.radius, c.d.duration - c.t)
			_say("sinks", c.at, 0.0)
		8:
			_form(c.who).armor_goal = 1.0
			_form(c.who).share = 1.0
			_dust(from + Vector3.UP, 7, 0.6, 0.8, 0.4, "grains")
			_say("cracks", from + Vector3.UP, -5.0, 1.2)
		9:
			c.start = from
			_dust(from, 8, 0.7, 1.3)
			_say("sinks", from, -2.0, 1.3)
			ring(c, c.at, c.d.radius, 1.05)
		10:
			c.way = c.from.direction_to(c.at)
			c.torn = 0.0
			_say("runs", c.from, 1.0)
		11:
			effects.project(c.key, "cracks", c.at, c.d.radius, 60.0)
			var glow := effects.project(c.key, "solar-circle", c.at, c.d.radius * 0.9, 60.0)
			c.glow = glow
			ring(c, c.at, c.d.radius, c.d.duration - c.t)
			for i in 3:
				_hot(c.key, c.at + _around(2.0) + Vector3.UP * 1.0, Vector2(4.5, 2.4), c.d.duration)
			_say("burns", c.at, -3.0)
		12:
			c.way = c.from.direction_to(c.at)
			c.lance = _part(c, "sand-lance", c.from, 0.6)
			c.hung = _palm(c.who)
			effects.sprite(LOOSE, "flare", c.hung, Vector2.ONE * 0.5, 0.25)
			_say("flies", c.from, 2.0, 1.2)
		15:
			for r: Node3D in c.get("rings", []):
				if r:
					r.hide()
			c.rays = []
			for i in 2:
				var n := effects.sprite(c.key, "beam", c.at, Vector2(2.6, 40.0), 60.0)
				if n:
					n.rotation.y = PI * 0.5 * i
				c.rays.append(n)
			c.core = effects.sprite(c.key, "flare", c.at, Vector2.ONE * 4.0, 60.0)
			c.lamp = OmniLight3D.new()
			c.lamp.light_color = Color(1.0, 0.80, 0.45)
			c.lamp.light_energy = 5.0
			c.lamp.omni_range = 13.0
			add_child(c.lamp)
			c.hot = _hot(c.key, c.at, Vector2(6.0, 4.0), 60.0)
			ring(c, c.at, c.d.radius, 60.0)
			c.mark = effects.active.back().node if effects.active else null
			c.last = Vector3.INF
			_say("hums", c.at + Vector3.UP * 2.0, 0.0)
		16:
			_form(c.who).goal = 1.0
			effects.project(LOOSE, "shockwave", from, 5.0, 0.5)
			_burst(from + Vector3.UP * 0.3, 10, 5.0, 0.7)
			_dust(from, 12, 1.4, 2.2)
			_shake(from, 0.6)
			_say("strikes", from + Vector3.UP, -2.0, 0.8)


func _beat(c: Dictionary, kind: String, i: int, from: Vector3, to: Vector3, late: float) -> void:
	match c.id:
		3:
			c.goal = to
		5, 9:
			c.out = true
			_erupts(c, to, _wide(c))
		6:
			if kind == "shot" and i < c.fan.size():
				var n: Node3D = c.fan[i]
				c.fan[i] = null
				c.fly.append(
					{"i": i, "node": n, "from": n.global_position if n else from, "at": from, "way": from.direction_to(to), "t": late}
				)
				_say("flies", from, -1.0, 1.5)
			elif kind == "impact":
				for f: Dictionary in c.fly.duplicate():
					if f.i == i:
						c.fly.erase(f)
						_drops(c, f.node)
				_burst(to, 3, 3.0, 0.4)
				_dust(to, 2, 0.2, 0.9)
				_say("breaks", to, -6.0, 1.3)
		13:
			if kind == "warning":
				ring(c, to, c.d.radius, Catalog.FALLS - late)
				var dark := effects.project(c.key, "crater", to, c.d.radius, Catalog.FALLS - late)
				c.get_or_add("falls", []).append(
					{"node": _part(c, "boulder", to + Vector3.UP * 60.0, 1.3), "at": to, "t": late, "dark": dark, "i": i}
				)
			else:
				for f: Dictionary in c.get("falls", []).duplicate():
					if f.i == i:
						c.falls.erase(f)
						_drops(c, f.node)
				_strikes(to, c.d.radius, 0.7)
		14:
			if kind == "warning":
				c.rim = ring(c, to, c.d.radius, Catalog.WARNING - late, true)
				c.under = to
				_say("rumbles", to, 2.0, 0.7)
			else:
				_breach(c, i, to)


func _strikes(at: Vector3, wide: float, power: float) -> void:  # something heavy comes down
	effects.project(LOOSE, "crater", at, wide * 0.9, 4.0)
	effects.project(LOOSE, "shockwave", at, wide * 1.2, 0.35)
	_burst(at + Vector3.UP * 0.3, 9, 5.5, 0.7)
	_dust(at, 9, wide * 0.6, 2.2, 1.6)
	_shake(at, power)
	_say("strikes", at, 1.0)


func _erupts(c: Dictionary, at: Vector3, wide: float) -> void:  # Sand Spikes, and whoever comes out of the ground
	if c.id == 5:
		for i in 5 if c.dominion else 3:
			var n := _part(c, "sand-spikes", at + Vector3(cos(i * 2.1 + 0.4), 0, sin(i * 2.1 + 0.4)) * wide * (0.42 if i else 0.0), 0.01)
			c.get_or_add("spikes", []).append(
				{"node": n, "at": n.global_position if n else at, "size": wide * (0.38 if i else 0.50), "turn": i * 1.3}
			)
		c.stays = 1.3
		_say("cracks", at, 1.0)
	else:
		effects.sprite(LOOSE, "eruption", at + Vector3.UP * 1.4, Vector2(4.4, 4.0), 0.7, Vector3.UP * 0.6)
		_say("strikes", at, 0.0, 1.2)
	effects.project(LOOSE, "shockwave", at, wide, 0.4)
	_burst(at + Vector3.UP * 0.2, 8, 5.0, 0.5, 1.6)
	_dust(at, 8, wide * 0.7, 1.7, 1.8)
	_shake(at, 0.5)


func _breach(c: Dictionary, i: int, at: Vector3) -> void:  # Leviathan
	var n := effects.model(LOOSE, "leviathan-breach", at + Vector3.DOWN * 2.1, Catalog.DIVE)
	if n:
		n.rotation.y = i * 2.2 + c.token
		var all := n.find_children("*", "AnimationPlayer", true, false)
		if all:
			var clip: AnimationPlayer = all[0]
			clip.play(clip.get_animation_list()[0], -1.0, 1.5)
	for k in 3:
		effects.sprite(LOOSE, "eruption", at + _around(2.5) + Vector3.UP * 2.0, Vector2(6.0, 6.0), 0.9, Vector3.UP * 2.0)
	_burst(at + Vector3.UP * 0.4, 14, 9.0, 1.1, 1.5)
	_dust(at, 14, 4.0, 3.6, 2.4)
	effects.project(LOOSE, "shockwave", at, c.d.radius, 0.5)
	effects.project(LOOSE, "crater", at, c.d.radius * 0.8, 5.0)
	_shake(at, 1.0)
	_say("roars", at + Vector3.UP * 2.0, 5.0, 0.7)


func _ends(k: Vector2i, why: String, at: Vector3) -> void:
	if not live.has(k):
		return
	var c: Dictionary = live[k]
	live.erase(k)
	if hands.has(c.who) and hands[c.who].id == c.id and (not c.begun or c.id == 15):
		hands.erase(c.who)
	match c.id:
		2:
			if is_instance_valid(c.get("decoy")):
				_dust(c.decoy.global_position + Vector3.UP * 0.6, 8, 0.4, 1.1, 0.5)
				c.decoy.queue_free()
			var f := _feet(c.who)
			if f.is_finite():
				for i in 3:
					_dust(f + Vector3.UP * 0.55 * i, 3, 0.35, 0.8, 1.2, "grains", 0.5)
		4:
			if c.begun:
				var p: Vector3 = at if why == "struck" else (c.stone.global_position if c.get("stone") else c.from)
				if why == "struck":
					_strikes(p, Catalog.SPLASH if c.dominion else 1.2, 0.4 + 0.3 * c.charge * 0.5)
				_burst(p, 7, 4.0, 0.8)
				_dust(p, 5, 0.5, 1.5)
		8:
			if forms.has(c.who):
				forms[c.who].armor_goal = 0.0
				if why == "broken":
					forms[c.who].armor = 0.0
			var f := _feet(c.who)
			if f.is_finite():
				_burst(f + Vector3.UP * 1.2, 8, 3.0, 0.5)
				_say("breaks", f + Vector3.UP, 0.0)
		12:
			if why == "struck":
				_dust(at, 5, 0.3, 0.9, 0.8, "grains")
				_burst(at, 3, 3.0, 0.3)
				_say("breaks", at, -4.0, 1.5)
				if c.dominion:
					_scorched(c.from, at)
		15:
			if is_instance_valid(c.get("lamp")):
				c.lamp.queue_free()
			if c.begun:
				_dust(c.at, 6, 1.0, 1.4, 1.0, "embers", 1.0)
		16:
			if forms.has(c.who):
				forms[c.who].goal = 0.0
			var f := _feet(c.who)
			if f.is_finite() and c.begun:
				_dust(f + Vector3.UP * 0.5, 10, 0.8, 1.6)
				_say("rush", f + Vector3.UP, -4.0)
	if c.id == 5 and c.begun and why == "expired" and not c.has("sinks"):  # the spikes stand a little longer than the rule lasts
		c.sinks = 0.0
		live[Vector2i(-1 - c.key, 0)] = c
		c.who = 0
		return
	for p: Array in c.parts:
		_give(p[0], p[1])
	c.parts = []
	effects.cancel(c.key)


func _scorched(from: Vector3, to: Vector3) -> void:  # what the lance leaves behind under Dominion
	var many := clampi(ceili(from.distance_to(to) / 1.8), 1, 24)
	for i in many + 1:
		_glass(skills.floor_(from.lerp(to, float(i) / many)), 1.0)


func _glass(at: Vector3, wide: float) -> void:
	effects.project(LOOSE, "solar-circle", at, wide, Catalog.TRAIL.lasts)
	effects.project(LOOSE, "cracks", at, wide, Catalog.TRAIL.lasts)


# ---- every picture
func _process(dt: float) -> void:
	clock += dt
	shook = maxf(shook - dt * 1.7, 0.0)
	for k: Vector2i in live.keys():
		var c: Dictionary = live[k]
		c.t += dt
		if c.t > c.d.duration + 25.0 and c.id != 4:  # the host has gone silent
			_ends(k, "cancelled", Vector3.ZERO)
			continue
		_moves(k, c, dt)
	for who: int in hands.keys():
		var h: Dictionary = hands[who]
		h.t += dt
		if h.begun and h.t > Gestures.HOLDS[h.id]:
			hands.erase(who)
	_fall(dt)
	for who: int in forms.keys():
		var f: Form = forms[who]
		if not is_instance_valid(f.figure) or f.over():
			_undress(who)
		else:
			f.tick(dt, who != main.net.me or main.me.out)
	for who: int in stacks.keys() + main.friends.all.keys():
		var many: int = stacks.get(who, 0) if _feet(who).is_finite() else 0
		_orbit(who, many + (5 if has(who, 16) else 0))
	_write(dt)
	for id: int in main.friends.all:  # sand on the wind has no body
		var f: Dictionary = main.friends.all[id]
		if hidden(id):
			f.figure.visible = false
			f.sandy = true
		elif f.get("sandy", false):
			f.sandy = false
			f.figure.visible = f.life > 0.0
	var storm: bool = skills.in_storm() and not main.life.dead()
	var thick: float = move_toward(
		veil.get_shader_parameter("much") if veil.get_shader_parameter("much") else 0.0, 1.0 if storm else 0.0, dt * 1.5
	)
	veil.set_shader_parameter("much", thick)
	veil.set_shader_parameter("light", 0.12 + 0.88 * main.day.light)
	sheet.visible = thick > 0.0


func _moves(k: Vector2i, c: Dictionary, dt: float) -> void:
	var from := _feet(c.who) if c.who else Vector3.INF
	match c.id:
		1:
			for i in _often(c, "a", 0.05, dt):
				var off := _around(c.d.radius)
				var side := off.normalized().rotated(Vector3.UP, 1.45) * 6.5
				var s := luck.randf_range(3.5, 6.5)
				effects.sprite(c.key, "dust", c.at + off + Vector3.UP * luck.randf_range(0.2, 3.0), Vector2(s, s * 0.7), 1.5, side)
			for i in _often(c, "b", 0.05, dt):
				var off := _around(c.d.radius)
				effects.sprite(
					c.key,
					"grains",
					c.at + off + Vector3.UP * luck.randf_range(0.2, 2.5),
					Vector2.ONE * 1.6,
					0.8,
					off.normalized().rotated(Vector3.UP, 1.5) * 9.0
				)
			_circles(c, c.at, c.d.radius * 0.7, 1.4, 1.1)
		2:
			if is_instance_valid(c.get("decoy")):  # one stands in it at first
				c.decoy.visible = (
					c.decoy.global_position.distance_to(
						main.walker.cam.global_position * Vector3(1, 0, 1) + Vector3.UP * c.decoy.global_position.y
					)
					> 1.1
				)
			if from.is_finite():
				for i in _often(c, "a", 0.03, dt):
					effects.sprite(
						LOOSE,
						"grains" if i % 2 else "dust",
						from + _around(0.35) + Vector3.UP * luck.randf_range(0.1, 1.5),
						Vector2.ONE * 0.9,
						0.7,
						Vector3.UP * 0.3
					)
		3:
			c.at = c.at.lerp(c.goal, 1.0 - exp(-dt * 9.0)) if c.at.distance_to(c.goal) < 8.0 else c.goal
			if c.funnel:
				c.funnel.global_position = c.at + Vector3.UP * 2.3
				c.funnel.scale.x = 4.4 * (0.93 + 0.07 * sin(clock * 21.0)) * (1.0 if fmod(clock, 0.16) < 0.08 else -1.0)
			if c.mark:
				c.mark.global_position = c.at
			for i in _often(c, "a", 0.07, dt):
				effects.sprite(LOOSE, "dust", c.at + _around(1.2) + Vector3.UP * 0.3, Vector2(1.8, 1.2), 0.7, _around(1.5))
			for i in _often(c, "b", 0.12, dt):
				effects.sprite(c.key, "slash", c.at + _around(1.4) + Vector3.UP * luck.randf_range(0.8, 3.5), Vector2(1.6, 0.6), 0.25)
			_circles(c, c.at, 1.7, 1.2, 5.0)
		4:
			_flies_boulder(c, dt)
		5:
			_grows_spikes(k, c, dt)
		6:
			_barrage(c, from, dt)
		7:
			if c.pool:
				c.pool.rotate_y(-dt * 1.1)
			for i in _often(c, "a", 0.12, dt):
				var off: Vector3 = _around(1.0).normalized() * c.d.radius * luck.randf_range(0.6, 1.0)
				effects.sprite(c.key, "dust", c.at + off + Vector3.UP * 0.2, Vector2(1.6, 0.8), 0.9, -off * 0.6)
		9:
			if not c.has("out"):
				var long := maxf(Judge.Execution._far(c.start, c.at) / c.d.speed, 0.05)
				var p: Vector3 = c.start.lerp(c.at, minf(c.t / long, 1.0))
				p = skills.floor_(p + Vector3.UP * 0.5)
				for i in _often(c, "a", 0.03, dt):
					effects.sprite(LOOSE, "dust", p + _around(0.4) + Vector3.UP * 0.25, Vector2(1.3, 1.0), 0.6, Vector3.UP * 0.9)
				if c.get("ridge", Vector3.INF).distance_to(p) > 1.3:
					c.ridge = p
					effects.project(LOOSE, "cracks", p, 0.9, 1.6)
					_burst(p, 2, 2.2, 0.35, 1.5)
		10:
			_tears(c, dt)
		11:
			if c.glow:
				c.glow.rotate_y(dt * 0.2)
			for i in _often(c, "a", 0.05, dt):
				effects.sprite(
					c.key,
					"embers",
					c.at + _around(c.d.radius) + Vector3.UP * 0.4,
					Vector2.ONE * luck.randf_range(0.8, 1.5),
					0.9,
					Vector3.UP * 1.1
				)
			for i in _often(c, "b", 0.35, dt):
				effects.sprite(c.key, "dust", c.at + _around(c.d.radius * 0.8) + Vector3.UP * 0.9, Vector2.ONE * 2.0, 1.4, Vector3.UP * 0.9)
		12:
			if c.lance:
				var p: Vector3 = c.from + c.way * minf(c.t * c.d.speed, c.d.range)
				p = c.hung.lerp(p, smoothstep(0.0, 0.15, c.t))
				var up := Vector3.RIGHT if absf(c.way.y) > 0.95 else Vector3.UP
				var side: Vector3 = c.way.cross(up).normalized()
				c.lance.global_transform = Transform3D(
					Basis(side, c.way, side.cross(c.way)).scaled_local(Vector3.ONE * 0.75), p - c.way * 1.2
				)
				for i in _often(c, "a", 0.02, dt):
					effects.sprite(LOOSE, "grains", p - c.way * luck.randf_range(0.5, 1.6), Vector2.ONE * 0.6, 0.4)
		13:
			for f: Dictionary in c.get("falls", []):
				f.t += dt
				var k_ := clampf(f.t / Catalog.FALLS, 0.0, 1.0)
				if f.node:
					f.node.global_position = f.at + Vector3.UP * (1.0 + 34.0 * (1.0 - k_ * k_))
					f.node.rotation = Vector3(f.t * 2.0, f.t * 1.3, 0.0)
				if f.dark:
					f.dark.scale = Vector3(1, 0, 1) * c.d.radius * lerpf(0.15, 0.8, k_) + Vector3.UP
		14:
			if c.has("under"):
				for i in _often(c, "a", 0.06, dt):
					var off := _around(1.0).normalized()
					effects.sprite(
						c.key, "dust", c.under + off * luck.randf_range(1.0, 4.0) + Vector3.UP * 0.2, Vector2(1.6, 0.9), 0.8, off * 3.0
					)
		15:
			_sun(c, from, dt)
		16:
			if not from.is_finite():
				return
			var fast := 1.0 if c.begun else 3.0
			for i in _often(c, "a", 0.05 if not c.begun else 0.16, dt):
				var off := _around(1.0).normalized() * (1.5 - minf(c.t, 1.0) * 0.6)
				effects.sprite(
					LOOSE,
					"dust" if i % 2 else "grains",
					from + off + Vector3.UP * luck.randf_range(0.0, 1.9 if not c.begun else 0.5),
					Vector2.ONE * 1.2,
					0.7,
					off.rotated(Vector3.UP, 1.5) * 2.5 * fast + Vector3.UP
				)


func _circles(c: Dictionary, at: Vector3, wide: float, high: float, fast: float) -> void:  # the stones of this cast go round
	for i in c.parts.size():
		var a: float = clock * fast * (1.0 + 0.15 * i) + i * TAU / c.parts.size()
		var n: Node3D = c.parts[i][1]
		n.global_position = at + Vector3(cos(a), 0, sin(a)) * wide * (0.6 + 0.12 * i) + Vector3.UP * (high + 0.8 * sin(a * 0.7 + i))
		n.rotation = Vector3(a, a * 1.3, 0.0)


func _flies_boulder(c: Dictionary, dt: float) -> void:
	if not c.get("stone"):
		return
	var n: Node3D = c.stone
	var full := clampf((c.charge if c.begun else c.t) / c.d.charge_limit, 0.0, 1.0)
	var size := lerpf(0.42, 0.80, full)
	if not c.begun:
		var up := smoothstep(0.0, 0.45, c.t)
		var hold := _ahead(c, 1.9) + Vector3.UP * lerpf(-0.5, 1.05, up)
		if c.who == main.net.me:
			var cam: Camera3D = main.walker.cam
			hold = c.root.lerp(cam.global_position + cam.global_basis * Vector3(0.0, -0.42, -2.6), up)
		n.global_transform = Transform3D(
			Basis.from_euler(Vector3(clock * 0.5, clock * 0.8, 0)).scaled(Vector3.ONE * size * maxf(up, 0.05)),
			hold + Vector3.UP * 0.03 * sin(clock * 3.0)
		)
		for i in _often(c, "a", 0.09, dt):
			effects.sprite(c.key, "grains", hold + _around(0.7) + Vector3.DOWN * 0.7, Vector2.ONE * 0.6, 0.5, Vector3.UP * 1.6)
		if full >= 1.0 and not c.has("full"):
			c.full = true
			effects.sprite(LOOSE, "flare", hold, Vector2.ONE * 2.0, 0.35)
		return
	var p: Vector3 = c.from + c.way * minf(c.t * c.d.speed, c.d.range)
	p = c.hung.lerp(p, smoothstep(0.0, 0.22, c.t))
	n.global_transform = Transform3D(Basis.from_euler(Vector3(-clock * 7.0, clock * 1.5, 0)).scaled(Vector3.ONE * size), p)
	for i in _often(c, "b", 0.03, dt):
		effects.sprite(LOOSE, "dust", p + _around(0.4), Vector2.ONE * 1.3, 0.6)


func _grows_spikes(k: Vector2i, c: Dictionary, dt: float) -> void:
	if not c.begun:
		for i in _often(c, "a", 0.05, dt):
			effects.sprite(c.key, "grains", c.at + _around(_wide(c)) + Vector3.UP * 0.2, Vector2.ONE * 0.7, 0.4, Vector3.UP * 1.4)
		return
	var up := smoothstep(0.0, 0.13, c.t) * (1.0 - smoothstep(0.75, 1.25, c.t))
	for s: Dictionary in c.get("spikes", []):
		if s.node:
			s.node.global_transform = Transform3D(
				Basis(Vector3.UP, s.turn).scaled(Vector3.ONE * s.size), s.at + Vector3.DOWN * s.size * 2.7 * (1.0 - up)
			)
	if c.has("sinks") and c.t > 1.3:
		live.erase(k)
		for p: Array in c.parts:
			_give(p[0], p[1])
		c.parts = []
		effects.cancel(c.key)
	elif c.t > 0.75:
		for i in _often(c, "b", 0.05, dt):
			effects.sprite(LOOSE, "dust", c.at + _around(_wide(c) * 0.7) + Vector3.UP * 0.4, Vector2.ONE * 1.4, 0.7)


func _barrage(c: Dictionary, from: Vector3, dt: float) -> void:
	var side := Vector3.RIGHT
	var ahead := Vector3.FORWARD
	if from.is_finite():
		ahead = (_ahead(c, 1.0) - from).normalized()
		side = ahead.cross(Vector3.UP)
	for i in c.fan.size():
		if c.fan[i]:
			var x: float = i - (c.fan.size() - 1) * 0.5
			var p := from + Vector3.UP * (2.05 - 0.05 * x * x + 0.04 * sin(clock * 3.0 + i)) + side * x * 0.42 + ahead * 0.9
			c.fan[i].global_transform = Transform3D(
				Basis.from_euler(Vector3(clock + i, clock * 1.4, 0)).scaled(Vector3.ONE * 0.17 * smoothstep(0.0, 0.3, c.t)), p
			)
	for f: Dictionary in c.fly:
		f.t += dt
		var p: Vector3 = f.at + f.way * minf(f.t * c.d.speed, c.d.range)
		p = f.from.lerp(p, smoothstep(0.0, 0.12, f.t))
		if f.node:
			f.node.global_transform = Transform3D(Basis.from_euler(Vector3(clock * 9.0, clock * 4.0, 0)).scaled(Vector3.ONE * 0.19), p)
		for i in _often(c, "a", 0.025, dt):
			effects.sprite(LOOSE, "embers" if i % 2 else "grains", p, Vector2.ONE * 0.45, 0.35)


func _tears(c: Dictionary, dt: float) -> void:  # the crack runs, and spikes come up behind it
	var goal := minf(c.t * c.d.speed, c.d.range)
	while c.torn < goal:
		var ways := [[c.from, c.way, c.torn]]
		if c.dominion and c.torn > Catalog.BRANCH.from and c.torn < Catalog.BRANCH.to:
			for s: float in [-1.0, 1.0]:
				ways.append(
					[c.from + c.way * Catalog.BRANCH.from, c.way.rotated(Vector3.UP, s * Catalog.BRANCH.turn), c.torn - Catalog.BRANCH.from]
				)
		for w: Array in ways:
			var p: Vector3 = skills.floor_(w[0] + w[1] * w[2] + Vector3.UP * 0.5)
			effects.project(LOOSE, "cracks", p, 1.35, 2.6)
			if near(p):
				var n := _part(c, "sand-spikes", p + Vector3.DOWN * 2.0, 0.34)
				c.get_or_add("teeth", []).append({"node": n, "at": p, "t": 0.0, "turn": c.torn})
				_dust(p, 1, 0.4, 1.1)
				effects.sprite(LOOSE, "flare", p + Vector3.UP * 0.2, Vector2.ONE * 0.9, 0.3)
			_shake(p, 0.22)
		c.torn += 1.5
	for s: Dictionary in c.get("teeth", []):
		s.t += dt
		var up := smoothstep(0.0, 0.12, s.t) * (1.0 - smoothstep(0.6, 1.0, s.t))
		if s.node:
			s.node.global_transform = Transform3D(
				Basis(Vector3.UP, s.turn).scaled(Vector3.ONE * 0.36), s.at + Vector3.DOWN * 1.0 * (1.0 - up)
			)


func _sun(c: Dictionary, from: Vector3, dt: float) -> void:
	if not c.begun:
		if from.is_finite():
			for i in 2:
				var r: Node3D = c.rings[i]
				if r:
					var wide := (3.6 - 1.4 * i) * smoothstep(0.0, 1.2, c.t)
					r.global_transform = Transform3D(
						(
							Basis(Vector3.UP, clock * (0.9 if i else -0.6))
							* Basis(Vector3.RIGHT, PI * 0.5).scaled(Vector3.ONE * maxf(wide, 0.01))
						),
						from + Vector3.UP * (3.3 + 0.35 * i)
					)
			for i in _often(c, "a", 0.05, dt):
				effects.sprite(c.key, "grains", from + _around(1.6), Vector2.ONE * 0.8, 1.1, Vector3.UP * 2.4)
		if c.t >= Catalog.SUN.summons and not c.has("told"):
			c.told = true
			ring(c, c.at, c.d.radius, c.d.cast_time - c.t)
			effects.project(c.key, "solar-circle", c.at, c.d.radius * 1.3, c.d.cast_time - c.t)
			_say("sun", c.at + Vector3.UP, -2.0, 1.4)
		return
	c.at = c.at.lerp(c.goal, 1.0 - exp(-dt * 12.0))
	var calm: bool = main.menu.wants("dim")
	var beat := 1.0 if calm else 1.0 + 0.08 * sin(clock * 31.0)
	var opens := smoothstep(0.0, 0.25, c.t) * (1.0 - smoothstep(c.d.duration - 0.35, c.d.duration, c.t))
	for i in 2:
		var n: Node3D = c.rays[i]
		if n:
			n.global_transform = Transform3D(
				Basis(Vector3.UP, PI * 0.5 * i + 0.3).scaled_local(Vector3(maxf(3.0 * beat * opens, 0.01), 50.0, 1.0)),
				c.at + Vector3.UP * 11.0  # its lower end narrows and fades out: under the ground
			)
	if c.core:
		c.core.global_position = c.at + Vector3.UP * 0.7
		c.core.scale = Vector3(4.2, 3.0, 1.0) * beat * maxf(opens, 0.01)
	if c.mark:
		c.mark.global_position = c.at
	c.lamp.global_position = c.at + Vector3.UP * 1.6
	c.lamp.light_energy = (2.5 if calm else 5.0) * opens * beat
	c.hot.global_position = c.at + Vector3.UP * 1.8
	if c.last.distance_to(c.at) > 1.2:
		c.last = c.at
		_glass(c.at, 1.1)
	for i in _often(c, "a", 0.05, dt):
		effects.sprite(LOOSE, "embers", c.at + _around(1.2) + Vector3.UP * 0.4, Vector2.ONE * 1.0, 0.7, _around(3.0) + Vector3.UP * 2.0)
	for i in _often(c, "b", 0.8, dt):
		effects.project(LOOSE, "shockwave", c.at, 2.8, 0.35)
	_shake(c.at, 0.16)


func _fall(dt: float) -> void:
	for b: Dictionary in bits.duplicate():
		b.left -= dt
		if b.left <= 0.0:
			_give(b.key, b.node)
			bits.erase(b)
			continue
		b.speed.y -= 13.0 * dt
		var p: Vector3 = b.node.global_position + b.speed * dt
		if p.y < b.floor and b.speed.y < 0.0:
			p.y = b.floor
			b.speed *= Vector3(0.5, -0.25, 0.5)
			b.spin *= 0.5
		b.node.global_position = p
		b.node.rotation += b.spin * dt
		b.node.scale = Vector3.ONE * b.size * smoothstep(0.0, 0.4, b.left)


# ---- bodies
func _form(who: int) -> Form:
	if not forms.has(who):
		var body := _figure(who)
		var cache := effects.cache
		var crack: Texture2D = cache.surfaces.cracks.get_shader_parameter("picture") if cache.surfaces.has("cracks") else null
		var f := Form.new(body, main.me.hands if who == main.net.me else null, cache.make("sandstone-armor"), crack, main.noise)
		add_child(f)
		forms[who] = f
	return forms[who]


func _undress(who: int) -> void:
	if forms.has(who):
		forms[who].ends()
		forms.erase(who)


func _orbit(who: int, many: int) -> void:  # a small shard for every cast that struck, and the larger ones of Dominion
	var all: Array = orbits.get_or_add(who, [])
	while all.size() > many:
		var last: Node3D = all.pop_back()
		if last:
			_give("shard-b", last)
	while all.size() < many:
		all.append(_take("shard-b"))
	if many == 0:
		orbits.erase(who)
		return
	var f := _feet(who)
	var seen := f.is_finite() and near(f) and not hidden(who)
	var small: int = stacks.get(who, 0)
	for i in many:
		var n: Node3D = all[i]
		if n == null:
			continue
		n.visible = seen
		if not seen:
			continue
		var big := i >= small
		var a := clock * (0.9 if big else 1.6) + i * TAU / maxi(many - small if big else small, 1)
		var high := 1.25 + 0.45 * sin(a * 1.7 + i) if big else 1.05 + 0.08 * sin(clock * 2.0 + i)
		var size := 0.75 if big else 0.28 * (1.35 if small == Catalog.STACKS else 1.0)
		n.global_transform = Transform3D(
			Basis.from_euler(Vector3(0.3, a * 1.5, 0.2)).scaled(Vector3.ONE * size),
			f + Vector3(cos(a), 0, sin(a)) * (1.25 if big else 0.75) + Vector3.UP * high
		)


# ---- hands and glyphs
func _hand(who: int) -> float:  # for figure/gestures.gd, below 0: they rest
	if not hands.has(who):
		return -1.0
	var h: Dictionary = hands[who]
	return h.id * Gestures.SPAN + (Gestures.RELEASED + minf(h.t, 9.9) if h.begun else minf(h.t, 9.9))


func arms(id: int, f: Dictionary, dt: float) -> bool:  # those of a friend. -> they belong to a skill (net/friends.gd)
	var x := _hand(id)
	if x < 0.0 and not f.get("sands", false):
		return false
	var b: Node3D = f.figure
	f.sands = x >= 0.0 or b.arms.much > 0.0
	b.arms.gestures.follow("skill" if x >= 0.0 else "away", maxf(x, 0.0))
	var eyes := Transform3D(
		f.node.global_basis.scaled_local(b.scale), f.node.global_position + f.node.global_basis * Vector3(0, 1.46, -0.07)
	)
	b.gesture(eyes, x >= 0.0, dt)
	return true


func mine(_dt: float) -> void:  # the own hands, and the own body while it is sand
	var x := _hand(main.net.me)
	var me: Node3D = main.me
	if x >= 0.0 and me.pose in ["away", "swing", "skill"] and not main.life.dead():
		me.pose = "skill"
		me.seals = x
		if x < 17.0 * Gestures.SPAN:
			me.shine(_palm(main.net.me), 0.55, GOLD)
	if hidden(main.net.me):
		me.figure.visible = false
		me.hands.visible = false


func _speaks(who: int, id: int) -> void:  # the invocation, word after word, one glyph each
	if not glyphs.has(who):
		var l := Label3D.new()
		l.font = Wheel.kirren
		l.font_size = 150
		l.outline_size = 14
		l.modulate = GOLD
		l.outline_modulate = Color(0.16, 0.08, 0.0, 0.6)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.render_priority = 6
		l.outline_render_priority = 5
		add_child(l)
		glyphs[who] = {"label": l}
	glyphs[who].merge({"words": Catalog.definition(id).phrase.split(" "), "t": 0.0, "id": id, "at": Vector3.INF}, true)


func _write(dt: float) -> void:
	for who: int in glyphs.keys():
		var g: Dictionary = glyphs[who]
		var l: Label3D = g.label
		g.t += dt
		var i := floori(g.t / SPOKEN)
		var from := _feet(who)
		if i >= g.words.size() and g.t > g.words.size() * SPOKEN + 0.35 or not from.is_finite():
			l.queue_free()
			glyphs.erase(who)
			continue
		var last: bool = i >= g.words.size() - 1
		i = mini(i, g.words.size() - 1)
		l.text = g.words[i]
		var x: float = g.t - i * SPOKEN
		var own: bool = who == main.net.me and not main.me.out
		var p := _palm(who) + Vector3.UP * 0.42
		if own:
			var cam: Camera3D = main.walker.cam
			p = cam.global_position + cam.global_basis * Vector3(0.0, 0.10, -1.35)
		if last and g.at == Vector3.INF and g.id == 2:  # it stays with the decoy
			g.at = p
		l.global_position = g.at if g.at != Vector3.INF else p
		l.pixel_size = 0.0013 if own else 0.0030
		l.visible = near(from) and not main.menu.open
		var gone := smoothstep(0.0, 0.35, g.t - g.words.size() * SPOKEN) if last else smoothstep(SPOKEN - 0.08, SPOKEN, x)
		l.modulate.a = smoothstep(0.0, 0.09, x) * (1.0 - gone) * (0.8 if own else 1.0)
		l.outline_modulate.a = 0.6 * l.modulate.a
