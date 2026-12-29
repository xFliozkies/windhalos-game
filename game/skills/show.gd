extends Node3D
# What one sees and hears of the skills of the Desert Sorcerer, the same way for the own ones and for those of others. It follows what the host tells (judge.gd) and decides nothing.
# Warnings are drawn always and on every graphics level. Dust, stones and light are fewer on the lower levels and beyond FAR.
const Catalog := preload("catalog.gd")
const Judge := preload("judge.gd")
const Effects := preload("effects.gd")
const Form := preload("form.gd")
const Gestures := preload("../figure/gestures.gd")
const Rite := preload("rite.gd")
const Zone := preload("zone.gd")
const Clones := preload("clones.gd")
const FAR := 170.0
const LOOSE := -1  # things that outlive their cast
const MARKS := -7
const BITS := 70  # stones that fly about at the same time
const LEAP := {"up": 10.0, "round": 6.5, "comes": 0.45, "long": 30.0}  # the way of the Leviathan: so many metres straight up out of the sand, a half circle with this radius, and as far straight down again; seconds of the warning until it breaks out; metres of its body
const HIGH := 150.0  # metres above the ground the sign of Judgment stands in the sky
const SUNNY := 16.0  # metres above the ground the small sun of Judgment stands
const STEP := {"every": 0.85, "wide": 0.95, "lasts": 6.0, "most": 60}  # what Dominion leaves behind: metres between two of them, metres each, seconds, how many at once
const GOLD := Color(1.0, 0.84, 0.52)
var skills: Node
var main: Node3D
var effects: Effects
var live := {}  # Vector2i(player, token): a cast
var hands := {}  # player: {id, begun, t}, what the hands do
var clones: Clones
var spun := {}  # player: seconds since Dust Devil has thrown them up
var stacks := {}
var forms := {}  # player: Form
var orbits := {}  # player: the shards that fly round them
var bits := []  # stones that fly about: {node, speed, spin, left, long, size}
var spare := {}  # model: stones nobody needs now
var rites := {}  # player: the circle of their ritual
var gems := {}  # player: the God Shard of Memory they have in their hand
var deserts := {}  # number of the cast (key): Zone
var acts := []  # what moves by itself for a while: {node, t, long, does}
var trodden := {}  # player: [where the last step of their Dominion fell]
var steps := PackedFloat32Array()  # when each of the steps that lie there will be gone
var level := ""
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
	effects.darkens = _dusky
	add_child(effects)
	clones = Clones.new(self)
	add_child(clones)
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
	if region >= 3 or absf(center.y - main.ground_at(center.x, center.z)) > 0.7:  # a room, a stone or a roof: flat
		return {"texture": null, "bounds": Vector4.ZERO}
	return {"texture": main.sheets[region].fine_height, "bounds": main.spread(main.grid(center.z))}


func _dusky(p: Vector3) -> bool:
	for z: Zone in deserts.values():
		if z.holds(p):
			return true
	return false


func warm() -> void:  # behind the loading picture everything is drawn once
	while not effects.cache.loaded:
		await main.breathe()
		await get_tree().process_frame
	for id in range(1, Catalog.ROWS.size() + 1):  # the letters of all rituals
		for w: String in Catalog.words(id):
			Rite.letter(w).get_mesh_arrays()
			await main.breathe()
	effects.cache.things["sky-letters"] = [_circle_of_letters(), effects.cache.things["sky-sign"][1].duplicate()]
	effects.cache.things["sky-letters"][1].set_shader_parameter("kind", 3)
	await main.breathe()
	var cam: Camera3D = main.walker.cam
	var at: Vector3 = cam.global_position - cam.global_basis.z * 5.0
	for key: String in effects.cache.things:
		effects.solid(LOOSE, key, at, Vector3.ONE, 2.0)
	for key: String in effects.cache.surfaces:
		effects.project(LOOSE, key, main.walker.position - cam.global_basis.z * 4.0, 1.0, 2.0)
	for key: String in effects.cache.models:
		var n := effects.model(LOOSE, key, at, 2.0)
		if n:
			n.scale = Vector3.ONE * 0.2
	var hot := _hot(LOOSE, at, Vector2.ONE, 2.0)
	var desert := Zone.new(effects, main.walker.position, 12.0, 0.1, 1)
	desert.t = 9.0
	desert.tick(0.0, 0.0, skills.floor_)
	var rite := Rite.new(effects, 14, true)
	add_child(rite)
	rite.tick(0.6, main.walker.position - cam.global_basis.z * 3.0, Vector3.UP, 0.0, false)
	var gem := effects.solid(LOOSE, "crystal", at, Vector3.ONE * 0.2, 2.0, Vector3.ZERO, false)
	var lamp := _lamp(main.walker.position - cam.global_basis.z * 4.0)  # land and grass below a lamp are drawn another way: without this the first beam stops the picture
	sheet.visible = true
	var form := _form(main.net.me)
	form.goal = 1.0
	form.sand = 1.0
	form.tick(0.0, true)
	var decoy: Node3D = main.pattern.copy()
	add_child(decoy)
	decoy.global_position = at
	clones.warm()
	skills.arena.warm()
	for i in 3:
		await RenderingServer.frame_post_draw
	skills.arena.cools()
	decoy.queue_free()
	rite.queue_free()
	lamp.queue_free()
	hot.hide()
	if gem:
		gem.hide()
	forget()


func _circle_of_letters() -> ArrayMesh:  # the words of Judgment round the circle in the sky, one mesh, 1 wide. One reads them from below
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var said: PackedStringArray = Catalog.words(15)
	var many := 20
	for i in many:
		var a := i * TAU / many
		var lies := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, PI * 0.5)
		var place := Vector3(sin(a), 0, cos(a)) * 0.865
		var word: Mesh = Rite.letter(said[i % said.size()])
		for k in word.get_surface_count():
			tool.append_from(word, k, Transform3D(lies.scaled_local(Vector3(0.40, 0.40, 0.05)), place))
	return tool.commit()


func forget() -> void:
	for k: Vector2i in live.keys():
		_ends(k, "cancelled", Vector3.ZERO)
	for who: int in forms.keys():
		_undress(who)
	for who: int in orbits.keys():
		_orbit(who, 0)
	for who: int in rites.keys():
		rites[who].queue_free()
	for who: int in gems.keys():
		_gem(who, false)
	for b: Dictionary in bits:
		_give(b.key, b.node)
	for p in ears:
		p.stop()
	rites.clear()
	deserts.clear()
	acts.clear()
	trodden.clear()
	steps.clear()
	bits.clear()
	hands.clear()
	stacks.clear()
	for who: int in spun.keys():
		_spins(who, 99.0)
	clones.forget()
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
	spun.erase(who)
	trodden.erase(who)
	_gem(who, false)
	if rites.has(who):
		rites[who].queue_free()
		rites.erase(who)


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
	if not is_inside_tree() or not effects.cache.sounds.has(key) or not near(at):  # not in it: the game is being closed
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


func _dust(at: Vector3, many: int, wide: float, size: float, up := 0.8, key := "dust", secs := 1.1) -> void:
	if not near(at):
		return
	for i in ceili(many * much()):
		var off := _around(wide)
		var s := size * luck.randf_range(0.7, 1.3)
		effects.solid(
			LOOSE,
			key,
			at + off + Vector3.UP * s * 0.3,
			Vector3(s, s * luck.randf_range(0.75, 1.0), s),
			secs * luck.randf_range(0.7, 1.2),
			off * 1.1 + Vector3.UP * up * luck.randf_range(0.5, 1.4)
		)


func _act(node: Node3D, long: float, does: Callable) -> void:  # does(node, seconds) in every picture, as long as it lives
	if node:
		acts.append({"node": node, "t": 0.0, "long": long, "does": does})
		does.call(node, 0.0)


func _spout(at: Vector3, wide: float, high: float, long := 0.9) -> void:  # the sand is thrown up: a column with a body, that rises, opens and falls together
	if not near(at):
		return
	for i in 2:
		var w: float = wide * [0.55, 0.75][i]
		var h: float = high * [1.0, 0.68][i]
		_act(
			effects.solid(LOOSE, "spout-%d" % (i + 1), at, Vector3.ONE * 0.01, long + 1.0, Vector3.ZERO, false),
			long,
			func(n: Node3D, t: float) -> void:
				var k := t / long
				n.global_transform = Transform3D(
					Basis.from_scale(
						Vector3(
							w * (0.7 + 0.8 * k),
							maxf(h * (1.0 - pow(1.0 - minf(k * 2.2, 1.0), 3.0)) * (1.0 - 0.45 * k), 0.01),
							w * (0.7 + 0.8 * k)
						)
					),
					at + Vector3.DOWN * 0.3
				)
				n.set_instance_shader_parameter(&"opacity", 1.3 * (1.0 - smoothstep(0.35, 1.0, k)))
		)
	_dust(at + Vector3.UP * high * 0.35, 5, wide * 0.4, wide * 0.55, high * 0.45)
	_dust(at, 6, wide * 0.8, wide * 0.55, 0.9)
	for i in ceili(4 * much()):
		effects.solid(
			LOOSE,
			"grains",
			at + Vector3.UP * high * 0.3 * i / 4.0,
			Vector3.ONE * wide * 1.1,
			0.9,
			Vector3.UP * high * luck.randf_range(0.5, 1.0) + _around(2.0)
		)


func _rim(at: Vector3, wide: float, long: float) -> void:  # broken rock stands up round the hole, and sinks again
	if not near(at):
		return
	var turn := luck.randf() * TAU
	_act(
		effects.solid(LOOSE, "rim", at, Vector3.ONE * wide, long + 1.0, Vector3.ZERO, false),
		long,
		func(n: Node3D, t: float) -> void:
			var up := smoothstep(0.0, 0.10, t) * (1.0 - smoothstep(long - 0.9, long, t))
			n.global_transform = Transform3D(
				Basis(Vector3.UP, turn).scaled(Vector3(wide, wide * 1.1, wide)), at + Vector3.DOWN * 0.55 * wide * (1.0 - up)
			)
	)


func _hot(token: int, at: Vector3, size: Vector2, secs: float) -> Node3D:  # trembling air. It shows the land as it was, so there is none in a desert
	var n := effects._node([effects.quad, heat])
	effects._track(n, token, secs, true)
	n.global_transform = Transform3D(Basis.from_scale(Vector3(size.x, size.y, 1.0)), at)
	n.visible = not _dusky(at)
	return n


func _lamp(at: Vector3) -> OmniLight3D:  # what the beam throws on the land
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.80, 0.45)
	l.light_energy = 5.0
	l.omni_range = 13.0
	add_child(l)
	l.global_position = at + Vector3.UP * 1.6
	return l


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
	return effects.project(c.key, key, at, wide, secs, false)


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
			m.node = effects.project(MARKS, all[i][0], all[i][1], all[i][2], 1.0, false)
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
				if v[2] == 3 and v[7] != Vector3.ZERO:
					spun[v[3]] = 0.0
					_say("wind", at + Vector3.UP, -3.0, 1.5)
		Judge.STACKS:
			var before: int = stacks.get(v[1], 0)
			stacks[v[1]] = v[2]
			if v[2] == Catalog.STACKS and before < v[2]:
				_say("ready", _feet(v[1]) + Vector3.UP, -10.0)
				if not hands.has(v[1]):
					hands[v[1]] = {"id": 17, "stage": Judge.ACTIVE, "t": 0.0}
					_speaks(v[1], 17)
		Judge.BEAM:
			var c: Dictionary = live.get(Vector2i(v[1], v[2]), {})
			if not c.is_empty():
				c.goal = v[3]
		Judge.HOLDER:
			_gem(v[1], v[2])
		Judge.CLONE:
			clones.hears(v, late)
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
	c.from = v[5]
	c.at = v[6]
	c.goal = v[6]
	c.t = v[7] + late
	c.charge = v[8]
	c.dominion = v[9]
	c.strong = v[10]
	c.stage = v[4]
	hands[c.who] = {"id": c.id, "stage": c.stage, "t": c.t}
	if c.stage == Judge.RITE:
		_speaks(c.who, c.id, c.t)
		return
	if c.stage == Judge.READY:  # the circle stays and glows. Whoever comes only now sees it too
		if not rites.has(c.who):
			_speaks(c.who, c.id, c.t + Catalog.rite(c.id))
		return
	if rites.has(c.who):
		rites[c.who].ends(true)
	if c.stage == Judge.ACTIVE:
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


func _lifts(c: Dictionary) -> void:  # the ritual is over, the hands begin
	match c.id:
		4:
			c.stone = _part(c, "boulder", _feet(c.who), 0.01)
			var ground: Vector3 = skills.floor_(_ahead(c, 1.7))
			effects.project(c.key, "crater", ground, 1.2, 60.0, false)
			c.root = ground
			_rim(ground, 0.9, 2.6)
			_spout(ground, 1.1, 1.6, 0.6)
			_say("lifts", ground, -4.0)
		5:
			ring(c, c.at, _wide(c), Catalog.FALLS - c.t)
			effects.project(c.key, "cracks", c.at, _wide(c), Catalog.FALLS - c.t, false)
			_say("rumbles", c.at, -8.0)
		15:
			_rises(c)
			_say("sun", _feet(c.who) + Vector3.UP * 2.0, -4.0)
		16:
			_say("changes", _feet(c.who) + Vector3.UP, -2.0)
			_closes_round(c)


func _closes_round(c: Dictionary) -> void:  # Dominion: walls of sand rise round everybody in reach and close over them
	c.at = _feet(c.who) if _feet(c.who).is_finite() else c.from
	var at: Vector3 = c.at
	var wide: float = Catalog.DOMINION.catches
	var long: float = c.d.cast_time
	_desert(c, 0.16, 0)
	for i in 4:
		_act(
			effects.project(LOOSE, "wall%d" % (i % 2), at, wide, long + 2.0, false),
			long + 0.9,
			func(n: Node3D, t_: float) -> void:
				var t: float = t_ + c.t * float(t_ == 0.0)
				var k := smoothstep(0.0, 0.7, t)
				var shuts := smoothstep(0.35, long, t)
				var r := lerpf(wide * (1.45 + 0.10 * i), wide * (1.0 - 0.13 * i), shuts)
				n.scale = Vector3(r, 1.0 + 1.6 * k, r)
				n.rotation.y = t * (0.5 + 0.2 * i)
				n.set_instance_shader_parameter(&"opacity", k * (1.0 - smoothstep(long, long + 0.9, t)))
		)
	for i in 10:
		_spout(skills.floor_(at + Vector3(cos(i * TAU / 10.0), 0, sin(i * TAU / 10.0)) * wide), 1.8, 4.5, 1.2)
	_shake(at, 0.6)
	_say("wind", at + Vector3.UP * 2.0, 4.0, 0.8)
	_say("rumbles", at, 0.0, 0.8)


func _rises(c: Dictionary) -> void:  # the sun of Judgment: a ball of fire, two shells of glow, three rings that turn round it, and the ring that carries the caster
	if c.has("sun"):
		return
	c.sun = effects.solid(c.key, "sun", c.at, Vector3.ONE * 0.01, 60.0, Vector3.ZERO, false)
	c.glow = []
	c.hoops = []
	c.sign = effects.solid(c.key, "sky-sign", c.at, Vector3.ONE * 0.01, 60.0, Vector3.ZERO, false)
	c.verse = effects.solid(c.key, "sky-letters", c.at, Vector3.ONE * 0.01, 60.0, Vector3.ZERO, false)
	c.pillar = []
	for key: String in ["pillar-1", "pillar-2"]:
		c.pillar.append(effects.solid(c.key, key, c.at, Vector3.ONE * 0.01, 60.0, Vector3.ZERO, false))
	c.shafts = effects.solid(c.key, "shafts", c.at, Vector3.ONE * 0.01, 60.0, Vector3.ZERO, false)
	for n: MeshInstance3D in c.pillar + [c.sign, c.verse, c.shafts]:
		if n:
			n.extra_cull_margin = 50.0
	for i in 2:
		c.glow.append(effects.solid(c.key, "corona", c.at, Vector3.ONE * 0.01, 60.0, Vector3.ZERO, false))
	for key: String in ["band", "hoop", "notches", "band", "notches"]:  # the last two below the feet
		c.hoops.append(effects.solid(c.key, key, c.at, Vector3.ONE * 0.01, 60.0, Vector3.ZERO, false))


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
			_desert(c, 0.034 if c.who == main.net.me else 0.10, 1)
			_say("wind", c.at + Vector3.UP * 2.0, 2.0)
			for i in ceili(9 * much()):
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
			_spout(c.from, 1.2, 1.9, 0.7)
			effects.project(LOOSE, "wave", c.from, 2.6, 0.5)
			_say("rush", c.from + Vector3.UP, -3.0)
		3:
			c.funnel = []
			for i in 3:
				c.funnel.append(effects.solid(c.key, "funnel-%d" % (i + 1), c.at, Vector3.ONE * 0.01, 60.0, Vector3.ZERO, false))
			c.mark = ring(c, c.at, c.d.radius, 60.0)
			_spout(c.at, 2.0, 2.4)
			for i in ceili(8 * much()):
				_part(c, ["shard-a", "shard-b", "shard-c"][i % 3], c.at, 0.7)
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
			c.pool = effects.project(c.key, "quicksand", c.at, c.d.radius * 1.05, 60.0, false)
			effects.project(LOOSE, "wave", c.at, c.d.radius, 0.8)
			ring(c, c.at, c.d.radius, c.d.duration - c.t)
			_say("sinks", c.at, 0.0)
		8:
			_form(c.who).armor_goal = 1.0
			_form(c.who).share = 1.0
			_dust(from + Vector3.UP, 7, 0.6, 0.8, 0.4, "grains")
			_spout(from, 1.3, 1.7, 0.6)
			effects.project(LOOSE, "wave", from, 3.0, 0.6)
			_say("cracks", from + Vector3.UP, -5.0, 1.2)
		9:
			c.start = from
			_spout(from, 1.4, 2.0, 0.7)
			effects.project(LOOSE, "crater", from, 1.3, 2.5)
			_say("sinks", from, -2.0, 1.3)
			ring(c, c.at, c.d.radius, 1.05)
		10:
			c.way = c.from.direction_to(c.at)
			c.torn = 0.0
			_say("runs", c.from, 1.0)
		11:
			effects.project(c.key, "hot", c.at, c.d.radius * 1.04, 60.0, false)
			effects.project(LOOSE, "wave", c.at, c.d.radius, 0.6)
			ring(c, c.at, c.d.radius, c.d.duration - c.t)
			for i in 3:
				_hot(c.key, c.at + _around(2.0) + Vector3.UP * 1.0, Vector2(4.5, 2.4), c.d.duration)
			_say("burns", c.at, -3.0)
		12:
			c.way = c.from.direction_to(c.at)
			c.lance = _part(c, "sand-lance", c.from, 0.6)
			c.hung = _palm(c.who)
			effects.solid(LOOSE, "flare", c.hung, Vector3.ONE * 0.5, 0.25)
			_say("flies", c.from, 2.0, 1.2)
		15:
			_rises(c)
			c.rays = []
			for i in 3:
				c.rays.append(effects.solid(c.key, "beam-%d" % (i + 1), c.at, Vector3.ONE * 0.01, 60.0, Vector3.ZERO, false))
			c.lamp = _lamp(c.at)
			c.hot = _hot(c.key, c.at, Vector2(6.0, 4.0), 60.0)
			c.mark = ring(c, c.at, c.d.radius, 60.0)
			c.last = Vector3.INF
			_say("hums", c.at + Vector3.UP * 2.0, 0.0)
		14:
			_desert(c, 0.044, 3)
			c.aura = []
			for i in 2:
				c.aura.append(effects.solid(c.key, "aura-%d" % (i + 1), from, Vector3.ONE * 0.01, 60.0, Vector3.ZERO, false))
			for key: String in ["band", "notches", "hoop"]:
				c.aura.append(effects.solid(c.key, key, from, Vector3.ONE * 0.01, 60.0, Vector3.ZERO, false))
			effects.project(LOOSE, "wave", from, 9.0, 0.9)
			_spout(from, 2.2, 3.0)
			_shake(from, 0.7)
			_say("roars", from + Vector3.UP, -3.0, 0.5)
			_say("wind", from + Vector3.UP * 3.0, 3.0, 0.7)
		16:
			if deserts.has(c.key):
				deserts[c.key].ends()
			_form(c.who).goal = 1.0
			effects.project(LOOSE, "wave", from, 6.0, 0.7)
			effects.project(LOOSE, "steps", from, 3.4, 9.0)
			_spout(from, 2.0, 3.2)
			_burst(from + Vector3.UP * 0.3, 10, 5.0, 0.7)
			_shake(from, 0.6)
			_say("strikes", from + Vector3.UP, -2.0, 0.8)


func _desert(c: Dictionary, thick: float, whirls: int) -> void:
	var wide: float = c.d.range if c.id == 14 else c.d.radius * 1.08
	deserts[c.key] = Zone.new(effects, c.at, wide, thick, whirls)
	deserts[c.key].t = c.t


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
				effects.solid(LOOSE, "grains", to, Vector3.ONE * 1.1, 0.5)
				_say("breaks", to, -6.0, 1.3)
		13:
			if kind == "warning":
				ring(c, to, c.d.radius, Catalog.FALLS - late)
				var dark := effects.project(c.key, "cracks", to, c.d.radius, Catalog.FALLS - late, false)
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
				_leaps(c, i, to, late)
			else:
				_breach(c, to)


func _strikes(at: Vector3, wide: float, power: float) -> void:  # something heavy comes down
	effects.project(LOOSE, "crater", at, wide * 1.05, 5.0)
	effects.project(LOOSE, "wave", at, wide * 1.7, 0.6)
	_rim(at, wide * 0.85, 4.2)
	_burst(at + Vector3.UP * 0.3, 9, 5.5, 0.7)
	_spout(at, wide * 0.8, wide * 1.3, 0.8)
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
		_say("strikes", at, 0.0, 1.2)
	_spout(at, wide * 0.75, 3.6 if c.id == 9 else 2.4)
	_rim(at, wide * 0.8, 2.4)
	effects.project(LOOSE, "crater", at, wide * 1.05, 3.5)
	effects.project(LOOSE, "wave", at, wide * 1.5, 0.6)
	_burst(at + Vector3.UP * 0.2, 8, 5.0, 0.5, 1.6)
	_shake(at, 0.5)


static func path_of(s: float) -> Vector2:  # where the way of the Leviathan is after so many metres: across, from -round to +round, and up. The same as in serpent.gdshader
	var turn := clampf((s - LEAP.up) / LEAP.round, 0.0, PI)
	return Vector2(0.0, minf(s, LEAP.up) - maxf(s - LEAP.up - PI * LEAP.round, 0.0)) + Vector2(-cos(turn), sin(turn)) * LEAP.round


static func path_long() -> float:  # metres from the sand to the sand
	return 2.0 * LEAP.up + PI * LEAP.round


func _leaps(c: Dictionary, i: int, at: Vector3, late: float) -> void:  # Leviathan: it breaks straight up out of the sand some metres away, turns over in a half circle and dives straight down into this place when the warning ends
	if not near(at):
		return
	var half: float = LEAP.round  # metres on the ground from the middle of its way to each end
	var way: Vector3 = (c.from - at) * Vector3(1, 0, 1)  # it comes from the side, now left, now right: so whoever called it sees the whole of it. But never from beyond the rim
	way = way.normalized() if way.length() > 3.0 else Vector3.FORWARD.rotated(Vector3.UP, c.token + i * 2.4)
	var side := 1.0 if (c.token + i) % 2 else -1.0
	var turn := 1.8
	while turn > 0.0 and Judge.Execution._far(c.from, at + way.rotated(Vector3.UP, side * turn) * half * 2.0) > c.d.range - 2.0:
		turn -= 0.1
	way = way.rotated(Vector3.UP, side * turn)
	var from: Vector3 = skills.floor_(at + way * half * 2.0)
	var along := (at - from).normalized()
	var stands := Basis(along, Vector3.UP, along.cross(Vector3.UP)).orthonormalized()
	var base := (from + at) * 0.5
	base.y = at.y  # so its mouth is at the ground of the place it strikes in the very moment of the blow
	var whole := path_long()
	var long: float = Catalog.WARNING + Catalog.DIVE
	var n := effects.solid(LOOSE, "serpent", base, Vector3.ONE, long + 1.0, Vector3.ZERO, false)
	if n == null:
		return
	n.global_transform = Transform3D(stands, base)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	n.extra_cull_margin = 60.0  # its shader lays it somewhere else
	n.hide()
	effects.project(LOOSE, "cracks", from, 4.5, LEAP.comes + 0.6)
	var seen := {"out": false, "roar": false, "next": 0.0}
	_act(
		n,
		long,
		func(b: Node3D, t_: float) -> void:
			var t := t_ + late
			var k: float = (t - LEAP.comes) / (Catalog.WARNING - LEAP.comes)
			b.visible = k > 0.0
			if k <= 0.0:
				if t > seen.next:
					seen.next = t + 0.09
					_dust(from, 1, 2.5, 1.8, 1.6)
				return
			var gone: float = whole * (k + 0.045 * sin(TAU * k) if k < 1.0 else 1.0 + (k - 1.0) * 1.283)  # a little slower where it is highest, and into the sand as fast as it came
			b.set_instance_shader_parameter(&"gone", gone)
			if not seen.out:
				seen.out = true
				_spout(from, 5.0, 7.5, 1.2)
				_rim(from, 3.2, 3.0)
				effects.project(LOOSE, "crater", from, 4.2, 5.0)
				effects.project(LOOSE, "wave", from, 7.0, 0.8)
				_burst(from + Vector3.UP * 0.4, 10, 8.0, 1.0, 1.6)
				_shake(from, 0.7)
				_say("roars", from + Vector3.UP * 6.0, 5.0, 0.62)
			if t > seen.next:  # sand runs off its body, and boils where the body goes through the land
				seen.next = t + 0.05
				var q := path_of(gone - luck.randf() * LEAP.long)
				var p: Vector3 = b.global_transform * Vector3(q.x, q.y, 0.0)
				if p.y > from.y + 1.5:  # it trickles down along the body: long thin veils, no balls
					effects.solid(LOOSE, "grains", p, Vector3(2.4, 4.2, 2.4), 1.2, Vector3.DOWN * 5.0)
					var wide := luck.randf_range(1.0, 1.9)
					effects.solid(LOOSE, "veil", p, Vector3(wide, wide * 2.6, wide), 1.2, Vector3.DOWN * 4.5)
				if gone < LEAP.long:
					_boils(from, 2.6)
				if gone > whole:
					_boils(at, 2.8)
	)


func _boils(at: Vector3, wide: float) -> void:  # sand that a body throws up where it goes through the land: low and broad, so that one cloud runs into the next
	for i in 2:
		var off := _around(1.0).normalized() * wide * luck.randf_range(0.6, 1.1)
		var s := luck.randf_range(2.6, 3.8)
		effects.solid(LOOSE, "veil", at + off + Vector3.UP * 0.1, Vector3(s, s * 0.75, s), 1.3, off * 0.7 + Vector3.UP * 1.3)


func _breach(c: Dictionary, at: Vector3) -> void:  # and down it comes
	_strikes(at, c.d.radius * 0.8, 1.0)
	_spout(at, 5.5, 8.0, 1.3)
	_burst(at + Vector3.UP * 0.4, 14, 9.0, 1.1, 1.5)
	_say("roars", at + Vector3.UP * 2.0, 5.0, 0.7)


func _ends(k: Vector2i, why: String, at: Vector3) -> void:
	if not live.has(k):
		return
	var c: Dictionary = live[k]
	live.erase(k)
	if hands.has(c.who) and hands[c.who].id == c.id and (not c.begun or c.id == 15):
		hands.erase(c.who)
	if c.stage in [Judge.RITE, Judge.READY] and rites.has(c.who):
		rites[c.who].ends(false)
		return
	if deserts.has(c.key):
		deserts[c.key].ends()
	if c.id == 1:
		clones.ends(k.x, k.y)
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
	effects.project(LOOSE, "hot", at, wide, Catalog.TRAIL.lasts)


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
		if h.stage == Judge.ACTIVE and h.t > Gestures.HOLDS[h.id]:
			hands.erase(who)
	_fall(dt)
	_goes_on(dt)
	_bodies()
	for who: int in forms.keys():
		var f: Form = forms[who]
		if not is_instance_valid(f.figure) or f.over():
			_undress(who)
		else:
			f.tick(dt, who != main.net.me or main.me.out)
	for who: int in stacks.keys() + main.friends.all.keys():
		var many: int = stacks.get(who, 0) if _feet(who).is_finite() else 0
		_orbit(who, many + (5 if has(who, 16) else 0))
	for who: int in spun.keys():
		_spins(who, dt)
	clones.tick(dt)
	for who: int in gems:
		_floats(who, dt)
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
	for c: Dictionary in live.values():
		if storm and c.id == 1 and c.begun and c.who != main.net.me:
			veil.set_shader_parameter("mid", c.at)
	sheet.visible = thick > 0.0


func _spins(who: int, dt: float) -> void:  # held up in the air by Dust Devil: the body turns, and sand runs round it
	spun[who] += dt
	var body := _figure(who)
	var long: float = 2.0 * Catalog.THROWS / 13.0 + Catalog.HANGS
	var x: float = spun[who] / long
	var from := _feet(who)
	if body and who != main.net.me:
		body.rotation.y = PI + (TAU * 3.0 * smoothstep(0.0, 1.0, x) if x < 1.0 else 0.0)
	if x >= 1.0:
		spun.erase(who)
		return
	if from.is_finite() and near(from) and luck.randf() < dt * 40.0 * much():
		var off := _around(1.0).normalized() * 0.8
		effects.solid(
			LOOSE,
			"grains" if luck.randf() < 0.6 else "dust",
			from + off + Vector3.UP * luck.randf_range(-0.6, 1.6),
			Vector3.ONE * 1.1,
			0.6,
			off.rotated(Vector3.UP, 1.5) * 6.0
		)


func _moves(k: Vector2i, c: Dictionary, dt: float) -> void:
	if c.stage in [Judge.RITE, Judge.READY]:
		return
	var from := _feet(c.who) if c.who else Vector3.INF
	match c.id:
		1:
			for i in _often(c, "a", 0.05, dt):
				var off := _around(c.d.radius)
				var side := off.normalized().rotated(Vector3.UP, 1.45) * 6.5
				var s := luck.randf_range(3.5, 6.5)
				effects.solid(c.key, "dust", c.at + off + Vector3.UP * luck.randf_range(0.2, 3.0), Vector3(s, s * 0.7, s), 1.5, side)
			for i in _often(c, "b", 0.05, dt):
				var off := _around(c.d.radius)
				effects.solid(
					c.key,
					"grains",
					c.at + off + Vector3.UP * luck.randf_range(0.2, 2.5),
					Vector3.ONE * 1.6,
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
			if c.who == main.net.me and not main.me.out and from.is_finite():  # before the own eyes the sand comes towards them, low and to both sides
				var ahead: Vector3 = -main.walker.cam.global_basis.z
				var side: Vector3 = main.walker.cam.global_basis.x
				for i in _often(c, "o", 0.035, dt):
					var off: float = luck.randf_range(0.5, 1.6) * (1.0 if luck.randf() < 0.5 else -1.0)
					var p: Vector3 = (
						main.walker.cam.global_position
						+ ahead * luck.randf_range(3.0, 4.5)
						+ side * off
						+ Vector3.DOWN * luck.randf_range(0.0, 1.1)
					)
					effects.solid(
						LOOSE,
						"dust" if i % 3 == 0 else "grains",
						p,
						Vector3.ONE * luck.randf_range(0.7, 1.2),
						0.45,
						-ahead * 5.0 + side * off
					)
			if from.is_finite():
				for i in _often(c, "a", 0.03, dt):
					effects.solid(
						LOOSE,
						"grains" if i % 2 else "dust",
						from + _around(0.35) + Vector3.UP * luck.randf_range(0.1, 1.5),
						Vector3.ONE * 0.9,
						0.7,
						Vector3.UP * 0.3
					)
		3:
			c.at = c.at.lerp(c.goal, 1.0 - exp(-dt * 9.0)) if c.at.distance_to(c.goal) < 8.0 else c.goal
			var grown := smoothstep(0.0, 0.5, c.t) * (1.0 - 0.6 * smoothstep(c.d.duration - 0.5, c.d.duration, c.t))
			for n: MeshInstance3D in c.funnel:
				if n:
					n.global_transform = Transform3D(
						Basis.from_scale(Vector3(2.0 * grown + 0.01, 5.6 * grown + 0.01, 2.0 * grown + 0.01)), c.at + Vector3.DOWN * 0.15
					)
			if c.mark:
				c.mark.global_position = c.at
			for i in _often(c, "a", 0.05, dt):  # the skirt of dust it drags along
				var off := _around(1.0).normalized()
				effects.solid(
					LOOSE, "dust", c.at + off * 0.9 + Vector3.UP * 0.25, Vector3(1.5, 1.0, 1.5), 0.8, off.rotated(Vector3.UP, 1.2) * 2.6
				)
			for i in _often(c, "b", 0.07, dt):  # and what it has torn out of the ground runs up in it
				var off := _around(1.0).normalized() * luck.randf_range(0.5, 1.3)
				effects.solid(
					c.key,
					"grains",
					c.at + off + Vector3.UP * luck.randf_range(0.2, 2.5),
					Vector3.ONE * 1.5,
					0.7,
					off.rotated(Vector3.UP, 1.5) * 4.0 + Vector3.UP * 3.0
				)
			_circles(c, c.at, 1.5, 0.0, 5.5, 4.2)
		4:
			_flies_boulder(c, dt)
		5:
			_grows_spikes(k, c, dt)
		6:
			_barrage(c, from, dt)
		7:
			for i in _often(c, "a", 0.12, dt):
				var off: Vector3 = _around(1.0).normalized() * c.d.radius * luck.randf_range(0.6, 1.0)
				effects.solid(c.key, "dust", c.at + off + Vector3.UP * 0.2, Vector3(1.6, 0.8, 1.6), 0.9, -off * 0.6)
		9:
			if not c.has("out"):
				var long := maxf(Judge.Execution._far(c.start, c.at) / c.d.speed, 0.05)
				var p: Vector3 = c.start.lerp(c.at, minf(c.t / long, 1.0))
				p = skills.floor_(p + Vector3.UP * 0.5)
				for i in _often(c, "a", 0.03, dt):
					effects.solid(LOOSE, "dust", p + _around(0.4) + Vector3.UP * 0.25, Vector3(1.3, 1.0, 1.3), 0.6, Vector3.UP * 0.9)
				if c.get("ridge", Vector3.INF).distance_to(p) > 1.3:
					c.ridge = p
					effects.project(LOOSE, "cracks", p, 1.3, 1.8)
					_burst(p, 2, 2.2, 0.35, 1.5)
					var turn := luck.randf() * TAU
					_act(
						effects.solid(LOOSE, "mound", p, Vector3.ONE * 0.01, 2.3, Vector3.ZERO, false),
						1.3,
						func(n: Node3D, t: float) -> void:
							var up := smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.5, 1.3, t))
							n.global_transform = Transform3D(
								Basis(Vector3.UP, turn).scaled(Vector3(2.1, 1.5 * up + 0.01, 1.7)), p + Vector3.DOWN * 0.25
							)
					)
		10:
			_tears(c, dt)
		11:
			for i in _often(c, "a", 0.05, dt):
				effects.solid(
					c.key,
					"embers",
					c.at + _around(c.d.radius) + Vector3.UP * 0.4,
					Vector3.ONE * luck.randf_range(0.8, 1.5),
					0.9,
					Vector3.UP * 1.1
				)
			for i in _often(c, "b", 0.35, dt):
				effects.solid(c.key, "smoke", c.at + _around(c.d.radius * 0.8) + Vector3.UP * 0.6, Vector3.ONE * 1.5, 1.6, Vector3.UP * 1.3)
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
					effects.solid(LOOSE, "grains", p - c.way * luck.randf_range(0.5, 1.6), Vector3.ONE * 0.6, 0.4)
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
			if c.has("under"):  # the ground boils where it will come down
				for i in _often(c, "a", 0.07, dt):
					var off := _around(1.0).normalized()
					var s := luck.randf_range(2.4, 3.4)
					effects.solid(
						c.key,
						"veil",
						c.under + off * luck.randf_range(1.0, 5.5) + Vector3.UP * 0.1,
						Vector3(s, s * 0.55, s),
						1.1,
						off * 1.4 + Vector3.UP * 0.7
					)
			if from.is_finite():
				_shines(c, from, dt)
		15:
			_sun(c, from, dt)
		16:
			if not from.is_finite():
				return
			if c.begun:
				_treads(c.who, from)
			var fast := 1.0 if c.begun else 3.0
			for i in _often(c, "a", 0.05 if not c.begun else 0.16, dt):
				var off := _around(1.0).normalized() * (1.5 - minf(c.t, 1.0) * 0.6)
				effects.solid(
					LOOSE,
					"dust" if i % 2 else "grains",
					from + off + Vector3.UP * luck.randf_range(0.0, 1.9 if not c.begun else 0.5),
					Vector3.ONE * 1.2,
					0.7,
					off.rotated(Vector3.UP, 1.5) * 2.5 * fast + Vector3.UP
				)


func _circles(c: Dictionary, at: Vector3, wide: float, high: float, fast: float, up := 0.0) -> void:  # the stones of this cast go round. up: they are spread over so many metres, wider above
	for i in c.parts.size():
		var a: float = clock * fast * (1.0 + 0.15 * (i % 3)) + i * TAU / c.parts.size()
		var n: Node3D = c.parts[i][1]
		var k := fposmod(clock * 0.45 + float(i) / c.parts.size(), 1.0) if up > 0.0 else 0.0
		n.global_position = (
			at
			+ Vector3(cos(a), 0, sin(a)) * wide * (0.45 + 0.9 * k * k if up > 0.0 else 0.6 + 0.05 * i)
			+ Vector3.UP * (high + up * k + (0.0 if up > 0.0 else 0.8 * sin(a * 0.7 + i)))
		)
		n.rotation = Vector3(a, a * 1.3, 0.0)


func _shines(c: Dictionary, from: Vector3, dt: float) -> void:  # the golden fire round whoever calls the Leviathan
	var much_ := smoothstep(0.0, 0.6, c.t) * (1.0 - smoothstep(c.d.duration - 1.0, c.d.duration, c.t))
	var calm: bool = main.menu.wants("dim")
	var beat := 1.0 if calm else 1.0 + 0.10 * sin(clock * 9.0)
	var own: bool = c.who == main.net.me and not main.me.out  # seen from inside it would only be a yellow fog
	for i in c.aura.size():
		var n: MeshInstance3D = c.aura[i]
		if n == null:
			continue
		if i < 2:
			n.global_transform = Transform3D(
				Basis.from_scale([Vector3(1.05, 3.8, 1.05), Vector3(1.7, 2.7, 1.7)][i] * beat), from + Vector3.DOWN * 0.1
			)
			n.set_instance_shader_parameter(&"opacity", [0.95, 0.6][i] * much_ * (0.6 if calm else 1.0) * (0.3 if own else 1.0))
		else:
			var k: float = [0.12, 0.95, 1.7][i - 2]
			var wide: float = [1.5, 1.15, 0.95][i - 2] * much_ * beat + 0.01
			if i > 2 and own:  # not before the own eyes
				wide = 0.01
			n.global_transform = Transform3D(
				(
					Basis(Vector3.RIGHT, 0.16 * sin(clock * 1.3 + i * 2.0))
					* Basis(Vector3.UP, clock * [0.5, -1.6, 2.1][i - 2]).scaled(Vector3(wide, 2.0, wide))
				),
				from + Vector3.UP * k
			)
			n.set_instance_shader_parameter(&"lit", 1.1 * much_)
	for i in _often(c, "g", 0.05, dt):
		effects.solid(c.key, "embers", from + _around(1.0).normalized() * 1.3 + Vector3.UP * 0.2, Vector3.ONE * 0.9, 1.0, Vector3.UP * 2.6)
	if c.who == main.net.me:
		main.me.shine(from + Vector3.UP * 1.0, 0.7 * much_, GOLD)


func _treads(who: int, from: Vector3) -> void:  # Dominion: the land below every step turns to sand
	var last: Vector3 = trodden.get(who, Vector3.INF)
	if last.distance_to(from) < STEP.every or steps.size() >= STEP.most or not near(from):
		return
	var p: Vector3 = skills.floor_(from + Vector3.UP * 0.3)
	if from.y - p.y > 0.6:  # in the air
		return
	trodden[who] = from
	steps.append(clock + STEP.lasts)
	effects.project(LOOSE, "steps", p, STEP.wide * luck.randf_range(0.85, 1.25), STEP.lasts)
	effects.solid(LOOSE, "dust", p + Vector3.UP * 0.15, Vector3(1.1, 0.6, 1.1), 0.8, Vector3.UP * 0.4)
	effects.solid(LOOSE, "grains", p + Vector3.UP * 0.2, Vector3.ONE * 0.8, 0.5, Vector3.UP * 1.2)


func _bodies() -> void:  # whatever turns the land to sand or lays a mark on it leaves them as they are (ground.gdshaderinc)
	var all := PackedVector4Array()
	var eye: Vector3 = main.walker.cam.global_position
	var feet: Array[Vector3] = [main.walker.position]
	for id: int in main.friends.all:
		feet.append(main.friends.all[id].node.global_position)
	for q: Dictionary in clones.all.values():
		feet.append(q.f.node.global_position)
	feet.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(eye) < b.distance_squared_to(eye))
	for p in feet.slice(0, 16):  # shortcut: the sixteen nearest
		all.append(Vector4(p.x, p.y, p.z, 1.0))
	for variants: Dictionary in effects.projected.values():
		for k: String in variants:
			variants[k].set_shader_parameter("bodies", all)
			variants[k].set_shader_parameter("many_bodies", all.size())


func _goes_on(dt: float) -> void:  # what no longer asks for its cast: columns of sand, rock round a hole, the Leviathan, the deserts, the circles of the rituals
	if level != main.level:
		level = main.level
		effects.sees({"low": 3, "medium": 4}.get(level, 6))
		veil.set_shader_parameter("looks", {"low": 5, "medium": 6}.get(level, 8))
	for a: Dictionary in acts.duplicate():
		a.t += dt
		if a.t >= a.long:
			a.node.hide()
			acts.erase(a)
		else:
			a.does.call(a.node, a.t)
	while steps and steps[0] < clock:
		steps.remove_at(0)
	for k: int in deserts.keys():
		if not deserts[k].tick(dt, clock, skills.floor_):
			deserts.erase(k)
	for who: int in rites.keys():
		var x: Rite = rites[who]
		if x.id == Catalog.RESONANCE and x.t > x.long:
			x.ends(true)
		var from := _feet(who)
		var lies := Vector3.UP
		if from.is_finite() and absf(from.y - main.ground_at(from.x, from.z)) < 0.5:
			var e := 0.8
			lies = (
				Vector3(
					main.ground_at(from.x - e, from.z) - main.ground_at(from.x + e, from.z),
					2.0 * e,
					main.ground_at(from.x, from.z - e) - main.ground_at(from.x, from.z + e)
				)
				. normalized()
			)
		var before := x.spoken()
		var ahead: float = (
			main.walker.turn if who == main.net.me else (main.friends.all[who].node.rotation.y if main.friends.all.has(who) else 0.0)
		)
		if not x.tick(dt, from, lies, ahead, main.menu.wants("dim")):
			x.queue_free()
			rites.erase(who)
			continue
		x.visible = near(from)
		if x.spoken() != before and x.over < 0.0:
			_say("ready", from + Vector3.UP, -9.0, 0.8 + 0.14 * before)
			effects.solid(LOOSE, "embers", from + Vector3.UP * 0.3, Vector3(2.6, 0.8, 2.6), 0.7, Vector3.UP * 1.5)


func _gem(who: int, on: bool) -> void:
	if on and not gems.has(who):
		var n := MeshInstance3D.new()
		n.visible = false
		add_child(n)
		gems[who] = n
	elif not on and gems.has(who):
		gems[who].queue_free()
		gems.erase(who)


func _bowl(who: int) -> Vector3:  # the hollow of the right hand
	if who == main.net.me:
		return main.me.palms()[1]
	var b := _figure(who)
	return b.skeleton.global_transform * b.arms.hollow(1) if b else Vector3.INF


func _floats(who: int, dt: float) -> void:  # the God Shard of Memory over their open right hand, and between both during a ritual
	var n: MeshInstance3D = gems[who]
	var own: bool = who == main.net.me
	var from := _feet(who)
	var eyes: bool = own and not main.me.out
	n.visible = near(from) and not hidden(who) and not (own and (main.life.dead() or main.walker.held)) if from.is_finite() else false
	if not n.visible:
		return
	if n.mesh == null and effects.cache.loaded:
		n.mesh = effects.cache.things.crystal[0]
		n.material_override = effects.cache.things.crystal[1]
	var speaks: bool = hands.get(who, {}).get("stage", Judge.ACTIVE) in [Judge.RITE, Judge.READY]
	var rests_: bool = hands.has(who) and not speaks  # the hands throw something: it waits a little higher, out of their way
	var size := 0.15 if eyes else 0.22
	var up: Vector3 = main.walker.cam.global_basis.y if eyes else Vector3.UP
	var to := _bowl(who) + up * (size * 0.62 + (0.035 if eyes else 0.05) + 0.006 * sin(clock * 1.8))
	if eyes:  # over the middle of the palm as the eyes see it, not over the ball of the thumb
		to -= main.walker.cam.global_basis.x * 0.05
	if speaks or rests_:
		to = _palm(who) + up * (0.09 if speaks else 0.16)
		size *= 0.85
	var k: float = move_toward(n.get_meta("k", 0.0), 1.0 if speaks else 0.0, dt * 4.0)
	n.set_meta("k", k)
	var rests: Vector3 = n.get_meta("off", Vector3.ZERO)  # it glides from one place to the other, but stays with whoever walks
	if n.get_meta("speaks", speaks) != speaks:
		rests = n.global_position - to
	n.set_meta("speaks", speaks)
	rests = rests.lerp(Vector3.ZERO, 1.0 - exp(-dt * 11.0))
	n.set_meta("off", rests)
	n.global_transform = Transform3D(Basis(Vector3.UP, clock * (0.7 + 5.0 * k)).scaled(Vector3.ONE * size), to + rests)
	n.set_instance_shader_parameter(&"lit", 0.50 + 0.06 * sin(clock * 2.1) + 0.5 * k)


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
			effects.solid(c.key, "grains", hold + _around(0.7) + Vector3.DOWN * 0.7, Vector3.ONE * 0.6, 0.5, Vector3.UP * 1.6)
		if full >= 1.0 and not c.has("full"):
			c.full = true
			effects.solid(LOOSE, "flare", hold, Vector3.ONE * 2.0, 0.35)
		return
	var p: Vector3 = c.from + c.way * minf(c.t * c.d.speed, c.d.range)
	p = c.hung.lerp(p, smoothstep(0.0, 0.22, c.t))
	n.global_transform = Transform3D(Basis.from_euler(Vector3(-clock * 7.0, clock * 1.5, 0)).scaled(Vector3.ONE * size), p)
	for i in _often(c, "b", 0.03, dt):
		effects.solid(LOOSE, "dust", p + _around(0.4), Vector3.ONE * 1.3, 0.7)
		if i == 0:
			effects.solid(LOOSE, "grains", p, Vector3.ONE * 1.4, 0.5)


func _grows_spikes(k: Vector2i, c: Dictionary, dt: float) -> void:
	if not c.begun:
		for i in _often(c, "a", 0.05, dt):
			effects.solid(c.key, "grains", c.at + _around(_wide(c)) + Vector3.UP * 0.2, Vector3.ONE * 0.7, 0.4, Vector3.UP * 1.4)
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
			effects.solid(LOOSE, "dust", c.at + _around(_wide(c) * 0.7) + Vector3.UP * 0.4, Vector3.ONE * 1.4, 0.7)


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
			effects.solid(LOOSE, "embers" if i % 2 else "grains", p, Vector3.ONE * 0.45, 0.35)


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
				effects.solid(LOOSE, "flare", p + Vector3.UP * 0.2, Vector3.ONE * 0.9, 0.3)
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
	var calm: bool = main.menu.wants("dim")
	var beat := 1.0 if calm else 1.0 + 0.07 * sin(clock * 31.0)
	var ends: float = 1.0 - smoothstep(c.d.duration - 0.35, c.d.duration, c.t) if c.begun else 1.0
	var rises: float = 1.0 if c.begun else smoothstep(0.1, c.d.cast_time, c.t)
	if c.begun:
		c.at = c.at.lerp(c.goal, 1.0 - exp(-dt * 12.0))
	var sun: Vector3 = c.at + Vector3.UP * (SUNNY - 3.0 * (1.0 - rises))
	_heaven(c, rises, ends, calm)
	var big := 4.4 * rises * ends + 0.01
	if c.sun:
		c.sun.global_transform = Transform3D(Basis(Vector3.UP, clock * 0.4).scaled(Vector3.ONE * big), sun)
	for i in 2:
		if c.glow[i]:
			c.glow[i].global_transform = Transform3D(Basis.from_scale(Vector3.ONE * big * [1.55, 2.3][i] * beat), sun)
			c.glow[i].set_instance_shader_parameter(&"opacity", [0.75, 0.35][i] * rises * ends * (0.6 if calm else 1.0))
	for i in c.hoops.size():
		var n: MeshInstance3D = c.hoops[i]
		if n == null:
			continue
		if i < 3:
			var wide: float = big * [0.95, 1.15, 1.05][i]
			n.global_transform = Transform3D(
				(
					Basis(Vector3.UP, clock * [0.5, -0.7, 0.3][i])
					* Basis(Vector3.RIGHT, [0.5, -0.9, 1.35][i] + 0.2 * sin(clock * 0.7 + i)).scaled(Vector3(wide, big * 0.9, wide))
				),
				sun
			)
		elif from.is_finite():
			var wide: float = [1.05, 1.25][i - 3] * smoothstep(0.0, 0.6, c.t) * ends + 0.01
			n.global_transform = Transform3D(
				Basis(Vector3.UP, clock * [0.4, -0.9][i - 3]).scaled(Vector3(wide, 1.4, wide)), from + Vector3.DOWN * 0.12
			)
		n.set_instance_shader_parameter(&"lit", 1.15 * rises * ends)
	if from.is_finite():  # sand falls from their feet
		for i in _often(c, "s", 0.07, dt):
			effects.solid(LOOSE, "grains", from + _around(0.7) + Vector3.DOWN * 0.3, Vector3.ONE * 1.1, 0.9, Vector3.DOWN * 2.5)
	if not c.begun:
		if c.t >= Catalog.SUN.summons and not c.has("told"):
			c.told = true
			ring(c, c.at, c.d.radius, c.d.cast_time - c.t)
			effects.project(c.key, "hot", c.at, c.d.radius, c.d.cast_time - c.t, false)
			_say("sun", c.at + Vector3.UP, -2.0, 1.4)
		return
	var opens: float = smoothstep(0.0, 0.25, c.t) * ends
	for i in 3:
		if c.rays[i]:
			var wide: float = [0.55, 1.15, 1.95][i] * beat * opens + 0.01
			c.rays[i].global_transform = Transform3D(
				Basis(Vector3.UP, clock * [0.9, -0.6, 0.3][i]).scaled(Vector3(wide, SUNNY + 0.6, wide)), c.at + Vector3.DOWN * 0.6
			)
			c.rays[i].set_instance_shader_parameter(&"opacity", opens * (0.65 if calm else 1.0))
	if c.mark:
		c.mark.global_position = c.at
	c.lamp.global_position = c.at + Vector3.UP * 1.6
	c.lamp.light_energy = (2.5 if calm else 5.0) * opens * beat
	c.hot.global_position = c.at + Vector3.UP * 1.8
	if c.last.distance_to(c.at) > 1.2:
		c.last = c.at
		_glass(c.at, 1.3)
	for i in _often(c, "a", 0.04, dt):
		effects.solid(LOOSE, "embers", c.at + _around(1.2) + Vector3.UP * 0.4, Vector3.ONE * 1.3, 0.7, _around(4.0) + Vector3.UP * 3.0)
	for i in _often(c, "e", 0.09, dt):
		var off := _around(1.0).normalized()
		effects.solid(LOOSE, "dust", c.at + off * 1.6 + Vector3.UP * 0.2, Vector3(1.4, 1.0, 1.4), 0.7, off * 3.5 + Vector3.UP)
	for i in _often(c, "b", 0.7, dt):
		effects.project(LOOSE, "wave", c.at, 3.2, 0.5)
	_shake(c.at, 0.16)


func _heaven(c: Dictionary, rises: float, ends: float, calm: bool) -> void:  # the light of Judgment comes from high above, out of a golden circle in the sky, through the small sun onto the land. Seen from far away
	var soft := 0.5 if calm else 1.0
	var beat := 1.0 if calm else 1.0 + 0.05 * sin(clock * 7.0)
	var above: Vector3 = c.at + Vector3.UP * HIGH
	var wide := 62.0 * (0.35 + 0.65 * rises) * (0.6 + 0.4 * ends)
	if c.sign:
		c.sign.global_transform = Transform3D(Basis(Vector3.UP, clock * 0.10).scaled(Vector3(wide, 1.0, wide)), above)
		c.sign.set_instance_shader_parameter(&"opacity", rises * ends * soft)
	if c.verse:
		c.verse.global_transform = Transform3D(Basis(Vector3.UP, clock * -0.06).scaled(Vector3(wide, wide, wide)), above)
		c.verse.set_instance_shader_parameter(&"opacity", rises * ends * soft)
	var comes := smoothstep(0.25, 1.0, rises) * ends * soft
	for i in 2:
		if c.pillar[i]:
			var thick: float = [2.1, 5.2][i] * beat * lerpf(0.4, 1.0, comes)
			c.pillar[i].global_transform = Transform3D(
				Basis(Vector3.UP, clock * [0.3, -0.2][i]).scaled(Vector3(thick, HIGH, thick)), c.at + Vector3.DOWN * 0.5
			)
			c.pillar[i].set_instance_shader_parameter(&"opacity", comes * (1.0 if c.begun else 0.55))
	if c.shafts:
		c.shafts.global_transform = Transform3D(
			Basis(Vector3.UP, clock * -0.07).scaled(Vector3(wide * 0.72, HIGH * 0.72, wide * 0.72)), above
		)
		c.shafts.set_instance_shader_parameter(&"opacity", comes * 0.8)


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
		var crack: Texture2D = cache.surfaces.cracks[1].get_shader_parameter("picture") if cache.surfaces.has("cracks") else null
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


# ---- hands, and what they speak
func _hand(who: int) -> float:  # for figure/gestures.gd, below 0: they rest
	if not hands.has(who):
		return -1.0
	var h: Dictionary = hands[who]
	if h.stage == Judge.READY:  # they stay in the last seal
		return h.id * Gestures.SPAN + Gestures.RITES + minf(Catalog.rite(h.id) + h.t, 9.9)
	return h.id * Gestures.SPAN + [Gestures.RITES, 0.0, Gestures.RELEASED][h.stage] + minf(h.t, 9.9)


func arms(id: int, f: Dictionary, dt: float) -> bool:  # those of a friend. -> they belong to a skill (net/friends.gd)
	var x := _hand(id)
	var bears: bool = x < 0.0 and gems.has(id) and f.life > 0.0
	if x < 0.0 and not bears and not f.get("sands", false):
		return false
	var b: Node3D = f.figure
	f.sands = x >= 0.0 or bears or b.arms.much > 0.0
	b.arms.gestures.follow("skill" if x >= 0.0 else "bears" if bears else "away", maxf(x, 0.0))
	var eyes := Transform3D(
		f.node.global_basis.scaled_local(b.scale), f.node.global_position + f.node.global_basis * Vector3(0, 1.46, -0.07)
	)
	b.gesture(eyes, x >= 0.0 or bears, dt)
	return true


func mine(_dt: float) -> void:  # the own hands, and the own body while it is sand
	var x := _hand(main.net.me)
	var me: Node3D = main.me
	if x >= 0.0 and me.pose in ["away", "swing", "skill"] and not main.life.dead():
		me.pose = "skill"
		me.seals = x
		if x < 17.0 * Gestures.SPAN:
			me.shine(_palm(main.net.me), 0.55, GOLD)
	elif (
		x < 0.0
		and me.pose == "away"
		and gems.has(main.net.me)
		and not main.life.dead()
		and not main.walker.held
		and main.walker.rides == null
	):
		me.pose = "bears"
		me.seals = 0.0
		me.shine(me.palms()[1] + Vector3.UP * 0.1, 0.35, GOLD)
	if hidden(main.net.me):
		me.figure.visible = false
		me.hands.visible = false


func _speaks(who: int, id: int, late := 0.0) -> void:  # the ritual, for everybody to see
	if not effects.cache.loaded:
		return
	if rites.has(who):
		if id == Catalog.RESONANCE:  # it waits for no one, but it does not talk over a ritual
			return
		rites[who].queue_free()
	var x := Rite.new(effects, id, who == main.net.me and not main.me.out)
	x.t = late
	add_child(x)
	rites[who] = x
	if id != Catalog.RESONANCE and _feet(who).is_finite():
		_say("changes", _feet(who) + Vector3.UP, -12.0, 1.3)
