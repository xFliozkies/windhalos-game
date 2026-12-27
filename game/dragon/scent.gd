extends RefCounted
# Whom he lets ride. Somebody who carried the light of a God Shard once set him free; whoever has been near one for some time smells of it, and he remembers.
# The smell comes slowly, stays for the long way back, and is lost in the end. Once he has found it on somebody he knows them.
const REACHES := 35.0  # metres from a God Shard
const COMES := 1.0 / 150.0  # a second: two minutes beside it are enough, also for the way back
const FADES := 1.0 / 9600.0  # and after an hour or so he finds nothing any more
const ENOUGH := 0.5
const TAKES := 4.0  # seconds he needs to smell it
const NEAR := 10.0  # metres
var main: Node3D
var much := 0.0
var friend := false
var holds := -1


func _init(m: Node3D) -> void:
	main = m


func forget() -> void:
	much = 0.0
	friend = false


func tick(dt: float, life: RefCounted, place: Vector3, flies: bool) -> void:
	var w: CharacterBody3D = main.walker
	if w == null or main.ritual == null:
		return
	var heart: Vector3 = main.storm.heart
	var by: bool = main.inside and Vector2(w.position.x - heart.x, w.position.z - heart.z).length() < REACHES
	much = clampf(much + dt * (COMES if by else -FADES), 0.0, 1.0)
	if holds >= 0 and main.ritual.holds > holds:  # its light has gone into them
		much = 1.0
	holds = main.ritual.holds
	if not friend and not main.inside and not flies and much >= ENOUGH and life.knows > TAKES and w.position.distance_to(place) < NEAR:
		friend = true
		life.play("greets")
	life.friend = friend
