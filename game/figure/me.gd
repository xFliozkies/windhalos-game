extends Node3D
# The player's own body. One sees it when one looks down: chest, stole, coat, boots. Hat and head only throw their shadow. The hands before the eyes are a pair of its own (hands.gd).
const Figure := preload("figure.gd")
const Hands := preload("hands.gd")
const TALL := 0.93  # the eyes of the figure are higher than those of the player (walker.gd, EYE)
const FACE := Vector3(0, 0.0, 0.085)  # from the joint of the head to the eyes
const BACK := 0.05  # the body stands so far behind the eyes, or the chest would cut into the picture
var walker: CharacterBody3D
var figure: Figure
var hands: Hands
var pose := "away"
var seals := 0.0  # seconds since the hands began, for the poses "seals" and "draw"
var holds := 0  # how many shards their own God Shard is made of
var head := Vector3.ZERO


func _init(w: CharacterBody3D, pattern: Figure) -> void:
	walker = w
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	figure = pattern.copy()
	figure.scale = Vector3.ONE * TALL
	add_child(figure)
	figure.own(load("res://shaders/figure_own.gdshader"))
	hands = Hands.new(pattern, Figure.Gestures.new())
	walker.cam.add_child(hands)


func _ready() -> void:
	figure.arms.as_seen()


func tick(dt: float) -> void:  # after the walker has moved its eyes
	var cam: Camera3D = walker.cam
	var v: Vector3 = walker.velocity
	if walker.is_on_floor():
		v.y = 0.0
	figure.rotation = Vector3(0, walker.turn + PI, 0)
	figure.move(v.rotated(Vector3.UP, -figure.rotation.y), not walker.is_on_floor(), dt)
	# the head stays where the eyes are, and the feet stay on the ground
	var h := figure.joint("Head") + FACE
	h.y = 0.0
	head = h if head == Vector3.ZERO else head.lerp(h, 1.0 - exp(-dt * 9.0))
	var off := figure.basis * (head + Vector3(0, 0, BACK))
	figure.position = Vector3(cam.position.x - off.x, walker.step_y, cam.position.z - off.z)
	hands.gestures.follow(pose, seals, holds)
	hands.gestures.step(dt)
	hands.show_now()
	figure.arms.gestures.follow(pose, seals, holds)
	figure.gesture(cam.global_transform, pose != "away", dt)
	var bare := 1.0 if hands.visible else 0.0
	for i in figure.parts():
		if i.get_meta("kind") in ["coat", "hands", "cuffs"]:
			i.set_instance_shader_parameter("bare", bare)


func palms() -> Array[Vector3]:  # the hollows of both hands, then the fingertips of the right one
	var out: Array[Vector3] = [hands.hollow(-1, walker.cam), hands.hollow(1, walker.cam)]
	for k in 5:
		out.append(hands.tip(k, walker.cam))
	return out


func turn_to_stone(much: float) -> void:
	figure.turn_to_stone(much)
	hands.turn_to_stone(much)


func burn(much: float) -> void:
	figure.burn(much)
	hands.burn(much)


func shine(at: Vector3, power: float, color: Color) -> void:
	figure.shine(at, power, color)
	hands.shine(at, power, color)
