extends Node3D
# Health. Everybody has 100. The own God Shard shows it: it beats in the chest and is seen through the body, as soon as danger is near or one is hurt. Every wound cracks it, and at 0 it shatters.
# Then one wakes up where the world begins, all fresh; nothing is lost. It is the same shard that E brings out between the hands, with the same cracks (ritual/ritual_light.gd).
# Whoever has not absorbed a God Shard yet has nothing that protects them: the first blow of a power kills (strikes()).
# Each computer knows only the health of its own player (hurts()) and tells it with the place, every 0.05 s (net/session.gd, ROW). Everything one sees of others follows from that number.
# Whoever builds a creature: hurts(much, -1) when it strikes this player, and threats[name] = [place, how far one feels it] while it is there.
const Glass := preload("glass.gd")
const MOST := 100.0
const RESTS := 8.0  # seconds without a wound until it heals
const HEALS := 4.0  # health a second
const BURNS := 10.0  # health a second in the fire of "gar"
const FALLS := 11.4  # metres a second: a fall of five metres is free
const FALLEN := 8.0  # health for each metre a second above that
const LOW := 45.0  # from here on the picture loses its color
const NEAR := 45.0  # metres: a word in somebody's hands so near is a danger
const SEEN := 60.0  # and so far one sees the shard of others
# death, in seconds: it stops, bursts, the picture goes dark, one wakes up
const BURSTS := 0.62
const DARK := 2.7
const WAKES := 4.4
const WHOLE := 1.0  # from waking up until it is one again, as in wakes.wav
const CRACKS := 0.40  # in shatters.wav the shard bursts so many seconds after the beginning
const FLIES := 1.7
const SEAT := Vector3(0.0, -0.215, -0.62)  # before the eyes, in the space of the hands
const TALL := 0.032  # its scale there: 3 m would be 1. It grows with every God Shard they absorb
var main: Node3D
var health := MOST
var rest := 99.0  # seconds since the last wound
var died := -1.0  # seconds since the shard began to break, below 0: they live
var woke := 99.0
var danger := 0.0
var threats := {}
var safe := false  # nothing hurts this player: tests, and the developer tool
var says_danger := -1.0  # the developer tool sets it
var own: Chest
var others := {}  # player: Chest
var struck := 0.0
var said := false
var lost := 0.0  # since the last crack that was heard
var sheet := ColorRect.new()
var look := ShaderMaterial.new()
var glass := ShaderMaterial.new()  # that of the own one is not that of the others: its heart beats by itself
var halo := ShaderMaterial.new()


class Chest:  # the shard of one player
	extends Node3D
	static var sounds := {}
	var glass := MeshInstance3D.new()
	var halo := MeshInstance3D.new()
	var ear: Node
	var beats: Array[AudioStreamPlayer] = []  # two in turn: fast beats overlap
	var last := 0
	var mine := false
	var shows := 0.0  # how far it has come out
	var wound := 0.0
	var fresh := 0.0
	var phase := 0.0
	var beat := 0.0
	var life := MOST
	var burst := 0.0
	var died := -1.0
	var count := 0

	func _init(l: Node3D, own_: bool) -> void:
		mine = own_
		top_level = true
		glass.mesh = Glass.made()
		glass.material_override = l.glass
		var square := QuadMesh.new()
		square.size = Vector2.ONE
		halo.mesh = square
		halo.material_override = l.halo
		for n: MeshInstance3D in [halo, glass]:
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.set_instance_shader_parameter(&"mine", 1.0 if mine else 0.0)
			n.set_instance_shader_parameter(&"through", 0.0 if mine else 0.34)
			n.extra_cull_margin = 3.0
			add_child(n)
		if mine:
			ear = AudioStreamPlayer.new()
			beats = [AudioStreamPlayer.new(), AudioStreamPlayer.new()]
		else:
			ear = AudioStreamPlayer3D.new()
			ear.unit_size = 7.0
			ear.max_distance = 90.0
		for p: Node in [ear] + beats:
			p.bus = "Sounds" if AudioServer.get_bus_index("Sounds") >= 0 else "Master"
			add_child(p)
		visible = false

	func plays(n: String, db := 0.0, since := 0.0) -> void:
		if sounds.has(n):
			ear.stream = sounds[n]
			ear.volume_db = db
			ear.play(since)

	func heard(loud: float) -> void:  # one beat, never the same twice in a row
		last = (last + 1 + randi() % 2) % 3
		beats.push_back(beats.pop_front())
		var p := beats[0]
		p.stream = sounds["beat_%d" % (last + 1)]
		p.volume_db = linear_to_db(clampf(loud, 0.02, 1.0)) + randf_range(-0.8, 0.8)
		p.pitch_scale = randf_range(0.97, 1.03)
		p.play()

	func pulses(rate: float, dt: float) -> bool:  # beats a minute. -> a beat begins
		phase += dt * rate / 60.0
		var begins := phase >= 1.0
		phase = fmod(phase, 1.0)
		var s := phase * 60.0 / rate
		beat = clampf(_thump(s) + 0.6 * _thump(s - 0.17), 0.0, 1.0)
		return begins

	static func _thump(s: float) -> float:
		return smoothstep(0.0, 0.045, s) * exp(-maxf(s, 0.0) / 0.12) * 1.35 if s > 0.0 else 0.0

	func put(at: Vector3, turned: Basis, size: float, holds: int) -> void:  # holds: how many God Shards it is made of, 0: there is none
		visible = shows > 0.001 and burst < 1.0 and (holds > 0 or died > BURSTS)
		glass.visible = holds > 0
		if not visible:
			return
		size *= Glass.RitualLight.size_of(holds)
		var k := size * smoothstep(0.0, 1.0, shows) * (1.0 + 0.055 * beat)
		glass.global_transform = Transform3D(turned.scaled(Vector3.ONE * k), at - turned * Glass.RitualLight.MIDDLE * k)
		halo.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * size * (9.0 if mine else 8.0)), at)
		for n: MeshInstance3D in [glass, halo]:
			n.set_instance_shader_parameter(&"beat", beat)
			n.set_instance_shader_parameter(&"burst", burst)
		glass.set_instance_shader_parameter(&"wound", wound)
		glass.set_instance_shader_parameter(&"fresh", fresh)


static func prepare() -> void:  # beside the loading of the land
	Glass.prepare()
	var all := ["mends", "shatters", "wakes"]
	for i in 3:
		all.append("beat_%d" % (i + 1))
	for i in 4:
		all.append("crack_%d" % (i + 1))
	for n: String in all:
		Chest.sounds[n] = AudioStreamWAV.load_from_file("res://sound/life/%s.wav" % n)


func _init(m: Node3D) -> void:
	main = m
	process_priority = 10  # after the eyes and the figures have moved
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	var a: Dictionary = main.args
	safe = a.has("words") or a.has("rite") or a.has("tour") or a.has("devtest") or a.has("meet")
	glass.shader = load("res://life/heart.gdshader")
	glass.render_priority = 1
	glass.set_shader_parameter(&"heart", 0.85)
	halo.shader = load("res://life/halo.gdshader")
	halo.render_priority = 3
	Glass.made()
	glass.set_shader_parameter(&"sides", Glass.sides)
	for k: String in main.ritual.WRATH:
		glass.set_shader_parameter(StringName(k), main.ritual.WRATH[k])
	own = Chest.new(self, true)
	add_child(own)
	var layer := CanvasLayer.new()
	layer.layer = 30  # over the land, under everything that is written
	add_child(layer)
	look.shader = load("res://life/pale.gdshader")
	sheet.material = look
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.visible = false
	layer.add_child(sheet)
	main.walker.landed.connect(_fallen)
	main.net.left.connect(_left)


func warm() -> void:  # once behind the loading picture
	own.shows = 1.0
	own.wound = 0.8
	sheet.visible = true
	set_process(false)
	var cam: Camera3D = main.walker.cam
	for x: float in [0.0, 0.3]:
		own.burst = x
		own.put(cam.global_transform * SEAT, cam.global_basis.orthonormalized(), TALL, 1)
		await RenderingServer.frame_post_draw
	set_process(true)
	forget()


func forget() -> void:  # another world, or this one begins anew: all fresh
	health = MOST
	rest = 99.0
	died = -1.0
	woke = 99.0
	struck = 0.0
	lost = 0.0
	threats.clear()
	own.wound = 0.0
	own.fresh = 0.0
	own.burst = 0.0
	own.shows = 0.0
	main.me.figure.visible = true


func dead() -> bool:
	return died >= 0.0


func tells() -> int:  # for the others: 0 only when it breaks
	return 0 if dead() else clampi(ceili(health), 1, 100)


func heals() -> void:  # after the ritual: the shard in the chest is the one that has just been made
	glass.set_shader_parameter(&"veil_map", main.ritual.mine.light._worn.get_shader_parameter(&"veil_map"))
	if not dead():
		health = MOST
		lost = 0.0


# ---- wounds
# A power hits this player: a word of somebody. by: as in hurts()
func strikes(much: float, by := -1, slowly := false) -> void:
	hurts(MOST if main.ritual.holds == 0 and by != 0 else main.skills.shields(much) if main.skills and by != 0 else much, by, slowly)


# much: of 100. by: whose blow, 0 this player, -1 nobody. slowly: a little in every frame, as fire does
func hurts(much: float, by := -1, slowly := false) -> void:
	if much <= 0.0 or safe or dead() or main.walker.held or main.menu.at_home:
		return
	if main.skills and main.skills.arena.holds():  # the sand of Dominion closes round them (skills/arena.gd)
		return
	if by > 0 and not main.net.fights:
		return
	health = maxf(health - much, 0.0)
	rest = 0.0
	lost += much
	if not slowly:
		struck = maxf(struck, clampf(much / 30.0, 0.25, 1.0))
	if health <= 0.0:
		_dies()
	elif lost >= (7.0 if slowly else 3.0) and main.ritual.holds > 0:
		own.fresh = 1.0
		own.count += 1
		own.plays("crack_%d" % (1 + own.count % 4), lerpf(-9.0, -2.0, clampf(lost / 30.0, 0.0, 1.0)))
		lost = 0.0


func becomes(much: float) -> void:  # the developer tool
	if much <= 0.0:
		health = 0.0
		if not dead():
			_dies()
	elif not dead():
		if much < health:
			own.fresh = 1.0
			rest = 0.0
		health = minf(much, MOST)


static func by_distance(harm: float, near: float) -> float:  # near: 0 at the rim of a blow, 1 in its middle
	return harm * lerpf(0.35, 1.0, smoothstep(0.0, 0.55, near))


func _fallen(speed: float) -> void:
	var p: Vector3 = main.walker.position
	if main.space_at(p) == 3:  # in the rooms of Remembrance nothing hurts (remembrance/README.md)
		return
	if main.depth_at(p.x, p.z) < 0.8 or p.y > main.pond_at(p.z).level + 0.5:
		hurts((speed - FALLS) * FALLEN)


func _dies() -> void:
	died = 0.0
	main.walker.held = true  # neither feet nor hands nor eyes: it is over
	main.walker.armed = false
	said = false
	main.words.away()
	main.words.ends_with(0)


func _wakes() -> void:
	died = -1.0
	main.stand(main.net.me)
	main.walker.held = false
	forget()
	woke = 0.0
	own.plays("wakes" if main.ritual.holds > 0 else "mends")


# ---- what one feels
func _feels() -> float:  # 0 calm, 1: it is at the throat
	if says_danger >= 0.0:
		return says_danger
	var here: Vector3 = main.walker.position
	var out := 0.85 * (1.0 - smoothstep(3.0, RESTS, rest))
	for t: Array in threats.values():
		out = maxf(out, 1.0 - smoothstep(0.2, 1.0, here.distance_to(t[0]) / maxf(t[1], 0.1)))
	if not main.net.fights:
		return out
	for id: int in main.friends.all:  # somebody near who holds a word
		var f: Dictionary = main.friends.all[id]
		if f.word > 0.0 and f.node.visible and f.life > 0.0:
			out = maxf(out, 0.95 - 0.95 * smoothstep(6.0, NEAR, here.distance_to(f.node.position)))
	var storm: Node3D = main.words.wake
	if storm.caller != 0 and storm.since() >= 0.0:
		out = maxf(out, 0.8 * storm.felt)
	return out


func rate(life: float, fear: float) -> float:  # beats a minute
	return maxf(lerpf(56.0, 112.0, fear), lerpf(142.0, 62.0, smoothstep(5.0, 90.0, life)))


func hushes() -> float:  # dB by which the world is quieter
	if dead():
		return -34.0 * smoothstep(0.1, BURSTS, died)
	return -34.0 * (1.0 - smoothstep(0.2, 2.2, woke)) - 5.0 * _low() * (1.0 - own.beat)


func _low() -> float:
	return smoothstep(LOW, 6.0, health) if not dead() else 1.0


func sinks() -> Vector3:  # the eyes of somebody who falls: metres down, how far they tilt and roll
	if not dead():
		return Vector3.ZERO
	var k := smoothstep(0.0, 1.5, died)
	return Vector3(1.05 * k * k, -0.10 * k, 0.20 * k)


func _process(dt: float) -> void:
	if main.menu.at_home:
		if health < MOST or dead() or own.shows > 0.0:
			forget()
		sheet.visible = false
		own.visible = false
		for id: int in others:
			others[id].visible = false
		return
	_mine(dt)
	for id: int in main.friends.all:
		_theirs(id, dt)
	_picture()


func _mine(dt: float) -> void:
	rest += dt
	woke += dt
	struck = maxf(struck - dt / 0.55, 0.0)
	var fire: Node3D = main.words.fire
	if fire.burns_now(0) and not dead():
		strikes(BURNS * dt, fire.alight[0].by, true)
	if dead():
		died += dt
		if not said and died >= BURSTS - CRACKS:
			said = true
			own.plays("shatters" if main.ritual.holds > 0 else "beat_1", 0.0, died - BURSTS + CRACKS if main.ritual.holds > 0 else 0.0)
		if died >= WAKES:
			_wakes()
	elif rest > RESTS and health < MOST:
		health = minf(health + HEALS * dt, MOST)
		if health == MOST and main.ritual.holds > 0:
			own.plays("mends", -6.0)
			lost = 0.0
	danger = lerpf(danger, _feels(), 1.0 - exp(-dt * 3.0))
	var out: bool = main.ritual.s > 0.0 or main.hom and (main.hom.open > 0.0 or main.craft.on())  # it lies between their hands already, or they look into the void
	var want := 1.0 if health < MOST or dead() or danger > 0.06 or woke < WHOLE + 0.6 else 0.0
	own.shows = move_toward(own.shows, 0.0 if out or main.menu.open else want, dt / (0.15 if out else 0.35 if want > 0.0 else 0.9))
	own.fresh = maxf(own.fresh - dt / 0.9, 0.0)
	own.wound = lerpf(own.wound, 1.0 - health / MOST, 1.0 - exp(-dt * (14.0 if health / MOST < 1.0 - own.wound else 3.0)))
	var big := 0.0
	if dead():
		big = smoothstep(0.02, BURSTS * 0.75, died)
		own.beat = lerpf(own.beat, exp(-maxf(died - BURSTS, 0.0) / 0.35) if died > BURSTS - 0.14 else 0.0, 1.0 - exp(-dt * 20.0))
		own.burst = clampf((died - BURSTS) / FLIES, 0.0, 1.0)
		if own.burst > 0.0:
			main.me.figure.visible = false
	elif woke < WHOLE + 0.8:  # the pieces run back together, then it sinks into the chest
		own.burst = pow(clampf(1.0 - woke / WHOLE, 0.0, 1.0), 1.6) * 0.98
		big = 1.0 - smoothstep(WHOLE - 0.1, WHOLE + 0.8, woke)
		own.beat = exp(-absf(woke - WHOLE) / 0.12)
		own.shows = 1.0
	elif own.pulses(rate(health, danger), dt) and own.shows > 0.3:
		own.heard(maxf(0.45 * danger, lerpf(0.12, 0.72, _low()) if health < MOST else 0.0))
	var cam: Camera3D = main.walker.cam
	var t: float = main.time
	var at := SEAT.lerp(Vector3(0.0, -0.005, -0.60), big) + Vector3(0.0, 0.002 * sin(t * 1.1), 0.0)
	at += Vector3(sin(t * 83.0), sin(t * 71.0), 0.0) * 0.006 * struck
	var turned := cam.global_basis.orthonormalized() * Basis(Vector3.UP, 0.35 * sin(t * 0.45) + 0.6)
	own.put(cam.global_transform * at, turned, TALL * (1.0 + 1.1 * big), main.ritual.holds)
	main.ritual.mine.light.wound = own.wound
	main.ritual.mine.light.fresh = own.fresh
	main.ritual.mine.light.pulse = own.beat * 0.6 * maxf(danger, own.wound)
	own.died = died
	own.halo.set_instance_shader_parameter(&"power", own.shows * (0.20 + 0.42 * maxf(danger, _low())))


func _theirs(id: int, dt: float) -> void:
	var f: Dictionary = main.friends.all[id]
	var c: Chest = others.get(id)
	var life: float = f.life
	if c == null:
		if life >= MOST and danger < 0.06:
			return
		c = Chest.new(self, false)
		c.life = life if life > 0.0 else MOST
		c.phase = fposmod(id * 0.37, 1.0)
		others[id] = c
		add_child(c)
	if life <= 0.0 and c.life > 0.0 and c.died < 0.0:
		c.died = 0.0
		c.burst = 0.0
		main.words.ends_with(id)
	elif life > 0.0 and c.died >= 0.0:  # they have woken up, somewhere else
		c.died = -1.0
		c.burst = 0.0
		c.shows = 0.0
		c.wound = 0.0
		f.figure.visible = true
	elif life > 0.0 and life <= c.life - 3.0 and f.now.z > 0.0:
		c.fresh = 1.0
		c.count += 1
		c.plays("crack_%d" % (1 + c.count % 4), -5.0)
	if life > 0.0:
		c.life = minf(c.life, life) if c.life - life < 3.0 and life < c.life else life
	else:
		c.life = 0.0
	c.fresh = maxf(c.fresh - dt / 0.9, 0.0)
	c.wound = lerpf(c.wound, 1.0 - c.life / MOST, 1.0 - exp(-dt * 12.0))
	var far: float = main.walker.cam.global_position.distance_to(f.node.position)
	var seen: bool = f.node.visible and far < SEEN * 1.3
	var want: bool = seen and f.now.y == 0.0 and (life < MOST or danger > 0.06 or c.died >= 0.0)
	c.shows = move_toward(c.shows, 1.0 - smoothstep(SEEN, SEEN * 1.3, far) if want else 0.0, dt / 0.4)
	if c.died >= 0.0:
		if c.died < BURSTS and c.died + dt >= BURSTS:
			c.plays("shatters" if f.now.z > 0.0 else "beat_1", 0.0, CRACKS if f.now.z > 0.0 else 0.0)
		c.died += dt
		c.beat = exp(-maxf(c.died - BURSTS, 0.0) / 0.35) if c.died > BURSTS - 0.14 else 0.0
		c.burst = clampf((c.died - BURSTS) / FLIES, 0.0, 1.0)
		f.figure.visible = c.burst <= 0.01
	else:
		c.pulses(rate(life, danger), dt)
	if not f.node.visible:
		c.visible = false
		return
	var bones: Skeleton3D = f.figure.skeleton
	var leads: Transform3D = f.figure.arms.casts.leads if f.figure.arms.casts else Transform3D.IDENTITY  # throwing a word moves the chest
	var at: Vector3 = bones.global_transform * leads * bones.get_bone_global_pose(bones.find_bone("UpperChest")).origin
	var frame := bones.global_basis.orthonormalized()
	var turned: Basis = (
		frame * leads.basis.orthonormalized() * frame.inverse() * f.figure.global_basis.orthonormalized() * Basis(Vector3.UP, 0.5)
	)
	if c.died < 0.0:
		c.position = at  # breaking, it stays where it was
		c.set_meta("at", at)
	c.put(c.get_meta("at", at), turned, 0.080 * (1.0 + 1.6 * smoothstep(0.1, BURSTS, c.died)), int(f.now.z))
	if f.rite:
		f.rite.light.wound = c.wound
		f.rite.light.fresh = c.fresh
		f.rite.light.pulse = c.beat * 0.6 * c.wound
	c.halo.set_instance_shader_parameter(&"power", c.shows * 0.34)


func _left(id: int) -> void:
	if others.has(id):
		others[id].queue_free()
		others.erase(id)


func _picture() -> void:
	var low := _low() if health < LOW and not dead() else 0.0
	var pale := smoothstep(0.0, BURSTS, died) if dead() else 1.0 - smoothstep(0.4, 1.8, woke)
	var dark := smoothstep(BURSTS + 0.5, DARK, died) if dead() else 1.0 - smoothstep(0.1, 1.5, woke)
	var flash := 0.75 * exp(-maxf(died - BURSTS, 0.0) / 0.10) if died > BURSTS else 0.0
	sheet.visible = low > 0.0 or pale > 0.0 or dark > 0.0 or struck > 0.0
	if not sheet.visible:
		return
	var big := dead() or woke < WHOLE + 0.8
	look.set_shader_parameter(&"keeps", Vector3(0.5, 0.5, 1.4) if big else Vector3(0.5, 0.875, 0.17))
	look.set_shader_parameter(&"hurt", low)
	look.set_shader_parameter(&"beat", own.beat)
	look.set_shader_parameter(&"struck", struck)
	look.set_shader_parameter(&"gone", pale)
	look.set_shader_parameter(&"dark", dark)
	look.set_shader_parameter(&"flash", flash)
