extends Node3D
# The ritual at the God Shard. It is a word like the others (words/words.gd): the mouse wheel picks "mul", sleep!, and the hands make its seals, anywhere. Then hold the left button near the stone: the word
# writes itself between the hands. Let go: it flies and burns itself into the stone. Click again and hold: through the word the light of the stone comes between the hands
# and builds a God Shard of one's own; let go, and it sinks in. The right button does nothing here. Later E anywhere: the own God Shard comes out.
# Let go too early, and the light goes back, but the word stays: click again. It goes out when they turn the wheel, walk away or wait too long (STAYS). The light was made and approved in the workshop (effect-ritual-light); the sound comes from there too (sound/ritual/round-2).
# First the hands make a series of seals (figure/gestures.gd), and a stone that is near answers each one. Three times t stands still: at SEALS the hands wait for the click, at HELD the word "mul", sleep! waits in them, at STANDS it stands in the stone and waits for the second click. Afterwards it stays there for good.
# Two numbers say everything: t, seconds since the hands began (the light begins at t = LIGHT), and s, how far the own God Shard is out. They go over the network with the place, so friends see the same (net/session.gd, friends.gd).
# How many shards somebody holds is kept only while the game runs: there are no saved worlds yet.
const RitualLight := preload("ritual_light.gd")
const RitualSound := preload("ritual_sound.gd")
const Gestures := preload("../figure/gestures.gd")
const LIGHT := Gestures.LIGHT
const BACK := 3.2  # let go: it runs back so many times as fast
const REACH := 8.5  # metres to the middle of the stone
const STAYS := 25.0  # seconds the word stands in the stone without the second click. Meanwhile nobody else can take its light
const FILLS := 3.0  # seconds until the stone is full again after somebody else has taken its light: everybody takes it once for themselves
const WRATH := {
	"pale": Color(1.0, 0.86, 0.80), "gold": Color(1.0, 0.33, 0.25), "deep": Color(0.70, 0.035, 0.06), "glow_color": Color(1.0, 0.22, 0.15)
}


class Rite:  # the light and the sound of one player
	extends Node3D
	var light := RitualLight.new()
	var sound: RitualSound
	var t := 0.0  # seconds of the light
	var aims := false  # the stone knows on which face the word will stand
	var s := 0.0
	var holds := 0

	func _init(ground: Callable, quiet: bool) -> void:
		light.ground = ground
		add_child(light)
		if not quiet:
			sound = RitualSound.new()
			add_child(sound)

	func _ready() -> void:
		light.dye(WRATH)

	func follow(dt: float, clock: float, now: Vector3, stone: MeshInstance3D, eye: Vector3, palms: Array[Vector3]) -> void:  # now: t, s, holds
		var seat := RitualLight.seat_of(palms[0], palms[1])
		var x := maxf(now.x - LIGHT, 0.0)
		if now.x > Gestures.HELD + 0.002 and not aims:
			stone.chest_height = 0.95
			stone.face_player(eye)
			stone.place_word()
		aims = now.x > Gestures.HELD + 0.002
		if x > 0.0 and t == 0.0:
			light.begin(stone, eye, palms[0], palms[1], int(now.z), now.y)
		elif now.x == 0.0 and now.y > 0.0 and t == 0.0 and s == 0.0:
			light.begin_own(eye, seat, int(now.z))
		if int(now.z) > holds and t > 0.0 and x == 0.0:
			light.grow()
		t = x
		s = now.y
		holds = int(now.z)
		if t > 0.0:
			light.show_at(t, clock, palms[0], palms[1], eye, s)
		elif now.x > 0.0 and s == 0.0:
			var waits := 0.22 * smoothstep(3.3, 3.6, now.x) * (1.0 - smoothstep(3.6, 3.75, now.x))
			light.show_seals(maxf(Gestures.flare(now.x), waits), palms[0], palms[1])
			light.show_word(now.x, stone, palms[0], palms[1], eye)
		else:
			light.show_own(s, clock, palms[0], palms[1], eye)
		if sound:
			sound.follow(dt, now.x, s, holds, stone.global_transform * RitualLight.MIDDLE, seat)

	func shine() -> Array:  # for the clothes: place, strength
		return light.lamp()


var main: Node3D
var stone: MeshInstance3D
var mine: Rite
var t := 0.0
var s := 0.0
static var holds := 0
var stood := 0.0  # seconds the word has waited in the stone
var taker := false  # the light of this stone went to me
var hint := Label.new()
var told := 0.0
var shown := 0.0
var cut := 0.0  # of the word in the stone
var hot := 0.0
var empty := 0.0  # how gray the stone was a moment ago
var calm := 0.0  # how strongly the stone sleeps while the word stands in it
var hushed := 0.0  # dB by which the world is quieter
var _crust: TriangleMesh
var _crust_at := Vector3.ZERO


static func prepare() -> void:  # beside the loading of the land
	RitualLight.prepare()
	RitualSound.prepare("res://sound/ritual")


func _init(m: Node3D) -> void:
	main = m
	stone = main.storm.shard
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var crust: MeshInstance3D = main.inner.get_node("crag_crust")
	_crust = crust.mesh.generate_triangle_mesh()
	_crust_at = crust.position + main.IN
	holds = maxi(holds, int(main.args.get("shards", "0")))  # to try the words without the long way


func _ready() -> void:
	mine = rite()
	mine.light.camera = main.walker.cam
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	hint.add_theme_font_override("font", main.menu.font)
	hint.add_theme_font_size_override("font_size", 26)
	hint.add_theme_color_override("font_color", Color(0.97, 0.95, 0.90, 0.95))
	hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 150)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.modulate.a = 0.0


func rite() -> Rite:
	var r := Rite.new(_ground, false)
	add_child(r)
	return r


func _ground(x: float, z: float) -> float:  # earth, or the plates of the crust round the stone
	var y: float = main.ground_at(x, z)
	var hit := _crust.intersect_ray(Vector3(x, y + 8.0, z) - _crust_at, Vector3.DOWN)
	return maxf(y, hit.position.y + _crust_at.y) if hit else y


func again() -> void:  # a new world: its stone is full of light. What the player holds stays with them
	t = 0.0
	s = 0.0
	taker = false
	empty = 0.0
	main.net.gray = false
	if main.words:
		main.words.away()


func state() -> Vector3:
	return Vector3(t, s, holds)


func near_stone() -> bool:
	var w: CharacterBody3D = main.walker
	var to := stone.global_position - w.position
	to.y = 0.0
	return main.inside and to.length() < REACH and absf(stone.global_position.y - w.position.y) < 5.0


func can_take() -> bool:
	var w: CharacterBody3D = main.walker
	if main.net.gray or not near_stone() or not w.is_on_floor():
		return false
	for id: int in main.friends.all:
		if main.friends.rite_of(id).x > Gestures.HELD + 0.005:  # one after the other
			return false
	var to := stone.global_position - w.position
	return Vector2(-sin(w.turn), -cos(w.turn)).dot(Vector2(to.x, to.z).normalized()) > 0.5


func tick(dt: float) -> void:  # after the walker and the body
	var w: CharacterBody3D = main.walker
	var shows: bool = w.key(KEY_E) > 0.0 and not w.at_hand and not w.using  # they want to see their own God Shard
	var picked: bool = main.words != null and main.words.takes()  # the wheel stands on the word of the ritual
	var pulls: bool = picked and main.words.pulls()
	if t == 0.0 and s == 0.0 and shows and holds and not picked:
		s = RitualLight.WAKES
	if t <= Gestures.SEALS:  # the seals make it ready, wherever the player is. They may walk meanwhile
		if picked and t < Gestures.SEALS:
			t = minf(t + dt, Gestures.SEALS) if s == 0.0 else t
		elif picked and pulls and s == 0.0 and can_take():
			t = Gestures.SEALS + 0.01
		elif not picked:
			t = 0.0 if t == Gestures.SEALS else maxf(t - dt * BACK, 0.0)
	var long := LIGHT + RitualLight.length(holds)
	var hold := shows if t == 0.0 else pulls and t > Gestures.STANDS
	if t > Gestures.HELD and not taker:  # somebody else was quicker by the blink of an eye
		var other: bool = main.net.gray
		for id: int in main.friends.all:
			other = other or id < main.net.me and main.friends.rite_of(id).x > Gestures.HELD + 0.005
		hold = hold and not other
		if other and t <= Gestures.STANDS:
			t = Gestures.SEALS
	if t > 0.0 and t == long and not hold:
		t = 0.0
		holds += 1
		main.life.heals()  # melted anew, it has no cracks
		taker = false
		s = RitualLight.OWN
		told = 0.0
		main.words.away()
	if t > Gestures.SEALS and t <= Gestures.STANDS:
		_word(dt, picked, pulls)
	elif t > Gestures.STANDS:
		var lit := t > LIGHT
		t = minf(t + dt, long) if hold or taker else maxf(t - dt * BACK, Gestures.STANDS)
		if lit and t <= LIGHT:
			t = Gestures.STANDS  # the light is back in the stone, and the hands are ready again
		if holds and s == 0.0 and hold and t > LIGHT:
			s = RitualLight.WAKES
		if t == long and not taker:
			taker = true
			main.net.gray = true
	if s > 0.0:
		if hold:
			s = minf(s + dt * 1.2, RitualLight.OWN)
		elif RitualLight.is_closed(t - LIGHT):
			s = maxf(s - dt, 0.0)
	w.rooted = t > Gestures.HELD and t != Gestures.STANDS
	main.me.pose = _pose(hold)
	main.me.seals = t
	main.me.holds = holds
	var eye: Vector3 = w.cam.global_position
	mine.follow(dt, main.time, state(), stone, eye, main.me.palms())
	var l: Array = mine.shine()
	main.me.shine(l[0], l[1], WRATH.glow_color)
	_stone_shows(dt)
	_hush(dt)
	_say(dt, hold, long)


func _word(dt: float, picked: bool, pulls: bool) -> void:  # it is written, held, thrown, and waits in the stone
	if t < Gestures.HELD:
		t = minf(t + dt, Gestures.HELD) if pulls else maxf(t - dt * BACK, Gestures.SEALS)
	elif t == Gestures.HELD:
		if not pulls:  # they let go: at the stone it flies, elsewhere it goes out
			t += dt if can_take() and main.words.may() else -dt
	elif t < Gestures.STANDS:
		t = minf(t + dt, Gestures.STANDS)
		stood = 0.0
	else:
		stood += dt
		if pulls and s == 0.0 and can_take():
			t += 0.01
		elif not picked or not near_stone() or stood > STAYS:
			t = Gestures.SEALS


func _stone_shows(dt: float) -> void:  # the light it still has: what the one who draws it has left there
	var now := Vector3(t if near_stone() else 0.0, 0.0, holds)  # who is farthest, me or a friend. Seals that are made elsewhere do not reach it
	for id: int in main.friends.all:
		var r: Vector3 = main.friends.rite_of(id)
		if r.x > now.x and main.friends.all[id].node.position.distance_to(stone.global_position) < REACH + 4.0:
			now = r
	var gone: float = 1.0 if main.net.gray and not (taker and t > 0.0) else 0.0
	var flare := maxf(Gestures.flare(now.x), lerpf(0.7, 1.3, smoothstep(0.50, 0.78, now.x - Gestures.STRIKES)) * Gestures.struck(now.x))  # from LIGHT on as it always was
	# the word: it is there at a blow, glows while the light runs out through it, and then it is a cold cut. Whoever lets go loses it again
	var stands: bool = now.x >= Gestures.STRIKES or main.net.gray
	if main.net.gray and stone.word == Transform3D.IDENTITY:  # they came later and have not seen it: the word stands on the side they come from
		stone.face_player(main.walker.cam.global_position)
		stone.place_word()
	cut = move_toward(cut, 1.0 if stands else 0.0, dt / (0.05 if stands else 0.7))
	var since: float = now.x - Gestures.STRIKES
	var warm := 0.0
	if now.x >= Gestures.STRIKES:
		warm = 0.55 + 1.1 * exp(-since * 3.0) + 0.9 * exp(-since * 20.0)
		warm *= 1.0 - smoothstep(0.55, 1.0, RitualLight.drained(maxf(now.x - LIGHT, 0.0), int(now.z)))
	if since >= 0.0 and since < 0.1 or warm < hot and since >= 0.0 and since < LIGHT - Gestures.STRIKES:
		hot = warm  # the blow, and how it cools
	else:
		hot = move_toward(hot, warm, dt * 1.6)
	# it sleeps: a ring of light has run through it, it is clearer, and it breathes slowly together with the word. All of this is gone when the light of the ritual begins
	var sleeps: bool = now.x > Gestures.HELD + 0.002 and now.x <= Gestures.STANDS + 0.002 and not main.net.gray
	calm = move_toward(calm, 1.0 if sleeps else 0.0, dt / (0.22 if sleeps or now.x > Gestures.STANDS else 0.7))
	var flown := RitualLight.flown(clampf((now.x - Gestures.PUSHES) / (Gestures.STRIKES - Gestures.PUSHES), 0.0, 1.0))
	if not stone.dyed:
		stone.dye(WRATH)
	stone.sleep(since if sleeps or now.x > Gestures.STANDS else 1.0, 5.5 * (1.0 - flown), calm, main.time)  # when the word goes out, everything fades where it is
	stone.write(cut, hot * (1.0 + 0.25 * stone.slept * stone.breath(main.time - 0.5)))
	var held := smoothstep(5.0, 5.13, now.x) * (1.0 - smoothstep(Gestures.STRIKES, Gestures.STRIKES + 0.1, now.x))  # just before the blow it holds its breath
	now.x = maxf(now.x - LIGHT, 0.0)
	if now.x > 0.0:
		gone = maxf(gone, RitualLight.drained(now.x, int(now.z)))
	empty = maxf(gone, empty - dt / FILLS)  # a friend has taken the light for themselves: for me it comes back
	gone = empty
	stone.set_instance_shader_parameter("drain", gone)
	stone.set_instance_shader_parameter("life", RitualLight.shown(now.x, int(now.z)) * (1.0 + 0.6 * flare) * (1.0 - 0.17 * held))
	stone.set_instance_shader_parameter(
		"pulse", lerpf(0.35, RitualLight.breath(now.x, int(now.z)), smoothstep(0.0, 0.4, now.x)) + 0.25 * stone.slept
	)
	var left := 1.0 - gone
	if absf(left - main.storm.left) > 0.002 or left != main.storm.left and left in [0.0, 1.0]:
		main.storm.burn(left)


# Wind, thunder and steps step back while the player's own hands work, or nobody hears glove, voice and silence, and a little while the word stands in the stone, or nobody hears it sleep. Almost nothing is left
# in the two silences of the sound: before the stone answers, and before the pieces are one
func _hush(dt: float) -> void:
	RitualSound.clock = main.time
	var i := AudioServer.get_bus_index(&"World")
	if i < 0:
		return
	var one := LIGHT + RitualLight.MELTS - (RitualLight.SKIPS if holds else 0.0)
	var to := 0.0
	if t == Gestures.STANDS:
		to = -8.0
	elif t > 0.0 and t < one + 1.2 and not Gestures.waits(t):
		to = -10.0
		if t > Gestures.TEARS and t < Gestures.STRIKES and t != Gestures.HELD or t > one - 0.6 and t < one:
			to = -26.0
	if main.words:
		to = minf(to, main.words.hushes())
	hushed = move_toward(hushed, to, dt * (70.0 if to < hushed else 12.0))
	if hushed != AudioServer.get_bus_volume_db(i):
		AudioServer.set_bus_volume_db(i, hushed)


# What the hands do. They follow the own God Shard to the heart, and there they begin when it comes out
func _pose(hold: bool) -> String:
	if t > 0.0 and t < LIGHT and s == 0.0:
		return "seals"  # also when they put it away: then the series runs back, and no hand cuts through the other on the way down
	if s == 0.0:  # there is none yet, or it is inside the player
		return "draw" if t > LIGHT and (hold or taker) else "away"
	if hold or not RitualLight.is_closed(t - LIGHT):  # they carry it until it has closed
		return "heart" if s < 0.95 else "draw"
	return "draw" if s > 1.90 else ("heart" if s > 0.50 else "away")


func _say(dt: float, hold: bool, long: float) -> void:
	told += dt
	var text := ""
	if t == long:
		text = "Let go"
	elif main.words and main.words.wake.y >= Gestures.WIELDS and not main.words.wake.told:
		text = "Hold the left mouse button and look: there the lightning strikes"
	elif t == 0.0 and s == 0.0 and can_take():
		text = "Turn the mouse wheel to the word mul, sleep!"
	elif t == Gestures.SEALS and s == 0.0 and can_take():
		text = "Hold the left mouse button"
	elif t == Gestures.HELD:
		text = "Let go" if can_take() else "Turn to the God Shard"
	elif t == Gestures.STANDS and s == 0.0 and can_take():
		text = "Hold the left mouse button again"
	elif t == Gestures.SEALS and s == 0.0 and main.words.pulls():
		text = "This God Shard is empty" if main.net.gray and near_stone() else "Step in front of a God Shard"
	elif t == 0.0 and s == 0.0 and holds and told < 9.0:
		text = "Hold E to see your God Shard"
	elif t == 0.0 and s == 0.0 and holds and told < 30.0 and main.words and not main.words.known and main.words.chosen == "pan":
		text = "Turn the mouse wheel: a word of Kirren"
	if text != "":
		hint.text = text
	var free: bool = not main.walker.held and not main.menu.open
	shown = move_toward(shown, 1.0 if text != "" and free else 0.0, dt * 2.5)
	hint.modulate.a = shown * (1.0 - main.life.own.shows if main.life else 1.0)  # the shard in the chest beats there
