extends Node3D
# The storm over the heart of the red land: hands dust, shard light and lightning to the shaders (shaders/storm.gdshaderinc), draws the bolt, plays the thunder.
# When and where it strikes follows from the time alone, and the host's time holds for everybody: all players see the same lightning.
const SLOT := 3.0  # seconds; in most of them it strikes once
const CALLED := 3  # and so many that a player has called (words/wake.gd): theirs lie in the world, not in the space of the island
const LANES := 4  # so many strikes can be on their way at once: while one marks the ground, the next ones come. Each has its own bolt and its own dust
const APART := 1.3  # never two strikes closer together than this: the land must not flicker, that hurts eyes
const NEAR := 34.0  # they hit so far from the shard
const FAR := 460.0
const DRAWN_IN := 2.2  # and the larger this is, the more of them near it. 0.5 would be the same everywhere
# A strike has a beginning, a height and an end. Seconds, counted from the moment it reaches the ground:
const GATHER := 1.15  # so long before, light begins to gather in the cloud
const FEEL := 0.10  # so long it feels its way down
const LONG := 1.3  # after that nothing of it is left in the air
const DUST := 3.4  # and the thrown-up earth has settled
const SHEET := 2.9  # in between it flickers up in the cloud, at most once in so many seconds
const TAKES := 3
const SHARD := 2.4  # the stone is 3 m high at size 1
const STONE := {  # smoky red quartz; its light is hot, but it stays red
	"live_clear": Color(0.24, 0.05, 0.055),
	"live_milky": Color(0.50, 0.22, 0.225),
	"core_gold": Color(1.0, 0.36, 0.33),
	"soil_color": Color("#6c3c35"),
	"soil_height": 0.35,
	"core_at": Vector3(0.30, 0.66, 0.15),
}
var main: Node3D
var heart := Vector3.ZERO  # in the space of the island. Everything here counts from there
var shift := Vector3.ZERO  # and from outside one sees it so much farther on
var high := 230.0
var lanes: Array[Dictionary] = []
var called: Array[Dictionary] = []
var wake: Node3D  # the storm a player has called, or nothing
var back := 1.0  # after a called storm the wheel of the red land comes back slowly
var shard_look := ShaderMaterial.new()
const GodShard := preload("ritual/god_shard.gd")
var shard := GodShard.new()
var left := 1.0  # how much of its light the stone still has: the whole land shines with it
var grit := MeshInstance3D.new()
var sparks := MeshInstance3D.new()
var eye := Vector3.ZERO
var thunder: Array[AudioStreamWAV] = []
var ears: Array[AudioStreamPlayer3D] = []
var waiting := []


func _init(m: Node3D) -> void:
	main = m
	var s: Array = main.red.storm
	heart = Vector3(s[0], s[2], s[1])
	for i in LANES:
		lanes.append(lane())
	for i in CALLED:
		called.append(lane(true))
	var grit_look := ShaderMaterial.new()
	grit_look.shader = load("res://shaders/grit.gdshader")
	specks(grit, grit_look, 0, 900)
	cracks()
	crystal()
	if not main.picturing:
		for i in TAKES:
			thunder.append(AudioStreamWAV.load_from_file("res://sound/thunder_%d.wav" % (i + 1)))
		for i in 6:
			var p := AudioStreamPlayer3D.new()
			p.max_distance = 6000.0
			p.unit_size = 260.0
			p.attenuation_filter_cutoff_hz = 20500.0
			add_child(p)
			ears.append(p)


func lane(called_ := false) -> Dictionary:  # one bolt and its dust, used again and again
	var bolt := MeshInstance3D.new()
	var bolt_look := ShaderMaterial.new()
	bolt_look.shader = load("res://shaders/bolt.gdshader")
	bolt.material_override = bolt_look
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bolt.visible = false
	add_child(bolt)
	var burst := MeshInstance3D.new()
	var burst_look := ShaderMaterial.new()
	burst_look.shader = load("res://shaders/burst.gdshader")
	burst_look.set_shader_parameter("close", 2.6 if called_ else 1.0)
	specks(burst, burst_look, 16, 54)
	# slot: which one it plays; drawn: which one the bolt in the scene belongs to
	return {
		"bolt": bolt,
		"bolt_look": bolt_look,
		"burst": burst,
		"burst_look": burst_look,
		"called": called_,
		"slot": -1,
		"drawn": -2,
		"struck": {},
		"since": -99.0,
		"heard": false
	}


func enter(by: Vector3) -> void:  # the eye has changed over to the other space
	shift = by
	for l in lanes:
		l.bolt.position = shift
	sparks.visible = left > 0.02 and shift == Vector3.ZERO
	var fog: Array = main.red.fog
	put("lost_at", Vector4(fog[0] + shift.x, fog[1] + shift.z, lost, main.red.low))


func put(n: String, v: Vector4) -> void:
	RenderingServer.global_shader_parameter_set(n, v)


func apply(l: Dictionary) -> void:
	var s: Dictionary = l.storm
	var d: Dictionary = l.dust
	high = s.high
	lost = s.lost
	enter(shift)
	put("dust_set", Vector4(d.thick, d.height, d.bank, d.bank_thick))
	dusty = Color(d.color).srgb_to_linear()
	takes = d.takes
	fire = Color(s.shard).srgb_to_linear() * float(s.shard_energy)
	burn(left)
	var c := Color(s.flash).srgb_to_linear()
	put("flash_color", Vector4(c.r, c.g, c.b, 1.0))
	main.mats.sky.set_shader_parameter("storm_dark", Color(s.dark))
	main.mats.sky.set_shader_parameter("storm_pale", Color(s.pale))
	main.mats.sky.set_shader_parameter("storm_high", high)


var fire := Color.BLACK
var lost := 0.0


func burn(much: float) -> void:
	left = much
	put("shard_light", Vector4(fire.r * left, fire.g * left, fire.b * left, 1.0))
	sparks.visible = left > 0.02 and shift == Vector3.ZERO


var dusty := Color.BLACK
var takes := 0.5


func strike(slot: int) -> Dictionary:  # what happens in this slot of time, the same for everybody
	var r := RandomNumberGenerator.new()
	r.seed = hash(slot * 7919 + 31)
	if r.randf() > 0.9:
		return {}
	var a := r.randf() * TAU
	var far := NEAR + (FAR - NEAR) * pow(r.randf(), DRAWN_IN)
	var x := heart.x + cos(a) * far
	var z := heart.z + sin(a) * far
	return {
		"at": GATHER + 0.1 + (SLOT - APART) * r.randf(),
		"foot": Vector3(x, main.top_at(x, z), z),
		"seed": r.randi(),
		"power": r.randf_range(0.7, 1.0),
		"again": again(r)
	}


func again(r: RandomNumberGenerator) -> Array:  # it runs down the same way once more, or a few times: [when, how strong]
	var a := [[0.0, 1.0]]
	var t := 0.0
	for i in r.randi_range(1, 4):
		t += r.randf_range(0.055, 0.12)
		a.append([t, r.randf_range(0.4, 0.85)])
	return a


func _process(_dt: float) -> void:
	if main.walker:
		look(main.walker.cam.global_position)
	for w: Array in waiting.duplicate():
		if Time.get_ticks_msec() >= w[0]:
			waiting.erase(w)
			sound(w[1], w[2], w[3])


func look(from: Vector3) -> void:
	eye = from - shift
	put("storm", Vector4(heart.x + shift.x, heart.z + shift.z, heart.y, main.share))
	wheel()
	grit.visible = main.share > 0.0 or first > 0
	var t: float = main.time
	if main.args.has("strike"):  # for pictures: slot 3 or another one, held at the moment --since, in seconds
		var l := lanes[0]
		if l.struck.is_empty():
			l.slot = int(main.args.strike)
			l.struck = strike(l.slot)
			if not l.struck.is_empty():
				hang(0, l.slot, mesh_of(draw(l.struck)))
		l.since = float(main.args.get("since", "0.01")) if not l.struck.is_empty() else -99.0
		return moments(0.0)
	var slot := floori(t / SLOT)
	for i in LANES:
		var l := lanes[i]
		var mine := slot - posmod(slot - i, LANES)  # the last slot that belongs to this lane
		if mine != l.slot:
			l.slot = mine
			l.struck = strike(mine)
			l.heard = false
			if not l.struck.is_empty():  # another core draws it, long before it is needed
				WorkerThreadPool.add_task(prepare.bind(i, mine, l.struck))
		l.since = t - mine * SLOT - l.struck.at if not l.struck.is_empty() else -99.0
		if wake and wake.rules(t - l.since):  # two storms do not strike at once
			l.since = -99.0
	moments(t)


func wheel() -> void:  # the great wheel of cloud: over the shard, or where a player has called one
	var sky: ShaderMaterial = main.mats.sky
	var theirs: bool = wake != null and wake.sky(sky)
	back = 0.0 if theirs else minf(back + get_process_delta_time() / 3.0, 1.0)
	if theirs:
		return
	sky.set_shader_parameter("wheel_at", Vector4(heart.x + shift.x, heart.z + shift.z, heart.y, main.share * back))
	sky.set_shader_parameter("wheel_light", Vector3(fire.r, fire.g, fire.b) * left)


func moments(t: float) -> void:  # all strikes that are on their way, and what they are together
	var land := 0.0  # the land is lit by the brightest one
	var flash := heart + shift
	var tall := high
	var gather := 0.0
	var over := heart + shift
	var calm := 1.0  # a flash up in the cloud waits until no strike is near
	var marks := Projection(Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO)
	first = maxi(first - 1, 0)
	for l: Dictionary in lanes + called:
		var i := lanes.find(l) if not l.called else -1
		var since: float = l.since
		var light := moment(l) * Vector2(1.0 if l.called else main.share, 1.0)
		if light.x > land:
			land = light.x
			flash = place_of(l)
			tall = l.struck.tall if l.called else heart.y + high - flash.y
		if light.y > gather:
			gather = light.y
			over = place_of(l)
		calm *= smoothstep(0.1, 0.5, -since) if since < 0.0 else smoothstep(0.5, 1.1, since)
		if since >= 0.0 and i >= 0:
			marks[i] = Vector4(l.struck.foot.x + shift.x, l.struck.foot.z + shift.z, since, l.struck.power)
	if wake:
		marks = wake.marks(marks)
	var middle := flash + Vector3.UP * tall * 0.45
	put("flash_at", Vector4(middle.x, middle.y, middle.z, land))
	var d := (middle + Vector3.UP * 80.0 - eye - shift).normalized()
	put("flash_dir", Vector4(d.x, d.y, d.z, 0))
	RenderingServer.global_shader_parameter_set("struck_at", marks)
	put("charge_at", Vector4(over.x, over.z, gather, 0.0))
	var up := sheet(t)
	put("sheet_at", Vector4(up.x + shift.x, up.y + shift.z, up.z * calm, 0.0))
	tint()


func place_of(l: Dictionary) -> Vector3:
	return l.struck.foot + (Vector3.ZERO if l.called else shift)


func moment(l: Dictionary) -> Vector2:  # one strike: its bolt, its dust, its thunder. x: how much light it throws on the land, y: how much gathers in the cloud
	var since: float = l.since
	var struck: Dictionary = l.struck
	if since >= 0.0 and since < LONG and not l.heard and (l.called or main.share > 0.02) and not main.args.has("strike"):
		l.heard = true
		waiting.append(
			[Time.get_ticks_msec() + int(place_of(l).distance_to(eye + shift) / 343.0 * 1000.0), place_of(l), struck.seed, l.called]
		)
	var power := 0.0
	var land := 0.0
	var ember := 0.0
	var gather := 0.0
	var grown := 1.0
	if since >= -GATHER and since < 0.0:
		gather = pow((since + GATHER) / GATHER, 2.4) * (0.62 + 0.38 * sin(since * 47.0) * sin(since * 19.0))
		grown = pow(clampf((since + FEEL) / FEEL, 0.0, 1.0), 1.4)
		power = 0.22 if since > -FEEL else 0.0
	elif since >= 0.0 and since < LONG:
		for a: Array in struck.again:
			if since >= a[0]:
				power = maxf(power, a[1] * exp(-(since - a[0]) / 0.06))
		var last: float = struck.again.back()[0]
		ember = exp(-maxf(since - last, 0.0) / 0.20) * smoothstep(LONG, LONG - 0.4, since)
		# The whole land lights up once and dies down softly, with one weaker breath: never more than two flashes a second, that hurts nobody's eyes
		land = minf(since / 0.015 + 0.3, 1.0) * exp(-since / 0.15) + 0.28 * exp(-pow((since - last - 0.05) / 0.06, 2.0))
	var k: float = struck.get("power", 0.0)
	var warm: bool = first > 0 and not main.picturing
	var near: bool = l.called or main.share > 0.25
	l.bolt.visible = near and l.drawn == l.slot and since > -FEEL and since < LONG or warm
	l.burst.visible = near and since >= 0.0 and since < DUST or warm
	if l.bolt.visible:
		l.bolt_look.set_shader_parameter("power", power * (0.5 + 0.5 * k))
		l.bolt_look.set_shader_parameter("grown", grown)
		l.bolt_look.set_shader_parameter("ember", ember)
	if l.burst.visible:
		l.burst_look.set_shader_parameter("age", clampf(since, 0.0, DUST))
		l.burst.position = place_of(l) if not struck.is_empty() else heart + shift
	return Vector2(land * k, gather * k)


func sheet(t: float) -> Vector3:  # a flash that never leaves the cloud: where, and how bright
	var r := RandomNumberGenerator.new()
	r.seed = hash(floori(t / SHEET) * 5381 + 7)
	if r.randf() > 0.6:
		return Vector3.ZERO
	var s := fposmod(t, SHEET) - r.randf_range(0.0, SHEET - 1.0)
	var a := r.randf() * TAU
	var far := 30.0 + 870.0 * pow(r.randf(), DRAWN_IN)
	var k := smoothstep(0.0, 0.07, s) * exp(-maxf(s - 0.07, 0.0) / 0.22) * smoothstep(1.0, 0.7, s)
	return Vector3(heart.x + cos(a) * far, heart.z + sin(a) * far, k * r.randf_range(0.4, 1.0))


var first := 90  # so many pictures long an invisible bolt is drawn, behind the loading picture: the driver prepares it then and not at the first strike


func tint() -> void:  # the dust is as bright as the day
	var l: float = clampf(main.day.light if main.day else 1.0, 0.05, 1.0)
	put("dust_color", Vector4(dusty.r * l, dusty.g * l, dusty.b * l, takes))


func deck(r: float, over_ := high) -> float:  # how high over the heart the cloud hangs so far from it, a little inside it: roof() in shaders/sky.gdshader
	return over_ + 62.0 + 400.0 * (1.0 - exp(-r * r / 3.2e6)) + 210.0 * exp(-pow(r / 185.0, 2.6))


func prepare(i: int, slot: int, what: Dictionary) -> void:  # on another core
	hang.call_deferred(i, slot, mesh_of(draw(what)))


func mesh_of(s: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s)
	return m


func hang(i: int, slot: int, m: ArrayMesh) -> void:
	var l: Dictionary = (lanes + called)[i]  # the called ones come after the others
	if l.slot != slot:
		return
	l.bolt.mesh = m
	l.bolt.extra_cull_margin = 40.0
	l.drawn = slot


# A tree of strips: a trunk, branches, twigs on the branches. Each way is bent in the middle, then each half again, a little less each time.
func draw(what: Dictionary) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = what.seed
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var way := func(
		a: Vector3, b: Vector3, levels: int, wild: float, thick: float, rank: float, begin: float, end: float
	) -> PackedVector3Array:
		var p := PackedVector3Array([a, b])
		var off := a.distance_to(b) * wild
		for l in levels:
			var q := PackedVector3Array()
			for i in p.size() - 1:
				q.append(p[i])
				q.append(p[i].lerp(p[i + 1], r.randf_range(0.34, 0.66)) + Vector3(r.randfn(), r.randfn() * 0.35, r.randfn()) * off)
			q.append(p[p.size() - 1])
			p = q
			off *= 0.56
		var steps := p.size() - 1
		var luck := r.randf()
		for i in steps:
			for q: Array in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]:
				var k: int = i + q[0]
				var f := float(k) / steps
				v.append(p[k])
				n.append((p[mini(k + 1, steps)] - p[maxi(k - 1, 0)]).normalized())
				c.append(Color(q[1], thick * lerpf(1.0, 0.6 if rank > 0.9 else 0.15, f), lerpf(begin, end, f), rank))
				u.append(Vector2(0.5 + 0.5 * sin(k * 0.9 + luck * 30.0) * sin(k * 0.37 + luck * 9.0), 0.0))
		return p
	var foot: Vector3 = what.foot
	var tall: float = what.get("tall", heart.y + deck(Vector2(foot.x - heart.x, foot.z - heart.z).length()) - foot.y)
	var top := foot + Vector3(r.randf_range(-50, 50), tall, r.randf_range(-50, 50))
	var trunk: PackedVector3Array = way.call(top, foot, 7, 0.058, 1.0, 1.0, 0.0, 1.0)
	for i in 9:
		var f := pow(r.randf_range(0.02, 0.80), 0.8)
		var from := trunk[int(f * 128)]
		var a := r.randf() * TAU
		var long := (1.0 - f) * tall * r.randf_range(0.25, 0.75)
		var open_ := r.randf_range(0.35, 0.85)  # they lean away from the trunk, and still go down
		var to := from + Vector3(cos(a) * sin(open_), -cos(open_), sin(a) * sin(open_)) * long
		var late := minf(f + long / tall * 0.8, 0.99)
		var arm: PackedVector3Array = way.call(from, to, 5, 0.10, 0.42, 0.55, f, late)
		for j in 5:
			var g := r.randf_range(0.1, 0.9)
			var b := r.randf() * TAU
			var w := long * r.randf_range(0.08, 0.30)
			var at := arm[int(g * 32)]
			way.call(
				at,
				at + ((to - from).normalized() + Vector3(cos(b), -0.1, sin(b)) * 0.8) * w,
				3,
				0.13,
				0.16,
				0.28,
				lerpf(f, late, g),
				minf(lerpf(f, late, g) + 0.08, 1.0)
			)
	for i in 14:  # and hair along the trunk
		var f := r.randf_range(0.05, 0.92)
		var a := r.randf() * TAU
		var from := trunk[int(f * 128)]
		way.call(
			from,
			from + Vector3(cos(a), -r.randf_range(0.3, 1.4), sin(a)) * r.randf_range(5, 17),
			3,
			0.13,
			0.14,
			0.25,
			f,
			minf(f + 0.05, 1.0)
		)
	var s := []
	s.resize(Mesh.ARRAY_MAX)
	s[Mesh.ARRAY_VERTEX] = v
	s[Mesh.ARRAY_NORMAL] = n
	s[Mesh.ARRAY_COLOR] = c
	s[Mesh.ARRAY_TEX_UV] = u
	return s


func specks(into: MeshInstance3D, look_: Material, puffs: int, crumbs: int) -> void:  # many small squares in one mesh; the shader moves them
	var r := RandomNumberGenerator.new()
	r.seed = 11 + crumbs
	var v := PackedVector3Array()
	var u := PackedVector2Array()
	var c := PackedColorArray()
	for i in puffs + crumbs:
		var a := r.randf() * TAU
		var p := Vector3(cos(a) * r.randf(), r.randf_range(0.05, 0.55) if i < puffs else r.randf_range(0.3, 1.1), sin(a) * r.randf())
		if puffs == 0:
			p = Vector3(r.randf(), r.randf(), r.randf())
		var tone := Color(r.randf(), r.randf(), r.randf(), 0.0 if i < puffs else 1.0)
		for q in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			v.append(p)
			u.append(q)
			c.append(tone)
	var s := []
	s.resize(Mesh.ARRAY_MAX)
	s[Mesh.ARRAY_VERTEX] = v
	s[Mesh.ARRAY_TEX_UV] = u
	s[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s)
	into.mesh = m
	into.material_override = look_
	into.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.custom_aabb = AABB(Vector3.ONE * -40.0, Vector3.ONE * 80.0)
	if puffs == 0:
		into.custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)
	add_child(into)


func cracks() -> void:  # the crust has burst round the shard (land/cracks.py), and here and there sparks fly out
	var c: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(main.ISLAND + "cracks.json"))
	var n := int(c.size)
	var map := Image.create_from_data(n, n, false, Image.FORMAT_RGBAH, FileAccess.get_file_as_bytes(main.ISLAND + "cracks.bin"))
	main.mats.ground.set_shader_parameter("cracks", ImageTexture.create_from_image(map))
	main.mats.ground.set_shader_parameter("cracks_span", c.span)
	var vents := PackedVector4Array()
	for v: Array in c.vents:
		var x: float = heart.x + v[0]
		var z: float = heart.z + v[1]
		vents.append(Vector4(x, main.ground_at(x, z), z, v[2]))
	var look_ := ShaderMaterial.new()
	look_.shader = load("res://shaders/sparks.gdshader")
	look_.set_shader_parameter("vents", vents)
	main.mats.ground.set_shader_parameter("vents", vents)  # there it glows before the sparks come
	sparks.mesh = strips(2400, 6, vents.size())
	sparks.material_override = look_
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.custom_aabb = AABB(heart - Vector3(28, 6, 28), Vector3(56, 34, 56))
	add_child(sparks)


func strips(many: int, pieces: int, places: int) -> ArrayMesh:  # thin strips; the shader lays each one along the way of its spark
	var luck := RandomNumberGenerator.new()
	luck.seed = 23
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	var ix := PackedInt32Array()
	for n in many:
		var a := [luck.randf(), luck.randf(), luck.randf(), luck.randf()]
		var b := [luck.randf(), luck.randf(), luck.randf(), luck.randf()]
		var strong := luck.randf()
		for k in pieces + 1:
			for side: float in [-1.0, 1.0]:
				v.append(Vector3(side, float(k) / pieces, n % places))
				uv.append(Vector2(strong, 0.0))
				c0.append_array(a)
				c1.append_array(b)
			if k < pieces:
				var o := (n * (pieces + 1) + k) * 2
				ix.append_array([o, o + 1, o + 2, o + 1, o + 3, o + 2])
	var s := []
	s.resize(Mesh.ARRAY_MAX)
	s[Mesh.ARRAY_VERTEX] = v
	s[Mesh.ARRAY_TEX_UV] = uv
	s[Mesh.ARRAY_CUSTOM0] = c0
	s[Mesh.ARRAY_CUSTOM1] = c1
	s[Mesh.ARRAY_INDEX] = ix
	var kind := (
		(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s, [], {}, kind)
	return m


var ear := 0
var take := 0


func sound(at: Vector3, seed_: int, called_ := false) -> void:  # at: in the world
	if ears.is_empty():
		return
	ear = (ear + 1) % ears.size()
	var p := ears[ear]
	take = (take + 1 + seed_ % (TAKES - 1)) % TAKES  # never the same one twice in a row
	var d := at.distance_to(eye + shift)
	if called_:
		p.bus = wake.BUS
	elif AudioServer.get_bus_index("World") >= 0:
		if AudioServer.get_bus_index("Thunder") < 0:  # claps that fall together must not overload the mix; a single one is left as it is
			var n := AudioServer.bus_count
			AudioServer.add_bus()
			AudioServer.set_bus_name(n, "Thunder")
			AudioServer.set_bus_send(n, "World")
			var most := AudioEffectHardLimiter.new()
			most.ceiling_db = -3.0
			AudioServer.add_bus_effect(n, most)
		p.bus = "Thunder"
	p.stream = thunder[take]
	p.position = shift + eye + (at - eye - shift).normalized() * 40.0
	p.unit_size = 40.0
	p.volume_db = -3.0 - 14.0 * smoothstep(80.0, 1200.0, d) + linear_to_db(1.0 if called_ else maxf(main.share, 0.001))
	p.attenuation_filter_cutoff_hz = lerpf(9000.0, 700.0, smoothstep(60.0, 900.0, d))
	p.pitch_scale = 0.92 + 0.16 * float(seed_ % 97) / 97.0
	p.play()


func crystal() -> void:  # the God Shard, the same stone as in the forest; here it holds the light of Wrath
	shard_look.shader = load("res://shaders/god_shard.gdshader")
	for k: String in ["normal_object", "mask", "veil", "grain"]:
		shard_look.set_shader_parameter(k + "_map", main.picture("res://assets/shard/shard_%s.png" % k))
	for k: String in STONE:
		shard_look.set_shader_parameter(k, STONE[k])
	shard_look.set_shader_parameter("word_map", main.picture("res://assets/kirren/spoken.png"))
	shard.name = "crag_shard"  # solid, like the rock
	shard.mesh = model("god_shard")
	shard.material_override = shard_look
	var y: float = main.ground_at(heart.x, heart.z)
	var at: Vector3 = Vector3(heart.x, y, heart.z) - main.IN
	shard.transform = Transform3D(Basis.from_euler(Vector3(-0.067, 2.6, -0.083)).scaled(Vector3.ONE * SHARD), at + Vector3.DOWN * 0.35)
	shard.set_instance_shader_parameter("life", 1.0)
	shard.set_instance_shader_parameter("pulse", 0.35)
	shard.set_instance_shader_parameter("aspect_color", Color("#f01c2c"))
	firm(shard)
	# the plates of the crust it has broken and pushed up
	var crust := MeshInstance3D.new()
	crust.name = "crag_crust"
	crust.mesh = model("crust")
	crust.material_override = main.mats.crag_wall
	crust.position = at
	firm(crust)


func model(file: String) -> ArrayMesh:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(ProjectSettings.globalize_path("res://assets/shard/%s.glb" % file), st)
	var m: ArrayMesh = (st.get_meshes()[0].mesh as ImporterMesh).get_mesh()
	m.surface_set_material(0, null)
	return m


func firm(e: MeshInstance3D) -> void:  # into the space of the island, and solid like its rock
	var faces := e.mesh.get_faces()
	for i in faces.size():
		faces[i] = e.transform * faces[i]
	e.set_meta("solid", faces)
	main.inner.add_child(e)
