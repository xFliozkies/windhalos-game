extends CanvasLayer
# Riding the dragon, for whoever he knows (scent.gd): E beside it gets on, W A S D steer, Shift hurries, Space flies up, C comes down, E lands and gets off. One sees oneself from behind and above; the mouse looks round, the wheel comes nearer.
const Sit := preload("../figure/sit.gd")
const SEAT := Vector3(-0.38, 4.03, 0.0)  # in the model at rest, on the middle of the back behind the wings' roots
const NEAR := 2.9  # metres from the line of its back
const LEAP := 0.95  # seconds up or down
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
var from := Vector3.ZERO  # where one leapt from
var to := Vector3.ZERO  # and where one lands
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
var leans := Vector2.ZERO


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
		on = clampf(on + way * dt / LEAP, 0.0, 1.0)
		if on >= 1.0 and way > 0:
			way = 0
		elif on <= 0.0 and way < 0:
			_land(w)
	if words != "":
		sign_.text = words
	shown = move_toward(shown, 1.0 if words != "" else 0.0, dt * 5.0)
	sign_.modulate.a = shown
	if rides():
		w.position = seat.origin if way == 0 else _path()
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
	from_turn = w.turn
	w.rides = self
	w.armed = false
	last = Vector3.INF
	was_yaw = dragon.walk.yaw
	seen_turn = w.turn
	calm = 9.0
	if sit == null:
		sit = Sit.new()
		main.me.figure.skeleton.add_child(sit)
	main.me.outside(true)
	dragon.ridden(true)


func _get_off(w: CharacterBody3D) -> void:
	var t: Transform3D = dragon.walk.skeleton.transform
	leaves = false
	for q: Vector3 in [Vector3(-0.6, 0, 2.3), Vector3(-0.6, 0, -2.3), Vector3(0.6, 0, 3.2), Vector3(0.6, 0, -3.2), Vector3(-5.8, 0, 0)]:
		var p := t * q
		p.y = main.ground_at(p.x, p.z) + 0.06
		if absf(p.y - dragon.walk.place.y) < 1.6 and w.fits(p) and main.depth_at(p.x, p.z) < 1.0:
			to = p
			from = p
			way = -1
			return
	told = 0.0  # no room here


func _path() -> Vector3:  # a leap up to the seat, or down from it
	var s := smoothstep(0.0, 1.0, on)
	return from.lerp(seat.origin, s) + Vector3.UP * (1.1 * sin(PI * on) * (1.0 if way > 0 else 0.6))


func _land(w: CharacterBody3D) -> void:
	w.position = to
	w.step_y = to.y
	let_go()


func let_go() -> void:  # at once
	var w: CharacterBody3D = main.walker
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
	if calm > 1.6 and (absf(dragon.walk.speed) > 0.3 or told < 3.0):
		w.turn = lerp_angle(w.turn, yaw, 1.0 - exp(-dt * 1.6))
		w.tilt = lerpf(w.tilt, -0.27, 1.0 - exp(-dt * 0.8))
	seen_turn = w.turn
	w.tilt = clampf(w.tilt, -1.2, 0.35)
	far = lerpf(far, goes_far, 1.0 - exp(-dt * 7.0))
	var b := Basis.from_euler(Vector3(w.tilt, w.turn, 0))
	var mid := seat.origin + Vector3.UP * 1.7
	var eye: Vector3 = mid + b.z * far * lerpf(1.0, 1.4, dragon.walk.lifted)  # opened, the wings need more room
	# nothing between the eyes and the rider, and never under the land
	var q := PhysicsRayQueryParameters3D.create(mid, eye, 1 | main.ROCK, [dragon.body.get_rid(), w.get_rid()])
	var hit := w.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		eye = mid + b.z * maxf(mid.distance_to(hit.position) - 0.5, 1.5)
	eye.y = maxf(eye.y, main.ground_at(eye.x, eye.z) + 0.6)
	var s := smoothstep(0.0, 1.0, on)
	var own: Vector3 = w.position + Vector3.UP * w.EYE
	w.cam.position = own.lerp(eye, s)
	w.cam.basis = b


func body(figure: Node3D, dt: float) -> void:  # the player's body: me.gd asks
	var sits := smoothstep(0.55, 1.0, on)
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
	figure.move(Vector3.ZERO, sits < 0.4, dt)
	figure.visible = on > 0.12
	# it keeps itself more upright than the back it sits on
	var level := Basis(Vector3.UP, walk.yaw - PI * 0.5)
	var b := level.slerp(seat.basis.orthonormalized() * Basis(Vector3.UP, PI), 0.6)
	var stands := Basis(Vector3.UP, from_turn + PI) if way > 0 else b
	b = stands.slerp(b, smoothstep(0.1, 0.9, on))
	figure.basis = b.scaled(Vector3.ONE * figure.scale.x)
	var hips: Vector3 = figure.joint("Hips")
	var place: Vector3 = main.walker.position if way != 0 else seat.origin
	figure.position = place - figure.basis * hips * (sits if way != 0 else 1.0)
