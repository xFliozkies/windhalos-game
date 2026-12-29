extends CharacterBody3D
signal stepped(foot: int, speed: float)  # one foot comes down; speed in m/s
signal jumped
signal landed(speed: float)  # how fast one fell
var on_rock := false  # stands on a stone, a rock wall or a root, not on the land
var air := 0.0
# Walking: W A S D, mouse, Shift runs, Space jumps. T lets time run faster. F3 shows the frame rate and the place. Esc: menu.gd
const WALK := 4.2
const RUN := 7.6
const JUMP := 4.6
const EYE := 1.7
var main: Node3D
var cam := Camera3D.new()
var turn := 0.0
var tilt := 0.0
var step_y := 0.0
var bob := 0.0
var swing := 0.0
var note := Label.new()
var rate := Label.new()
var shown := 0.0
var veil := ColorRect.new()
var dim := 0.0  # 1: black, in the dark door under the seal (remembrance/quest.gd)


func setup(m: Node3D, at: Vector3) -> void:
	main = m
	var c := CollisionShape3D.new()
	var k := CapsuleShape3D.new()
	k.radius = 0.32
	k.height = 1.78
	c.shape = k
	c.position.y = 0.89
	add_child(c)
	position = at
	floor_snap_length = 0.45
	floor_max_angle = deg_to_rad(50)
	floor_constant_speed = true
	safe_margin = 0.02
	collision_mask = 1 | main.ROCK | 4  # 4: things (hom/goods.gd)
	platform_floor_layers = 1 | main.ROCK
	cam.top_level = true
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.fov = 70
	cam.near = 0.08
	cam.far = 20000
	add_child(cam)
	cam.current = true
	cam.position = at + Vector3.UP * EYE
	step_y = at.y
	reset_physics_interpolation()
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.visible = false
	layer.add_child(veil)
	for l: Label in [note, rate]:
		l.add_theme_font_override("font", main.menu.font)
		l.add_theme_font_size_override("font_size", 21)
		l.add_theme_color_override("font_color", Color(0.97, 0.95, 0.90, 0.95))
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
		layer.add_child(l)
	note.text = "W A S D  walk      Mouse  look      Shift  run      Space  jump      E  use      F  store, hold: the void      1 2 3 4 R  skills      K  choose them      J  journal      Enter  chat      V  microphone      Tab  players      Esc  menu"
	note.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 42)
	rate.position = Vector2(24, 18)
	rate.visible = false
	note.modulate.a = 0.0
	shown = 99.0


var wants := Vector3.ZERO  # how fast the feet would go if nothing stood in the way
var rooted := false  # during the ritual the feet stand still
var using := false  # the same for what the quest offers (remembrance/quest.gd)
var rides: Object  # dragon/ride.gd, while one sits on the dragon: it says where one is and where the eyes are
var at_hand := false  # something to use with E stands before the player (town/hands.gd): then E does not show their God Shard
var held := true  # nobody walks behind the loading picture or behind the menu


func begin() -> void:
	held = false
	shown = 0.0
	if not main.menu.testing:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(e: InputEvent) -> void:
	if held or main.menu.open:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		turn -= e.relative.x * 0.0021
		tilt = clampf(tilt - e.relative.y * 0.0021, -1.54, 1.54)
	elif e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if e.pressed and rides:
			rides.wheel(-1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		elif e.pressed and main.words:
			main.words.turn(-1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
	elif e is InputEventMouseButton and e.pressed:
		if main.menu.testing or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:  # the click that catches the mouse throws no word
			armed = armed or e.button_index == MOUSE_BUTTON_LEFT and rides == null
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F3:
		rate.visible = not rate.visible


var thrown := 0.0  # seconds in which a blow lifts them off the ground (words/wake.gd)
var armed := false  # the left button went down to throw a word (words/words.gd)


func key(a: Key) -> float:
	if a == KEY_E and main.skills and main.skills.binds():  # the hands perform a skill
		return 0.0
	return raw(a) if rides == null else 0.0


func raw(a: Key) -> float:  # also while riding
	return 1.0 if Input.is_physical_key_pressed(a) and not held and not main.menu.open and not main.menu.typing else 0.0


func _physics_process(dt: float) -> void:
	if rides or main.skills and main.skills.carries(dt):  # under the sand, or in the air below the sun (skills/skills.gd)
		return
	var there: Vector3 = main.through(position)
	if there != position:  # into the other space
		var by: float = main.turned(position, there)
		var dark: bool = main.space_at(there) == 3 or main.space_at(position) == 3
		cam.position += there - position
		position = there
		if dark:  # by the door under the solar seal: the same narrow way on both sides
			step_y = there.y
		elif by == 0.0:
			make_room()
		else:  # through an arch: it is the same stone on both sides, but it looks another way
			turn += by
			velocity = velocity.rotated(Vector3.UP, by)
			step_y = there.y
		reset_physics_interpolation()
	var feels: int = main.felt_at(position)
	if feels != collision_mask:
		collision_mask = feels
	var way := Vector2(key(KEY_D) - key(KEY_A), key(KEY_S) - key(KEY_W)).limit_length(1.0).rotated(-turn)
	if rooted:
		way = Vector2.ZERO
	var under: float = main.ground_at(position.x, position.z)
	var deep: float = minf(main.depth_at(position.x, position.z), 1.5) if position.y < main.pond_at(position.z).level else 0.0
	var fast: float = (
		(RUN if key(KEY_SHIFT) > 0.0 else WALK) * (1.0 - 0.45 * minf(deep, 1.0)) * (main.skills.pace() if main.skills else 1.0)
	)
	var want: Vector2 = way * fast
	var now := Vector2(velocity.x, velocity.z).move_toward(
		want, (28.0 if way != Vector2.ZERO else 34.0) * dt * (0.0 if thrown > 0.0 else (1.0 if is_on_floor() else 0.25))
	)
	velocity.x = now.x
	velocity.z = now.y
	wants = Vector3(want.x, 0, want.y)
	thrown = maxf(thrown - dt, 0.0)
	if thrown > 0.0:
		velocity.y -= 13.0 * dt
	elif is_on_floor():
		if key(KEY_SPACE) > 0.0 and not rooted:
			velocity.y = JUMP
			jumped.emit()
		else:
			velocity.y = -0.5
	else:
		velocity.y -= 13.0 * dt
	var fell := -velocity.y
	var was := is_on_floor()
	var from := position
	var go := Vector3(velocity.x, 0, velocity.z) * dt
	move_and_slide()
	if is_on_floor() and not was and air > 0.12:
		landed.emit(fell)
	climbs = (
		3
		if (
			(was or climbs > 0)
			and is_on_wall()
			and way != Vector2.ZERO
			and (position - from).dot(go.normalized()) < go.length() * 0.5  # sliding back is no way forward
			and climb(go)
		)
		else maxi(climbs - 1, 0)
	)
	air = 0.0 if is_on_floor() else air + dt
	on_rock = is_on_floor() and position.y > under + 0.16
	var f: Dictionary = main.grid(position.z)
	position.x = clampf(position.x, f.x + 40, f.x + f.s * f.nx - 40)
	position.z = clampf(position.z, f.z + 40, f.z + f.s * f.nz - 40)
	over_the_edge(dt)
	# The safety net. Under an overhang the map knows only the land above, so it is no proof to be lower than that:
	# either there is nothing at all below, or one is shut in behind the rock and gets nowhere
	# and whoever fell off the island and drifts in under the rim sinks on into the clouds: over_the_edge() brings them back
	var beside: bool = main.within(position) and position.y < under - 12.0
	if not beside and position.y < under - 2.5 and position.y < main.floor_at(position.x, position.z) - 2.5:
		var gets := Vector2(position.x - from.x, position.z - from.z).length()
		shut_in = shut_in + dt if is_on_floor() and way != Vector2.ZERO and gets < go.length() * 0.2 else 0.0
		if shut_in > 2.0 or not is_on_floor() and nothing_below():
			shut_in = 0.0
			position.y = under + 0.1
			velocity.y = 0


# The change from one space to the other happens in the thickest fog, but the rock beside the way is not the same in both.
# Whoever would come out in the middle of a stone is moved towards the middle of the way, where it is free
func make_room() -> void:
	if not is_inside_tree():
		return
	var middle: float = main.middle_at(position)
	for k in 24:
		var p := Vector3(move_toward(position.x, middle, k * 1.0), position.y, position.z)
		if k:
			p.y = maxf(p.y, main.ground_at(p.x, p.z) + 0.05)
		if fits(p):
			if k:
				position = p
			return


func fits(p: Vector3) -> bool:  # room for a body, and not shut in behind the skin of a rock
	var space := get_world_3d().direct_space_state
	var body := PhysicsShapeQueryParameters3D.new()
	var k := CapsuleShape3D.new()
	k.radius = 0.4
	k.height = 1.7
	body.shape = k
	body.transform = Transform3D(Basis(), p + Vector3.UP * 1.35)
	body.collision_mask = collision_mask & ~1
	body.exclude = [get_rid()]
	if not space.intersect_shape(body, 1).is_empty():
		return false
	return not under_stone(p)


func under_stone(p: Vector3) -> bool:  # rock is above, but it has no underside to be seen: one is in the middle of it. The engine never tells of a face seen from behind
	var space := get_world_3d().direct_space_state
	var rock := collision_mask & ~1
	var up := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.1, p + Vector3.UP * 500.0, rock)
	var down := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 500.0, p + Vector3.UP * 0.3, rock)
	return space.intersect_ray(up).is_empty() and not space.intersect_ray(down).is_empty()


# Whoever falls off the island sinks into the clouds and finds themself where they last stood well
var firm := Vector3.INF
var firm_for := 0.0
var fetched := 0
var mist := 0.0


func over_the_edge(dt: float) -> void:
	if not main.within(position):
		return
	if is_on_floor():
		firm_for += dt
		if firm_for > 0.5:
			firm_for = 0.0
			var good := true
			for i in 6:
				var a := i * TAU / 6.0
				good = good and main.floor_at(position.x + cos(a) * 4.0, position.z + sin(a) * 4.0) > -100.0
			if good:
				firm = position
	elif position.y < -48.0:
		var p := firm if firm != Vector3.INF else Vector3(main.red.fog[0], main.red.low + 0.3, main.red.fog[1] - 6.0)
		position = p + Vector3.UP * 0.1
		velocity = Vector3.ZERO
		fetched += 1
		reset_physics_interpolation()


var shut_in := 0.0


func nothing_below() -> bool:
	var q := PhysicsRayQueryParameters3D.create(position + Vector3.UP * 0.5, position + Vector3.DOWN * 600.0)
	q.exclude = [get_rid()]
	q.hit_back_faces = true
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


var climbs := 0


# something low in the way (a step, a flat stone, the edge of the turf at a rim): over it as legs would, up to 0.42 m, without losing speed
func climb(go: Vector3) -> bool:
	var up := Vector3.UP * 0.42
	var here := global_transform
	var far := go.normalized() * 0.3
	var hit := KinematicCollision3D.new()
	if (
		go.length() < 1e-5
		or test_move(here, up)
		or test_move(here.translated(up), far)
		or not test_move(here.translated(up + far), -up * 1.1, hit)
		or hit.get_normal().y < cos(floor_max_angle)
	):
		return false
	var next := here.translated(up + go)
	position = next.origin + (hit.get_travel() if test_move(next, -up, hit) else -up)
	var dt := get_physics_process_delta_time()
	velocity = Vector3(go.x / dt, 0, go.z / dt)
	return true


func _process(dt: float) -> void:
	var p := get_global_transform_interpolated().origin
	step_y = p.y if absf(p.y - step_y) > 1.0 or not is_on_floor() else lerpf(step_y, p.y, 1.0 - exp(-dt * 22.0))
	var v := Vector2(velocity.x, velocity.z).length() if is_on_floor() else 0.0
	var beat := floori(bob / PI)
	bob += v * dt * (2.6 - 0.17 * v)
	if floori(bob / PI) != beat:
		stepped.emit(beat & 1, v)
	swing = lerpf(swing, clampf(v / RUN, 0, 1), 1.0 - exp(-dt * 7.0))
	var sway := 0.0 if main.menu.wants("calm") else swing
	cam.position = Vector3(p.x, step_y + EYE + sin(bob * 2.0) * 0.026 * sway, p.z) + cam.basis.x * sin(bob) * 0.016 * sway
	cam.rotation = Vector3(tilt, turn, 0)
	if rides:
		rides.see(self, dt)
	if main.words:  # the blow of lightning that a player has called. The body feels it, the mark of a word does not wander far
		var by: Vector3 = main.words.shakes() + (main.skills.shakes() if main.skills else Vector3.ZERO)
		cam.position += cam.basis * by * 0.35
		cam.rotation += Vector3(by.y, by.x, by.z) * 0.10
	if main.life:
		var down: Vector3 = main.life.sinks()
		cam.position.y -= down.x
		cam.rotation += Vector3(down.y, 0, down.z)
	if main.craft:
		main.craft.tick(dt)
	if main.me:
		main.me.tick(dt)
	if main.craft:
		main.craft.held.show_()
	if main.ritual:
		main.ritual.tick(dt)
	if main.words:
		main.words.tick(dt)
	if main.skills:
		main.skills.tick(dt)
	if main.hom:
		main.hom.tick(dt)
	if main.craft:
		main.craft.held.tick(dt)
		main.craft.cut.tick()
	shown += dt
	mist = maxf(smoothstep(-6.0, -40.0, p.y) if main.day and main.within(p) else 0.0, mist - dt * 1.1)
	veil.visible = maxf(mist, dim) > 0.0
	if dim > 0.0:
		veil.color = Color(0.0, 0.0, 0.0, dim)
	elif mist > 0.0:
		var l: float = 0.12 + 0.88 * main.day.light
		veil.color = Color(0.44 * l, 0.45 * l, 0.51 * l, mist)
	note.modulate.a = (
		0.0
		if held or rides or main.menu.open or main.hom and main.hom.open > 0.0
		else clampf(minf(shown - 1.0, 9.0 - shown), 0.0, 1.0) * (1.0 - main.life.own.shows if main.life else 1.0)
	)
	rate.modulate.a = 0.0 if main.menu.open else 1.0
	if rate.visible:
		var w := get_window().size
		rate.text = (
			"%d FPS\n%s\n%d x %d, %s\nPlace %s"
			% [Engine.get_frames_per_second(), main.menu.chip, w.x, w.y, main.menu.level().capitalize(), place()]
		)


func place() -> String:  # where one stands and looks to, written like a view: play.py --pics DIR --views takes it as it is
	var eye: float = cam.position.y - main.ground_at(position.x, position.z)
	return (
		"%d:%d:%.1f:%d:%d"
		% [roundi(position.x), roundi(position.z), eye, roundi(rad_to_deg(wrapf(turn, -PI, PI))), roundi(rad_to_deg(tilt))]
	)
