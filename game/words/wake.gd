extends Node3D
# "rin rag", wake, Wrath!  The first of the three gravest words of Wrath: a storm that obeys whoever has called it.
# The wheel picks it, the hands make five seals (three belong to no other word, tools/hands/signs.py) and wait. Hold the left button: "rin" writes itself. Let go: the first thrust throws it into the sky, the world falls silent, the hands haul
# the clouds down (_call() in figure/gestures.gd), the second thrust sets "rag" into the clouds. Turned on before the second thrust it breaks off, without a price.
# Then the lightning is theirs. Hold the left button: one hand rises, a ring lies on whatever they look at, as far as the clouds reach. Let go: the hand comes down, and with it the bolt. Eight of them, and a last one that breaks the word.
# Before every bolt the ground glows where it will strike (OMEN), so whoever stands there can still get away. Whoever does not is thrown off their feet, the caller too. Each computer decides that only for its own player (_hits).
# The price: when the storm is over, the hands of its caller are gray stone for a while and throw nothing.
# Everything follows from the time since it began (main.time is that of the host), so all players see the same. Only where and when it strikes must be told: the computer of the caller sends each bolt (net/session.gd, WAKE).
# The cloud itself is drawn by shaders/sky.gdshader, bolts and thunder by storm.gd. Over the red land the storm of the shard answers, elsewhere a wheel of its own opens over the caller.
const Cast := preload("cast.gd")
const Gestures := preload("../figure/gestures.gd")
const NAME := "rin rag"
const BUS := "Wake"  # not in "World": the silence must not swallow it
enum { BEGIN, STRIKE, BREAK }
const ARRIVES := 0.95  # "rin" is in the clouds
const RESTS := 14.9  # the last bolt that is aimed
const BOLTS := 8
const APART := 1.25  # seconds between two of them at least: never more than two flashes a second, that hurts eyes
const LEAD := 1.0  # seconds from the open hand to the bolt: OMEN, and a little for the way over the network. In Gestures the hand comes down just then
const LAST := 16.2  # the one that breaks the word
const OVER := 20.0  # the storm lets go, and the hands turn to stone
const GONE := 29.0  # the last ash
const STONE := 20.0  # seconds
const OMEN := 0.9  # so long before a bolt the ground tells where: whoever starts to run at once gets out of it
const HISS := 0.62  # and so long before it one hears it
const REACH := 1800.0  # metres round the caller: so far the cloud is whole
const HURTS := 3.6  # metres round a bolt in which it throws people off their feet
const AWAY := 620.0  # metres before the caller stands the word in the clouds
const HIGH := 390.0  # the clouds of a wheel of its own, before the hands haul
const LOW := 205.0
const DEEP := 55.0  # so much lower comes the storm of the red land
const SCARS := 6
static var sounds := {}
var main: Node3D
var began := -1.0  # main.time of the first thrust; below 0: no storm
var broken := INF  # seconds after that it was broken off
var caller := 0  # 0: me, or the id of a friend
var place := Vector3.ZERO
var way := Vector3.FORWARD
var seed_ := 0
var floor_ := 0.0
var in_red := false  # for this eye the storm of the shard answers
var strikes := {}  # number of the bolt: where (foot), when (at, seconds since the beginning), and the marks it leaves
var aims := 0.0  # 0 to 1: their hand is up, the button is held
var falls := -1.0  # seconds since they let go; below 0: nothing falls
var spot := Vector3.INF  # what they aim at; INF: nothing there
var asked := 0  # so many have been thrown
var felt := 0.0  # how much of it this eye sees: 0 far off or in the other space
var tired := {}  # player: main.time from which on their hands are stone
var told := false  # they have thrown a bolt: no more hint (ritual/ritual.gd)
var stun := 0.0  # 1 after a bolt has thrown this player, and it fades
var stiff := 0.0  # seconds that they still show their stone hands
var y := 0.0  # what the own hands do, see _call() in figure/gestures.gd
var held := {}  # player: the word in their hands
var sealed := {}  # player: so many of their seals have sounded
var aimed := false
var dull: AudioEffectLowPassFilter  # what one hears after a blow
var dull_at := 0
var played := {}  # what has been heard of this storm
var scars: Array[Dictionary] = []
var trail := MeshInstance3D.new()
var trail_look := ShaderMaterial.new()
var ash := MeshInstance3D.new()
var ash_look := ShaderMaterial.new()
var voice := AudioStreamPlayer3D.new()
var hauls := AudioStreamPlayer.new()
var bed := AudioStreamPlayer.new()


func _init(m: Node3D) -> void:
	main = m
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	main.storm.wake = self
	if AudioServer.get_bus_index(BUS) < 0:
		var n := AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(n, BUS)
		AudioServer.set_bus_send(n, "Sounds" if AudioServer.get_bus_index("Sounds") >= 0 else "Master")
		var most := AudioEffectHardLimiter.new()
		most.ceiling_db = -2.0
		AudioServer.add_bus_effect(n, most)
	dull = AudioEffectLowPassFilter.new()
	dull_at = AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0, dull)
	AudioServer.set_bus_effect_enabled(0, dull_at, false)
	if sounds.is_empty():
		for i in 5:
			sounds["seal_%d" % (i + 1)] = AudioStreamWAV.load_from_file("res://sound/ritual/seal_%d.wav" % (i + 1))
		for n: String in ["rin_thrown", "sky_hauled", "rag_spoken", "omen", "rag_breaks"]:
			sounds[n] = AudioStreamWAV.load_from_file("res://sound/words/%s.wav" % n)
		sounds.bed = AudioStreamWAV.load_from_file("res://sound/storm_bed.wav")
		sounds.bed.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sounds.bed.loop_end = int(sounds.bed.get_length() * sounds.bed.mix_rate) - 64
	for p: Node in [voice, hauls, bed]:
		p.bus = BUS
		add_child(p)
	voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	voice.attenuation_filter_cutoff_hz = 20500.0
	voice.max_db = 6.0
	hauls.stream = sounds.sky_hauled
	bed.stream = sounds.bed
	for i in SCARS:
		var scar := MeshInstance3D.new()
		scar.mesh = Cast.box
		scar.material_override = Cast.look("scar", 1)
		var chips := MeshInstance3D.new()
		chips.mesh = Cast.chips
		chips.material_override = Cast.look("chips", 3)
		chips.custom_aabb = AABB(Vector3.ONE * -16.0, Vector3.ONE * 32.0)
		var hiss := AudioStreamPlayer3D.new()
		hiss.stream = sounds.omen
		hiss.bus = BUS
		hiss.unit_size = 7.0
		hiss.max_distance = 120.0
		hiss.max_db = 0.0
		for n: Node3D in [scar, chips, hiss]:
			n.top_level = true
			n.visible = false
			if n is MeshInstance3D:
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(n)
		var glow := MeshInstance3D.new()  # the light over the place where a bolt is about to strike: seen over the grass
		glow.mesh = QuadMesh.new()
		(glow.mesh as QuadMesh).size = Vector2(2, 2)
		glow.material_override = Cast.look("glow", 2)
		glow.custom_aabb = AABB(Vector3.ONE * -4.0, Vector3.ONE * 8.0)
		glow.top_level = true
		glow.visible = false
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(glow)
		scars.append({"scar": scar, "chips": chips, "hiss": hiss, "glow": glow})
	trail_look = Cast.look("trail", 2)
	trail.mesh = _strip()
	trail.material_override = trail_look
	ash_look = Cast.look("ash", 2)
	ash.mesh = _flakes()
	ash.material_override = ash_look
	for n: MeshInstance3D in [trail, ash]:
		n.top_level = true
		n.visible = false
		n.custom_aabb = AABB(Vector3.ONE * -9000.0, Vector3.ONE * 18000.0)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
	main.mats.sky.set_shader_parameter("word_map", main.picture("res://assets/kirren/rag.png"))
	main.net.waked.connect(heard)


func _strip() -> ArrayMesh:
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	for i in 49:
		v.append(Vector3(-1, i / 48.0, 0))
		v.append(Vector3(1, i / 48.0, 0))
		if i < 48:
			var o := i * 2
			ix.append_array([o, o + 1, o + 2, o + 1, o + 3, o + 2])
	return _mesh(v, ix)


func _flakes() -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 47
	var v := PackedVector3Array()
	var u := PackedVector2Array()
	var c := PackedColorArray()
	for i in 900:
		var p := Vector3(r.randf(), r.randf(), r.randf())
		var tone := Color(r.randf(), r.randf(), r.randf())
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			v.append(p)
			u.append(q)
			c.append(tone)
	return _mesh(v, PackedInt32Array(), u, c)


func _mesh(v: PackedVector3Array, ix: PackedInt32Array, u := PackedVector2Array(), c := PackedColorArray()) -> ArrayMesh:
	var s := []
	s.resize(Mesh.ARRAY_MAX)
	s[Mesh.ARRAY_VERTEX] = v
	if not ix.is_empty():
		s[Mesh.ARRAY_INDEX] = ix
	if not u.is_empty():
		s[Mesh.ARRAY_TEX_UV] = u
		s[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s)
	return m


# ---- what others ask
func since() -> float:  # seconds since the first thrust, or -1
	return main.time - began if began >= 0.0 else -1.0


func alive(s: float) -> float:  # broken off, everything of it fades
	return 1.0 - smoothstep(broken, broken + 2.0, s)


func rules(moment: float) -> bool:  # the lightning of the red land is silent as long as this storm lasts
	return in_red and felt > 0.0 and began >= 0.0 and moment > began and moment < began + minf(LAST + 1.5, broken + 1.0)


func hushes() -> float:  # dB by which the world is quieter: not a breath between the two thrusts
	var s := since()
	return -36.0 * felt if s > ARRIVES and s < Gestures.SECOND and s < broken else 0.0


func shakes() -> Vector3:
	var s := since()
	if s < 0.0 or felt <= 0.0:
		return Vector3.ZERO
	var much := 0.010 * _haul(s) * (1.0 - smoothstep(Gestures.SECOND, Gestures.SECOND + 0.2, s)) * alive(s)
	if s > Gestures.SECOND + 0.08:
		much += 0.05 * exp(-(s - Gestures.SECOND - 0.08) / 0.16) * alive(s)
	var eye: Vector3 = main.walker.cam.global_position
	for i: int in strikes:
		var x: float = s - strikes[i].at
		if x > 0.0 and x < 1.5:
			much += (0.20 if i == BOLTS else 0.15) * exp(-x / 0.17) * exp(-eye.distance_to(strikes[i].foot) / 45.0)
	much = minf(much + 0.10 * stun * stun, 0.22)
	return Vector3(sin(s * 83.0) + 0.5 * sin(s * 131.0), sin(s * 97.0 + 1.0) + 0.5 * sin(s * 149.0), 0.6 * sin(s * 71.0 + 2.0)) * much


func stone_of(id: int) -> float:  # how far the hands of a player are stone
	if not tired.has(id):
		return 0.0
	var x: float = main.time - tired[id]
	return smoothstep(-1.5, 0.6, x) * (1.0 - smoothstep(STONE - 2.0, STONE, x))


func refuses() -> void:  # somebody turns the wheel with hands of stone: they look at them
	stiff = maxf(stiff, 1.6)
	main.words.wheel.show_word(["pan"], 0, "Your hands are stone")


func heavy() -> bool:  # they cannot throw
	return tired.has(0) and main.time >= tired[0] and main.time < tired[0] + STONE


# ---- the sky: storm.gd asks every frame. -> the wheel of cloud is ours
func _haul(s: float) -> float:  # how far the hands have hauled the clouds down
	return smoothstep(Gestures.DRAGS, Gestures.SECOND - 0.1, s)


func sky(m: ShaderMaterial) -> bool:
	var s := since()
	if s < 0.0:
		return false
	var there := alive(s) * felt
	var low := _haul(s) * alive(s) * (1.0 - smoothstep(LAST + 0.5, OVER, s))
	var seat := place + way * AWAY
	# light in the cloud: where "rin" goes in, then a glow that waits, and the blow of the second word
	var x := s - ARRIVES
	var shines := 0.0
	if x > 0.0:
		shines = 2.4 * smoothstep(0.0, 0.05, x) * exp(-x / 0.35) + 0.45 * smoothstep(0.2, 2.2, x) * (1.0 - smoothstep(LAST, LAST + 2.0, s))
	x = s - Gestures.SECOND - 0.10
	if x > 0.0:
		shines += 1.8 * smoothstep(0.0, 0.06, x) * exp(-x / 0.5)
	m.set_shader_parameter("kindled", Vector4(seat.x, seat.z, 130.0 + 200.0 * smoothstep(ARRIVES, 3.0, s), shines * there))
	var lit := 0.0
	if x > 0.0:
		lit = (0.62 + 1.5 * exp(-x / 0.30)) * smoothstep(0.0, 0.05, x) * (1.0 + 0.10 * sin(s * 2.1))
		for i: int in strikes:  # with every bolt it flares up
			if i < BOLTS and s > strikes[i].at:
				lit += 0.45 * exp(-(s - strikes[i].at) / 0.25)
	var breaks := s - LAST
	if breaks > 0.0:
		lit *= exp(-breaks / 0.75) * (1.0 - smoothstep(1.8, 2.6, breaks))
	m.set_shader_parameter("word_at", Vector4(place.x, place.z, way.x, way.z))
	var over := _deck(seat, LOW if not in_red else main.storm.high - DEEP) - place.y - 45.0  # less the bellies
	m.set_shader_parameter("word_lit", Vector4(lit * there, over, smoothstep(0.0, 1.1, breaks), 0.0))
	m.set_shader_parameter("wheel_wrath", smoothstep(ARRIVES, 2.6, s) * (1.0 - smoothstep(LAST + 1.0, OVER + 2.0, s)) * there)
	if in_red:
		m.set_shader_parameter("storm_high", main.storm.high - DEEP * low * felt)
		return false
	m.set_shader_parameter("storm_high", lerpf(HIGH, LOW, low))
	m.set_shader_parameter("wheel_at", Vector4(place.x, place.z, floor_, there * smoothstep(ARRIVES, ARRIVES + 0.25, s)))
	var fire: Color = main.storm.fire
	m.set_shader_parameter("wheel_light", Vector3(fire.r, fire.g, fire.b) * (0.30 + 0.55 * low) * there)
	var opens := maxf(smoothstep(LAST + 0.8, OVER + 3.0, s), smoothstep(broken, broken + 2.0, s))
	m.set_shader_parameter("wheel_grown", Vector4(seat.x, seat.z, 260.0 * exp(minf(maxf(s - ARRIVES, 0.0) * 2.5, 6.0)), opens))
	return s < OVER + 3.0


func marks(old: Projection) -> Projection:  # the last bolts have burned veins into the ground (shaders/ground.gdshader). Only four fit, so these cool faster
	var s := since()
	if s < 0.0 or felt <= 0.0:
		return old
	var n := 0
	for i: int in range(BOLTS, -1, -1):
		if n < 4 and strikes.has(i) and s >= strikes[i].at:
			var foot: Vector3 = strikes[i].foot
			old[n] = Vector4(foot.x, foot.z, (s - strikes[i].at) * 1.5, 1.0)
			n += 1
	return old


# ---- beginning and end
func idle() -> bool:
	return began < 0.0 or since() > OVER + 3.0 or since() > broken + 2.0


func begin(who: int, at: Vector3, to: Vector3, seed_of: int, when: float) -> void:
	clear()
	caller = who
	place = at
	way = to
	seed_ = seed_of
	began = when
	floor_ = at.y
	in_red = main.share >= 0.02
	tired[who] = when + OVER


func clear() -> void:
	began = -1.0
	broken = INF
	strikes.clear()
	played.clear()
	asked = 0
	aims = 0.0
	falls = -1.0
	spot = Vector3.INF
	felt = 0.0
	main.blow = 1.0
	if main.day:
		main.day.gloom = 0.0
	for l: Dictionary in main.storm.called:
		l.since = -99.0
		l.slot = -1
		l.drawn = -2
		l.struck = {}
	for q in scars:
		q.scar.visible = false
		q.chips.visible = false
		q.glow.visible = false
	trail.visible = false
	ash.visible = false
	hauls.stop()
	bed.stop()
	var m: ShaderMaterial = main.mats.sky
	m.set_shader_parameter("kindled", Vector4(0, 0, 1, 0))
	m.set_shader_parameter("word_lit", Vector4.ZERO)
	m.set_shader_parameter("wheel_wrath", 0.0)
	m.set_shader_parameter("wheel_grown", Vector4(0, 0, 1e7, 0))
	m.set_shader_parameter("storm_high", main.storm.high)


func forget() -> void:  # another world, or this one begins anew
	clear()
	tired.clear()
	stun = 0.0
	y = 0.0
	stiff = 0.0


func break_off() -> void:
	if since() < Gestures.SECOND and broken == INF:
		broken = since()
		tired.erase(caller)
		hauls.stop()


func heard(id: int, v: Array) -> void:  # from somebody else
	match v[0]:
		BEGIN:
			# two at the same moment: everywhere the earlier one counts
			if tired.has(id) and main.time < tired[id] + STONE or not idle() and began <= v[4]:
				return
			begin(id, v[1], Vector3(sin(v[2]), 0, cos(v[2])), v[3], v[4])
		STRIKE:
			if caller == id and began >= 0.0:
				land(v[1], v[2], v[3])
		BREAK:
			if caller == id:
				break_off()


# ---- the own hands. -> they are busy with it
func tick(dt: float) -> bool:
	var words: Node3D = main.words
	var w: CharacterBody3D = main.walker
	var picked: bool = words.chosen == NAME
	main.me.turn_to_stone(stone_of(0))
	if heavy() and words.chosen != "pan" and main.ritual.t <= Gestures.SEALS:
		words.away()
		picked = false
	if tired.has(0) and once("stone", main.time > tired[0] - 1.6 and main.time < tired[0]) and words.state() == 0.0:
		stiff = 4.2
	stiff = maxf(stiff - dt, 0.0)
	if main.ritual.t > 0.0 or main.ritual.s > 0.0 or words.gather > 0.0 or words.since >= 0.0:
		stiff = 0.0
	if y == 0.0 and stiff > 0.0 or y >= Gestures.STIFF and y < Gestures.WIELDS:
		y = maxf(y + dt, Gestures.STIFF) if stiff > 0.0 else 0.0
		w.armed = false
		if y > 0.0:
			main.me.pose = "cast"
			main.me.seals = Gestures.CALLS + y
		return true
	if y == 0.0 and wields() and picked and words.turned > words.PAUSE and words.gather == 0.0 and words.since < 0.0 and words.may():  # back from another word: the storm still obeys
		y = Gestures.WIELDS
	if y == 0.0:
		if (
			not picked
			or words.turned < words.PAUSE
			or words.gather > 0.0
			or words.since >= 0.0
			or main.ritual.t > 0.0
			or main.ritual.s > 0.0
		):
			return false
	var down: bool = w.armed and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if y >= Gestures.RISES:
		if caller != 0 or began < 0.0:  # somebody else was quicker by the blink of an eye
			y = 0.0
		elif not picked and since() < Gestures.SECOND:
			break_off()
			main.net.wake([BREAK])
			y = 0.0
		else:
			if since() <= Gestures.DONE:
				y = Gestures.RISES + since()
				w.armed = w.armed and down
			else:
				y = _wield(dt, down)
	elif not picked:
		y = 0.0 if y >= Gestures.SEALS else maxf(y - dt * 3.2, 0.0)
	elif y < Gestures.SEALS:
		y = minf(y + dt, Gestures.SEALS)
	elif y < Gestures.SPEAKS:
		if down and words.may():
			if idle():
				y = Gestures.SPEAKS
			else:
				words.wheel.say("The sky is awake already")
				w.armed = false
	else:
		if not words.may():
			y = Gestures.SEALS
		elif down or y < Gestures.SPEAKS + 0.35:  # whoever lets go at once throws it as soon as it is written
			y = minf(y + dt, Gestures.SPEAKS + 1.0)
		elif idle():
			var to := Vector3(-sin(w.turn), 0, -cos(w.turn))
			var v := [BEGIN, w.position, atan2(to.x, to.z), randi() & 0x7fffffff, main.time]
			begin(0, v[1], to, v[3], v[4])
			main.net.wake(v)
			y = Gestures.RISES
			w.armed = false
		else:
			y = Gestures.SEALS
	if not down:
		w.armed = false
	if y > 0.0:
		main.me.pose = "cast"
		main.me.seals = Gestures.CALLS + y
	return true


func wields() -> bool:  # the lightning is theirs
	return caller == 0 and began >= 0.0 and broken == INF and since() > Gestures.DONE and since() < LAST + 0.4


func _wield(dt: float, down: bool) -> float:  # -> what the hands do
	var w: CharacterBody3D = main.walker
	if not wields() or main.words.chosen != NAME:
		aims = 0.0
		falls = -1.0
		if main.words.chosen == NAME:
			main.words.away()
		return 0.0
	if falls >= 0.0:
		falls += dt
		w.armed = w.armed and down  # whoever presses early aims as soon as the hand is up again
		if falls < APART:
			return Gestures.FALLS + falls
		falls = -1.0
	if not main.words.may():
		aims = 0.0
		w.armed = false
		return Gestures.WIELDS
	if down:
		aims = minf(aims + dt / 0.22, 1.0)
		spot = aim()
	elif aims > 0.0:
		aims = 0.0
		if asked < BOLTS and since() + LEAD <= RESTS and spot != Vector3.INF:
			_throws(asked, spot, since() + LEAD)
	return Gestures.WIELDS + 0.99 * aims


func _throws(i: int, at: Vector3, when: float) -> void:
	falls = 0.0
	told = told or i < BOLTS
	asked = i + 1
	land(i, at, when)
	main.net.wake([STRIKE, i, at, when])


func aim() -> Vector3:  # what they look at: somebody, a rock, the land, as far as the clouds reach. INF: nothing
	var cam: Camera3D = main.walker.cam
	var from := cam.global_position
	var to := -cam.global_basis.z
	var far := 140.0
	var found := Vector3.INF
	var ray := PhysicsRayQueryParameters3D.create(from, from + to * far, 1 | main.ROCK, [main.walker.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit:
		found = hit.position
		far = from.distance_to(found)
	else:  # farther away there is nothing to touch, only the map of the land
		var t := far
		var was := far
		var least := 0.10  # over a ridge the bolt still takes the ridge
		while t < REACH * 1.4:
			var p := from + to * t
			var over: float = p.y - main.ground_at(p.x, p.z)
			if over <= 0.0:
				for i in 9:
					var m := (was + t) * 0.5
					p = from + to * m
					if p.y > main.ground_at(p.x, p.z):
						was = m
					else:
						t = m
				found = from + to * t
				break
			if over / t < least and p.distance_to(place) < REACH:
				least = over / t
				found = p
			was = t
			t = t * 1.045 + 1.0
		if found != Vector3.INF:
			found.y = main.ground_at(found.x, found.z)
			far = from.distance_to(found)
	for id: int in main.friends.all:  # the feet of somebody they point at
		var body: Node3D = main.friends.all[id].node
		if not body.visible:
			continue
		var d := body.global_position + Vector3.UP - from
		var t := d.dot(to)
		if t > 2.0 and t < far + 1.5 and (d - to * t).length() < maxf(0.8, t * 0.012):
			far = t
			found = body.global_position
	if (
		found == Vector3.INF
		or found.y < -400.0
		or Vector2(found.x - place.x, found.z - place.z).length() > REACH
		or main.within(found) != main.within(place)
	):
		return Vector3.INF
	return found


func _show_aim() -> void:  # the ring on the land, only for the eyes of the caller. As wide as the bolt is dangerous, and never too small to be seen
	var ring: MeshInstance3D = main.words.mark
	ring.visible = false
	if aims <= 0.0 or spot == Vector3.INF:
		return
	var eye: Vector3 = main.walker.cam.global_position
	var far := eye.distance_to(spot)
	var size := maxf(HURTS / 0.62, far * 0.085)
	var out := Vector3(0, 1, 0)
	if far < 140.0:
		out = _out(spot)
	else:
		var d := size * 0.5
		out = (
			Vector3(
				main.ground_at(spot.x - d, spot.z) - main.ground_at(spot.x + d, spot.z),
				2.0 * d,
				main.ground_at(spot.x, spot.z - d) - main.ground_at(spot.x, spot.z + d)
			)
			. normalized()
		)
	ring.global_transform = Cast.laid(spot, out, spot - eye, size)
	ring.global_transform.basis.y *= size * 0.6
	ring.visible = true
	ring.set_instance_shader_parameter(&"kind", 1.0)
	ring.set_instance_shader_parameter(&"age", main.time * 1.6)
	ring.set_instance_shader_parameter(&"strength", aims * (1.0 if asked < BOLTS and since() + LEAD <= RESTS else 0.45))


func _out(at: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at + Vector3.DOWN * 2.0, 1 | main.ROCK, [main.walker.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return main.words._even(hit.position, hit.normal) if hit else Vector3.UP


# What one sees of it in somebody's hands, every frame. now: see _call() in figure/gestures.gd, 0: nothing any more. -> the light for the clothes: place, strength
func shows(id: int, now: float, palms: Array[Vector3], eye: Vector3, dt: float) -> Array:
	var seat := (palms[0] + palms[1]) * 0.5 + Vector3.UP * 0.035
	var x := now - Gestures.CALLS
	var c: Cast = held.get(id)
	if c == null:
		if x < 0.0 or x > Gestures.RISES + 0.4:
			return [seat, _glow(x)]
		c = main.words._free()
		c.take(id == 0, "rin")
		held[id] = c
		sealed[id] = 0
	if x < 0.0:  # put away
		c.keep(0.0, 0.0, seat, eye, dt)
		if c.gone_out():
			held.erase(id)
		return [seat, c.shines()]
	if x < Gestures.SEALS - 0.002:
		var n := 0
		for at: float in Gestures.CALL_SERIES:
			n += int(x > at - Cast.LEAD)
		if n > sealed[id]:
			c.says.stream = sounds["seal_%d" % n]
			c.says.position = seat
			c.says.pitch_scale = 0.84  # deeper than the seals of the ritual
			c.says.play()
		sealed[id] = n
		var f := Gestures.flare(x, Gestures.CALL_SERIES)
		c.glows = maxf(f, move_toward(c.glows, 0.0, dt * 4.0))
		c._lights(seat, (0.24 + 0.16 * f) * c._zoom(), c.glows * 0.9, 0.35 * f * f)
		return [seat, f * 0.8]
	if x < Gestures.SPEAKS:
		c.wait(Gestures.READY, seat, dt)
		return [seat, c.shines()]
	if x < Gestures.RISES:
		c.keep(clampf(x - Gestures.SPEAKS, 0.02, 1.0), 0.0, seat, eye, dt)
		return [seat, c.shines()]
	held.erase(id)
	if began >= 0.0:
		c.fly(goal(), Vector3.UP, 0.0)
		trail_look.set_shader_parameter("from", c.from.origin)
		trail_look.set_shader_parameter("to", goal())
	else:
		c.stop()
	return [seat, 1.0]


func _glow(x: float) -> float:  # the hands hold the light of the clouds
	if x >= Gestures.STIFF and x < Gestures.WIELDS:
		return 0.0
	if x >= Gestures.WIELDS:  # and with every bolt it flares up
		var f := x - Gestures.FALLS
		return 0.35 + 0.5 * (x - Gestures.WIELDS) if f < 0.0 else 0.35 + 1.1 * smoothstep(0.6, LEAD, f) * exp(-maxf(f - LEAD, 0.0) / 0.2)
	var s := x - Gestures.RISES
	return (
		0.55 * smoothstep(Gestures.GRIPS, Gestures.GRIPS + 0.3, s) * (1.0 - smoothstep(Gestures.SECOND + 0.1, Gestures.DONE, s))
		if s > 0.0
		else 0.0
	)


func goal() -> Vector3:  # where "rin" goes into the clouds
	return place + way * AWAY + Vector3.UP * (_deck(place + way * AWAY, HIGH if not in_red else main.storm.high) - place.y)


func drop(id: int) -> void:
	if held.has(id):
		held[id].stop()
		held.erase(id)
	tired.erase(id)


# ---- the storm
func _deck(at: Vector3, high: float) -> float:  # how high the cloud hangs there, in the world
	if in_red:
		var h: Vector3 = main.storm.heart + main.storm.shift
		return h.y + main.storm.deck(Vector2(at.x - h.x, at.z - h.z).length(), high)
	return floor_ + main.storm.deck(Vector2(at.x - place.x, at.z - place.z).length(), high)


func _process(dt: float) -> void:
	stun = maxf(stun - dt / 1.6, 0.0)
	if dull:
		var hz := lerpf(20000.0, 500.0, smoothstep(0.0, 0.7, stun))
		dull.cutoff_hz = hz
		AudioServer.set_bus_effect_enabled(0, dull_at, stun > 0.0)
	if began < 0.0:
		return
	var s := since()
	if s > GONE or s < -2.0 or s > broken + 2.5:
		clear()
		return
	var eye: Vector3 = main.walker.cam.global_position
	var far := Vector2(eye.x - place.x, eye.z - place.z).length()
	var here := (1.0 - smoothstep(REACH + 100.0, REACH + 900.0, far)) * float(main.within(eye) == main.within(place))
	felt = here if s < ARRIVES else move_toward(felt, here, dt)
	if s < ARRIVES:
		in_red = main.share >= 0.02
	var there := felt * alive(s)
	var ends := 1.0 - smoothstep(LAST + 0.5, OVER + 1.0, s)
	main.day.gloom = (
		(0.35 if in_red else 0.88) * smoothstep(ARRIVES + 0.2, Gestures.SECOND, s) * (1.0 - smoothstep(LAST + 0.5, OVER + 3.0, s)) * there
	)
	var wind := lerpf(1.0, 0.04, smoothstep(ARRIVES, ARRIVES + 0.5, s))
	wind = lerpf(wind, 1.0 + 0.8 * ends, smoothstep(Gestures.SECOND, Gestures.SECOND + 0.6, s))
	main.blow = lerpf(1.0, wind, there)
	trail.visible = s < 3.0 and felt > 0.0
	trail_look.set_shader_parameter("age", s)
	ash.visible = s > LAST and felt > 0.0
	ash_look.set_shader_parameter("age", s - LAST)
	ash_look.set_shader_parameter("much", smoothstep(LAST, LAST + 1.0, s) * (1.0 - smoothstep(GONE - 5.0, GONE, s)) * there)
	_sounds(s, there, ends)
	if s < broken:
		_last(s)
	_bolts(s)
	_hits(s)
	if y >= Gestures.WIELDS:
		_show_aim()
		aimed = true
	elif aimed:  # the ring belongs to the other words again
		main.words.mark.visible = false
		aimed = false


func _sounds(s: float, there: float, ends: float) -> void:
	var eye: Vector3 = main.walker.cam.global_position
	if once("rin", s >= 0.0 and s < 0.5):
		say("rin_thrown", place + Vector3.UP * 1.6 - eye, -1.0 - minf(eye.distance_to(place) * 0.10, 40.0))
	if once("haul", s >= Gestures.GRIPS and s < Gestures.SECOND - 0.5 and s < broken):
		hauls.volume_db = linear_to_db(maxf(there, 0.001)) - 2.0
		hauls.play(maxf(s - Gestures.GRIPS, 0.0))
	if once("rag", s >= Gestures.SECOND + 0.10 - Cast.LEAD and s < Gestures.SECOND + 1.0 and s < broken):
		say("rag_spoken", place + way * AWAY + Vector3.UP * LOW - eye, linear_to_db(maxf(there, 0.001)))
	if once("breaks", s >= LAST and s < LAST + 1.0):
		say("rag_breaks", place + way * AWAY + Vector3.UP * LOW - eye, linear_to_db(maxf(there, 0.001)) - 1.0)
	var loud := there * ends * smoothstep(Gestures.SECOND, Gestures.SECOND + 1.2, s) * (0.0 if in_red else 1.0)
	if loud > 0.001:
		bed.volume_db = linear_to_db(loud) - 5.0
		if not bed.playing:
			bed.play()
	else:
		bed.stop()


func once(what: String, now: bool) -> bool:
	if not now or played.has(what):
		return false
	played[what] = true
	return true


func say(what: String, to: Vector3, db: float) -> void:  # one voice is enough: they never overlap
	voice.stream = sounds[what]
	voice.position = main.walker.cam.global_position + to.normalized() * 30.0
	voice.volume_db = db
	voice.play()


func _last(s: float) -> void:  # the one that breaks the word comes by itself, there where its caller looks
	if caller != 0 or strikes.has(BOLTS) or s < LAST - LEAD or s > LAST - 0.2:
		return
	var at := aim() if y >= Gestures.WIELDS else Vector3.INF
	if at == Vector3.INF:
		at = place + way * 70.0
		at.y = main.ground_at(at.x, at.z)
	_throws(BOLTS, at, LAST)
	aims = 0.0


func _hits(s: float) -> void:  # each computer decides for its own player
	var w: CharacterBody3D = main.walker
	for i: int in strikes:
		var q: Dictionary = strikes[i]
		if q.done or s < q.at:
			continue
		q.done = true
		if s > q.at + 0.5 or w.held:
			continue
		var off: Vector3 = w.position - q.foot
		var near := 1.0 - off.length() / HURTS
		if near <= 0.0 or main.within(w.position) != main.within(q.foot):
			continue
		off.y = 0.0
		var to := off.normalized() if off.length() > 0.2 else Vector3(sin(seed_ + i), 0, cos(seed_ + i))
		w.velocity = to * (7.0 + 9.0 * near) + Vector3.UP * (4.0 + 3.5 * near)
		w.thrown = 0.12
		stun = 0.55 + 0.45 * near
		main.words.charge = 0.0  # and the word in their hands goes out
		aims = 0.0


func land(i: int, foot: Vector3, when: float) -> void:  # bolt i will strike there
	if (
		strikes.has(i)
		or i > BOLTS
		or since() > when + 1.0
		or when > (RESTS if i < BOLTS else LAST) + 0.01
		or Vector2(foot.x - place.x, foot.z - place.z).length() > REACH + 300.0
	):
		return
	for k: int in strikes:  # whatever a foreign computer says: never quicker than eyes can bear
		if absf(strikes[k].at - when) < APART - 0.1:
			return
	var r := RandomNumberGenerator.new()
	r.seed = hash(seed_ + i * 7919)
	var low: float = LOW if not in_red else main.storm.high - DEEP
	var q: Dictionary = scars[i % SCARS]
	var out := _out(foot)
	strikes[i] = {"foot": foot, "at": when, "mark": q, "done": false, "hissed": false}
	var turn := r.randf() * TAU
	q.scar.global_transform = Cast.laid(foot, out, Vector3(sin(turn), 0, cos(turn)), 1.0)
	q.scar.set_instance_shader_parameter(&"luck", r.randf() * 50.0)
	q.scar.set_instance_shader_parameter(&"size", 1.0)
	q.scar.set_instance_shader_parameter(&"strength", 1.0)
	q.chips.global_transform = Transform3D(q.scar.global_transform.basis, foot)
	q.chips.set_instance_shader_parameter(&"size", 1.5)
	q.chips.set_instance_shader_parameter(&"red", main.share_at(foot.x, foot.z))
	q.chips.visible = false
	var k: int = i % main.storm.CALLED
	var l: Dictionary = main.storm.called[k]
	l.burst_look.set_shader_parameter("red", main.share_at(foot.x, foot.z))
	l.slot = i
	l.heard = false
	l.struck = {"foot": foot, "seed": r.randi(), "power": 1.0, "again": main.storm.again(r), "tall": _deck(foot, low) - foot.y}
	WorkerThreadPool.add_task(main.storm.prepare.bind(main.storm.LANES + k, i, l.struck))


func _bolts(s: float) -> void:
	for l: Dictionary in main.storm.called:
		l.since = s - strikes[l.slot].at if strikes.has(l.slot) and felt > 0.0 else -99.0
	for i: int in strikes:
		var q: Dictionary = strikes[i].mark
		if strikes.has(i + SCARS):  # its place belongs to a later one
			continue
		var x: float = s - strikes[i].at
		if x > -HISS and not strikes[i].hissed:
			strikes[i].hissed = true
			if x < -0.3 and felt > 0.0:
				q.hiss.position = strikes[i].foot
				q.hiss.play(x + HISS)
		q.scar.visible = x > -OMEN and x < Cast.LASTS and felt > 0.0
		q.scar.set_instance_shader_parameter(&"kind", 2.0 if x < 0.0 else 3.0)
		q.scar.set_instance_shader_parameter(&"age", clampf(1.0 + x / OMEN, 0.0, 1.0) if x < 0.0 else x)
		q.scar.set_instance_shader_parameter(&"strength", 1.0 - smoothstep(Cast.LASTS * 0.5, Cast.LASTS, x))
		q.glow.visible = x > -OMEN and x < 0.0 and felt > 0.0
		if q.glow.visible:
			var u := 1.0 + x / OMEN
			var m: ShaderMaterial = q.glow.material_override
			q.glow.global_position = strikes[i].foot + Vector3.UP * 0.35
			m.set_shader_parameter("radius", lerpf(3.0, 1.7, u))
			m.set_shader_parameter("strength", (0.5 + 1.9 * u * u) * (0.8 + 0.2 * sin(s * 61.0)))
			m.set_shader_parameter("star", 0.7 * u * u * u)
			m.set_shader_parameter("before", 1.2)
		q.chips.visible = x >= 0.0 and x < 2.6 and felt > 0.0
		q.chips.set_instance_shader_parameter(&"age", maxf(x, 0.0))


func warm() -> void:  # behind the loading picture: every part of it is drawn once
	var eye: Vector3 = main.walker.cam.global_position
	var ahead: Vector3 = eye - main.walker.cam.global_basis.z * 5.0
	begin(0, eye, Vector3.FORWARD, 1, main.time)
	set_process(false)
	felt = 1.0
	var q := scars[0]
	q.scar.global_position = ahead
	q.scar.visible = true
	q.chips.global_position = ahead
	q.chips.visible = true
	trail.visible = true
	trail_look.set_shader_parameter("from", ahead)
	trail_look.set_shader_parameter("to", ahead + Vector3.UP * 5.0)
	trail_look.set_shader_parameter("age", 0.5)
	ash.visible = true
	ash_look.set_shader_parameter("much", 1.0)
	ash_look.set_shader_parameter("age", 4.0)
	for kind: float in [2.0, 3.0]:
		q.scar.set_instance_shader_parameter(&"kind", kind)
		q.scar.set_instance_shader_parameter(&"age", 0.5)
		q.chips.set_instance_shader_parameter(&"age", 0.3)
		began = main.time - 5.0
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
	forget()
	set_process(true)
