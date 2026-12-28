extends CanvasLayer
# Riding the dragon, for whoever he knows (scent.gd): E beside it gets on, W A S D steer, Shift hurries, Space flies up, C comes down, E lands and gets off. One sees oneself from behind and above; the mouse looks round, the wheel comes nearer.
const Sit := preload("../figure/sit.gd")
const Climb := preload("../figure/climb.gd")
const SEAT := Vector3(-0.38, 4.03, 0.0)  # in the model at rest, on the middle of the back behind the wings' roots
const NEAR := 2.9  # metres from the line of its back
const WALKS := 4.2  # metres a second to the paw, where one begins to climb
const CLOSE := 4.6  # metres from the eyes to whoever climbs
const FAR := [9.0, 26.0]
const HURRY := 5.0  # metres a second
const LAND := "W A S D   ride      Shift   faster      Space   fly      Mouse wheel   distance      E   get off"
const AIR := "W A S D   fly      Shift   faster      Space   up      C   down      E   land and get off"
var main: Node3D
var dragon: Node3D
var sign_ := Label.new()
var shown := 0.0
var told := 99.0  # seconds since one got on, for the line with the keys
var on := 0.0  # 0 on the ground, 1 in the seat
var way := 0  # 1 getting on, -1 getting off
var side := 1  # of the dragon: 1 its left, -1 its right
var since := 0.0  # seconds since one began to get on or off
var walks := 0.0  # so many of them one walks to the paw
var lasts := 1.0
var heard := 0.0  # up to this second its sounds are heard
var climb := Climb.new()
var hold := Transform3D.IDENTITY  # from the space of climb.gd to the world
var from := Vector3.ZERO  # where one stood
var to := Vector3.ZERO  # and where one lands
var was_at := Vector3.ZERO
var from_turn := 0.0
var far := 17.0
var goes_far := 17.0
var down := true
var flew := false
var leaves := false  # wants to get off as soon as it stands
var seat := Transform3D.IDENTITY  # in the world: where the hips are, -z ahead
var sit: Sit
var last := Vector3.INF
var calm := 0.0  # seconds without the mouse
var seen_turn := 0.0
var was_yaw := 0.0
var swings := 0.0  # seconds since the eyes have a new goal: they begin to turn gently
var goal := 0
var seated := 0.0  # seconds in the seat: only then the eyes go back, slowly at first
var leans := Vector2.ZERO
var pace := 1.0  # for the tests: 0 one hangs still on the way up
var view := Transform3D.IDENTITY  # and from here one looks, if it is anywhere


func _init(m: Node3D, d: Node3D) -> void:
	main = m
	dragon = d
	layer = 40


func _ready() -> void:
	sign_.add_theme_font_override("font", main.menu.font)
	sign_.add_theme_font_size_override("font_size", 24)
	sign_.add_theme_color_override("font_color", Color(0.97, 0.95, 0.90, 0.95))
	sign_.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	sign_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(sign_)
	sign_.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 150)
	sign_.grow_horizontal = Control.GROW_DIRECTION_BOTH
	sign_.modulate.a = 0.0


func rides() -> bool:
	return way != 0 or on > 0.0


func tick(dt: float) -> void:  # before the walker moves its eyes, after the dragon has made its step
	var w: CharacterBody3D = main.walker
	_seat()
	var e: bool = w.raw(KEY_E) > 0.0
	var press := e and not down
	down = e
	var words := ""
	if not rides():
		if _may(w) and not dragon.scent.friend:  # he does not know them: he snorts and turns his head away
			w.at_hand = true
			if press and dragon.walk.life.act == "":
				dragon.walk.life.play("snort")
		elif _may(w):
			words = "E   ride"
			w.at_hand = true
			if press:
				_get_on(w)
	elif last != Vector3.INF and w.position.distance_to(last) > 0.5:  # something else has moved the player: woken up elsewhere, sent to a place
		let_go()
	else:
		told += dt
		if way == 0:
			if press:
				leaves = not leaves
			if leaves and absf(dragon.walk.speed) < 0.4 and not dragon.walk.flies():
				_get_off(w)
			if flew != dragon.walk.flies():  # the keys mean something else now
				flew = not flew
				told = 0.0
			if told < 9.0:
				words = AIR if flew else LAND
		if way != 0:
			since += pace * dt
			on = clampf(since / lasts if way > 0 else 1.0 - since / lasts, 0.0, 1.0)
			_climbs(dt)
		if on >= 1.0 and way > 0:
			way = 0
			_done()
		elif on <= 0.0 and way < 0:
			_land(w)
	if words != "":
		sign_.text = words
	shown = move_toward(shown, 1.0 if words != "" else 0.0, dt * 5.0)
	sign_.modulate.a = shown
	if rides():
		w.position = seat.origin if way == 0 else hold * climb.hips if since > walks else _walk()
		w.velocity = Vector3.ZERO
		w.step_y = w.position.y
		w.reset_physics_interpolation()
		last = w.position


func _seat() -> void:
	var walk: RefCounted = dragon.walk
	var i: int = walk.id.chest
	var b: Basis = walk.turn[i]
	var model := Transform3D(b, walk.at[i] + b * (SEAT - walk.rest[i]))
	var world: Transform3D = walk.skeleton.transform * model
	# ahead is -x in the model, a player looks to -z
	seat = Transform3D(world.basis * Basis(Vector3.UP, PI * 0.5), world.origin + world.basis.y * Sit.SEAT)


func _may(w: CharacterBody3D) -> bool:
	if w.held or w.rooted or main.inside or main.menu.open or main.menu.typing or main.life and main.life.health <= 0.0:
		return false
	var a: Vector3 = dragon.walk.skeleton.transform * Vector3(-1.9, 0, 0)
	var b: Vector3 = dragon.walk.skeleton.transform * Vector3(1.9, 0, 0)
	var p := Vector2(w.position.x, w.position.z)
	var q := Geometry2D.get_closest_point_to_segment(p, Vector2(a.x, a.z), Vector2(b.x, b.z))
	if p.distance_to(q) > NEAR or absf(w.position.y - dragon.walk.place.y) > 3.0 or absf(dragon.walk.speed) > 1.0:
		return false
	if dragon.walk.flies():
		return false
	var ahead := Vector2(-sin(w.turn), -cos(w.turn))
	return ahead.dot((q - p).normalized()) > 0.3


func _get_on(w: CharacterBody3D) -> void:
	way = 1
	on = 0.0
	told = 0.0
	flew = false
	leaves = false
	from = w.position
	was_at = from
	from_turn = w.turn
	Climb.learn()
	side = 1 if (dragon.walk.skeleton.transform.affine_inverse() * from).z > 0.0 else -1
	since = 0.0
	heard = 0.0
	var begin := _hung() * _v3(Climb.about.begins)
	walks = clampf(Vector2(begin.x - from.x, begin.z - from.z).length() / WALKS, 0.2, 1.4)
	lasts = walks + Climb.lasts(1)
	w.rides = self
	w.armed = false
	last = Vector3.INF
	was_yaw = dragon.walk.yaw
	seen_turn = w.turn
	goal = 0
	calm = 9.0
	far = CLOSE
	if sit == null:
		sit = Sit.new()
		main.me.figure.skeleton.add_child(sit)
		main.me.figure.skeleton.move_child(sit, main.me.figure.arms.get_index())  # before the arms: these lay the hands on their wrists
	main.me.outside(true)
	dragon.ridden(true)


func _get_off(w: CharacterBody3D) -> void:
	var t: Transform3D = dragon.walk.skeleton.transform
	leaves = false
	calm = 9.0
	Climb.learn()
	var lands := _v3(Climb.about.lands)
	for q: Vector2 in [Vector2(0, side), Vector2(0, -side), Vector2(0.8, side), Vector2(0.8, -side)]:
		var p := t * Vector3(lands.x, 0, (lands.z + q.x) * q.y)
		p.y = main.ground_at(p.x, p.z) + 0.06
		if absf(p.y - dragon.walk.place.y) < 1.6 and w.fits(p) and main.depth_at(p.x, p.z) < 1.0:
			to = p
			from = p
			side = int(q.y)
			way = -1
			since = 0.0
			heard = 0.0
			walks = 0.0
			lasts = Climb.lasts(-1)
			return
	told = 0.0  # no room here


func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _hung() -> Transform3D:  # the space of climb.gd in the world: it hangs on the chest of the dragon, that breathes and makes itself small
	var walk: RefCounted = dragon.walk
	var i: int = walk.id.chest
	var c: Array = Climb.about.chest
	var small := Transform3D(Basis(Quaternion(c[3], c[4], c[5], c[6]).normalized()), _v3(c))
	var now: Transform3D = walk.skeleton.transform * Transform3D(walk.turn[i], walk.at[i]) * small.affine_inverse()
	return now if side > 0 else now * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)


func _begins() -> Vector3:  # in the space of climb.gd
	return _v3(Climb.about.begins) * Vector3(side, 1, 1)


func _walk() -> Vector3:  # from where one stood to the paw, in a bow round the wing
	var u := clampf(since / walks, 0.0, 1.0)
	var t: Transform3D = dragon.walk.skeleton.transform
	var end := _hung() * _begins()
	var mid := t.affine_inverse() * ((from + end) * 0.5)
	mid.z = side * maxf(absf(mid.z), 1.9)
	var bow := t * mid
	var p := from.lerp(bow, u).lerp(bow.lerp(end, u), u)
	p.y = lerpf(from.y, main.ground_at(p.x, p.z), minf(u * 4.0, 1.0))
	return p


func _climbs(dt: float) -> void:  # hips, feet and hands at this moment
	var x := maxf(since - walks, 0.0)
	climb.moment(way, x, side)
	hold = _hung()
	# the first step and the last are on the ground as it is there, and not as high as the dragon believes
	var ground := Vector3.ZERO
	var share := 0.0
	if way > 0:
		var b := hold * _begins()
		ground = Vector3(0, main.ground_at(b.x, b.z) - b.y, 0)
		share = 1.0 - smoothstep(0.25, 0.8, x)
	else:
		ground = to - Vector3.UP * 0.06 - hold * (_v3(Climb.about.lands) * Vector3(side, 1, 1))
		share = smoothstep(float(Climb.about.touches) - 0.62, float(Climb.about.touches), x)
	hold.origin += ground * share
	climb.much = (1.0 - climb.sits) * smoothstep(0.0, 0.15, since - walks if way > 0 else 1.0)
	var end := Climb.lasts(way)
	climb.arms = smoothstep(0.0, 0.2, x) * (1.0 - smoothstep(end - 0.4, end, x))
	climb.looks = Climb.LOOKS * (1.0 - smoothstep(1.4, 2.2, x)) if way > 0 else -Climb.LOOKS * smoothstep(0.7, 1.1, x)
	for q: Array in Climb.about.sounds if way > 0 else Climb.about.sounds_down:
		if heard < q[1] and x >= q[1]:
			main.craft.say(q[0], hold * (_v3(q[2]) * Vector3(side, 1, 1)))
	heard = x
	var figure: Node3D = main.me.figure
	figure.arms.climb = climb
	figure.arms.whole = true
	figure.arms.joins = 1.0
	figure.arms.much = climb.arms
	figure.arms.gestures.follow(("climb_up" if way > 0 else "climb_down") + ("" if side > 0 else "_"), x)
	figure.arms.gestures.step(dt)


func _done() -> void:  # the arms are free again
	var a: SkeletonModifier3D = main.me.figure.arms
	a.climb = null
	a.whole = false
	a.joins = 0.0
	a.much = 0.0


func _land(w: CharacterBody3D) -> void:
	w.position = to
	w.step_y = to.y
	let_go()


func let_go() -> void:  # at once
	var w: CharacterBody3D = main.walker
	_done()
	way = 0
	on = 0.0
	last = Vector3.INF
	w.rides = null
	w.tilt = clampf(w.tilt, -0.5, 0.5)
	w.reset_physics_interpolation()
	if sit:
		sit.much = 0.0
	main.me.outside(false)
	dragon.ridden(false)


func wheel(by: int) -> void:
	goes_far = clampf(goes_far * (1.0 + 0.12 * by), FAR[0], FAR[1])


func see(w: CharacterBody3D, dt: float) -> void:  # the walker asks where the eyes are
	var yaw: float = dragon.walk.yaw + PI * 0.5  # as a player counts it
	# the eyes turn with the dragon; left alone, they come back behind it
	calm = calm + dt if absf(angle_difference(seen_turn, w.turn)) < 0.0005 else 0.0
	w.turn += angle_difference(was_yaw, dragon.walk.yaw)
	was_yaw = dragon.walk.yaw
	var beside := way != 0 and (way < 0 or on < 0.86)
	var now := 1 if beside else 2
	swings = swings + dt * pace if goal == now else 0.0
	goal = now
	var soft := smoothstep(0.0, 0.7, swings)
	if beside:  # while one climbs they look from the side and a little from ahead: there no wing is before them
		if calm > 1.6:
			var look: Vector3 = dragon.walk.skeleton.transform.basis * Vector3(0.66, 0, -0.75 * side)
			w.turn = lerp_angle(w.turn, atan2(-look.x, -look.z), 1.0 - exp(-dt * pace * 3.0 * soft))
			w.tilt = lerpf(w.tilt, -0.12, 1.0 - exp(-dt * pace * 2.0 * soft))
	elif calm > 1.6 and (absf(dragon.walk.speed) > 0.3 or told < 7.0):
		w.turn = lerp_angle(w.turn, yaw, 1.0 - exp(-dt * 1.6 * soft))
		w.tilt = lerpf(w.tilt, -0.27, 1.0 - exp(-dt * 0.8 * soft))
	seen_turn = w.turn
	w.tilt = clampf(w.tilt, -1.2, maxf(0.35, lerpf(w.tilt, 0.35, 1.0 - exp(-dt * 8.0))))  # who looked up steeply comes down gently
	seated = seated + dt if way == 0 else 0.0
	var wants := lerpf(minf(goes_far, 9.0), goes_far, smoothstep(0.0, 1.4, seated))
	if way != 0:  # one is near while one climbs, and goes back when one sits
		wants = lerpf(CLOSE, minf(goes_far, 9.0), smoothstep(0.85, 1.0, on))
	far = lerpf(far, wants, 1.0 - exp(-dt * (2.0 if told < 6.0 or way < 0 else 7.0)))
	var b := Basis.from_euler(Vector3(w.tilt, w.turn, 0))
	var mid := (
		seat.origin + Vector3.UP * 1.7
		if way == 0
		else w.position.lerp(seat.origin, climb.sits if since > walks else 0.0) + Vector3.UP * lerpf(0.5, 1.7, smoothstep(0.75, 1.0, on))
	)
	if way != 0 and since < walks:
		mid.y += main.me.figure.joint("Hips").y * main.me.figure.scale.y
	var eye: Vector3 = mid + b.z * far * lerpf(1.0, 1.4, dragon.walk.lifted)  # opened, the wings need more room
	# nothing between the eyes and the rider, and never under the land
	var q := PhysicsRayQueryParameters3D.create(
		mid, eye + b.z * 0.5, main.ROCK if way != 0 else 1 | main.ROCK, [dragon.body.get_rid(), w.get_rid()]
	)
	var hit := w.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		eye = mid + b.z * maxf(mid.distance_to(hit.position) - 0.5, 1.5)
	eye.y = maxf(eye.y, main.ground_at(eye.x, eye.z) + 0.6)
	var s := 1.0
	if way > 0:
		s = smoothstep(0.0, 0.45, since)
	elif way < 0:
		s = 1.0 - smoothstep(lasts - 0.4, lasts, since)
	var own: Vector3 = (w.position if way > 0 else to) + Vector3.UP * w.EYE
	if way > 0 and since > walks:  # the place is that of the hips now, not of the feet
		own.y -= main.me.figure.joint("Hips").y * main.me.figure.scale.y
	w.cam.position = own.lerp(eye, s)
	w.cam.basis = b
	if view != Transform3D.IDENTITY:
		w.cam.transform = view


func body(figure: Node3D, dt: float) -> void:  # the player's body: me.gd asks
	var sits := 1.0
	if way != 0:
		sits = climb.sits
	sit.much = sits
	var walk: RefCounted = dragon.walk
	leans = leans.lerp(
		Vector2(
			clampf(walk.speed * 0.012, 0.0, 0.08) + 0.02 * sin(walk.phase * TAU * 2.0) * walk.going,
			walk.turning * 0.22 + 0.03 * sin(walk.phase * TAU) * walk.going
		),
		1.0 - exp(-dt * 5.0)
	)
	sit.leans = leans
	figure.visible = figure.global_position.distance_to(main.walker.cam.position) > 1.9
	if way != 0:
		_body_climbs(figure, sits, dt)
		return
	figure.move(Vector3.ZERO, false, dt)
	figure.basis = _rider().scaled(Vector3.ONE * figure.scale.x)
	figure.position = seat.origin - figure.basis * figure.joint("Hips")


func _rider() -> Basis:  # it keeps itself more upright than the back it sits on
	var level := Basis(Vector3.UP, dragon.walk.yaw - PI * 0.5)
	return level.slerp(seat.basis.orthonormalized() * Basis(Vector3.UP, PI), 0.6)


func _body_climbs(figure: Node3D, sits: float, dt: float) -> void:
	var at: Vector3 = main.walker.position
	var big := Vector3.ONE * figure.scale.x
	if since < walks and way > 0:
		var v := (at - was_at) / maxf(dt * pace, 0.001) if pace > 0.0 else Vector3.ZERO
		was_at = at
		v.y = 0.0
		var ahead := atan2(v.x, v.z) if v.length() > 0.4 else figure.rotation.y
		var turns := lerp_angle(from_turn + PI, ahead, smoothstep(0.0, 0.25, since))
		var to_paw: Vector3 = hold.basis * Vector3.FORWARD
		var looks := atan2(to_paw.x, to_paw.z)
		turns = lerp_angle(turns, looks, smoothstep(walks - 0.25, walks, since))
		figure.basis = Basis(Vector3.UP, turns).scaled(big)
		figure.move(v.rotated(Vector3.UP, -turns), false, dt)
		figure.position = at
		return
	figure.move(Vector3.ZERO, false, dt)
	var b := hold.basis.orthonormalized() * Basis(Vector3.UP, climb.turn.x + PI)
	b = b.slerp(_rider(), sits).orthonormalized()
	figure.basis = b.scaled(big)
	figure.position = at.lerp(seat.origin, sits) - figure.basis * figure.joint("Hips")
	climb.hold = figure.skeleton.global_transform.affine_inverse() * hold
