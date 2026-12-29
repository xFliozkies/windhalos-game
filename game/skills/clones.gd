extends Node3D
# The figures of a Sandstorm: bodies like that of whoever has called it, with the same name over them, that run about in it. Where to, and when one falls apart, the host says (judge.gd, CLONE); between two of its words each runs straight on, so every computer shows them at the same place.
const Catalog := preload("catalog.gd")
const RISES := 0.35  # seconds in which one stands up out of the sand
const SPARE := 8  # bodies that wait for the next storm
var show_: Node3D
var main: Node3D
var all := {}  # Vector3i(whose, token, index): {f: the body, from, to, t, stands, up}
var spare := []


func _init(s: Node3D) -> void:
	show_ = s
	main = s.main
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func warm() -> void:  # behind the loading picture: a body is much work to put together
	for i in Catalog.CLONES.many:
		var f: Dictionary = main.friends.body(0)
		f.node.visible = false
		spare.append(f)


func hears(v: Array, late: float) -> void:  # [CLONE, whose, token, index, whether it stands, from, to, seconds]
	var k := Vector3i(v[1], v[2], v[3])
	if not show_.live.has(Vector2i(v[1], v[2])):
		return
	if not all.has(k):
		if not v[4]:
			return
		all[k] = {"f": spare.pop_back() if spare else main.friends.body(0), "stands": false, "up": 0.0}
		all[k].f.label.text = main.net.players[v[1]].name if main.net.players.has(v[1]) else main.menu.player_name()
	var q: Dictionary = all[k]
	q.from = v[5]
	q.to = v[6]
	q.t = v[7] + late
	if q.stands and not v[4]:
		_crumbles(q)
	elif not q.stands and v[4]:
		q.up = 0.0
		show_._dust(q.from + Vector3.UP * 0.4, 4, 0.4, 1.1, 1.2)
	q.stands = v[4]


func _crumbles(q: Dictionary) -> void:
	var at: Vector3 = q.f.node.position
	if q.f.node.visible:
		for i in 4:
			show_._dust(at + Vector3.UP * (0.25 + 0.45 * i), 2, 0.25, 0.8, -0.5, "grains", 0.8)
		show_._dust(at + Vector3.UP * 0.8, 5, 0.35, 1.2, 0.2)
		show_._say("breaks", at + Vector3.UP, -8.0, 1.5)
	q.f.node.visible = false


func ends(who: int, token: int) -> void:  # the storm is over
	for k: Vector3i in all.keys():
		if k.x == who and k.y == token:
			if all[k].stands:
				_crumbles(all[k])
			_gives(k)


func _gives(k: Vector3i) -> void:
	var f: Dictionary = all[k].f
	all.erase(k)
	f.node.visible = false
	if spare.size() < SPARE:
		spare.append(f)
	else:
		f.node.queue_free()


func forget() -> void:
	for k: Vector3i in all.keys():
		_gives(k)


func stand() -> Array:  # where one sees them, for whoever aims at them with a word (words/words.gd)
	return (
		all
		. values()
		. filter(func(q: Dictionary) -> bool: return q.stands and q.f.node.visible)
		. map(func(q: Dictionary) -> Vector3: return q.f.node.position)
	)


func tick(dt: float) -> void:
	for k: Vector3i in all:
		var q: Dictionary = all[k]
		q.t += dt
		q.up = minf(q.up + dt / RISES, 1.0)
		var n: Node3D = q.f.node
		var way: Vector3 = (q.to - q.from) * Vector3(1, 0, 1)
		var far := way.length()
		var gone := minf(q.t * Catalog.CLONES.speed, far)
		var p: Vector3 = q.from.lerp(q.to, gone / far) if far > 0.01 else q.from
		n.visible = q.stands and show_.near(p)
		if not n.visible:
			continue
		p = show_.skills.floor_(p + Vector3.UP * 0.5)
		n.position = Vector3(p.x, p.y if absf(p.y - n.position.y) > 1.5 else lerpf(n.position.y, p.y, 1.0 - exp(-dt * 18.0)), p.z)
		var runs := way.normalized() * Catalog.CLONES.speed if far > 0.01 and gone < far else Vector3.ZERO
		if runs != Vector3.ZERO:
			var goal := atan2(-runs.x, -runs.z)
			n.rotation.y = lerp_angle(n.rotation.y, goal, 1.0 - exp(-dt * 12.0)) if q.up == 1.0 else goal
		n.scale = Vector3(1.0, maxf(smoothstep(0.0, 1.0, q.up), 0.05), 1.0)
		q.f.figure.move(Vector3(0, 0, runs.length()), false, dt)
		q.f.flags = main.voice.flags() if k.x == main.net.me else main.friends.flags_of(k.x)
		main.friends.tag(q.f, main.walker.cam.global_position, q.up == 1.0)
