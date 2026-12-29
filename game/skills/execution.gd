extends RefCounted
# One authoritative timeline per caster. Consumers resolve contacts synchronously during effect.
const Catalog := preload("catalog.gd")
signal changed(token: int, stage: String, at: float)
signal effect(token: int, kind: String, index: int, at: float, from: Vector3, to: Vector3)

var casts := {}
var ready := {}
var hands := 0
var serial := 0
var last_request := 0
var now := 0.0
var validate: Callable  # Host checks availability, resources, space and collision.
var retarget: Callable  # Returns the place of the next warning or null for a missed one.
var renew: Callable  # When the ready skill is cast: [origin, goal] as they are now, or nothing if it cannot go there.
var resolve: Callable  # Host checks target, guard and PvP policy before applying damage.


func remaining(id: int) -> float:
	return maxf(0.0, ready.get(id, 0.0) - now)


func begin(id: int, request: int) -> int:
	var d := Catalog.definition(id)
	if hands or request <= last_request or d.is_empty() or d.category == "passive" or remaining(id) > 0.0:
		return 0
	if not validate.is_valid() or not validate.call(id, null):
		return 0
	last_request = request
	serial += 1
	hands = serial
	casts[serial] = {"skill": d, "stage": "targeting", "hits": {}, "window": "", "index": 0}
	changed.emit(serial, "targeting", now)
	return serial


func confirm(token: int, origin: Vector3, point: Vector3) -> bool:
	if token != hands or not casts.has(token) or casts[token].stage != "targeting":
		return false
	var c: Dictionary = casts[token]
	var d: Dictionary = c.skill
	if not _fits(d, origin, point):
		return false
	c.origin = origin
	c.point = point
	c.start = now
	c.stage = "ritual"
	c.dominion = false
	changed.emit(token, "ritual", now)
	return true


func _fits(d: Dictionary, origin: Vector3, point: Vector3) -> bool:
	if not origin.is_finite() or not point.is_finite() or _far(origin, point) > d.range + 0.001:
		return false
	if d.targeting in ["direction", "charged"] and origin.is_equal_approx(point):
		return false
	return validate.call(d.id, point)


func _spoken(token: int) -> void:  # the ritual is over: the skill lies ready in the hands, for as long as they like
	var c: Dictionary = casts[token]
	c.start += Catalog.rite(c.skill.id)
	c.stage = "ready"
	changed.emit(token, "ready", c.start)


func go(token: int) -> bool:  # and now it begins, at the newest goal. Where it cannot go there it stays ready
	if token != hands or not casts.has(token) or casts[token].stage != "ready":
		return false
	var c: Dictionary = casts[token]
	var d: Dictionary = c.skill
	var line: Array = renew.call(token) if renew.is_valid() else [c.origin, c.point]
	if line.is_empty() or not _fits(d, line[0], line[1]):
		return false
	c.origin = line[0]
	c.point = line[1]
	c.start = now
	c.stage = "casting"
	c.dominion = d.category == "normal" and status("dominion")  # from the warning on, so that it shows what will be hit
	changed.emit(token, "casting", c.start)
	if d.charge_limit == 0.0 and d.cast_time == 0.0:
		_activate(token)
	return true


static func _far(a: Vector3, b: Vector3) -> float:  # over the land: a goal may lie deep below or high above
	return Vector2(a.x - b.x, a.z - b.z).length()


func release(token: int) -> bool:
	if token != hands or not casts.has(token) or casts[token].skill.charge_limit <= 0.0:
		return false
	return casts[token].stage == "casting" and _activate(token)


func _activate(token: int) -> bool:
	if not casts.has(token):
		return false
	var c: Dictionary = casts[token]
	var d: Dictionary = c.skill
	if not validate.call(d.id, c.point):
		cancel(token)
		return false
	c.charge = minf(now - c.start, d.charge_limit)
	c.active = now if d.charge_limit > 0.0 else c.start + d.cast_time
	c.stage = "active"
	c.travel = 0.0
	c.locked = null
	c.arrives = _far(c.origin, c.point) / d.speed if d.id == 9 else 0.0
	c.beats = Catalog.beats(d.id, c.dominion, c.arrives)
	c.cools = d.cooldown
	ready[d.id] = c.active + c.cools
	if d.targeting != "channel":
		hands = 0
	changed.emit(token, "active", c.active)
	_run(token)
	return true


func advance(dt: float) -> void:
	if not is_finite(dt) or dt < 0.0:
		return
	now += dt
	for id: int in ready.keys():
		if ready[id] <= now:
			ready.erase(id)
	for token: int in casts.keys():
		if not casts.has(token):
			continue
		var c: Dictionary = casts[token]
		if c.stage == "ritual" and now >= c.start + Catalog.rite(c.skill.id):
			_spoken(token)
		if c.stage == "casting" and c.skill.charge_limit == 0.0 and now >= c.start + c.skill.cast_time:
			_activate(token)
		elif c.stage == "active":
			_run(token)


func _run(token: int) -> void:
	if not casts.has(token):
		return
	var c: Dictionary = casts[token]
	var d: Dictionary = c.skill
	var age := minf(now - c.active, d.duration)
	while casts.has(token) and c.index < c.beats.size() and c.beats[c.index][0] <= age:
		var beat: Array = c.beats[c.index]
		c.index += 1
		if d.locks.is_empty():
			_emit(token, beat[1], beat[2], beat[0], c.origin, c.point)
			continue
		if beat[1] == "warning":
			c.locked = retarget.call(token, beat[2]) if retarget.is_valid() else null
			if not c.locked is Vector3 or not c.locked.is_finite() or _far(c.origin, c.locked) > d.range:
				c.locked = null
		if c.locked != null:
			_emit(token, beat[1], beat[2], beat[0], c.locked, c.locked)
	if casts.has(token) and c.beats.is_empty():
		var distance := minf(d.range, age * d.speed)
		if distance > c.travel:
			var direction: Vector3 = c.origin.direction_to(c.point)
			var previous: Vector3 = c.origin + direction * c.travel
			c.travel = distance
			_emit(token, "sweep", 0, age, previous, c.origin + direction * distance)
		if distance >= d.range:
			cancel(token, "expired")
	if age >= d.duration:
		cancel(token, "expired")


func _emit(token: int, kind: String, index: int, offset: float, from: Vector3, to: Vector3) -> void:
	var c: Dictionary = casts[token]
	c.window = "" if kind == "warning" else "%s/%d" % [kind, index]
	effect.emit(token, kind, index, c.active + offset, from, to)
	c.window = ""


# Only the host's contact detector calls this. Reserve before callbacks, including blocked hits.
# window: a contact that comes later than its beat, as a stone that has flown
func hit(token: int, target: int, window := "") -> bool:
	if not casts.has(token) or not resolve.is_valid():
		return false
	var c: Dictionary = casts[token]
	if window == "":
		window = c.window
	if window == "" or c.skill.damage <= 0.0:
		return false
	var key := "%s/%d" % [window, target]
	if c.hits.has(key):
		return false
	c.hits[key] = true
	return resolve.call(token, target, c.skill.damage)


func status(name: String) -> bool:
	for c: Dictionary in casts.values():
		if c.stage == "active" and c.skill.targeting == "self" and c.skill.status == name:
			return true
	return false


func cancel(token: int, reason := "cancelled") -> void:
	if not casts.erase(token):
		return
	if hands == token:
		hands = 0
	changed.emit(token, reason, now)


func clear(new_session := true) -> void:
	for token: int in casts.keys():
		cancel(token)
	ready.clear()
	if new_session:
		last_request = 0
