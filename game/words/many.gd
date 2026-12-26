extends Node3D
# "take", break, all of you! "tak" with the ending -e, many (kirren/README.md): the light word of Wrath against more than one. Its seal: five fingertips stand on the palm of the other hand.
# Hold the left mouse button: the word writes itself, falls apart, and a small "tak" stands burning on each fingertip. The right button as well: faster, less straight, as with "tak".
# Let go: the arm sweeps them out over the land. They leave one finger after the other and strike one after the other, from the left to the right, like knuckles cracking. Each is a small "tak" (cast.gd).
# words.gd has the wheel, the seal and the charge; here is what one sees, and where the five go. The number of the hands counts from Gestures.MANY.
const Cast := preload("cast.gd")
const Gestures := preload("../figure/gestures.gd")
const FIVE := 5
const FROM := 5.0  # metres: thrown at once
const TO := 22.0  # and the farthest
const WIDE := 0.135  # between two of them, as a part of the way: 3 m at the end of the farthest throw
const SMALL := 0.64  # as large as a "tak"
const TINY := 0.44  # and on the fingertip
const SEEN := 0.21  # there on somebody else, for each metre between us: an opponent must see from afar what is coming
const SPLITS := 0.36  # seconds until the written word falls apart
const SETTLES := 0.22  # and until each part stands on its finger
const LEAVES := 0.06  # seconds after the throw the first one goes
const APART := 0.045  # and each next one so much later
const CRACKS := 0.075  # and so much later still they strike
var main: Node3D
var held := {}  # player: what they have in their hands
var coming := {}  # player: [goals, normals, power, seconds], as in words.gd


class Fan:
	var whole: Cast  # "take"
	var small: Array[Cast] = []
	var gone := 0  # so many have left
	var cracked := false  # the word is heard falling apart
	var spoken := false  # and the shout


func _init(m: Node3D) -> void:
	main = m


func _ready() -> void:
	main.net.waked.connect(
		func(id: int, v: Array) -> void:
			if v[0] == 9:
				coming[id] = [v[1], v[2], v[3], 0.0]
	)


func reach(charge: float) -> float:
	return lerpf(FROM, TO, charge)


func aims(charge: float, off := Vector2.ZERO) -> Array:  # five times what words.aim() says
	var out := []
	for i in FIVE:
		var beside: Vector2 = Vector2((i - 2) * WIDE, [0.004, -0.010, 0.012, -0.006, 0.008][i]) + off * [1.0, -0.8, 1.2, -1.0, 0.7][i]
		out.append(main.words.aim(beside, reach(charge) * [0.92, 1.0, 0.95, 1.03, 0.90][i]))
	return out


func throws(charge: float, off: Vector2) -> void:  # the own ones
	var goals := PackedVector3Array()
	var normals := PackedVector3Array()
	for to: Array in aims(charge, off):
		goals.append(to[0])
		normals.append(to[1])
	coming[0] = [goals, normals, charge, 0.0]
	main.net.wake([9, goals, normals, charge])


func _take(id: int) -> Fan:
	var f := Fan.new()
	f.whole = main.words._free()
	f.whole.take(id == 0, "take")
	held[id] = f
	return f


# What one sees of it in somebody's hands, every frame. palms: hollow of the left and the right hand, then the five tips of the right one. -> the light for the clothes
func shows(id: int, now: float, shaky: float, palms: Array[Vector3], eye: Vector3, dt: float) -> Array:
	var seat := (palms[0] + palms[1]) * 0.5 + Vector3.UP * 0.035
	var f: Fan = held.get(id)
	var x := now - Gestures.MANY
	if f == null:
		if (x < 0.0 or x >= 2.4) and not coming.has(id):
			return [seat, 0.0]
		f = _take(id)
	var c := f.whole
	if x < 1.0 and not coming.has(id):  # the seal, or ready, or put away
		_drops(f)
		if x < 0.0 and now != Gestures.READY:
			c.keep(0.0, 0.0, seat, eye, dt)
			if c.gone_out():
				held.erase(id)
		else:
			c.wait(Gestures.READY if x < 0.0 else Gestures.GATHERS + x, seat, dt)
		return [seat, c.shines()]
	var hand := (palms[1] + palms[4]) * 0.5
	if f.small.is_empty() and f.gone == 0:
		for i in FIVE:
			var s: Cast = main.words._free()
			s.take(id == 0)
			s.small = TINY
			s.burns(true)
			s.hushed = true
			f.small.append(s)
	var throws_ := x >= 2.4
	if not throws_:
		c.charge = clampf(x - 1.0, 0.0, 1.0)
	c.keep(maxf(c.charge, 0.01), shaky, seat, eye, dt)
	var split := smoothstep(SPLITS, SPLITS + 0.10, c.age)
	c.words[0].set_instance_shader_parameter(&"broken", smoothstep(SPLITS - 0.05, SPLITS + 0.10, c.age))
	c.words[0].set_instance_shader_parameter(&"strength", (0.62 + 0.75 * c.charge) * (1.0 - split))
	c.words[0].visible = split < 1.0
	c._lights(seat.lerp(hand, split), 0.30 * c._zoom(), 0.30 + 0.55 * c.charge, 0.0)
	c.hums.position = seat.lerp(hand, split)
	if not f.cracked and c.age > SPLITS - Cast.LEAD:  # the blow in the file is where it begins to break
		f.cracked = true
		_says(c, "take_splits", hand, 0.0)
	for i in range(f.gone, FIVE):
		var s := f.small[i]
		var there := smoothstep(0.0, SETTLES, c.age - SPLITS - 0.02 * i + 0.04)
		var tip := palms[2 + i] + Vector3.UP * 0.085 * s.small * s._zoom()
		if id != 0:  # larger, and further apart, like a crown round the hand
			s.small = clampf(SEEN * main.walker.cam.global_position.distance_to(hand), 0.8, 2.8)
			var out := palms[2 + i] - palms[1]
			tip = palms[2 + i] + out.normalized() * 0.105 * s.small
		var at := seat.lerp(tip, there) + Vector3.UP * 0.03 * sin(there * PI)
		s.keep(maxf(c.charge, 0.01), shaky * 0.5, at, eye, dt)
		s.words[0].set_instance_shader_parameter(&"written", 1.0)
		s.words[0].set_instance_shader_parameter(&"strength", (0.85 + 0.35 * c.charge) * split)
		s.glow.visible = false  # five lights beside each other would be a fog
	if coming.has(id):
		var to: Array = coming[id]
		to[3] += dt
		var since: float = x - 2.5 if throws_ else to[3] - 0.5  # the hand of a friend is seen a little later than the message comes
		if not f.spoken and since > 0.0:  # one shout for all five: it goes with the arm, from the first goal to the side of the last
			f.spoken = true
			var side: Vector3 = (to[0][4] - to[0][0]).normalized() * 1.2
			var s := f.small[2]  # it lives longer than the hand is raised
			_says(s, "take_spoken", hand - side, Cast.LEAD - LEAVES + minf(since, 0.1))
			s.create_tween().tween_property(s.says, "position", hand + side, LEAVES + FIVE * APART)
		while f.gone < FIVE and since > LEAVES + f.gone * APART:
			var s := f.small[f.gone]
			s.by = id
			s.small = SMALL
			s.breaks.stream = Cast.sounds["take_breaks_%d" % (f.gone + 1)]
			s.tone = 0.94 + 0.05 * sin(to[0][0].x * 7.0 + to[0][0].z * 3.0)  # all five of a throw alike, the next throw a little different
			s.fly(to[0][f.gone], to[1][f.gone], to[2])
			s.long += f.gone * CRACKS
			f.gone += 1
		if f.gone == FIVE:
			f.small.clear()
			c.stop()
			held.erase(id)
			coming.erase(id)
	return [seat.lerp(hand, split), c.shines() * (1.0 if id == 0 else 1.0 - 0.6 * split)]


func _says(s: Cast, file: String, at: Vector3, from: float) -> void:
	s.says.stream = Cast.sounds[file]
	s.says.pitch_scale = 1.0
	s.says.position = at
	s.says.play(from)


func _drops(f: Fan) -> void:  # put away before the throw
	for i in range(f.gone, f.small.size()):
		f.small[i].stop()
	f.small.clear()
	f.gone = 0
	f.cracked = false


func drop(id: int) -> void:
	coming.erase(id)
	if held.has(id):
		_drops(held[id])
		held[id].whole.stop()
		held.erase(id)
