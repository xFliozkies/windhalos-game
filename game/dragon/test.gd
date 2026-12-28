extends RefCounted


# play.py --pics DIR --dragon round:  four minutes of its life in fast motion, as numbers.
# play.py --pics DIR --dragon side,front:  looks at the walk in fixed steps, as a sheet of pictures, and counts: does a foot slide, is a leg too short?
func run(main: Node3D) -> void:
	if main.args.dragon == "round":
		life(main)
		return
	var s: Array = main.stage()
	var v: SubViewport = s[0]
	var cam: Camera3D = s[1]
	var d: Node3D = main.dragon
	var w: RefCounted = d.walk
	cam.fov = 45
	var dt := 1.0 / 60.0
	var at := Vector3(float(main.args.get("x", "-1")), 0, float(main.args.get("z", "-48")))
	w.put(at, deg_to_rad(float(main.args.get("yaw", "0"))))
	w.wants = float(main.args.get("speed", "0" if main.args.has("flies") or main.args.has("act") else str(w.WALK)))
	w.wants_turn = float(main.args.get("turns", "0"))
	var from := float(main.args.get("from", "3.0"))
	var many := int(main.args.get("many", "12"))
	var gap := float(main.args.get("gap", "0.15"))
	var slid := 0.0
	var early := 0.0
	var i := 0
	var next := from
	var t := 0.0
	var before := {}
	var acts := (main.args.act as String).split("+", false) if main.args.has("act") else PackedStringArray()
	var doing := -1
	while i < many * maxi(acts.size(), 1):
		if main.args.has("flies"):  # leaps at 0.5 s; --flies 0 hovers, 14 flies on; --down 6 comes down after so many seconds
			if t >= 0.5 and t - dt < 0.5:
				w.leap()
			if w.flies():
				w.wants = float(main.args.flies) if t > 2.5 else 0.0
				w.wants_climb = float(main.args.get("climbs", "0"))
				if t > float(main.args.get("down", "1000")):
					w.mode = w.LANDS
					w.wants_climb = -3.0
					w.wants = 1.5
			elif t > 2.0:
				w.wants = 0.0
		if acts and i % many == 0 and i / many != doing:  # --act yawn+lie: things it does of its own (life.gd), one after the other
			doing = i / many
			w.life.play(acts[doing] if acts[doing] in w.life.LONG else "")
			gap = float(main.args.get("gap", str((w.life.LONG.get(acts[doing], 6.0) as float) / many)))
			next = t + gap * 0.6
			w.life.side = 1.0
			w.life.bored = 999.0
		w.life.tick(dt, w)
		w.step(dt)
		t += dt
		for k in 4:
			var l: Dictionary = w.legs[k]
			var toe: Vector3 = w.skeleton.transform * w.at[l.bones[4]]
			if l.air < 0.0 and before.has(k) and not w.flies():
				slid = maxf(slid, Vector2(toe.x - before[k].x, toe.z - before[k].z).length())
			if l.air < 0.0 and not w.flies():
				before[k] = toe
			else:
				before.erase(k)
		if t < from and w.stretched > 0.0:
			early = maxf(early, w.stretched)
			w.stretched = 0.0
		if t < next:
			continue
		next += gap
		if main.args.has("up") and i == 0:
			w.place.y += float(main.args.up)
		for look: String in (main.args.dragon as String).split(","):
			var a: Array = {
				"side": [90, 21, 3.6, 0.5],
				"root": [125, 8, 6.5, 0.2],
				"over": [100, 8, 4.5, -0.3],
				"mug": [70, 2.6, 6.3, -3.3],
				"mugfront": [12, 3.0, 6.0, -3.6],
				"below": [0, 1, -34, 0.0],
				"front2": [0, 38, 5.0, 0.0],
				"air": [90, 34, 4.0, 0.5],
				"airfront": [15, 34, 4.0, 0.0],
				"airback": [170, 30, 8.0, 0.0],
				"airthree": [50, 32, 5.0, 0.0],
				"far": [-90, 13, 3.6, 0.5],
				"front": [12, 16, 3.5, -3],
				"three": [50, 15, 3.0, -1],
				"legs": [90, 8.5, 1.9, 0.3],
				"back": [160, 20, 5, 3],
				"neck": [40, 7, 5.5, -2.5],
				"wing": [130, 9, 7, 0],
				"face": [35, 9, 3.9, -3.5],
				"hip": [100, 6.5, 2.6, 1.6],
				"shoulder": [70, 6, 3.0, -2.0]
			}[look]
			var b := Basis(Vector3.UP, w.yaw)
			var mid: Vector3 = w.skeleton.transform.origin + b * Vector3(a[3], 0, 0)
			var r := deg_to_rad(a[0])
			cam.position = mid + b * Vector3(-cos(r), 0, sin(r)) * a[1] + Vector3.UP * (a[2] + 0.3)
			cam.position.y = maxf(cam.position.y, main.ground_at(cam.position.x, cam.position.z) + 0.5)
			cam.look_at(mid + Vector3.UP * (4.0 if look == "below" else a[2]), b * Vector3.LEFT if look == "below" else Vector3.UP)
			main.moved(cam.position)
			w.looks_at = cam.position if main.args.has("eye") else Vector3.INF
			for q in 3:
				await RenderingServer.frame_post_draw
			var im := v.get_texture().get_image()
			im.save_jpg("%s/%s-%02d.jpg" % [main.args.pics, look, i], 0.9)
		i += 1
	print(
		(
			"dragon: %.1f s, a standing foot moved %.4f m at most in one step of time, a leg was %.3f m too short at most, speed %.2f"
			% [t, slid, w.stretched, w.speed]
		)
	)
	print("dragon: too short before the pictures: %.3f m. The worst: " % early, w.worst)
	main.get_tree().quit()


func life(main: Node3D) -> void:
	var d: Node3D = main.dragon
	var w: RefCounted = d.walk
	var free := INF
	var steep := 0.0
	var stood := 0.0
	var gone := 0.0
	var points := {}
	var began := Time.get_ticks_usec()
	for i in 240 * 60:
		var was: Vector3 = w.place
		d._mind(1.0 / 60.0)
		d._feels(1.0 / 60.0)
		w.step(1.0 / 60.0)
		gone += was.distance_to(w.place)
		stood += 1.0 / 60.0 if w.speed < 0.05 else 0.0
		steep = maxf(steep, absf(w._slope.x))
		points[d.next] = true
		if i % 30 == 0:
			for s: Dictionary in main.things.stones:
				if s.size > 0.45:
					free = minf(free, Vector2(s.x - w.place.x, s.z - w.place.z).length() - s.size)
	var each := (Time.get_ticks_usec() - began) / 14400.0
	print(
		(
			"dragon: in 240 s it walked %.0f m past %d of %d points and stood %.0f s; nearest stone %.1f m from its middle, steepest %.0f degrees, a leg %.3f m too short at most; %.2f ms for each picture"
			% [gone, points.size(), d.ROUND.size(), stood, free, rad_to_deg(steep), w.stretched, each / 1000.0]
		)
	)
	print("dragon: the worst: ", w.worst)
	main.get_tree().quit()


# play.py --tour DIR --ride 1:  a player walks up to the dragon, rides it, bumps it into the tree, gets off
func ride(main: Node3D, press: Callable) -> void:
	var w: CharacterBody3D = main.walker
	var d: Node3D = main.dragon
	var shot := func(n: String) -> void:
		await RenderingServer.frame_post_draw
		main.get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [main.args.tour, n], 0.92)
	var hold := func(keys: Array, s: float) -> void:
		for k: Key in keys:
			press.call(k, true)
		var t := 0.0
		while t < s:
			for k: Key in keys:
				if not Input.is_physical_key_pressed(k):
					press.call(k, true)
			await main.get_tree().process_frame
			t += main.get_process_delta_time()
		for k: Key in keys:
			press.call(k, false)
	var bands := _listens(main, d)
	if main.args.ride == "alone":  # the player only stands 40 m away: does it go its round?
		w.position = Vector3(9.0, main.ground_at(9.0, -10.0) + 0.05, -10.0)
		for i in 4:
			await hold.call([], 5.0)
			print("ride: alone, after %d s at %s, speed %.2f, rests %.1f" % [5 * i + 5, d.walk.place, d.walk.speed, d.rests])
		_wrote(main, d, bands)
		main.get_tree().quit()
		return
	if main.args.ride == "scent":
		await scent(main, hold, shot)
		_wrote(main, d, bands)
		main.get_tree().quit()
		return
	if main.args.ride == "visits":
		await visits(main, hold, shot)
		_wrote(main, d, bands)
		main.get_tree().quit()
		return
	if main.args.ride == "meets":
		await meets(main, hold, shot)
		_wrote(main, d, bands)
		main.get_tree().quit()
		return
	d.rests = 60.0
	await hold.call([], 1.0)
	var p: Vector3 = d.walk.skeleton.transform * Vector3(-0.3, 0, 2.6 * float(main.args.get("side", "1")))
	w.position = Vector3(p.x, main.ground_at(p.x, p.z) + 0.05, p.z)
	var q: Vector3 = d.walk.place - w.position
	w.turn = atan2(-q.x, -q.z)
	w.tilt = 0.25
	await hold.call([], 1.0)
	await shot.call("0-beside")
	print("ride: may get on: %s" % d.ride._may(w))
	if main.args.ride == "film":
		await film(main, hold)
		main.get_tree().quit()
		return
	if main.args.ride == "eyes":
		await eyes(main, hold)
		main.get_tree().quit()
		return
	if main.args.ride == "climb":
		await climb(main, hold, shot)
		_wrote(main, d, bands)
		main.get_tree().quit()
		return
	await hold.call([KEY_E], 0.2)
	await hold.call([], 0.35)
	await shot.call("1-climbs")
	await hold.call([], 4.6)
	await shot.call("2-sits")
	var own: Dictionary = {"side": [1.45, -0.1, 9.0], "front": [2.7, -0.05, 11.0], "near": [0.6, -0.45, 9.0]}
	for n: String in own:
		w.turn = d.walk.yaw + PI * 0.5 + own[n][0]
		w.tilt = own[n][1]
		d.ride.goes_far = own[n][2]
		d.ride.far = own[n][2]
		await hold.call([], 0.3)
		await shot.call("3-" + n)
	if main.args.ride == "sit":  # only how one sits, from near
		for n: int in 6:
			w.turn = d.walk.yaw + PI * 0.5 + [0.0, 0.5, 1.5, 2.2, 3.1, -1.2][n]
			w.tilt = [-0.35, -0.6, -0.35, -0.3, -0.2, -0.9][n]
			d.ride.goes_far = 3.6
			d.ride.far = 3.6
			await hold.call([], 0.2)
			await shot.call("9-%d" % n)
		for n: Vector3 in [Vector3(0.55, 5.5, 0.75), Vector3(0.5, 5.4, -0.8), Vector3(-0.6, 6.2, 0.1)]:
			var from: Vector3 = d.walk.skeleton.transform * n
			d.ride.view = Transform3D(Basis.looking_at(d.walk.skeleton.transform * Vector3(-0.65, 4.35, 0.0) - from), from)
			await hold.call([], 0.2)
			await shot.call("9-near%.1f" % n.z)
		d.ride.view = Transform3D.IDENTITY
		var f: Node3D = main.me.figure
		print(
			(
				"ride: seat %s, hips %s, head %s, scale %s"
				% [d.ride.seat.origin, f.to_global(f.joint("Hips")), f.to_global(f.joint("Head")), f.scale]
			)
		)
		_wrote(main, d, bands)
		main.get_tree().quit()
		return
	if main.args.ride == "fly":
		await fly(main, hold, shot)
		_wrote(main, d, bands)
		main.get_tree().quit()
		return
	d.ride.goes_far = 17.0
	w.turn = d.walk.yaw + PI * 0.5
	w.tilt = -0.27
	var was: Vector3 = d.walk.place
	await hold.call([KEY_W], 4.0)
	await shot.call("4-walks")
	print("ride: walked %.1f m, speed %.2f" % [was.distance_to(d.walk.place), d.walk.speed])
	await hold.call([KEY_W, KEY_A, KEY_SHIFT], 3.0)
	await shot.call("5-turns")
	print("ride: hurries at %.2f, turns %.2f" % [d.walk.speed, d.walk.turning])
	was = d.walk.place
	await hold.call([KEY_S], 4.0)
	print("ride: back %.1f m, speed %.2f" % [was.distance_to(d.walk.place), d.walk.speed])
	# against the lone tree
	var t: Dictionary = main.things.list.tree
	d.walk.put(Vector3(t.x - 13.0, main.ground_at(t.x - 13.0, t.z), t.z), PI)
	w.position = d.ride.seat.origin
	d.ride._seat()
	d.ride.last = Vector3.INF
	await hold.call([KEY_W], 5.0)
	await shot.call("6-tree")
	print(
		(
			"ride: stops %.1f m before the tree, speed %.2f, still rides %s"
			% [Vector2(d.walk.place.x - t.x, d.walk.place.z - t.z).length(), d.walk.speed, d.ride.rides()]
		)
	)
	await hold.call([KEY_E], 0.2)
	await hold.call([], 3.4)
	await shot.call("7-off")
	print(
		(
			"ride: off %s, on the floor %s, %.2f m over the ground, %.1f m from the dragon, body seen from outside %s"
			% [
				w.rides == null,
				w.is_on_floor(),
				w.position.y - main.ground_at(w.position.x, w.position.z),
				w.position.distance_to(d.walk.place),
				main.me.out
			]
		)
	)
	_wrote(main, d, bands)
	main.get_tree().quit()


# up, sit, and down again, seen by somebody who stands beside them (../tools/craft/film.py)
func film(main: Node3D, hold: Callable) -> void:
	var r: CanvasLayer = main.dragon.ride
	var s := float(main.args.get("side", "1"))
	var place: Transform3D = main.dragon.walk.skeleton.transform
	var low: Vector3 = place * Vector3(-2.9, 0.0, 4.4 * s)
	low.y = main.ground_at(low.x, low.z) + main.walker.EYE
	var high: Vector3 = place * Vector3(-0.7, 7.1, 2.0 * s)
	var sees := func(secs: float, until: Callable) -> void:  # goes up and down with the one who climbs
		var t := 0.0
		while t < secs and not until.call():
			var up := smoothstep(0.25, 1.0, r.on)
			var from := low.lerp(high, up)
			r.view = Transform3D(Basis.looking_at(place * Vector3(-0.8, lerpf(1.5, 4.8, up), 0.9 * s * (1.0 - up)) - from), from)
			for l: Node in main.find_children("*", "CanvasLayer", true, false):
				l.visible = false
			await main.get_tree().process_frame
			t += main.get_process_delta_time()
	r.view = Transform3D(Basis.looking_at(place * Vector3(-0.8, 1.5, 0.9 * s) - low), low)
	await hold.call([KEY_E], 0.1)
	var from := Engine.get_frames_drawn()
	await sees.call(20.0, func() -> bool: return r.way <= 0)
	await sees.call(3.0, func() -> bool: return false)
	await hold.call([KEY_E], 0.1)
	await sees.call(20.0, func() -> bool: return r.way < 0)
	await sees.call(20.0, func() -> bool: return r.way >= 0)
	print("FILM dragon %d %d" % [from, Engine.get_frames_drawn() - 1])


# What the own eyes do from the moment one presses E, from several places beside it: how fast they move and turn from one picture to the next (../tools/craft/film.py, dragon_eyes)
func eyes(main: Node3D, hold: Callable) -> void:
	var r: CanvasLayer = main.dragon.ride
	var w: CharacterBody3D = main.walker
	var place: Transform3D = main.dragon.walk.skeleton.transform
	var n := 0
	for q: Array in [
		[-1.6, 2.4, 0.0, 0.0],
		[-0.3, 2.6, 0.0, 0.7],
		[1.7, 2.5, 0.3, 0.1],
		[1.7, 2.5, -0.9, -0.4],
		[-2.6, 2.0, -0.6, 0.3],
		[-0.6, -2.5, 0.5, 0.2]
	]:
		n += 1
		var p: Vector3 = place * Vector3(q[0], 0, q[1])
		w.position = Vector3(p.x, main.ground_at(p.x, p.z) + 0.05, p.z)
		w.velocity = Vector3.ZERO
		var to: Vector3 = main.dragon.walk.place - w.position
		w.turn = atan2(-to.x, -to.z) + q[2]
		w.tilt = q[3]
		main.dragon.rests = 60.0
		await hold.call([], 0.8)
		var from := Engine.get_frames_drawn()
		if not r._may(w):
			print("EYES %d may not get on" % n)
			continue
		var was: Transform3D = w.cam.global_transform
		var v := Vector3.ZERO
		var worst := [0.0, 0.0, 0.0]
		var when := [0.0, 0.0, 0.0]
		var pictures := 0
		var hid := 0
		await hold.call([KEY_E], 0.05)
		was = w.cam.global_transform
		await main.get_tree().process_frame
		v = (w.cam.global_transform.origin - was.origin) / main.get_process_delta_time()
		was = w.cam.global_transform
		while r.way > 0:
			await main.get_tree().process_frame
			var dt: float = main.get_process_delta_time()
			var now: Transform3D = w.cam.global_transform
			var speed := (now.origin - was.origin) / dt
			var much := [
				speed.length(),
				(speed - v).length(),
				rad_to_deg((was.basis.inverse() * now.basis).get_rotation_quaternion().get_angle()) / dt
			]
			for i in 3:
				if pictures > 0 and much[i] > worst[i]:
					worst[i] = much[i]
					when[i] = r.since
			var ray := PhysicsRayQueryParameters3D.create(now.origin, w.position + Vector3.UP * 0.6)
			ray.exclude = [w.get_rid()]
			ray.hit_from_inside = true
			hid += int(not w.get_world_3d().direct_space_state.intersect_ray(ray).is_empty())
			v = speed
			was = now
			pictures += 1
		print(
			(
				"EYES %d walks %.2f s: at most %.1f m/s at %.2f, jumps by %.1f m/s at %.2f, turns %.0f degrees/s at %.2f, something before them in %d of %d"
				% [n, r.walks, worst[0], when[0], worst[1], when[1], worst[2], when[2], hid, pictures]
			)
		)
		print("FILM eyes%d %d %d" % [n, from, Engine.get_frames_drawn()])
		r.let_go()
		await hold.call([], 0.3)


# play.py --tour DIR --ride climb [--side -1]:  the way up and down, stopped at some moments and seen from near; --at 0.2,0.5 other moments, in shares of the way
func climb(main: Node3D, hold: Callable, shot: Callable) -> void:
	var r: CanvasLayer = main.dragon.ride
	var k: RefCounted = main.dragon.walk
	await hold.call([KEY_E], 0.1)
	for at: String in (main.args.get("at", "0,0.2,0.3,0.4,0.5,0.6,0.7,0.78,0.86,1") as String).split(","):
		r.pace = 1.0
		while r.way > 0 and r.on < float(at):
			await main.get_tree().process_frame
		r.pace = 0.0
		await hold.call([], 1.6 if at == "0" else 0.3)
		for n: String in ["front", "side", "back"]:
			var to: Vector3 = k.skeleton.transform * (Vector3(-0.8, 3.4, 0.4) if n == "back" else Vector3(-0.9, 2.1, 0.9 * r.side))
			var from: Vector3 = (
				k.skeleton.transform
				* (
					{"front": Vector3(-4.4, 2.2, 3.2 * r.side), "side": Vector3(-1.2, 2.4, 5.6 * r.side), "back": Vector3(-0.7, 6.9, -1.3)}[n]
					as Vector3
				)
			)
			r.view = Transform3D(Basis.looking_at(to - from), from)
			await hold.call([], 0.12)
			await shot.call("climb-%s-%s" % [at, n])
		r.view = Transform3D.IDENTITY
		await hold.call([], 0.12)
		await shot.call("climb-%s-own" % at)
		if at == "0":
			var all := []
			for i in k.at.size():
				var q: Quaternion = (k.turn[i] as Basis).get_rotation_quaternion()
				all.append([k.at[i].x, k.at[i].y, k.at[i].z, q.x, q.y, q.z, q.w])
			var f := FileAccess.open(main.args.tour + "/pose.json", FileAccess.WRITE)
			f.store_string(JSON.stringify(all))
	r.pace = 1.0
	while r.way > 0:
		await main.get_tree().process_frame
	await hold.call([], 1.0)
	await hold.call([KEY_E], 0.1)
	while r.way >= 0:
		await main.get_tree().process_frame
	for at: String in (main.args.get("down", "0.15,0.3,0.45,0.6,0.72,0.8") as String).split(","):
		r.pace = 1.0
		while r.way < 0 and 1.0 - r.on < float(at):
			await main.get_tree().process_frame
		r.pace = 0.0
		await hold.call([], 0.3)
		for n: String in ["front", "side"]:
			var to: Vector3 = k.skeleton.transform * Vector3(-0.9, 2.1, 0.9 * r.side)
			var from: Vector3 = (
				k.skeleton.transform * ({"front": Vector3(-4.4, 2.2, 3.2 * r.side), "side": Vector3(-1.2, 2.4, 5.6 * r.side)}[n] as Vector3)
			)
			r.view = Transform3D(Basis.looking_at(to - from), from)
			await hold.call([], 0.12)
			await shot.call("down-%s-%s" % [at, n])
		r.view = Transform3D.IDENTITY
		await hold.call([], 0.12)
		await shot.call("down-%s-own" % at)
	r.view = Transform3D.IDENTITY
	r.pace = 1.0
	while r.way < 0:
		await main.get_tree().process_frame
	await hold.call([], 0.5)
	print("ride: down again %s, on the floor %s" % [not r.rides(), main.walker.is_on_floor()])


# what one hears during the test, as sound files beside the pictures: dragon.wav alone, world.wav with everything, and in sounds.txt when each sound began
func _listens(main: Node3D, d: Node3D) -> Array:
	var bands := []
	for n: String in ["Dragon", "World"]:
		var r := AudioEffectRecord.new()
		AudioServer.add_bus_effect(AudioServer.get_bus_index(n), r)
		r.set_recording_active(true)
		bands.append(r)
	var from := Time.get_ticks_msec()
	var was := {}
	var lines := []
	bands.append(lines)
	main.get_tree().process_frame.connect(
		func() -> void:
			for k: String in d.sound.played:
				if d.sound.played[k] != was.get(k, 0):
					was[k] = d.sound.played[k]
					lines.append("%.2f %s" % [(Time.get_ticks_msec() - from) * 0.001, k])
	)
	return bands


func _wrote(main: Node3D, d: Node3D, bands: Array) -> void:
	for i in 2:
		bands[i].set_recording_active(false)
		bands[i].get_recording().save_to_wav("%s/%s.wav" % [main.args.tour, ["dragon", "world"][i]])
	FileAccess.open(main.args.tour + "/sounds.txt", FileAccess.WRITE).store_string("\n".join(bands[2]))
	print("ride: heard ", d.sound.played)


# --ride visits:  is it away at first, does it cross the sky by the clock, does it come, land, carry somebody and go when the developer tool says so?
func visits(main: Node3D, hold: Callable, shot: Callable) -> void:
	var d: Node3D = main.dragon
	var k: RefCounted = d.walk
	var v: RefCounted = d.visits
	var w: CharacterBody3D = main.walker
	var names := ["away", "over", "comes", "here", "goes"]
	var told := func(what: String) -> void:
		print(
			(
				"ride: %s: %s, seen %s, solid %s, %.0f m from the player, %.0f m over the land, speed %.1f, mode %d"
				% [what, names[v.role], d.visible, not d.parts[0][2].disabled, k.place.distance_to(w.position), k.high(), k.speed, k.mode]
			)
		)
	var follow := func(name_: String, from: float, gap: float, many: int) -> void:  # the eyes go with it
		for i in many:
			for j in 6:
				await hold.call([], (from if i == 0 else gap) / 6.0)
				var q: Vector3 = k.place - w.cam.position
				w.turn = atan2(-q.x, -q.z)
				w.tilt = atan2(q.y, Vector2(q.x, q.z).length())
			await main.get_tree().process_frame
			await shot.call("%s%d" % [name_, i])
			told.call("%s%d" % [name_, i])
	main.day.fixed = 60.0  # the clock jumps here, the sun must not
	v.forget()
	told.call("at first")
	for i in 6:
		var c: Dictionary = v.planned(i)
		print("ride: planned: over %s at %.0f s, %.0f m high, circles %d" % [c.middle, c.begins, c.high, c.circles])
	var c0: Dictionary = v.planned(0)
	main.time = c0.begins - v.LONG / v.PACE - 1.0
	await hold.call([], 0.5)
	told.call("a second before its flight")
	await hold.call([], 1.2)
	await follow.call("a-far", 0.2, 0.2, 1)
	main.time = c0.begins - 8.0
	w.position = Vector3(c0.middle.x + 30.0, main.ground_at(c0.middle.x + 30.0, c0.middle.y) + 0.05, c0.middle.y)
	await follow.call("b-over", 5.0, 2.5, 3)
	main.time = c0.begins + (v.LONG + v._ring(c0)) / v.PACE + 0.5
	await hold.call([], 0.3)
	told.call("after its flight")
	await hold.call([], 1.0)
	told.call("and it stays away")
	w.position = Vector3(0, main.ground_at(0, 0) + 0.05, 0)
	w.turn = 0.0
	print("ride: ", main.dev.run("dragon flies over"))
	await follow.call("c-called", 9.0, 3.0, 2)
	v.becomes(v.AWAY)
	w.turn = 0.0
	print("ride: ", main.dev.run("dragon lands"))
	await follow.call("d-lands", 6.0, 3.0, 5)
	for i in 30:
		if v.role != v.HERE:
			await hold.call([], 0.5)
	told.call("landed, %.1f m from the place it chose" % Vector2(k.place.x - v.spot.x, k.place.z - v.spot.z).length())
	await hold.call([], 3.0)
	print("ride: ", main.dev.run("dragon lands"))
	print("ride: ", main.dev.run("dragon goes"))
	await follow.call("e-goes", 4.5, 4.0, 3)
	main.time += v.LONG / v.PACE
	await hold.call([], 0.3)
	told.call("gone")
	# the desert lies in another space: he does not come there
	var there: Vector3 = main.DESERT
	w.position = Vector3(there.x, main.ground_at(there.x, there.z) + 0.05, there.z)
	await hold.call([], 1.0)
	print("ride: in the desert: ", main.dev.run("dragon flies over"))
	print("ride: in the desert: ", main.dev.run("dragon lands"))
	print("ride: %s: space %d, still %s" % ["pass" if main.space == 2 and v.role == v.AWAY else "FAIL", main.space, names[v.role]])


# --ride scent:  he lets no stranger ride, but somebody who has been near a God Shard
func scent(main: Node3D, hold: Callable, shot: Callable) -> void:
	var d: Node3D = main.dragon
	var k: RefCounted = d.walk
	var w: CharacterBody3D = main.walker
	d.rests = 60.0
	d.scent.forget()
	var side: Vector3 = k.skeleton.transform * Vector3(-0.4, 0, 2.6)
	w.position = Vector3(side.x, main.ground_at(side.x, side.z) + 0.05, side.z)
	w.turn = atan2(-(k.place.x - side.x), -(k.place.z - side.z))
	k.life.stop()
	d.scent.much = 0.0
	await hold.call([], 5.0)
	await hold.call([KEY_E], 0.2)
	await hold.call([], 1.0)
	await shot.call("d-stranger")
	print("ride: a stranger rides: %s, he does '%s'" % [d.ride.rides(), k.life.act])
	var was: Vector3 = w.position
	var fake: bool = main.inside
	main.inside = true  # two minutes beside the God Shard, counted at once
	w.position = main.storm.heart + Vector3(20, 0, 0)
	for i in 125:
		d.scent.tick(1.0, k.life, k.place, true)
	main.inside = fake
	w.position = was
	for i in 660:  # and the way back, eleven minutes
		d.scent.tick(1.0, k.life, k.place, true)
	print("ride: smell %.2f after two minutes there and the way back" % d.scent.much)
	d.scent.much = maxf(d.scent.much, d.scent.ENOUGH)
	await hold.call([], 5.0)
	await shot.call("d-friend")
	print("ride: friend %s, he does '%s'" % [d.scent.friend, k.life.act])
	await hold.call([KEY_E], 0.2)
	await hold.call([], 1.2)
	print("ride: rides %s; %s" % [d.ride.rides(), main.dev.run("dragon goes")])
	await hold.call([KEY_E], 0.2)
	await hold.call([], 1.8)
	print("ride: rides %s" % d.ride.rides())


# --ride meets:  how it behaves towards a player: before it, beside it, behind it, a word that strikes near, night
func meets(main: Node3D, hold: Callable, shot: Callable) -> void:
	var d: Node3D = main.dragon
	var k: RefCounted = d.walk
	var w: CharacterBody3D = main.walker
	d.rests = 99.0
	var stand := func(from: Vector3) -> void:  # the player, seen from the dragon, with the eyes on it
		var p: Vector3 = k.place + Basis(Vector3.UP, k.yaw) * from
		w.position = Vector3(p.x, main.ground_at(p.x, p.z) + 0.05, p.z)
		var q: Vector3 = k.place - w.position
		w.turn = atan2(-q.x, -q.z)
		w.tilt = 0.1
	var told := func(what: String) -> void:
		var head: Vector3 = k.skeleton.transform * k.at[k.id.head]
		var aside := rad_to_deg(angle_difference(k.yaw, atan2(w.position.z - k.place.z, -w.position.x + k.place.x)))
		print(
			(
				"ride: %s: does '%s', head %.1f m high and %.1f m from the player, low %.2f, lying %.2f, asleep %s, player %.0f degrees aside"
				% [what, k.life.act, head.y - k.place.y, head.distance_to(w.position), k.life.v.low, k.life.v.lying, k.life.asleep, aside]
			)
		)
	stand.call(Vector3(-22, 0, 3))
	await hold.call([], 1.2)
	await shot.call("a-far")
	told.call("far")
	k.life.bored = 99.0
	stand.call(Vector3(-9.5, 0, 0.6))
	for i in 3:
		await hold.call([], 1.6)
		await shot.call("b-near%d" % i)
	told.call("before it")
	stand.call(Vector3(9.0, 0, 5.0))
	k.life.bored = 99.0
	for i in 3:
		await hold.call([], 3.0)
		await shot.call("c-behind%d" % i)
		told.call("behind it, after %d s" % (3 * i + 3))
	var hit: Vector3 = k.place + Basis(Vector3.UP, k.yaw) * Vector3(-8, 0, -9)
	stand.call(Vector3(-13, 0, 5))
	k.life._calm = 0.0
	main.words.struck.emit(hit, 2.0, 0.0, 0.0, 1.0, 0, 0, 0.0)
	await hold.call([], 0.45)
	await shot.call("d-word0")
	told.call("a word strikes")
	await hold.call([], 0.9)
	await shot.call("d-word1")
	stand.call(Vector3(-17, 0, 3))
	await hold.call([], 2.0)
	for act: String in ["roar", "yawn"]:  # these two are rare: here one hears them for certain
		k.life.play(act)
		await hold.call([], 2.0)
		await shot.call("d-" + act)
		await hold.call([], 3.0)
	main.dev.run("hour 22")
	stand.call(Vector3(-15, 0, 9))
	k.life.bored = 0.5
	await hold.call([], 4.0)
	await shot.call("e-night0")
	await hold.call([], 9.0)
	await shot.call("e-night1")
	told.call("night, light %.2f" % main.day.light)
	stand.call(Vector3(-5.8, 0, 3.4))
	await hold.call([], 2.0)
	await shot.call("e-night2")
	told.call("beside the sleeper")
	main.dev.run("hour 10")
	stand.call(Vector3(-0.3, 0, 2.6))
	await hold.call([KEY_E], 0.2)
	await hold.call([], 0.4)
	await shot.call("f-gets-on")
	told.call("getting on")
	await hold.call([], 1.8)
	await hold.call([KEY_W], 2.5)
	await shot.call("g-rides")
	told.call("rides, speed %.2f" % k.speed)


func fly(main: Node3D, hold: Callable, shot: Callable) -> void:
	var d: Node3D = main.dragon
	var k: RefCounted = d.walk
	var told := func(what: String) -> void:
		print(
			(
				"ride: %s: mode %d, speed %.1f, climb %.1f, %.1f m high, at %.0f, %.0f, rides %s"
				% [what, k.mode, k.speed, k.climb, k.high(), k.place.x, k.place.z, d.ride.rides()]
			)
		)
	var moved := func(x: float, z: float, up: float, yaw: float) -> void:  # there at once, in the air
		k.place = Vector3(x, main.ground_at(x, z) + up, z)
		k.yaw = yaw
		k.turning = 0.0
		k._tail.fill(Vector2(yaw, 0.0))
		d.ride.last = Vector3.INF
	if main.args.has("high"):  # over the red land and its range: rock in the way, and what one sees from up there
		await hold.call([KEY_SPACE], 1.5)
		for n: int in 4:  # the last one: low through the town
			moved.call(
				[1900.0, 2060.0, 960.0, 262.0][n],
				[-150.0, -170.0, -470.0, -125.0][n],
				90.0 if n < 3 else 5.0,
				[PI * 1.5, PI * 1.5, PI, PI][n]
			)
			main.walker.turn = k.yaw + PI * 0.5
			main.walker.tilt = -0.25
			var least := INF
			for i in 3:
				await hold.call([KEY_W, KEY_SHIFT], 2.0)
				least = minf(least, k.high())
				if i in [0, 2]:
					await shot.call("n%d-%d" % [n, i])
				told.call("high %d, lowest %.0f" % [n, least])
		return
	main.walker.turn = k.yaw + PI * 0.5
	main.walker.tilt = -0.2
	d.ride.goes_far = 17.0
	await hold.call([KEY_SPACE], 0.3)
	await hold.call([], 0.45)
	await shot.call("a-crouch")
	await hold.call([], 0.7)
	await shot.call("b-leaps")
	await hold.call([KEY_SPACE], 1.5)
	await shot.call("c-up")
	told.call("after the leap")
	await hold.call([KEY_W], 2.5)
	await shot.call("d-ahead")
	told.call("ahead")
	await hold.call([KEY_W, KEY_SHIFT, KEY_A], 2.5)
	await shot.call("e-turns")
	told.call("quick, turns")
	await hold.call([KEY_W, KEY_SHIFT], 2.0)
	await shot.call("f-quick")
	var t: Dictionary = main.things.list.tree
	moved.call(t.x - 45.0, t.z, 3.0, PI)
	var near := INF
	for i in 12:
		await hold.call([KEY_W, KEY_SHIFT], 0.33)
		near = minf(near, k.place.distance_to(Vector3(t.x, main.ground_at(t.x, t.z) + 4.0, t.z)))
		if i == 5:
			await shot.call("g-tree")
	told.call("past the tree, nearest %.1f m" % near)
	var f: Dictionary = main.place.fine
	moved.call(f.x + 230.0, -300.0, 40.0, 0.0)
	await hold.call([KEY_W, KEY_SHIFT], 6.0)
	told.call("map edge (%.0f)" % f.x)
	await shot.call("h-edge")
	var c := Vector2(main.red.fog[0] + main.OUT.x - main.IN.x, main.red.fog[1] + main.OUT.z - main.IN.z)
	moved.call(c.x, c.y + 260.0, 60.0, PI * 1.5)
	await hold.call([KEY_W, KEY_SHIFT], 5.0)
	told.call("the crack at %.0f, %.0f" % [c.x, c.y])
	await shot.call("i-crack")
	var o: Dictionary = main.place.pond
	print("ride: pond ", o.keys())
	moved.call(-1.0, -48.0, 14.0, 0.0)
	k.speed = 0.0
	await hold.call([KEY_C], 2.2)
	await shot.call("j-lands")
	told.call("coming down")
	await hold.call([KEY_C], 1.6)
	await shot.call("k-touches")
	await hold.call([], 1.6)
	told.call("landed")
	await shot.call("l-stands")
	await hold.call([KEY_SPACE], 0.3)
	await hold.call([], 2.5)
	told.call("up again")
	await hold.call([KEY_E], 0.2)
	for i in 24:  # however slow the computer is
		if d.ride.rides():
			await hold.call([], 0.5)
	told.call("E: landed and off")
	await shot.call("m-off")
