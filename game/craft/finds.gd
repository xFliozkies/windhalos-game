extends Node3D
# Stones that lie about and can be picked up: cobbles to make an axe head from and round ones to strike with, along the path from the start and at the pond (materials/CRAFTING.md). They are things like all others (hom/goods.gd): F takes them.
# Where they lie comes from a fixed seed, so for everybody alike. Only those near the player exist. What was taken stays away for some days.
const Goods := preload("../hom/goods.gd")
const HERE := 90.0  # metres: from there on they are too small to be seen coming
const GONE := 100.0
const DAYS := 2.0  # until another one lies there
const OFTEN := 0.25  # seconds between two looks
var main: Node3D
var spots: Array[Spot] = []
var since := 0.0
var last := "cobble"


class Spot:
	var kind := ""
	var at := Vector3.ZERO  # on the land
	var turn := 0.0
	var good: Goods.Good
	var out := false  # its stone is in the world, at least it was put there
	var gone := -1.0  # the day it was taken; below 0: it is there


func _init(m: Node3D) -> void:
	main = m
	name = "Finds"


func _ready() -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = 4127
	for way: Array in [main.place.path, main.place.way]:
		_along(luck, way)
	var p: Dictionary = main.place.pond
	var many := 34
	for i in many:  # where the shore is: from the middle of the pond outward until the land comes out of the water
		var a := (i + luck.randf_range(-0.35, 0.35)) * TAU / many
		var out := Vector2(cos(a) * p.rx, sin(a) * p.rz)
		var far := 0.6
		while far < 1.4 and main.depth_at(p.x + out.x * far, p.z + out.y * far) > 0.0:
			far += 0.01
		var at := Vector2(p.x, p.z) + out * far + out.normalized() * luck.randf_range(0.3, 1.6)
		if far < 1.4:
			_spot(luck, at)


func _along(luck: RandomNumberGenerator, way: Array) -> void:
	var next := 6.0  # metres along the path to the next one
	for i in range(1, way.size()):
		var a := Vector2(way[i - 1][0], way[i - 1][1])
		var b := Vector2(way[i][0], way[i][1])
		var long := a.distance_to(b)
		while next < long:
			var side := (b - a).normalized().orthogonal() * (1.0 if luck.randf() < 0.5 else -1.0)
			_spot(luck, a.lerp(b, next / long) + side * luck.randf_range(0.75, 1.5))
			next += luck.randf_range(8.0, 19.0)
		next -= long


func _spot(luck: RandomNumberGenerator, p: Vector2) -> void:
	if main.share_at(p.x, p.y) > 0.02:  # gray stones belong to the highland, not to the red land
		return
	var s := Spot.new()
	s.kind = "hammer_stone" if last == "cobble" else "cobble"  # in turn: nobody shall look long for the one that is missing
	last = s.kind
	s.at = Vector3(p.x, main.ground_at(p.x, p.y), p.y)
	s.turn = luck.randf() * TAU
	spots.append(s)


func has(i: int) -> bool:
	return i >= 0 and i < spots.size()


func good(i: int) -> Goods.Good:
	return spots[i].good if has(i) and is_instance_valid(spots[i].good) else null


func lose(i: int) -> void:  # its stone belongs to the world, or to somebody
	if has(i):
		spots[i].good = null
		spots[i].out = false
		spots[i].gone = main.day.days(main.time)


func taken(i: int, how: int) -> void:  # by a friend. how: 0 it lies there no longer, 1 one sees it go (hom.gd)
	var g := good(i)
	lose(i)
	if g and how == 0:
		main.hom.goods.drop(g)


func clear() -> void:  # a new beginning: all are there again. The things themselves are cleared by the void
	for s in spots:
		s.good = null
		s.out = false
		s.gone = -1.0
	since = 0.0
	for s in spots:
		if s.at.distance_to(main.walker.position) < HERE:
			_lay(s)


func _physics_process(dt: float) -> void:
	since += dt
	if since < OFTEN or main.walker == null or main.walker.held:
		return
	since = 0.0
	var me: Vector3 = main.walker.position
	var laid := false
	for s in spots:
		var far := s.at.distance_squared_to(me)
		if s.out:
			if not is_instance_valid(s.good) or s.good.is_queued_for_deletion():  # somebody took it
				s.out = false
				s.good = null
				s.gone = main.day.days(main.time)
			elif far > GONE * GONE and s.good.global_position.distance_squared_to(me) > GONE * GONE:
				s.out = false
				main.hom.goods.drop(s.good)
				s.good = null
		elif far < HERE * HERE and not laid:
			if s.gone < 0.0:
				_lay(s)
				laid = true  # one at a time: nobody shall feel it
		elif s.gone >= 0.0 and main.day.days(main.time) - s.gone > DAYS and main.hom.share.may_grow(s.at, GONE):
			s.gone = -1.0
			main.hom.share.grown("finds", spots.find(s))


func mine(g: Node3D) -> bool:
	return spots.any(func(s: Spot) -> bool: return s.good == g)


func _lay(s: Spot) -> void:
	var up: Vector3 = main.hom._slope(s.at, 0.10)
	var b := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, s.turn) * Basis(Vector3.BACK, PI * 0.5)
	var deep := 0.25 if s.kind == "cobble" else 0.18  # a little of it is in the ground: it has lain there for long
	var at := s.at + up * (-float(Goods.list[s.kind].low[0]) - deep * Goods.size(s.kind).x)
	s.good = main.hom.goods.put(s.kind, Transform3D(b, at), true)
	s.good.find = spots.find(s)
	s.good.freeze = true
	s.good.laid = true
	s.out = true
