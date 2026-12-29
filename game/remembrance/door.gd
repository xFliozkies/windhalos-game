extends Node3D
# The door of two hands: a gatehouse of old sandstone over the head of the stair, and in it two leaves of stone that turn on pivots. Each leaf carries one sliding puzzle:
# left the village, 3 x 3, right the shard, 4 x 4. The right one is dead stone until the left is whole. When both are, dust falls and the leaves turn inwards, where nobody can stand.
# desert.gd has one and hands it on what it hears: jobs()   follow(snap)   answer(action, code)   tick(dt)   swing(k)   look_from(eye, share)
# Nothing here decides anything: a push is a wish for the host (state.gd, "slide"), and a stone glides when the run says that it lies elsewhere.
# STANDING AT A LEAF. E takes the view to it: the one camera of the walker is led there after the walker has set it, picture for picture, so there is nothing to give back but the hand.
# The mouse chooses a stone on its face, arrows and A D W S push one that way, Z takes the own last push back, R lays all as they were in the beginning. E, Esc and going away end it.
# Everything counts from the middle of the stair (desert.gd, seat()): x to the east, y over the sand, z towards whoever comes. The walls are cut on a thread, always with the same dice.
const Slides := preload("res://remembrance/slides.gd")
const Threads := preload("res://remembrance/threads.gd")
const SIDES := {3: "Village", 4: "Shard"}  # how many stones lie side by side, and what they show
const KEYS := {3: "picture", 4: "inscription"}
const FACE := 3.90  # z of the front of the leaves
const THICK := 0.16
const HIGH := 2.575  # of a leaf
const FOOT := 0.125  # and its lower edge: a finger over the threshold
const PIVOT := 1.30  # x of the two pivots
const TURNS := 1.535  # radians: then the leaves stand along the walls
const MIDDLE := Vector2(0.645, 1.42)  # of a picture on its leaf, from pivot and lower edge
const SINKS := 0.05  # so deep the frame of a picture lies in the leaf
const INNER := 1.42  # the walls beside the stair
const OUTER := 2.12
const FRONT := 4.24
const BACK := -1.22
const LEANS := 0.04  # the outer walls lean inwards, as Egypt built them
const LINTEL := 2.64
const TOP := 3.16  # of the wall under the cornice
const STEP := 2.15  # z: north of it the house is lower
const LOW := 2.15  # and so high
const CEILING := 1.80  # there
const THRESHOLD := 0.11
const FROM := Vector3(0, -0.075, 1.24)  # the eye before the middle of a picture; it looks straight at the wall
const GLIDE := 0.7  # seconds until the view is there
const PUSH := 0.26  # until a stone is one place further
const LIFT := 0.011  # so far the stone under the pointer comes out
const JOINS := 1.5  # until the joints of a finished picture have closed
const STAYS := 1.1  # and so long one still looks at it
const LAMPS := [Vector3(-1.78, 0.36, 4.86), Vector3(1.78, 0.36, 4.86), Vector3(-0.78, -1.80, -0.49), Vector3(0.78, -1.80, -0.49)]
const WAYS := {
	KEY_LEFT: Vector2i.LEFT,
	KEY_A: Vector2i.LEFT,
	KEY_RIGHT: Vector2i.RIGHT,
	KEY_D: Vector2i.RIGHT,
	KEY_UP: Vector2i.UP,
	KEY_W: Vector2i.UP,
	KEY_DOWN: Vector2i.DOWN,
	KEY_S: Vector2i.DOWN
}
const DUST := """shader_type spatial;  // dust that falls out of joints. Where a flake is follows from "age" alone
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/place.gdshaderinc"
instance uniform float age = 0.0;  // seconds
instance uniform vec3 wide = vec3(1.0);  // how wide it comes down, how far, how large a flake is
varying float thick;
varying vec2 own;
float hash(float n) {
	return fract(sin(n * 91.17 + 4.1) * 43758.5453);
}
void vertex() {
	float k = float(INSTANCE_ID), late = hash(k + 0.2) * 0.7 * wide.y, t = max(age - late, 0.0), life = 0.7 + 1.5 * wide.y;
	float s = clamp(t / life, 0.0, 1.0);
	vec3 a = vec3((hash(k) - 0.5) * wide.x, 0.0, 0.03 + 0.10 * hash(k + 0.4) * wide.y);
	a.y -= wide.y * (1.0 - exp(-t * 1.5)) * (0.55 + 0.45 * hash(k + 0.6));
	a.z += 0.22 * s * wide.y * hash(k + 0.8);
	vec3 world = (MODEL_MATRIX * vec4(a, 1.0)).xyz;
	thick = age > late ? smoothstep(0.0, 0.12, s) * (1.0 - smoothstep(0.3, 1.0, s)) : 0.0;
	own = vec2(hash(k + 0.1), hash(k + 0.9));
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz + VERTEX * wide.z * (0.35 + 1.3 * s) * (0.6 + 0.8 * own.x);
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float n = texture(noise, UV * 0.31 + own).r * 0.65 + texture(noise, UV * 0.9 + own.yx).g * 0.35;
	ALPHA = clamp((1.0 - smoothstep(0.1, 1.0, length(q))) * smoothstep(0.25, 0.75, n) * thick * 0.42, 0.0, 1.0);
	ALBEDO = vec3(0.86, 0.50, 0.24) * day_tint.rgb * 0.85;
}
"""
var part: Node3D  # desert.gd
var quest: Node3D
var main: Node3D
var walls: Node3D
var hewn: ShaderMaterial
var smooth: ShaderMaterial
var coats: Array[ShaderMaterial] = []  # everything of ours that the small fires light
var fires := PackedVector4Array()
var leaves := {}  # 3, 4: {node, board, tiles, over, paint, cells, goes, whole, alive}
var heap: MeshInstance3D  # the sand before the closed door
var falls: MultiMeshInstance3D  # dust along the lintel
var puff: MultiMeshInstance3D  # and under one stone
var falling := -1.0
var puffing := -1.0
var turned := -1.0  # how far the leaves are open, 0 to 1
var snap := {}
var side := 0  # the leaf one stands at; 0: none
var eye := Transform3D()  # where the view is led to, and how far it is on its way
var share := 0.0
var scene := false  # desert.gd leads the view
var pointed := -1  # the place under the pointer
var history: Array[int] = []  # what takes the own pushes back, the last at the end
var asked := {}  # the push the host has not answered yet: what the board will be, and whether it takes one back
var leaving := -1.0  # seconds until the view goes back from a finished picture
var told := false  # the keys have been shown
var cut := {}
var task := -1
var shadows := true


func _init(p: Node3D) -> void:
	part = p
	quest = p.quest
	main = p.main
	name = "door"
	position = p.at_


func jobs() -> Array[Callable]:
	task = WorkerThreadPool.add_task(func() -> void: cut = Mason.new().build())
	return [stands, leaf.bind(3), leaf.bind(4), paint, dusts, solid] as Array[Callable]


func _exit_tree() -> void:
	if task >= 0:
		Threads.finish(task)
		task = -1


# ---- what stands there
func stands() -> void:
	if not WorkerThreadPool.is_task_completed(task):
		part.jobs.push_front(stands)
		OS.delay_usec(50)
		return
	WorkerThreadPool.wait_for_task_completion(task)
	task = -1
	hewn = painted(null, 3.0)
	smooth = painted(null, 3.0)
	smooth.set_shader_parameter("dressed", 1.0)
	walls = shown(cut.walls, hewn, self)
	var sand := painted(null, 1.0)
	shown(cut.drift, sand, self)
	heap = shown(cut.heap, sand, self)
	# what the small fires do not shine through; from outside, for its walls lean and are rough
	var at: Vector3 = main.DESERT + position
	var box_: Array[Vector4] = [
		Vector4(at.x - OUTER + 0.17, at.y - 3.0, at.z + BACK + 0.15, 1.0), Vector4(at.x + OUTER - 0.17, at.y + TOP, at.z + FRONT - 0.2, 1.0)
	]
	for m: ShaderMaterial in coats + [main.dune.mats.get("ground"), main.dune.mats.get("ground_open"), main.dune.mats.get("ground_trail")]:
		if m:
			m.set_shader_parameter("house", box_)


func shown(m: Mesh, with: Material, on: Node3D) -> MeshInstance3D:
	var e := MeshInstance3D.new()
	e.mesh = m
	e.material_override = with
	on.add_child(e)
	return e


func painted(picture: Texture2D, how: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/remembrance_door.gdshader")
	m.set_shader_parameter("part", how)
	if main.dune.mats.has("building"):  # not without a picture
		for n: String in ["dune_base", "dune_relief", "stone_base", "stone_relief", "sand_warm", "sand_pale"]:  # the desert's own
			m.set_shader_parameter(n, main.dune.mats.building.get_shader_parameter(n))
	coats.append(m)
	if picture:
		m.set_shader_parameter("picture", picture)
	return m


func sign_of(n: int) -> float:  # which way a leaf reaches from its pivot
	return 1.0 if n == 3 else -1.0


func leaf(n: int) -> void:
	var s := sign_of(n)
	var node := Node3D.new()
	node.name = "Leaf_" + SIDES[n]
	node.position = Vector3(-s * PIVOT, FOOT, FACE - THICK * 0.5)
	add_child(node)
	shown(cut[n], smooth, node).name = "Stone"
	for y: float in [0.0, HIGH - 0.17]:  # shoes of bronze on the pivots
		var shoe := CylinderMesh.new()
		shoe.top_radius = 0.086
		shoe.bottom_radius = 0.086
		shoe.height = 0.17
		shoe.radial_segments = 14
		shoe.rings = 0
		shown(shoe, quest.kit.mats.desert.Oxide, node).position = Vector3(0, y + 0.085, 0)
	var board: Node3D = quest.kit.make("Door_Tiles_" + SIDES[n])
	board.name = "Board"
	board.position = Vector3(s * MIDDLE.x, MIDDLE.y, THICK * 0.5 - SINKS)
	node.add_child(board)
	leaves[n] = {
		"node": node, "board": board, "tiles": {}, "goes": {}, "cells": Slides.initial(n), "whole": -1.0, "alive": 1.0, "sinks": -1.0
	}


func paint() -> void:
	for n: int in leaves:
		var l: Dictionary = leaves[n]
		var m := painted(quest.kit.painting(SIDES[n]), 0.0)
		l.paint = m
		for e: MeshInstance3D in l.board.get_children():
			var made: PackedStringArray = e.mesh.get_meta("made")
			if e.name.begins_with("Tile_"):
				l.tiles[int(e.name.trim_prefix("Tile_"))] = e
				e.set_surface_override_material(made.find(SIDES[n]), m)
				e.set_surface_override_material(made.find("Limestone"), quest.kit.mats.desert.Sandstone)
			else:  # it has lain in the wind for longer than gold keeps its shine
				e.set_surface_override_material(made.find("Jet"), quest.kit.mats.desert.Sandstone)
				e.set_surface_override_material(made.find("Gold"), quest.kit.mats.desert.Oxide)
				e.set_surface_override_material(made.find("Blue"), quest.kit.mats.desert.Sandstone)
		var q := QuadMesh.new()
		q.size = Vector2.ONE * 0.998
		l.over = shown(q, painted(quest.kit.painting(SIDES[n]), 2.0), l.board)
		l.over.position.z = 0.0742
		l.over.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		l.over.visible = false
		var bed := QuadMesh.new()
		bed.size = Vector2.ONE * 1.05
		l.bed = shown(bed, painted(null, 4.0), l.board)
		l.bed.position.z = 0.0385
		l.bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lay(n, true)


func dusts() -> void:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = DUST
	for many: int in [70, 9]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = QuadMesh.new()
		mm.instance_count = many
		for i in many:
			mm.set_instance_transform(i, Transform3D())
		var e := MultiMeshInstance3D.new()
		e.multimesh = mm
		e.material_override = m
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		e.custom_aabb = AABB(Vector3(-2, -3, -1), Vector3(4, 4, 3))
		e.visible = false
		add_child(e)
		if many == 70:
			falls = e
			e.position = Vector3(0, LINTEL + 0.05, FACE + 0.03)
			e.set_instance_shader_parameter("wide", Vector3(2.5, 2.4, 0.42))
		else:
			puff = e
			e.set_instance_shader_parameter("wide", Vector3(0.26, 0.16, 0.055))


func solid() -> void:  # what one bumps into: plain boxes a little inside of what one sees
	var house := StaticBody3D.new()
	house.collision_layer = main.ROCK
	for s: float in [-1.0, 1.0]:
		box(house, Vector3(s * 1.27, -0.4, FACE + 0.03), Vector3(s * (OUTER - 0.04), TOP, FRONT - 0.03))
		box(house, Vector3(s * INNER, -0.4, BACK), Vector3(s * (OUTER - 0.04), LOW, FACE + 0.03))
		box(house, Vector3(s * INNER, LOW, STEP), Vector3(s * (OUTER - 0.04), TOP, FACE + 0.03))
	box(house, Vector3(-INNER, 0.0, BACK), Vector3(INNER, LOW, -0.52))
	box(house, Vector3(-INNER, CEILING, BACK), Vector3(INNER, LOW, STEP + 0.05))
	box(house, Vector3(-INNER, CEILING, STEP - 0.05), Vector3(INNER, TOP, STEP + 0.15))
	box(house, Vector3(-2.0, 2.78, STEP), Vector3(2.0, 3.5, FRONT - 0.15))
	box(house, Vector3(-1.27, LINTEL, FACE + 0.03), Vector3(1.27, TOP, FRONT - 0.14))
	box(house, Vector3(-1.24, -0.2, 3.05), Vector3(1.24, THRESHOLD, 5.02))
	box(house, FALLEN[0] - FALLEN[1] * 0.45, FALLEN[0] + FALLEN[1] * 0.45)
	add_child(house)
	for n: int in leaves:
		var s := sign_of(n)
		var body := StaticBody3D.new()
		body.collision_layer = main.ROCK
		box(body, Vector3(0, 0, -THICK * 0.5), Vector3(s * (PIVOT - 0.005), HIGH, THICK * 0.5))
		var frame := Vector3(s * MIDDLE.x, MIDDLE.y, THICK * 0.5)
		box(body, frame - Vector3(0.58, 0.58, 0.02), frame + Vector3(0.58, 0.58, 0.02))
		leaves[n].node.add_child(body)
	for q: Vector3 in LAMPS.slice(0, 2):
		part.put("Pierced_Lantern", part.at_ + Vector3(q.x, -0.02, q.z), 20.0 + q.x * 9.0)
	var middle: Vector3 = part.at_
	main.dune.village.lamps.append(  # small fires light what is near them, as in a village (dune.gd, lamps())
		{
			"middle": [middle.x, middle.y, middle.z],
			"at": LAMPS.map(func(q: Vector3) -> Array: return [middle.x + q.x, middle.y + q.y, middle.z + q.z])
		}
	)
	main.dune.near_ = -1
	follow(snap)


func box(body: StaticBody3D, a: Vector3, b: Vector3) -> void:
	var s := BoxShape3D.new()
	s.size = (b - a).abs()
	var c := CollisionShape3D.new()
	c.shape = s
	c.position = (a + b) * 0.5
	body.add_child(c)


func inside(p: Vector3) -> bool:  # in the house or in its doorway. p: in the world
	var q: Vector3 = p - main.DESERT - position
	return absf(q.x) < INNER + 0.1 and q.z > BACK and q.z < FRONT and q.y > -3.0 and q.y < TOP


# ---- the leaves
func swing(k: float) -> void:  # 0: shut, 1: along the walls
	if k == turned or leaves.size() < 2:
		return
	turned = k
	for n: int in leaves:
		leaves[n].node.rotation.y = sign_of(n) * TURNS * k
	if heap:  # the sand before it runs off to both sides and in
		heap.visible = k < 0.6
		heap.scale.y = 1.0 - smoothstep(0.0, 0.6, k)


func dust() -> void:
	falling = 0.0


func follow(s: Dictionary) -> void:
	snap = s
	if leaves.size() < 2 or not leaves[4].has("over"):
		return
	for n: int in leaves:
		var l: Dictionary = leaves[n]
		var text: String = s.get(KEYS[n], "")
		var next: Array = Slides.solved(n) if s.get("seal_open", false) else Slides.initial(n) if text == "" else Slides.unpack(text, n)
		if next.is_empty() or next == l.cells and l.whole != -1.0:
			continue
		var before: Array = l.cells
		var first: bool = l.whole == -1.0 or quest.warming or not near(12.0)
		l.cells = next
		if side == n and not asked.is_empty() and asked.cells == next:
			pass  # the own push; answer() keeps what takes it back
		elif side == n:
			history.clear()
		if first or quest.calm():
			lay(n, true)
		else:
			moves(n, before)
		var now := next == Slides.solved(n)
		if first:
			l.whole = 1.0 if now else -0.5
			joined(n)
		elif now:
			l.whole = 0.0
			quest.play("right", null, false)
			if side == n:
				leaving = JOINS + STAYS
		else:
			l.whole = -0.5
			joined(n)
	wake(0.0)
	if side and leaving < 0.0 and s.get("stage", "idle") != "seal":  # the journey has ended, or is another
		quest.let_go()


func is_whole(n: int) -> bool:
	return leaves.has(n) and leaves[n].cells == Slides.solved(n)


func place(n: int, i: int) -> Vector3:  # where a stone lies on its board
	return Vector3((i % n + 0.5) / n - 0.5, 0.5 - (i / n + 0.5) / n, 0.055)


func lay(n: int, all: bool) -> void:  # every stone where it belongs
	var l: Dictionary = leaves[n]
	for t: int in l.tiles:
		if all or not l.goes.has(t):
			l.tiles[t].position = place(n, l.cells.find(t))
	if all:
		l.goes.clear()
		l.sinks = -1.0
		gap(n, l.cells.find(0), l.cells.find(0))


func gap(n: int, a: int, b: int) -> void:  # the bed is open there, or while a stone glides from one to the other between the two
	if leaves[n].has("bed"):
		var middle := (place(n, a) + place(n, b)) * 0.5
		var far := (place(n, a) - place(n, b)).abs() * 0.5 + Vector3.ONE * 0.5 / n
		leaves[n].bed.material_override.set_shader_parameter("gap", Vector4(middle.x, middle.y, far.x, far.y) / 1.05)


func moves(n: int, before: Array) -> void:
	var l: Dictionary = leaves[n]
	var gone: Array = l.tiles.keys().filter(func(t: int) -> bool: return before.find(t) != l.cells.find(t))
	if gone.size() > 1:  # laid anew: they sink into their bed and come out elsewhere, for no stone goes through another
		l.goes.clear()
		l.sinks = 0.0
		quest.play("sand", part.quest.place("leaf_" + SIDES[n].to_lower()), false)
		return
	gap(n, before.find(0), l.cells.find(0))
	for t: int in gone:
		l.goes[t] = {"from": l.tiles[t].position, "to": place(n, l.cells.find(t)), "t": 0.0}
		puff.reparent(l.board, false)
		puff.position = place(n, l.cells.find(t)) - Vector3(0, 0.46 / n, 0)
		puffing = 0.0
	quest.play("slide", quest.place("leaf_" + SIDES[n].to_lower()) + Vector3.UP * 1.5, false)


func joined(n: int) -> void:  # shows how far the joints have closed
	var l: Dictionary = leaves[n]
	var k := clampf(l.whole, 0.0, 1.0)
	l.over.visible = k > 0.0
	l.over.material_override.set_shader_parameter("whole", smoothstep(0.0, 1.0, k))
	for t: int in l.tiles:
		l.tiles[t].visible = k < 1.0


func wake(dt: float) -> void:  # the right leaf is stone until the left is whole
	var l: Dictionary = leaves[4]
	var to := 1.0 if is_whole(3) else 0.0
	var now: float = to if dt == 0.0 and (quest.warming or not near(12.0)) or quest.calm() else move_toward(l.alive, to, dt / 2.4)
	if now != l.alive or dt == 0.0:
		l.alive = now
		l.paint.set_shader_parameter("alive", now)


func done() -> bool:  # have the joints of both closed, and does nobody look at one any more?
	return side == 0 and share == 0.0 and leaves.size() == 2 and leaves.values().all(func(l: Dictionary) -> bool: return l.whole >= 1.0)


func near(far: float) -> bool:
	return main.walker.position.distance_to(main.DESERT + position + Vector3(0, 0, FACE)) < far


# ---- one stands before it
func offers() -> Array:  # for the offers of desert.gd
	var out := []
	for n: int in SIDES:
		var at := Vector3(sign_of(n) * (MIDDLE.x - PIVOT), FOOT + MIDDLE.y, FACE + 0.05)
		var open_ := func() -> bool: return not is_whole(n) and not snap.get("seal_open", false)
		out.append({"at": main.DESERT + position + at, "text": "DO_STONES", "reach": 3.4, "use": step_up.bind(n), "when": open_})
	return out


func step_up(n: int) -> void:
	if snap.get("stage", "idle") != "seal":
		quest.say("SAY_DOOR_SLEEPS" if snap.get("id", "") != "" else "SAY_NO_RUN")
		return
	if n == 4 and not is_whole(3):
		quest.say("SAY_DEAD_STONE")
		return
	var words := func() -> String: return tr("DO_STEP_BACK") if told else "%s        %s" % [tr("DO_STEP_BACK"), tr("KEYS_STONES")]
	quest.hold(main.walker.position, 1.2, words, func(_way: Vector2, _dt: float) -> void: pass, stepped_back)
	side = n
	pointed = -1
	history.clear()
	asked = {}
	leaving = -1.0
	var at: Vector3 = main.DESERT + position + Vector3(sign_of(n) * (MIDDLE.x - PIVOT), FOOT + MIDDLE.y, FACE) + FROM
	eye = Transform3D(Basis(), at)
	if not main.menu.testing:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func stepped_back() -> void:  # whatever ended it: E, Esc, a page, the way of others, the end of the world
	if side == 0:
		return
	told = true
	side = 0
	pointed = -1
	history.clear()
	asked = {}
	leaving = -1.0
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	if not main.menu.testing and not main.menu.open and not main.walker.held:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(e: InputEvent) -> void:  # before the walker, who would catch the mouse, and the menu, that would open
	if side == 0 or main.menu.open or main.menu.typing:
		return
	if e is InputEventMouseMotion:
		pointed = under(e.position)
	elif e is InputEventMouseButton:
		get_viewport().set_input_as_handled()
		if e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			pointed = under(e.position)
			push(pointed)
	elif e is InputEventKey and e.pressed:
		var key: int = e.physical_keycode if e.physical_keycode else e.keycode
		if key in WAYS:
			var from: Vector2i = spot(leaves[side].cells.find(0)) - WAYS[key]
			if not e.echo and Rect2i(0, 0, side, side).has_point(from):
				push(from.y * side + from.x)
		elif key == KEY_Z:
			if not e.echo and not history.is_empty():
				push(history.back(), true)
		elif key == KEY_R:
			if not e.echo:
				anew()
		elif key == KEY_ESCAPE:
			quest.let_go()
		else:
			return
		get_viewport().set_input_as_handled()


func spot(i: int) -> Vector2i:
	return Vector2i(i % side, i / side)


func under(at: Vector2) -> int:  # the place on the board behind this point of the picture, or -1
	var cam: Camera3D = main.walker.cam
	var into: Transform3D = leaves[side].board.global_transform.affine_inverse()
	var a: Vector3 = into * cam.project_ray_origin(at)
	var way: Vector3 = into.basis * cam.project_ray_normal(at)
	if way.z > -0.01:
		return -1
	var p := a + way * ((0.073 - a.z) / way.z)
	var c := Vector2i((Vector2(p.x + 0.5, 0.5 - p.y) * side).floor())
	return c.y * side + c.x if Rect2i(0, 0, side, side).has_point(c) else -1


func may(i: int) -> bool:
	return i >= 0 and leaves[side].whole < 0.0 and Slides.adjacent(side, leaves[side].cells.find(0), i)


func push(i: int, takes_back := false) -> void:  # one at a time: the next waits until the host has spoken
	if not asked.is_empty() or not may(i):
		return
	var cells: Array = leaves[side].cells.duplicate()
	asked = {"cells": cells, "back": takes_back, "undo": cells.find(0), "since": 0.0}
	Slides.shift(cells, side, i)
	quest.do("slide", {"side": side, "before": snap.get(KEYS[side], ""), "index": i})


func anew() -> void:
	if asked.is_empty() and leaves[side].whole < 0.0:
		quest.do("slide", {"side": side, "before": snap.get(KEYS[side], ""), "index": -1, "reset": true})


func answer(action: String, code: String) -> void:
	if action != "slide" or asked.is_empty():
		return
	if code != "ok":  # somebody else was faster: what they did is not ours to take back
		history.clear()
	elif asked.back:
		history.pop_back()
	else:
		history.append(asked.undo)
	asked = {}


# ---- each frame
func look_from(at: Transform3D, much: float) -> void:  # for the scene of desert.gd
	scene = true
	eye = at
	share = much


func tick(dt: float) -> void:
	if leaves.size() < 2 or not leaves[4].has("over"):
		return
	if side:
		if not asked.is_empty():
			asked.since += dt
			if asked.since > 3.0:  # the line was cut in between
				asked = {}
				history.clear()
		if leaving >= 0.0:
			leaving -= dt
			if leaving < 0.0:
				quest.let_go()
		elif not main.menu.testing and not main.menu.open and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not scene:
		var to := 1.0 if side else 0.0
		share = to if quest.calm() else move_toward(share, to, dt / GLIDE)
	if share > 0.0:
		var cam: Camera3D = main.walker.cam
		cam.global_transform = cam.global_transform.interpolate_with(eye, smoothstep(0.0, 1.0, share))
		if main.me:  # one looks past oneself
			main.me.figure.visible = false
			main.me.hands.visible = false
	scene = false
	if fires != main.dune.fires:
		fires = main.dune.fires
		for m in coats:
			m.set_shader_parameter("lamps", fires)
	if not near(40.0):
		return
	stones(dt)
	if falling >= 0.0:
		falling = fallen(falls, falling + dt, 4.6)
	if puffing >= 0.0:
		puffing = fallen(puff, puffing + dt, 1.6)


func fallen(e: MultiMeshInstance3D, t: float, long: float) -> float:
	e.visible = t < long and not quest.calm()
	e.set_instance_shader_parameter("age", t)
	return t if t < long else -1.0


func stones(dt: float) -> void:
	var close := near(7.0)
	if close != shadows:  # from afar nobody sees the shade in a joint
		shadows = close
		for l: Dictionary in leaves.values():
			for e: MeshInstance3D in l.tiles.values():
				e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if close else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for n: int in leaves:
		var l: Dictionary = leaves[n]
		if l.sinks >= 0.0:
			var was: float = l.sinks
			l.sinks += dt / 0.8
			for t: int in l.tiles:
				if was < 0.5 and l.sinks >= 0.5:
					l.tiles[t].position = place(n, l.cells.find(t))
				l.tiles[t].position.z = 0.055 - 0.045 * sin(PI * minf(l.sinks, 1.0))
			if l.sinks >= 1.0:
				lay(n, true)
		for t: int in l.goes.keys():
			var g: Dictionary = l.goes[t]
			g.t += dt / PUSH
			l.tiles[t].position = g.from.lerp(g.to, smoothstep(0.0, 1.0, g.t))
			if g.t >= 1.0:
				l.goes.erase(t)
				gap(n, l.cells.find(0), l.cells.find(0))
		if l.whole >= 0.0 and l.whole < 1.0 and l.goes.is_empty():
			l.whole = 1.0 if quest.calm() else minf(l.whole + dt / JOINS, 1.0)
			joined(n)
	if leaves[4].alive != (1.0 if is_whole(3) else 0.0):
		wake(dt)
	if side:
		lifts(dt)


func lifts(dt: float) -> void:  # the stone under the pointer, if it can be pushed
	var l: Dictionary = leaves[side]
	var on: int = l.cells[pointed] if may(pointed) and leaving < 0.0 else 0
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if on else Input.CURSOR_ARROW)
	if l.sinks >= 0.0:
		return
	for t: int in l.tiles:
		if not l.goes.has(t):
			l.tiles[t].position.z = move_toward(l.tiles[t].position.z, 0.055 + (LIFT if t == on else 0.0), dt * 0.12)


func warm(on: bool) -> void:  # everything that is hidden most of the time, once
	if leaves.size() < 2:
		return
	for l: Dictionary in leaves.values():
		l.over.visible = on
		for e: MeshInstance3D in l.tiles.values():
			e.visible = true
	falls.visible = on
	puff.visible = on
	falls.set_instance_shader_parameter("age", 1.0)
	if not on:
		for n: int in leaves:
			leaves[n].whole = -1.0


const FALLEN := [Vector3(2.95, 0.12, 5.35), Vector3(0.62, 0.42, 0.46)]  # a piece of the cornice that lies in the sand: middle, size


# ---- the walls. COLOR says what dune_building.gdshader has to know: what it is made of (0.5: sandstone), its tone, how far inside, how much sky
class Mason:
	extends RefCounted
	var r := RandomNumberGenerator.new()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var tone := Color(0.5, 0.5, 0.0, 1.0)
	var leaning := true

	func build() -> Dictionary:
		r.seed = 866
		front()
		sides()
		roofs()
		cornice()
		sun()
		var out := {"walls": done()}
		leaning = false
		for k: int in [3, 4]:
			slab(1.0 if k == 3 else -1.0)
			out[k] = done()
		out.drift = drift(false)
		out.heap = drift(true)
		return out

	func done() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		v = PackedVector3Array()
		n = PackedVector3Array()
		c = PackedColorArray()
		return m

	func lean(p: Vector3) -> Vector3:
		if not leaning:
			return p
		if absf(p.x) > 1.75:
			p.x -= signf(p.x) * p.y * LEANS
		if p.z > 4.05:
			p.z -= p.y * LEANS
		elif p.z < -0.9:
			p.z += p.y * LEANS
		return p

	func face(p: Array, out: Vector3) -> void:  # seen from where "out" points to
		var across: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
		if across.length() < 1e-9:
			return
		var m := across.normalized()
		if m.dot(out) > 0.0:  # the engine wants them the way of the clock
			p.reverse()
		else:
			m = -m
		for i in range(1, p.size() - 1):
			for q: Vector3 in [p[0], p[i], p[i + 1]]:
				v.append(q)
				n.append(m)
				c.append(tone)

	func block(a: Vector3, b: Vector3, worn := 0.018, rough := 0.012, on := Transform3D()) -> void:  # with broken edges, and none quite like another
		var lo := a.min(b)
		var hi := a.max(b)
		var d := minf(worn * r.randf_range(0.6, 1.5), (hi - lo)[(hi - lo).min_axis_index()] * 0.3)
		tone.g = clampf(0.5 + r.randf_range(-0.20, 0.20), 0.0, 1.0)
		var at := {}
		for i in 8:
			var s := Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
			var corner := Vector3(hi.x if i & 1 else lo.x, hi.y if i & 2 else lo.y, hi.z if i & 4 else lo.z)
			corner -= s * Vector3(r.randf(), r.randf(), r.randf()) * rough
			for k in 3:
				var q := corner - s * d
				q[k] += s[k] * d
				at[i * 3 + k] = on * lean(q)
		var middle := on * lean((lo + hi) * 0.5)
		for k in 3:  # six faces, each between the four corners on its side
			var u := (k + 1) % 3
			var w := (k + 2) % 3
			for s: int in [0, 1]:
				var p := []
				for q: Array in [[0, 0], [1, 0], [1, 1], [0, 1]]:
					p.append(at[((s << k) | (q[0] << u) | (q[1] << w)) * 3 + k])
				face(p, (p[0] + p[2]) * 0.5 - middle)
			for q: Array in [[0, 0], [1, 0], [0, 1], [1, 1]]:  # and four edges that run along k
				var i: int = (q[0] << u) | (q[1] << w)
				var j: int = i | (1 << k)
				var p := [at[i * 3 + u], at[i * 3 + w], at[j * 3 + w], at[j * 3 + u]]
				face(p, (p[0] + p[2]) * 0.5 - middle)
		for i in 8:
			var p := [at[i * 3], at[i * 3 + 1], at[i * 3 + 2]]
			face(p, p[0] - middle)

	func core(a: Vector3, b: Vector3) -> void:  # behind the joints it is dark, never open
		var was := tone
		tone = Color(0.5, 0.0, 0.6, 0.12)
		var q := AABB(a.min(b), (b - a).abs())
		for k in 3:
			for s: float in [-1.0, 1.0]:
				var o := Vector3.ZERO
				o[k] = s
				var u := Vector3.ZERO
				u[(k + 1) % 3] = q.size[(k + 1) % 3] * 0.5
				var w := Vector3.ZERO
				w[(k + 2) % 3] = q.size[(k + 2) % 3] * 0.5
				var m := q.get_center() + o * q.size * 0.5
				face([m - u - w, m + u - w, m + u + w, m - u + w].map(lean), o)
		tone = was

	func course(from: float, to: float, high: float, put: Callable, long := 0.86) -> void:  # one row of stones between two points of a line
		var at := from
		while at < to - 0.01:
			var next := at + long * r.randf_range(0.75, 1.25)
			if to - next < long * 0.45:
				next = to
			put.call(at + 0.003, next - 0.003, high)
			at = next

	func front() -> void:  # the two posts and the lintel
		for s: float in [-1.0, 1.0]:
			core(Vector3(s * 1.30, -0.4, FACE + 0.05), Vector3(s * (OUTER - 0.05), TOP, FRONT - 0.06))
			var y := -0.40
			var k := 0
			while y < TOP - 0.01:
				var up := minf(y + [0.52, 0.44, 0.48][k % 3], TOP)
				if TOP - up < 0.2:
					up = TOP
				var mid := 1.27 + (0.34 if (k + int(s)) % 2 else 0.52)
				for q: Array in [[1.27, mid], [mid, OUTER]]:
					block(
						Vector3(s * (q[0] + 0.002), y + 0.003, FACE + 0.03),
						Vector3(s * (q[1] - 0.002), up - 0.003, FRONT + r.randf_range(-0.02, 0.012)),
						0.02
					)
				y = up
				k += 1
		core(Vector3(-1.6, LINTEL + 0.04, FACE + 0.05), Vector3(1.6, TOP, FRONT - 0.16))
		for q: Array in [[-1.25, -0.42, 5.02], [-0.415, 0.52, 4.94], [0.525, 1.25, 5.0]]:  # the threshold: many feet have worn it
			block(Vector3(q[0], -0.2, 3.04), Vector3(q[1], THRESHOLD + r.randf_range(-0.004, 0.004), q[2]), 0.014, 0.02)
		block(Vector3(-1.5, LINTEL, FACE + 0.03), Vector3(1.5, TOP - 0.02, FRONT + 0.03), 0.026, 0.02)

	func sides() -> void:
		for s: float in [-1.0, 1.0]:
			core(Vector3(s * (INNER + 0.05), -0.4, BACK + 0.06), Vector3(s * (OUTER - 0.06), LOW - 0.05, FACE + 0.05))
			core(Vector3(s * (INNER + 0.05), LOW - 0.1, STEP + 0.05), Vector3(s * (OUTER - 0.06), TOP, FACE + 0.05))
			for y in range(0, 7):
				var a := -0.40 + y * 0.51
				var b := minf(a + 0.51, TOP) if y < 6 else TOP
				var from := BACK if b < LOW + 0.1 else STEP
				b = LOW if b > LOW - 0.1 and from == BACK else b
				a = LOW if from == STEP and a < LOW else a
				var out_ := func(p: float, q: float, _h: float) -> void:
					block(Vector3(s * (OUTER - 0.24), a + 0.003, p), Vector3(s * (OUTER + r.randf_range(-0.022, 0.012)), b - 0.003, q))
				course(from, FACE + 0.03, 0.0, out_, 0.92)
				tone.b = 1.0
				tone.a = 0.28
				if b > 0.15:
					var in_ := func(p: float, q: float, _h: float) -> void:
						block(
							Vector3(s * (INNER + 0.12), maxf(a, -0.02) + 0.003, p),
							Vector3(s * (INNER + r.randf_range(-0.006, 0.01)), b - 0.003, q),
							0.014,
							0.004
						)
					course(-0.52 if from == BACK else STEP, FACE + 0.03, 0.0, in_, 0.78)
				tone.b = 0.0
				tone.a = 1.0
		core(Vector3(-INNER - 0.1, -0.02, BACK + 0.06), Vector3(INNER + 0.1, LOW - 0.05, -0.60))
		for y in 5:  # the back
			var a := -0.02 + y * 0.434
			course(
				-OUTER + 0.2,
				OUTER - 0.2,
				0.0,
				func(p: float, q: float, _h: float) -> void:
					block(
						Vector3(
							p, a - (0.38 if y == 0 and absf(p + q) > 3.2 else 0.16 if y == 0 else 0.0), BACK + r.randf_range(-0.012, 0.02)
						),
						Vector3(q, a + 0.43, BACK + 0.24)
					),
				0.95
			)
			tone.b = 1.0
			tone.a = 0.2
			if a < CEILING:
				course(
					-INNER,
					INNER,
					0.0,
					func(p: float, q: float, _h: float) -> void: block(Vector3(p, a, -0.62), Vector3(q, a + 0.43, -0.52), 0.014, 0.004)
				)
			tone.b = 0.0
			tone.a = 1.0

	func roofs() -> void:
		# great slabs from wall to wall: seen from below when one goes down, from above from the crest
		tone.a = 0.5
		course(
			BACK - 0.03,
			STEP + 0.02,
			0.0,
			func(p: float, q: float, _h: float) -> void:
				block(Vector3(-OUTER - 0.05, CEILING, p), Vector3(OUTER + 0.05, LOW + r.randf_range(0.0, 0.03), q), 0.03, 0.02),
			0.8
		)
		tone.b = 0.7
		tone.a = 0.22
		block(Vector3(-INNER - 0.1, CEILING + 0.003, STEP), Vector3(INNER + 0.1, 2.82, STEP + 0.14))
		course(
			STEP + 0.02,
			FACE + 0.05,
			0.0,
			func(p: float, q: float, _h: float) -> void: block(Vector3(-OUTER + 0.25, 2.78, p), Vector3(OUTER - 0.25, 3.05, q), 0.03, 0.01),
			0.8
		)
		tone.b = 0.0
		tone.a = 1.0
		block(Vector3(-OUTER + 0.2, LOW, STEP - 0.01), Vector3(0.12, TOP, STEP + 0.2))
		block(Vector3(0.126, LOW, STEP - 0.02), Vector3(OUTER - 0.2, TOP, STEP + 0.2))
		block(Vector3(-1.98, 3.05, STEP + 0.05), Vector3(1.98, 3.50, FRONT - 0.14), 0.03, 0.02)

	func cornice() -> void:  # a round staff and over it the hollow throat of an Egyptian roof, in pieces. The eastern corner has come down
		var line := []  # how far out, how high
		for i in 7:
			var t := PI * i / 6.0
			line.append(Vector2(0.052 * sin(t), TOP + 0.052 - 0.052 * cos(t)))
		for i in 7:
			var t := PI * 0.5 * i / 6.0
			line.append(Vector2(0.012 + 0.21 * (1.0 - cos(t)), TOP + 0.11 + 0.27 * sin(t)))
		line.append(Vector2(0.222, TOP + 0.47))
		line.append(Vector2(-0.16, TOP + 0.47))
		line.append(Vector2(-0.16, TOP + 0.30))
		var x := OUTER - TOP * LEANS
		var z := FRONT - TOP * LEANS
		var was := leaning
		leaning = false
		var runs := [
			[Vector3(-x, 0, z), Vector3(x, 0, z), Vector3.BACK, 5],
			[Vector3(-x, 0, STEP), Vector3(-x, 0, z), Vector3.LEFT, 2],
			[Vector3(x, 0, STEP), Vector3(x, 0, z), Vector3.RIGHT, 2]
		]
		for run: Array in runs:
			var along: Vector3 = (run[1] - run[0]).normalized()
			var long: float = (run[1] - run[0]).length()
			for k: int in run[3]:
				if run[2] == Vector3.BACK and k == 4 or run[2] == Vector3.RIGHT and k == 1:
					continue
				tone.g = 0.5 + r.randf_range(-0.16, 0.16)
				var shift := r.randf_range(-0.008, 0.008)
				var ends := [long * k / run[3] + 0.004, long * (k + 1) / run[3] - 0.004]
				var rows := []
				for q: Vector2 in line:
					var pair := []
					for e in 2:
						var at: float = ends[e]
						if e == 0 and k == 0 and run[2] == Vector3.BACK:
							at = -q.x  # mitred with the run round the corner
						elif e == 1 and k == run[3] - 1 and run[2] != Vector3.BACK:
							at = long + q.x
						pair.append(run[0] + along * at + run[2] * (q.x + shift) + Vector3.UP * (q.y + shift))
					rows.append(pair)
				for i in rows.size() - 1:
					var out: Vector3 = run[2] if i < line.size() - 3 else Vector3.UP if i == line.size() - 3 else -run[2]
					face(
						[rows[i][0], rows[i][1], rows[i + 1][1], rows[i + 1][0]],
						out + (Vector3.DOWN * 0.9 if i > 6 and i < 12 else Vector3.ZERO)
					)
				for e in 2:
					for i in range(1, rows.size() - 1):
						face([rows[0][e], rows[i][e], rows[i + 1][e]], along * (-1.0 if e == 0 else 1.0))
		tone.a = 0.5
		block(Vector3(-x + 0.03, TOP + 0.02, z - 0.20), Vector3(x * 0.6 - 0.03, TOP + 0.466, z - 0.02))  # so that no sky looks through the joints
		block(Vector3(-x + 0.02, TOP + 0.02, STEP + 0.05), Vector3(-x + 0.2, TOP + 0.44, z - 0.2))
		tone.a = 1.0
		block(Vector3(x - 0.72, TOP, z - 0.3), Vector3(x - 0.10, TOP + 0.17, z - 0.04), 0.05, 0.07)  # what is left of the corner, and what lies in the sand
		var lies := Transform3D(Basis.from_euler(Vector3(0.16, 0.6, 0.22)), FALLEN[0])
		block(-FALLEN[1] * 0.5, FALLEN[1] * 0.5, 0.05, 0.07, lies)
		leaning = was

	func sun() -> void:  # on the lintel: a sun with two wings, cut out of the stone
		var was := leaning
		leaning = false
		var y := (LINTEL + TOP) * 0.5 - 0.01
		var z := FRONT + 0.028 - y * LEANS
		tone = Color(1.0, 0.0, 0.0, 1.0)  # round everything the stone is cut away, and there it is dark
		for i in 28:
			face(
				(
					[Vector3(0, y, z + 0.002)]
					+ [i, i + 1].map(
						func(k: int) -> Vector3: return Vector3(cos(k * TAU / 28.0) * 0.205, y + sin(k * TAU / 28.0) * 0.205, z + 0.002)
					)
				),
				Vector3.BACK
			)
		tone = Color(0.65, 1.0, 0.0, 1.0)
		disc(Vector3(0, y, z), 0.185, 0.06, 0.0, TAU, 0.0)
		for s: float in [-1.0, 1.0]:
			for row in 3:
				for i in 9 - row * 2:
					var a := 0.215 + i * 0.105
					var on := Transform3D(Basis(Vector3.BACK, s * (0.05 + 0.02 * i)), Vector3(s * a, y + 0.10 - row * 0.085 - i * 0.004, z))
					tone = Color(1.0, 0.0, 0.0, 1.0)
					var dark := [
						Vector3(-s * 0.004, -0.050, 0.002),
						Vector3(s * 0.108, -0.050, 0.002),
						Vector3(s * 0.108, 0.043, 0.002),
						Vector3(-s * 0.004, 0.043, 0.002)
					]
					face(dark.map(func(q: Vector3) -> Vector3: return on * q), Vector3.BACK)
					tone = Color(0.65, 0.5, 0.0, 1.0)
					block(Vector3(0, -0.038, -0.03), Vector3(s * 0.099, 0.038, 0.026 - row * 0.006), 0.008, 0.004, on)
		tone = Color(0.5, 0.5, 0.0, 1.0)
		leaning = was

	func disc(at: Vector3, wide: float, high: float, from: float, to: float, hole: float) -> void:  # a raised round, or a part of one
		tone.g = 1.0
		var open_ := tone.a
		var many := maxi(6, roundi((to - from) / TAU * 28.0))
		for i in many:
			var p := []
			for t: float in [lerpf(from, to, float(i) / many), lerpf(from, to, float(i + 1) / many)]:
				p.append(Vector3(cos(t), sin(t), 0))
			var w := wide - 0.012
			face(
				[
					at + p[0] * hole + Vector3(0, 0, high),
					at + p[0] * w + Vector3(0, 0, high),
					at + p[1] * w + Vector3(0, 0, high),
					at + p[1] * hole + Vector3(0, 0, high)
				],
				Vector3.BACK
			)
			face(
				[
					at + p[0] * w + Vector3(0, 0, high),
					at + p[0] * wide + Vector3(0, 0, high - 0.012),
					at + p[1] * wide + Vector3(0, 0, high - 0.012),
					at + p[1] * w + Vector3(0, 0, high)
				],
				p[0] + Vector3.BACK
			)
			tone.a = 0.25  # in the corner it is dark
			face(
				[
					at + p[0] * wide + Vector3(0, 0, high - 0.012),
					at + p[0] * wide - Vector3(0, 0, 0.03),
					at + p[1] * wide - Vector3(0, 0, 0.03),
					at + p[1] * wide + Vector3(0, 0, high - 0.012)
				],
				p[0]
			)
			if hole > 0.0:
				face(
					[
						at + p[0] * hole + Vector3(0, 0, high),
						at + p[0] * hole - Vector3(0, 0, 0.03),
						at + p[1] * hole - Vector3(0, 0, 0.03),
						at + p[1] * hole + Vector3(0, 0, high)
					],
					-p[0]
				)
			tone.a = open_

	func slab(s: float) -> void:  # a leaf, from its pivot. A window is left in it for the bed of the stones
		var z := THICK * 0.5
		var end := PIVOT - 0.004
		var a := MIDDLE.x - 0.545
		var b := MIDDLE.x + 0.545
		var low := MIDDLE.y - 0.545
		var high := MIDDLE.y + 0.545
		tone.a = 0.85
		block(Vector3(0, 0, -z), Vector3(s * end, HIGH, -0.02), 0.02, 0.004)
		block(Vector3(0, 0, -0.03), Vector3(s * end, low, z), 0.012, 0.004)
		block(Vector3(0, high, -0.03), Vector3(s * end, HIGH, z), 0.012, 0.004)
		block(Vector3(0, low + 0.002, -0.03), Vector3(s * a, high - 0.002, z), 0.008, 0.003)
		block(Vector3(s * b, low + 0.002, -0.03), Vector3(s * end, high - 0.002, z), 0.008, 0.003)
		tone.a = 0.9
		# a carved border below, and over the picture one half of a sun that is whole while the door is shut
		block(Vector3(s * 0.12, 0.13, z - 0.02), Vector3(s * (end - 0.07), 0.19, z + 0.018), 0.008, 0.003)
		block(Vector3(s * 0.12, low - 0.17, z - 0.02), Vector3(s * (end - 0.07), low - 0.11, z + 0.018), 0.008, 0.003)
		for i in 9:
			var x := 0.17 + i * 0.122
			block(Vector3(s * x, 0.23, z - 0.02), Vector3(s * (x + 0.058), low - 0.21, z + 0.012), 0.012, 0.004)
		var at := Vector3(s * end, high + 0.10, z)
		tone.r = 0.65
		var from := PI * 0.5 if s > 0.0 else 0.0
		disc(at, 0.14, 0.05, from, from + PI * 0.5, 0.0)
		disc(at, 0.215, 0.035, from, from + PI * 0.5, 0.18)
		for i in 5:
			var t := from + PI * 0.5 * (i + 0.5) / 5.0
			var on := Transform3D(Basis(Vector3.BACK, t), at)
			block(Vector3(0.245, -0.014, -0.02), Vector3(0.36, 0.016, 0.034), 0.006, 0.002, on)
		tone.r = 0.5
		tone.a = 1.0

	# ---- the sand that the wind has laid against the walls. moves: only what lies before the closed leaves
	func high_at(p: Vector2, moves: bool) -> float:
		var bump := 0.5 + 0.28 * sin(p.x * 1.9 + 1.3 * sin(p.y * 1.1)) + 0.22 * sin(p.y * 2.3 + p.x * 0.7)
		if moves:
			var d := maxf(p.y - FACE - 0.05, 0.0)
			return (0.125 + 0.10 * bump + 0.05 * absf(p.x)) * pow(maxf(1.0 - d / 1.25, 0.0), 1.6) * (1.0 - smoothstep(1.15, 1.7, absf(p.x)))
		var x := OUTER - 0.02
		var off := Vector2(maxf(absf(p.x) - x, 0.0), maxf(maxf(p.y - FRONT + 0.02, BACK + 0.02 - p.y), 0.0))
		var up := 0.0
		if p.y < BACK + 0.02:
			up = 0.46
		elif p.x < 0.0:
			up = 0.36
		else:
			up = 0.24
		if p.y > FRONT - 0.4:
			up = lerpf(up, 0.2 * smoothstep(1.1, 1.8, absf(p.x)), smoothstep(FRONT - 0.4, FRONT, p.y))
		return up * (0.6 + 0.8 * bump) * pow(maxf(1.0 - off.length() / 1.7, 0.0), 1.7)

	func drift(moves: bool) -> ArrayMesh:
		const CELL := 0.15
		var t := SurfaceTool.new()
		t.begin(Mesh.PRIMITIVE_TRIANGLES)
		var area := Rect2(-1.8, FACE + 0.02, 3.6, 1.5) if moves else Rect2(-4.2, -3.3, 8.4, 9.6)
		var base := THRESHOLD - 0.13 if moves else -0.03
		for j in ceili(area.size.y / CELL):
			for i in ceili(area.size.x / CELL):
				var a := area.position + Vector2(i, j) * CELL
				var p := [a, a + Vector2(CELL, 0), a + Vector2(CELL, CELL), a + Vector2(0, CELL)]
				var h: Array = p.map(func(q: Vector2) -> float: return high_at(q, moves))
				if h.max() < 0.004 or not moves and Rect2(-OUTER + 0.4, BACK + 0.4, OUTER * 2.0 - 0.8, FRONT - BACK - 0.8).has_point(a):
					continue
				if not moves and a.y > FRONT - 0.45 and a.y < FRONT and absf(a.x + CELL * 0.5) < 1.46:
					continue
				for k: int in [0, 1, 2, 0, 2, 3]:
					const E := 0.05
					var q: Vector2 = p[k]
					var slope := Vector2(
						high_at(q + Vector2(E, 0), moves) - high_at(q - Vector2(E, 0), moves),
						high_at(q + Vector2(0, E), moves) - high_at(q - Vector2(0, E), moves)
					)
					t.set_normal(Vector3(-slope.x, 2.0 * E, -slope.y).normalized())
					t.add_vertex(Vector3(q.x, base + h[k], q.y))
		t.index()
		return t.commit()
