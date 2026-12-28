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
var swing := {}  # the moments of the tool in the hand (craft/held.gd)
var holds := 0  # how many shards their own God Shard is made of
var head := Vector3.ZERO
var sunk := 0.0  # metres the eyes are lower than when one stands: then the body is so far in the ground, one kneels (craft/craft.gd)
var out := false  # one sees oneself from outside (hom/space.gd)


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
	if walker.rides:
		walker.rides.body(figure, dt)
		hands.visible = false
		if figure.arms.climb == null:
			figure.gesture(cam.global_transform, false, dt)
		return
	figure.visible = true
	if walker.is_on_floor():
		v.y = 0.0
	figure.basis = Basis(Vector3.UP, walker.turn + PI).scaled(Vector3.ONE * TALL)
	figure.move(v.rotated(Vector3.UP, -figure.rotation.y), not walker.is_on_floor(), dt)
	# the head stays where the eyes are, and the feet stay on the ground
	var h := figure.joint("Head") + FACE
	h.y = 0.0
	head = h if head == Vector3.ZERO else head.lerp(h, 1.0 - exp(-dt * 9.0))
	var off := figure.basis * (head + Vector3(0, 0, BACK))
	figure.position = Vector3(cam.position.x - off.x, walker.step_y - sunk, cam.position.z - off.z)
	hands.gestures.follow(pose, seals, holds)
	hands.gestures.step(dt)
	hands.show_now()
	hands.visible = hands.visible and not out
	figure.arms.gestures.gives = hands.gestures.gives
	if not swing.is_empty() and pose in ["swing", "away"] and figure.swings(seals if pose == "swing" else 0.0, walker.tilt, swing):
		pass
	else:
		figure.arms.swings(false)
		figure.arms.gestures.follow(pose, seals, holds)
	figure.gesture(cam.global_transform, pose != "away", dt)
	var bare := 1.0 if hands.visible else 0.0
	for i in figure.parts():
		if i.get_meta("kind") in ["coat", "hands", "cuffs"]:
			i.set_instance_shader_parameter("bare", bare)


func outside(on: bool) -> void:  # hat and head are there again, and the hands of the body in place of those before the eyes
	out = on
	hands.visible = hands.visible and not on
	for i in figure.parts():
		match i.get_meta("kind"):
			"tool":
				i.cast_shadow = (
					GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				)
			"hat":
				i.cast_shadow = (
					GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				)
			"wrap":
				i.set_instance_shader_parameter("bare", 0.0 if on else 1.0)
			"coat", "hands", "cuffs":
				i.set_instance_shader_parameter("bare", 0.0 if on else (1.0 if hands.visible else 0.0))


func palms() -> Array[Vector3]:  # the hollows of both hands, then the fingertips of the right one
	var all: Array[Vector3] = [hands.hollow(-1, walker.cam), hands.hollow(1, walker.cam)]
	for k in 5:
		all.append(hands.tip(k, walker.cam))
	return all


func turn_to_stone(much: float) -> void:
	figure.turn_to_stone(much)
	hands.turn_to_stone(much)


func burn(much: float) -> void:
	figure.burn(much)
	hands.burn(much)


func word(much: float) -> void:  # hom on the back of the right hand: 0 only ink, 1 it glows (hom/hom.gd)
	for m in hands.pieces:
		m.set_instance_shader_parameter(&"spoken", much)
	for i in figure.parts():
		if i.get_meta("kind") == "hands":
			i.set_instance_shader_parameter(&"spoken", much)


func shine(at: Vector3, power: float, color: Color) -> void:
	figure.shine(at, power, color)
	hands.shine(at, power, color)
