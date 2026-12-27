extends Node3D
# What the gravest words of Wrath have in common: five seals, a first word held between the hands, a thrust, then a second one (rift.gd, ward.gd; the storm, wake.gd, was there first and does it by itself).
# y says what the own hands do: to Gestures.SEALS the seals, from SPEAKS the word writes itself, from RISES the seconds since the first thrust. BASE + y goes over the network with the place.
# Turned on before the second thrust it breaks off without a price; afterwards the hands of its caller are stone for a while (wake.tired).
const Cast := preload("cast.gd")
const Gestures := preload("../figure/gestures.gd")
const BUS := "Wake"
const SPAN := 11.0  # so many numbers belong to each of them
var main: Node3D
var title := ""  # as in words.LIST
var base := 0.0
var series := []  # seconds at which the seals close
var first := "tak"  # the word between the hands
var second := 2.0  # the second thrust
var done := 4.0  # the hands sink
var y := 0.0
var began := -1.0  # main.time of the first thrust; below 0: nothing
var caller := 0
var seed_ := 0
var place := Vector3.ZERO
var held := {}  # player: the word in their hands
var sealed := {}
var thrown := {}  # players whose first word has left their hands: they get no second one out of the same thrust
var played := {}


func _init(m: Node3D) -> void:
	main = m
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


# ---- what each of them says for itself
func _thrust() -> void:  # the own first thrust
	pass


func _turned_away() -> void:  # broken off
	pass


func idle() -> bool:
	return began < 0.0


func clear() -> void:
	began = -1.0
	played.clear()


func leaves(_id: int, c: Cast) -> void:  # the first word goes out of somebody's hands
	c.stop()


func light(_x: float) -> float:  # of the hands, x seconds since the first thrust
	return 0.0


# ---- the same for all
func since() -> float:
	return main.time - began if began >= 0.0 else -1.0


func once(what: String, now: bool) -> bool:
	if not now or played.has(what):
		return false
	played[what] = true
	return true


func forget() -> void:
	clear()
	y = 0.0


func state() -> float:
	return base + y if y > 0.0 else 0.0


func shakes() -> Vector3:
	return Vector3.ZERO


func hushes() -> float:
	return 0.0


func tick(dt: float) -> bool:  # -> the hands are busy with it
	var words: Node3D = main.words
	var w: CharacterBody3D = main.walker
	var picked: bool = words.chosen == title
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
		if caller != 0 or began < 0.0:
			y = 0.0
		elif not picked and since() < second:
			_turned_away()
			y = 0.0
		elif since() > done:
			y = 0.0
			if picked:
				words.away()
		else:
			y = Gestures.RISES + maxf(since(), 0.0)
		w.armed = false
	elif not picked:
		y = 0.0 if y >= Gestures.SEALS else maxf(y - dt * 3.2, 0.0)
	elif y < Gestures.SEALS:
		y = minf(y + dt, Gestures.SEALS)
	elif y < Gestures.SPEAKS:
		if down and words.may():
			if idle():
				y = Gestures.SPEAKS
			else:
				words.wheel.say("It is not over yet")
				w.armed = false
	elif not words.may():
		y = Gestures.SEALS
	elif down or y < Gestures.SPEAKS + 0.35:
		y = minf(y + dt, Gestures.SPEAKS + 1.0)
	elif idle():
		y = Gestures.RISES
		w.armed = false
		_thrust()
	else:
		y = Gestures.SEALS
	if not down:
		w.armed = false
	if y > 0.0:
		main.me.pose = "cast"
		main.me.seals = base + y
	return true


# What one sees of it in somebody's hands, every frame. now: the number of their hands. -> the light for the clothes: place, strength
func shows(id: int, now: float, palms: Array[Vector3], eye: Vector3, dt: float) -> Array:
	var seat := (palms[0] + palms[1]) * 0.5 + Vector3.UP * 0.035
	var x := now - base
	if x < Gestures.RISES:
		thrown.erase(id)
	var c: Cast = held.get(id)
	if c == null:
		if x < 0.0 or x > Gestures.RISES + 0.4 or thrown.has(id):
			return [seat, light(x - Gestures.RISES) if x > 0.0 else 0.0]
		c = main.words._free()
		c.take(id == 0, first)
		held[id] = c
		sealed[id] = 0
	if x < 0.0:  # put away
		c.keep(0.0, 0.0, seat, eye, dt)
		if c.gone_out():
			held.erase(id)
		return [seat, c.shines()]
	if x < Gestures.SEALS - 0.002:
		var n := 0
		for at: float in series:
			n += int(x > at - Cast.LEAD)
		if n > sealed[id]:
			c.says.stream = main.words.wake.sounds["seal_%d" % n]
			c.says.position = seat
			c.says.pitch_scale = 0.84
			c.says.play()
		sealed[id] = n
		var f := Gestures.flare(x, series)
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
	thrown[id] = true
	leaves(id, c)
	return [seat, 1.0]


func drop(id: int) -> void:
	if held.has(id):
		held[id].stop()
		held.erase(id)


func warm() -> void:
	pass
