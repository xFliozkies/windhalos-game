extends Node3D
# The arena of Dominion of the Sands: a round floor of stone under a dusk of its own, with an hourglass in the middle that runs for as long as the arena stands. Who is taken along and when it ends the host decides (judge.gd).
# Each computer moves only its own player: while the sand closes they are held where they are, below a sheet of sand they step over, and at the end back to exactly where they stood. Whoever dies in it wakes where the dead always wake.
# There are Catalog.PLACES of them, one beside the other, each a space of its own (main.gd, ARENAS): nobody sees or hears from one into another. All have their solid parts from the beginning; what one sees is there once and stands in the one where the eyes are.
const Judge := preload("judge.gd")
const Catalog := preload("catalog.gd")
const Rite := preload("rite.gd")
const Solids := preload("solids.gd")
const HIGH := 40.0  # metres the wall that nobody passes is high
const TABLE := {"wide": 1.55, "high": 1.0}
const GLASS := {"half": 1.55, "wide": 0.92, "neck": 0.055, "full": 0.62}  # metres of one bulb, its radius, that of its neck, how much of it the sand fills
const STANDS_AT := 9.0  # metres from the middle, where they come in
const COVERS := 0.55  # seconds in which the sheet is thick when everybody goes home
const SLICES := 48
# the light in there, instead of that of the day (day.gd)
const LIGHT := {
	"shade": Color(0.115, 0.125, 0.20),
	"bounce": Color(0.16, 0.095, 0.045),
	"sky": Color(0.018, 0.028, 0.075),
	"moon": Color(0.52, 0.60, 1.0),
	"strong": 0.42,
	"from": Vector3(0.45, 0.62, -0.64)
}
var skills: Node
var main: Node3D
var all := {}  # place: {who, token, stage, t, members}
var mine := {}  # the one this player belongs to: {place, home: [where, turn, tilt], inside, last}
var stood := Vector3.INF  # where they last had firm ground below them, outside
var partner := {}  # the same for the made-up player of the developer tool
var room := Node3D.new()
var sheet := ColorRect.new()
var veil := ShaderMaterial.new()
var thick := 0.0
var upper: MeshInstance3D
var lower: MeshInstance3D
var stream: MeshInstance3D
var flames: Array[MeshInstance3D] = []
var lamps: Array[OmniLight3D] = []
var letters := []  # [node, which ring]
var bowls := PackedFloat32Array()  # how much of a bulb lies below each height, 0 to 1
var clock := 0.0


func _init(s: Node) -> void:
	skills = s
	main = s.main
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	_solid()
	var layer := CanvasLayer.new()
	layer.layer = 29  # over the land, under everything that is written
	add_child(layer)
	veil.shader = preload("arena_veil.gdshader")
	veil.set_shader_parameter("grain", main.noise)
	sheet.material = veil
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.visible = false
	layer.add_child(sheet)
	room.visible = false
	add_child(room)
	var sum := 0.0
	for i in SLICES + 1:
		bowls.append(sum)
		sum += pow(_bulb((i + 0.5) / SLICES), 2.0)
	for i in bowls.size():
		bowls[i] /= bowls[-1] if bowls[-1] > 0.0 and i < bowls.size() - 1 else 1.0
	bowls[-1] = 1.0


func _solid() -> void:
	var ground := BoxShape3D.new()
	ground.size = Vector3(60, 2, 60)
	var side := BoxShape3D.new()
	var many := 32
	side.size = Vector3(2.0 * (Catalog.DOMINION.wide + 1.0) * tan(PI / many) + 0.2, HIGH, 2.0)
	var table := CylinderShape3D.new()
	table.radius = TABLE.wide
	table.height = TABLE.high
	var glass := CylinderShape3D.new()
	glass.radius = GLASS.wide + 0.1
	glass.height = GLASS.half * 2.0 + 0.4
	for i in Catalog.PLACES:
		var b := StaticBody3D.new()
		b.collision_layer = main.ROCK
		b.collision_mask = 0
		add_child(b)
		b.position = main.arena_at(i)
		_shape(b, ground, Transform3D(Basis(), Vector3.DOWN))
		_shape(b, table, Transform3D(Basis(), Vector3.UP * TABLE.high * 0.5))
		_shape(b, glass, Transform3D(Basis(), Vector3.UP * (TABLE.high + glass.height * 0.5)))
		for k in many:
			var turn := Basis(Vector3.UP, k * TAU / many)
			_shape(b, side, Transform3D(turn, turn.z * (Catalog.DOMINION.wide + 1.0) + Vector3.UP * (HIGH * 0.5 - 1.0)))


func _shape(b: StaticBody3D, s: Shape3D, at: Transform3D) -> void:
	var c := CollisionShape3D.new()
	c.shape = s
	c.transform = at
	b.add_child(c)


# ---- what one sees, made once behind the loading picture
static func _bulb(y: float) -> float:  # the radius of the glass, y: 0 at the neck, 1 at the cap
	var out := smoothstep(0.0, 0.62, y)
	var in_ := clampf((y - 0.62) / 0.38, 0.0, 1.0)
	return lerpf(GLASS.neck, GLASS.wide, out) * sqrt(1.0 - 0.42 * in_ * in_)


static func _lathe(rows: Array, flutes := 0, deep := 0.0) -> ArrayMesh:  # rows: [radius, height]. flutes: so many grooves carved into it all round
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var index := PackedInt32Array()
	var many := 64
	for j in rows.size():
		var a: Array = rows[maxi(j - 1, 0)]
		var b: Array = rows[mini(j + 1, rows.size() - 1)]
		var lean := Vector2(b[1] - a[1], a[0] - b[0]).normalized()
		for i in many + 1:
			var w := i * TAU / many
			var r: float = rows[j][0]
			if flutes and rows[j].size() > 2:
				r -= deep * (0.5 + 0.5 * cos(w * flutes))
			points.append(Vector3(cos(w) * r, rows[j][1], sin(w) * r))
			normals.append(Vector3(cos(w) * lean.x, lean.y, sin(w) * lean.x))
			uv.append(Vector2(float(i) / many, float(j) / (rows.size() - 1)))
	for j in rows.size() - 1:
		for i in many:
			var q := j * (many + 1) + i
			index.append_array([q, q + 1, q + many + 1, q + 1, q + many + 2, q + many + 1])
	return Solids._surface(points, {Mesh.ARRAY_NORMAL: normals, Mesh.ARRAY_TEX_UV: uv}, index)


func _look(shader: Shader, values := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	for k: String in values:
		m.set_shader_parameter(k, values[k])
	return m


func _piece(mesh: Mesh, look: Material, at := Transform3D.IDENTITY, shadow := false) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = look
	n.transform = at
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	room.add_child(n)
	return n


func build() -> void:
	if room.get_child_count() > 0:
		return
	var things: Dictionary = skills.show_.effects.cache.things
	var gold: Material = things.band[1]
	var stone := _look(preload("sandstone.gdshader"), {"tint": Color(0.50, 0.33, 0.17)})
	var wide: float = Catalog.DOMINION.wide
	# the floor, the sand round it, the sky
	var disk := PlaneMesh.new()
	disk.size = Vector2.ONE * 240.0
	_piece(disk, _look(preload("arena.gdshader"), {"wide": wide}))
	var dome := SphereMesh.new()
	dome.radius = 420.0
	dome.height = 840.0
	_piece(dome, _look(preload("arena_sky.gdshader")))
	# two walls of sand: curtains that fall, and behind them the storm
	var round_ := Solids.sheet(72, 1, func(u: float, v: float) -> Vector3: return Vector3(cos(u * TAU), v, sin(u * TAU)))
	for i in 2:
		var r: float = wide + [0.85, 2.4][i]
		var n := _piece(
			round_,
			_look(preload("arena_wall.gdshader"), {"falls": [1.0, 0.0][i]}),
			Transform3D(Basis.from_scale(Vector3(r, [9.0, 13.0][i], r)), Vector3.DOWN * 0.1)
		)
		n.sorting_offset = -10.0 * i
	# pillars with a fire on each
	var pillar := _lathe(
		[
			[0.62, 0.0],
			[0.62, 0.34],
			[0.44, 0.42],
			[0.40, 0.55, 1],
			[0.36, 1.8, 1],
			[0.33, 3.1, 1],
			[0.40, 3.25],
			[0.56, 3.42],
			[0.56, 3.58],
			[0.40, 3.60],
			[0.0, 3.50]
		],
		12,
		0.05
	)
	for i in 10:
		var a := (i + 0.5) * TAU / 10.0
		var p := Vector3(sin(a), 0, cos(a)) * (wide + 0.45)
		_piece(pillar, stone, Transform3D(Basis(), p), true)
		_piece(things.band[0], gold, Transform3D(Basis.from_scale(Vector3(0.50, 1.6, 0.50)), p + Vector3.UP * 3.34))
		flames.append(_piece(things.sun[0], things.sun[1], Transform3D(Basis(), p + Vector3.UP * 3.88)))
		flames[-1].sorting_offset = 20.0  # before the curtains
		if i % 2 == 0:
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.62, 0.26)
			l.omni_range = 17.0
			l.position = p * 0.90 + Vector3.UP * 3.9
			l.visible = false
			room.add_child(l)
			lamps.append(l)
	# the rings of letters
	var said: PackedStringArray = Catalog.words(16)
	for ring in 3:
		var r: float = [3.6, 7.6, 12.6][ring]
		var many: int = [8, 14, 22][ring]
		for i in many:
			var a := i * TAU / many
			var size: float = [1.9, 2.5, 2.9][ring]
			var lies := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -PI * 0.5)
			var n := _piece(
				Rite.letter(said[i % said.size()]),
				gold,
				Transform3D(lies.scaled_local(Vector3(size, size, 0.6)), Vector3(sin(a), 0, cos(a)) * r + Vector3.UP * 0.012)
			)
			letters.append([n, ring])
	_hourglass(things, gold, stone)


func _hourglass(things: Dictionary, gold: Material, stone: Material) -> void:
	var w: float = TABLE.wide
	var h: float = TABLE.high
	var foot := [
		[w * 0.92, 0.0],
		[w * 0.92, 0.12],
		[w * 0.74, 0.20],
		[w * 0.66, 0.30, 1],
		[w * 0.62, 0.50, 1],
		[w * 0.68, 0.70, 1],
		[w * 0.98, 0.80],
		[w, 0.84],
		[w, h - 0.04],
		[w * 0.98, h],
		[0.0, h]
	]
	_piece(_lathe(foot, 16, 0.07), stone, Transform3D.IDENTITY, true)
	_piece(things.band[0], gold, Transform3D(Basis.from_scale(Vector3(w * 1.0, 1.3, w * 1.0)), Vector3.UP * (h - 0.09)))
	_piece(things.notches[0], gold, Transform3D(Basis.from_scale(Vector3(w * 0.88, 0.8, w * 0.88)), Vector3.UP * h))
	var mid := h + 0.16 + GLASS.half
	var cap := _lathe([[0.0, -0.08], [1.0, -0.08], [1.06, -0.04], [1.06, 0.03], [0.96, 0.08], [0.0, 0.08]])
	for up: float in [-1.0, 1.0]:
		var b := Basis.from_scale(Vector3(GLASS.wide * 1.12, 1.0, GLASS.wide * 1.12))
		var n := _piece(cap, gold, Transform3D(b, Vector3.UP * (mid + up * (GLASS.half + 0.08))), true)
		n.set_instance_shader_parameter(&"lit", 0.30)
	for i in 4:
		var a := (i + 0.5) * TAU / 4.0
		var p := Vector3(sin(a), 0, cos(a)) * GLASS.wide * 1.04
		var rows := []
		for k in 25:
			var y := k / 24.0
			rows.append([0.040 + 0.022 * pow(absf(sin(y * PI * 4.0)), 3.0), (y - 0.5) * GLASS.half * 2.0])
		var n := _piece(_lathe(rows), gold, Transform3D(Basis(), p + Vector3.UP * mid), true)
		n.set_instance_shader_parameter(&"lit", 0.30)
	var clasp := _piece(things.band[0], gold, Transform3D(Basis.from_scale(Vector3(0.13, 1.6, 0.13)), Vector3.UP * mid))
	clasp.set_instance_shader_parameter(&"lit", 0.6)
	# the sand in it: the whole inside of a bulb, its shader lays down what is above the sand (hourglass.gdshader)
	var inside := []
	var skin := []
	for i in SLICES + 1:
		var y := float(i) / SLICES
		inside.append([_bulb(y) * 0.95, y * GLASS.half])
	for i in SLICES * 2 + 1:
		var y := float(i) / SLICES - 1.0
		skin.append([_bulb(absf(y)), y * GLASS.half])
	var bowl := _lathe(inside)
	var grain := preload("hourglass.gdshader")
	upper = _piece(bowl, _look(grain, {"half_": GLASS.half}), Transform3D(Basis(), Vector3.UP * mid))
	lower = _piece(bowl, _look(grain, {"half_": GLASS.half, "heap": 1.0}), Transform3D(Basis(), Vector3.UP * mid))
	stream = _piece(_lathe([[1.0, -1.0], [1.0, 0.0]]), _look(grain, {"runs": 1.0}), Transform3D(Basis(), Vector3.UP * mid))
	for n: MeshInstance3D in [upper, lower, stream]:
		n.extra_cull_margin = 4.0
	var glass := _piece(_lathe(skin), _look(preload("hourglass_glass.gdshader")), Transform3D(Basis(), Vector3.UP * mid))
	glass.sorting_offset = 5.0


static func level_of(table: PackedFloat32Array, share: float) -> float:  # up to which height (0 to 1) so much of a bulb is filled
	for i in range(1, table.size()):
		if table[i] >= share:
			return (i - 1 + (share - table[i - 1]) / maxf(table[i] - table[i - 1], 1e-6)) / (table.size() - 1)
	return 1.0


func runs(t: float) -> void:  # the hourglass, t seconds after the arena began to stand
	var gone := clampf(t / Catalog.definition(16).duration, 0.0, 1.0)
	var above := level_of(bowls, GLASS.full * (1.0 - gone))
	var below := level_of(bowls, 1.0 - GLASS.full * gone)  # measured from the neck
	var slope := 0.20
	for q: Array in [[upper, above, minf(slope, above * GLASS.half * 0.8)], [lower, below, minf(slope, (1.0 - below) * GLASS.half * 1.2)]]:
		var look: ShaderMaterial = q[0].material_override
		look.set_shader_parameter("level", q[1] * GLASS.half)
		look.set_shader_parameter("rim", _bulb(q[1]) * 0.95)
		look.set_shader_parameter("lean", q[2])
	upper.visible = gone < 0.999
	lower.visible = gone > 0.001
	stream.visible = gone > 0.0 and gone < 1.0
	stream.scale = Vector3(0.028, maxf(below * GLASS.half - 0.05, 0.01), 0.028)


func warm() -> void:  # everything of it is drawn once behind the loading picture: before the eyes, wherever these are
	build()
	runs(12.0)
	room.position = main.walker.position + Vector3.DOWN * 0.5 - main.walker.cam.global_basis.z * 6.0
	room.visible = true
	for l in lamps:
		l.visible = true
		l.light_energy = 1.0
	sheet.visible = true
	veil.set_shader_parameter("much", 0.5)


func cools() -> void:  # that was the warming
	room.visible = false
	sheet.visible = false
	for l in lamps:
		l.visible = false


# ---- this player
func holds() -> bool:  # the sand closes round them, or lets them go: they do nothing, and nothing happens to them
	return not mine.is_empty() and all.has(mine.place) and all[mine.place].stage != Judge.STANDS


func inside() -> bool:
	return not mine.is_empty() and mine.inside


func hears(v: Array) -> void:  # [ARENA, whose, token, place, stage, seconds, everybody in it]
	var me: int = main.net.me
	var place: int = v[3]
	if place < 0 or place >= Catalog.PLACES:
		return
	var members: PackedInt32Array = v[6]
	all[place] = {"who": v[1], "token": v[2], "stage": v[4], "t": v[5], "members": members}
	_other(place, v[4], members)
	if not me in members:
		if not mine.is_empty() and mine.place == place:
			_leaves()
		return
	match v[4]:
		Judge.OPENS:
			if mine.is_empty():
				_taken(place)
		Judge.STANDS:
			if mine.is_empty():  # they were not here when it began
				skills.ask([Judge.OUT])
			elif not mine.inside and mine.place == place:
				_steps_in(place, members)
		Judge.CLOSES:
			if not mine.is_empty() and not mine.inside:
				mine = {}


func _taken(place: int) -> void:
	var w: CharacterBody3D = main.walker
	if w.rides != null or w.held or main.life.dead() or main.menu.at_home or main.space_at(w.position) >= 3:
		skills.ask([Judge.OUT])
		return
	var home: Vector3 = w.position
	if not w.is_on_floor():  # in the middle of a leap or a fall: where they last stood, if that is near
		var near: bool = stood.is_finite() and main.space_at(stood) == main.space_at(home) and stood.distance_to(home) < 60.0
		home = stood if near else skills.floor_(home)
	_frees()
	mine = {"place": place, "home": [home, w.turn, w.tilt], "inside": false, "last": Vector3.ZERO}


func _frees() -> void:  # whatever they were doing ends cleanly
	var craft: Node3D = main.craft
	if craft:
		for t: Node3D in craft.takes:
			if t.on():
				t._end()
		if craft.now != "":
			craft._rests()
			craft._end(false)
	if main.hom:
		main.hom.down = -1.0
	main.words.charge = 0.0
	main.words.wants = false
	main.words.guard.lowers()
	main.words.wake.aims = 0.0
	skills.lands()


func _moves(to: Vector3, turn: float, tilt: float) -> void:
	var w: CharacterBody3D = main.walker
	w.velocity = Vector3.ZERO
	w.thrown = 0.0
	w.air = 0.0
	w.position = to
	w.step_y = to.y
	w.turn = turn
	w.tilt = tilt
	w.collision_mask = main.felt_at(to)
	w.reset_physics_interpolation()
	w.cam.position = to + Vector3.UP * w.EYE


func _steps_in(place: int, members: PackedInt32Array) -> void:
	var a := members.find(main.net.me) * TAU / members.size()
	var out := Vector3(sin(a), 0, cos(a))
	mine.inside = true
	mine.last = main.arena_at(place) + out * STANDS_AT + Vector3.UP * 0.03
	_moves(mine.last, a, 0.0)
	thick = 1.0
	skills.lands()


func _leaves() -> void:  # home, if they are still in there and alive. The dead wake elsewhere
	var home: Array = mine.home
	var was: bool = mine.inside
	mine = {}
	if was and not main.life.dead() and main.space_at(main.walker.position) >= main.ARENA:
		skills.lands()
		_moves(home[0] + Vector3.UP * 0.03, home[1], home[2])
		thick = 1.0


func forget() -> void:  # another world, or this one is over
	if not mine.is_empty():
		_leaves()
	all.clear()
	partner = {}
	thick = 0.0


func _other(place: int, stage: int, members: PackedInt32Array) -> void:  # the made-up player has no computer that would move them
	if main.dev == null or main.dev.parts.partner.is_empty() or not main.net.state in ["alone", "hosting"]:
		return
	var parts: Node = main.dev.parts
	var here: bool = parts.PARTNER in members
	if here and stage == Judge.OPENS:
		partner = {"place": place, "home": parts.partner.at}
	elif here and stage == Judge.STANDS and not partner.is_empty():
		var a := members.find(parts.PARTNER) * TAU / members.size()
		parts.partner.at = main.arena_at(place) + Vector3(sin(a), 0, cos(a)) * STANDS_AT
		parts.partner.speed = Vector3.ZERO
	elif not partner.is_empty() and partner.place == place and stage != Judge.STANDS:
		if here and main.space_at(parts.partner.at) >= main.ARENA:
			parts.partner.at = partner.home
			parts.partner.speed = Vector3.ZERO
		partner = {}


# ---- every step of the feet. -> they are held
func carries() -> bool:
	var w: CharacterBody3D = main.walker
	if holds():
		w.velocity = Vector3.ZERO
		return true
	if mine.is_empty():
		if main.space_at(w.position) >= main.ARENA and not w.held and not main.life.dead():  # nobody is ever left in there
			main.stand(main.net.me)
		elif w.is_on_floor() and main.space_at(w.position) < 3:
			stood = w.position
		return false
	if not mine.inside or main.life.dead():
		return false
	# nobody gets out before it ends, by whatever way: words that open a door, or a blow
	var mid: Vector3 = main.arena_at(mine.place)
	var off: Vector3 = w.position - mid
	if Vector2(off.x, off.z).length() > Catalog.DOMINION.wide or off.y < -1.5 or off.y > HIGH - 2.0:
		var was: Vector3 = w.position
		w.position = mine.last
		w.velocity = Vector3.ZERO
		w.step_y = w.position.y
		w.cam.position += w.position - was
		w.reset_physics_interpolation()
	elif w.is_on_floor():
		mine.last = w.position
	return false


# ---- every picture
func tick(dt: float) -> void:
	clock += dt
	for place: int in all.keys():
		all[place].t += dt
		var over: float = 10.0 if all[place].stage == Judge.CLOSES else 45.0  # the host has gone silent
		if all[place].t > over:
			all.erase(place)
	if not mine.is_empty() and not all.has(mine.place) or main.life.dead() and not mine.is_empty():
		_leaves()
	var goal := 0.0
	var fast := 1.0 / 1.3
	if not mine.is_empty():
		var a: Dictionary = all[mine.place]
		if a.stage == Judge.OPENS:
			goal = smoothstep(0.25, 1.25, a.t)
			fast = 3.0
		elif a.stage == Judge.CLOSES:
			goal = 1.0
			fast = 1.0 / COVERS
	thick = move_toward(thick, goal, dt * fast)
	if not mine.is_empty() and all[mine.place].stage == Judge.CLOSES and thick >= 1.0:
		_leaves()
	sheet.visible = thick > 0.0
	veil.set_shader_parameter("much", thick)
	_shows()


func _shows() -> void:
	var here: int = main.space_at(main.walker.cam.global_position) - main.ARENA
	room.visible = here >= 0 and room.get_child_count() > 0
	if not room.visible:
		return
	room.position = main.arena_at(here)
	var a: Dictionary = all.get(here, {})
	var t: float = a.t if a.get("stage", Judge.OPENS) == Judge.STANDS else 0.0 if a.get("stage", Judge.OPENS) == Judge.OPENS else 30.0
	runs(t)
	var calm: bool = main.menu.wants("dim")
	var few: bool = main.level == "low"
	for i in flames.size():
		var beat := 1.0 if calm else 1.0 + 0.10 * sin(clock * 9.0 + i * 2.1) + 0.06 * sin(clock * 23.0 + i)
		flames[i].scale = Vector3(0.42, 0.62 * beat, 0.42)
	for i in lamps.size():
		lamps[i].visible = not few or i % 2 == 0
		lamps[i].light_energy = (4.2 if few else 3.2) * (1.0 if calm else 1.0 + 0.07 * sin(clock * 11.0 + i * 1.7))
	for i in letters.size():
		var wave := 0.5 + 0.5 * sin(clock * 0.9 - letters[i][1] * 1.4 + i * 0.35)
		letters[i][0].set_instance_shader_parameter(&"lit", 1.0 + 0.7 * wave)


func lights() -> void:  # after the day has said its own (day.gd): only while the eyes are in there. The next word of the day puts everything back
	var put := RenderingServer.global_shader_parameter_set
	var v := func(c: Color) -> Vector4: return Vector4(c.r, c.g, c.b, 1.0)
	for n: String in ["air_near", "air_far", "sky_low", "sky_10", "sky_25", "sky_45", "sky_top"]:
		put.call(n, v.call(LIGHT.sky))
	put.call("air_set", Vector4(1.0 / 9000.0, 0.0, 1000.0, 1.0))
	put.call("shade_color", v.call(LIGHT.shade))
	put.call("bounce_color", v.call(LIGHT.bounce))
	put.call("sky_glow", Vector4(0, 0, 0, 1))
	var d: Vector3 = (LIGHT["from"] as Vector3).normalized()
	put.call("sun_dir", Vector4(d.x, d.y, d.z, 0))
	put.call("sky_sun", Vector4(d.x, d.y, d.z, 1))
	put.call("sun_arc", Vector4(90, 0, 0, 0))
	put.call("day_tint", Vector4(0.62, 0.52, 0.46, 1.0))
	main.sun.visible = true
	main.sun.light_color = LIGHT.moon
	main.sun.light_energy = LIGHT.strong
	main.sun.look_at_from_position(d * 10.0, Vector3.ZERO)
