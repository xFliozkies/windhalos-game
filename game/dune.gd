extends Node3D
# The desert of dunes: the third space of the world (main.gd, DESERT). It is entered on foot through an arch full of dust, west of the start; a second arch leads back.
# What stands where is computed by land/dune/*.py and lies in data/dune/. Everything here counts from the middle of the desert.
const DATA := "res://data/dune/"
const PICTURES := "res://assets/dune/"
const HEAD := """shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
#define GROUND
#include "res://shaders/dune.gdshaderinc"
"""
const CELL := 16.0
const ALWAYS := [-2.0, -1.0, 1e6, 2e6]
# metres at which a level melts into the next: from, to, then the same where it goes. The last one goes where the thing is no wider than a point
const TREES := [[-2.0, -1.0, 22.0, 30.0], [22.0, 30.0, 85.0, 105.0], [85.0, 105.0, 1300.0, 1500.0]]
const BUSHES := [[-2.0, -1.0, 7.0, 11.0], [7.0, 11.0, 24.0, 33.0], [24.0, 33.0, 260.0, 320.0]]
const GRASS := [[-2.0, -1.0, 7.0, 10.0], [7.0, 10.0, 21.0, 29.0], [21.0, 29.0, 150.0, 200.0]]
const STONES := [[-2.0, -1.0, 7.0, 10.0], [7.0, 10.0, 20.0, 27.0], [20.0, 27.0, 80.0, 110.0]]
const HOUSES := [[-2.0, -1.0, 30.0, 40.0], [30.0, 40.0, 85.0, 110.0], [85.0, 110.0, 3000.0, 3200.0]]
const SMALL := [[-2.0, -1.0, 12.0, 17.0], [12.0, 17.0, 30.0, 40.0], [30.0, 40.0, 170.0, 220.0]]
const TRUNKS := {
	"palm_a": [0.24, 8.0],
	"palm_b": [0.24, 6.0],
	"palm_c": [0.24, 9.5],
	"acacia": [0.26, 2.0],
	"barrel": [0.38, 0.55],
	"pear1": [0.30, 0.6],
	"pear2": [0.30, 0.6]
}
const TALL := ["house_a", "house_b", "house_c", "house_d", "tower", "wall", "well"]
var main: Node3D
var place := {}
var village := {}
var rocks := {}
var houses := {}
var mats := {}
var kinds := []  # of plants and small stones: where they stand, square by square, and what draws them
var parts := []  # houses and their things: node, level, distances
var shades := []
var melting := []  # materials whose levels move nearer on the lower settings: material, distances
var sheets := {}
var prints := PackedVector4Array()
var next_print := 0
var at := Vector2i(1 << 30, 0)
var gate_out: MeshInstance3D  # the arch that stands in the highland


func _init(m: Node3D) -> void:
	main = m
	place = main.read(DATA + "place.json")
	village = main.read(DATA + "village.json")
	rocks = main.read(DATA + "rocks.json")
	houses = load(DATA + "houses.res").get_meta("pieces")


var files := {}


# The same file for everybody who needs it, read once. The kingdom asks on a thread for what is here already: when it read them there itself, the engine lost track of its own reading and never gave it back
func file(n: String) -> Resource:
	if not files.has(n):
		files[n] = load(DATA + n)
	return files[n]


func setup() -> void:
	for n: String in ["dune", "ripple", "wash", "sandstone"]:
		for k: String in ["base", "normal"]:
			sheets[n + k] = main.picture(PICTURES + "%s_%s.webp" % [n, k])
			await main.breathe()
	mats.ground = look("")
	mats.ground_open = look("")
	mats.ground_open.shader.code = HEAD.replace("#define GROUND", "#define GROUND\n#define PIT")
	mats.ground_trail = look("")
	mats.ground_trail.shader.code = HEAD.replace("#define GROUND", "#define GROUND\n#define TRAIL")
	for n: String in ["light", "sun", "grows", "more"]:
		var wide := main.picture(DATA + "far_%s.png" % n) as Texture2D
		for m: ShaderMaterial in [mats.ground, mats.ground_open, mats.ground_trail]:
			m.set_shader_parameter("wide_" + n, wide)
		await main.breathe()
	var far: Dictionary = place.far.duplicate()
	far.x += main.DESERT.x
	far.z += main.DESERT.z
	for m: ShaderMaterial in [mats.ground, mats.ground_open, mats.ground_trail]:
		m.set_shader_parameter("wide_map", main.spread(far))
	for n: String in ["rock", "building", "cloth", "water", "drift", "bird"]:
		mats[n] = look(n)
	var land: Resource = await main.bring(DATA + "ground.res")
	for piece: Mesh in land.get_meta("pieces"):
		grounds.append(node(piece, Transform3D(), mats.ground, false))
	await main.breathe()
	stones()
	await main.breathe()
	plants()
	await main.breathe()
	people()
	await main.breathe()
	water()
	await main.breathe()
	air()
	reach(1.0)


var grounds: Array[MeshInstance3D] = []


# Leaves out a rectangle of the sand (x, z in the world), for the stair under the solar seal. Only the piece of ground that lies there changes its material: everywhere else, and as long as it is closed, nothing is different and nothing costs more
func pit(r: Rect2, open: bool) -> void:
	if not mats.has("ground_open"):  # a test without pictures
		return
	mats.ground_open.set_shader_parameter("pit", Vector4(r.position.x, r.position.y, r.end.x, r.end.y))
	wears(mats.ground_open, r, open)


# Footprints of the one who goes ahead (remembrance/guide.gd), the newest last: x, z in the world, turn, and the foot (1 right, -1 left) times how deep. Pressed into the look of the sand only on the pieces of ground they cross;
# its shape and what one feels under the feet stay as they are
func tread(marks: PackedVector4Array) -> void:
	if not mats.has("ground_trail"):
		return
	var all := marks.duplicate()
	all.resize(48)
	var around := PackedVector4Array()  # eight at a time, so that most of the sand is done with six looks
	var r := Rect2()
	for i in 6:
		var b := Rect2()
		for k in range(i * 8, mini(i * 8 + 8, marks.size())):
			var p := Vector2(all[k].x, all[k].y)
			b = Rect2(p, Vector2.ZERO) if k == i * 8 else b.expand(p)
		around.append(Vector4(b.get_center().x, b.get_center().y, b.size.length() * 0.5 + 0.2 if i * 8 < marks.size() else -1.0, 0.0))
		if i * 8 < marks.size():
			r = b if i == 0 else r.merge(b)
	mats.ground_trail.set_shader_parameter("treads", all)
	mats.ground_trail.set_shader_parameter("around", around)
	wears(mats.ground_trail, r.grow(1.0), not marks.is_empty())


func wears(with: ShaderMaterial, r: Rect2, on: bool) -> void:
	for e in grounds:
		var b := e.mesh.get_aabb()
		var lies := Rect2(b.position.x + main.DESERT.x, b.position.z + main.DESERT.z, b.size.x, b.size.z)
		if on and lies.intersects(r):
			e.material_override = with
		elif e.material_override == with:
			e.material_override = mats.ground


func step(foot: int, speed: float) -> void:
	var walker: CharacterBody3D = main.walker
	if main.space_at(walker.position) != 2 or speed < 0.1 or not walker.is_on_floor():
		return
	var side := 1.0 if foot else -1.0
	var turn: float = main.walker.turn - side * 0.09
	var at_foot := walker.position + Vector3.RIGHT.rotated(Vector3.UP, turn) * side * 0.095
	stamp(at_foot, turn, side)


func stamp(p: Vector3, turn: float, side: float) -> void:
	if absf(p.y - main.ground_at(p.x, p.z)) > 0.14 or main.depth_at(p.x, p.z) > 0.01:
		return
	if prints.is_empty():
		prints.resize(16)
	# The sign mirrors the instep. Zero marks an unused slot.
	prints[next_print] = Vector4(p.x, p.z, turn, side * (main.time + 1.0))
	next_print = (next_print + 1) % prints.size()
	mats.ground.set_shader_parameter("prints", prints)
	mats.ground_open.set_shader_parameter("prints", prints)
	mats.ground_trail.set_shader_parameter("prints", prints)


func look(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if n == "":
		m.shader = Shader.new()
		m.shader.code = HEAD
	else:
		m.shader = load("res://shaders/dune_%s.gdshader" % n)
	for q: Array in [["dune", "dune"], ["ripple", "ripple"], ["wash", "wash"], ["stone", "sandstone"]]:
		m.set_shader_parameter(q[0] + "_base", sheets[q[1] + "base"])
		m.set_shader_parameter(q[0] + "_relief", sheets[q[1] + "normal"])
	return m


func melts(from: ShaderMaterial, level: Array) -> ShaderMaterial:
	var m: ShaderMaterial = from.duplicate()
	m.set_shader_parameter("fade", Vector4(level[0], level[1], level[2], level[3]))
	if level != ALWAYS:
		melting.append([m, level])
	return m


func node(m: Mesh, where: Transform3D, with: Material, shade := true) -> MeshInstance3D:
	var e := MeshInstance3D.new()
	e.mesh = m
	e.transform = where
	e.material_override = with
	if not shade:
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(e)
	return e


func gate_at(g: Dictionary) -> Transform3D:  # where one of main.gates stands (their turn is in radians already)
	return Transform3D(Basis(Vector3.UP, g.turn), Vector3(g.x, main.ground_at(g.x, g.z), g.z))


func big(q: Array) -> Transform3D:  # one rock of rocks.json
	var b := Basis(Vector3.UP, deg_to_rad(q[4])) * Basis(Vector3(0, 0, 1), deg_to_rad(q[5]))
	return Transform3D(b.scaled_local(Vector3.ONE * q[6]), Vector3(q[1], q[2], q[3]))


func stones() -> void:
	var r: Resource = file("rocks.res")
	var names: Array = r.get_meta("names")
	var pieces: Array = r.get_meta("pieces")
	var home: Transform3D = gate_at(main.gates[1])
	home.origin -= main.DESERT
	node(pieces[names.find("gate")], home, mats.rock)
	node(pieces[names.find("arch")], arch(), mats.rock)
	mats.rock_out = mats.rock.duplicate()
	mats.rock_out.set_shader_parameter("sandy", 0.0)
	gate_out = node(pieces[names.find("gate")], gate_at(main.gates[0]), mats.rock_out)
	remove_child(gate_out)
	main.outer.add_child(gate_out)
	var where := {}
	for q: Array in rocks.big:
		if not where.has(q[0]):
			where[q[0]] = []
		where[q[0]].append(big(q))
	# large stones: some near each other in one list, so that the engine chooses a level for them together
	for n: String in where:
		var squares := {}
		for t: Transform3D in where[n]:
			var c := Vector2i((Vector2(t.origin.x, t.origin.z) / 64.0).floor())
			if not squares.has(c):
				squares[c] = []
			squares[c].append(t)
		for c: Vector2i in squares:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = pieces[names.find(n)]
			mm.instance_count = squares[c].size()
			for i in squares[c].size():
				mm.set_instance_transform(i, squares[c][i])
			var e := MultiMeshInstance3D.new()
			e.multimesh = mm
			e.material_override = mats.rock
			e.visibility_range_end = 900.0
			add_child(e)
	var level := func(n: String, l: int) -> Mesh: return less(pieces[names.find(n)], [0.5, 0.08, 0.015][l])
	grown(DATA + "stones.bin", level, mats.rock, func(_n: String) -> Array: return STONES, 26.0)


func less(m: ArrayMesh, share: float) -> ArrayMesh:  # one of the coarser levels the engine has made (build.gd) as a mesh of its own
	var a := m.surface_get_arrays(0)
	var lods := RenderingServer.mesh_get_surface(m.get_rid(), 0)
	var best: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var want := best.size() * share
	var wide: int = 2 if a[Mesh.ARRAY_VERTEX].size() <= 65536 else 4
	for l: Dictionary in lods.get("lods", []):
		var raw: PackedByteArray = l.index_data
		if absf(raw.size() / wide - want) < absf(best.size() - want):
			best = PackedInt32Array()
			for i in range(0, raw.size(), wide):
				best.append(raw.decode_u16(i) if wide == 2 else raw.decode_u32(i))
	a[Mesh.ARRAY_INDEX] = best
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out


func arch() -> Transform3D:
	var g: Dictionary = place.arch
	var y: float = main.ground_at(g.x + main.DESERT.x, g.z + main.DESERT.z)
	return Transform3D(Basis(Vector3.UP, deg_to_rad(g.turn)), Vector3(g.x, y - 0.3, g.z))


func plants() -> void:
	var pieces: Dictionary = file("plants.res").get_meta("pieces")
	var level := func(n: String, l: int) -> Mesh: return pieces[n].levels[l]
	mats.plant = look("plant")
	var how := func(n: String) -> Array:
		return TREES if n.begins_with("palm") or n == "acacia" else GRASS if n.begins_with("grass") or n in ["reed", "sedge"] else BUSHES
	grown(DATA + "grown.bin", level, mats.plant, how, 48.0)


# lists of many small things; near() hands them out round the player
func grown(file: String, level: Callable, with: ShaderMaterial, how: Callable, shade: float) -> void:
	var f := FileAccess.open(file, FileAccess.READ)
	var same := {}
	for i in f.get_32():
		var n := f.get_buffer(8).get_string_from_ascii()
		var many := f.get_32()
		var raw := f.get_buffer(many * 48)
		var v := raw.to_float32_array()
		var kind := {"name": n, "cells": {}, "draw": []}
		for k in many:
			var c := Vector2i(floori(v[k * 12 + 3] / CELL), floori(v[k * 12 + 11] / CELL))
			if not kind.cells.has(c):
				kind.cells[c] = PackedByteArray()
			kind.cells[c].append_array(raw.slice(k * 48, k * 48 + 48))
		var steps: Array = how.call(n)
		for l in 4:
			var dark := l == 3
			var fade: Array = ALWAYS if dark else steps[l]
			if not same.has(fade):
				same[fade] = melts(with, fade)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = level.call(n, (1 if steps == TREES else 2) if dark else l)
			var e := MultiMeshInstance3D.new()
			e.multimesh = mm
			e.material_override = same[fade]
			e.cast_shadow = (
				GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if dark else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			)
			add_child(e)
			kind.draw.append([e, (170.0 if steps == TREES else shade) if dark else fade[3]])
		kinds.append(kind)


func near(p: Vector2) -> void:  # p: from the middle of the desert
	var c := Vector2i((p / CELL).floor())
	if c == at:
		return
	at = c
	var middle := (Vector2(c) + Vector2.ONE * 0.5) * CELL
	for kind: Dictionary in kinds:
		var away := {}
		for here: Vector2i in kind.cells:
			away[here] = Vector2(here - c).length() * CELL
		for q: Array in kind.draw:
			var far: float = q[1] + CELL * 1.42
			var got := PackedByteArray()
			for here: Vector2i in away:
				if away[here] < far:
					got.append_array(kind.cells[here])
			var e: MultiMeshInstance3D = q[0]
			var many := got.size() / 48
			e.visible = many > 0
			if many == 0:
				continue
			var mm := e.multimesh
			if mm.instance_count < many:
				mm.instance_count = many + 32
			got.resize(mm.instance_count * 48)
			mm.buffer = got.to_float32_array()
			mm.visible_instance_count = many
			e.custom_aabb = AABB(Vector3(middle.x - far - 12, -5, middle.y - far - 12), Vector3(2 * far + 24, 100, 2 * far + 24))


func spot(p: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, p.turn).scaled(Vector3.ONE * p.size), Vector3(p.at[0], p.at[1], p.at[2]))


func people() -> void:  # the villages
	var plain := StandardMaterial3D.new()  # for the shadow only
	for p: Dictionary in village.pieces:
		var levels: Array = houses[p.piece].levels
		var large: bool = p.piece in TALL
		var steps := HOUSES if large else SMALL
		for l in 3:
			var e := node(levels[l], spot(p), mats.building, false)
			parts.append([e, steps[l], l, 8.0 if large else 1.0])
		var s := node(levels[1], spot(p), plain)
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		s.visibility_range_end = 230.0 if large else 45.0
	for c: Dictionary in village.cloths:
		node(awning(c), Transform3D(), mats.cloth)
	var q := QuadMesh.new()
	q.size = Vector2(0.13, 0.21)
	q.center_offset = Vector3(0, 0.06, 0)
	mats.flame = ShaderMaterial.new()
	mats.flame.shader = load("res://shaders/flame.gdshader")
	for g: Dictionary in village.lamps:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = q
		mm.instance_count = g.at.size()
		for i in g.at.size():
			mm.set_instance_transform(i, Transform3D(Basis(), Vector3(g.at[i][0], g.at[i][1] - 0.02, g.at[i][2])))
			mm.set_instance_custom_data(i, Color(fposmod(i * 0.381 + 0.13, 1.0), 0, 0))
		var e := MultiMeshInstance3D.new()
		e.multimesh = mm
		e.material_override = mats.flame
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		e.visibility_range_end = 420.0
		add_child(e)


func awning(c: Dictionary) -> ArrayMesh:  # hangs through a little between its four corners; its front has a border that hangs down
	var k: Array = c.corners.map(func(q: Array) -> Vector3: return Vector3(q[0], q[1], q[2]))
	var dye := Color(c.color)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const NX := 18
	const NY := 14
	for j in NY + 1:
		for i in NX + 1:
			var u := float(i) / NX
			var v := minf(float(j) / (NY - 2), 1.0)
			var p: Vector3 = (k[0] as Vector3).lerp(k[1], u).lerp((k[3] as Vector3).lerp(k[2], u), v)
			var belly := 4.0 * u * (1.0 - u)
			p.y -= 0.24 * belly * sin(v * PI) + 0.11 * belly * v
			var free := clampf(belly * (0.25 + v) * 1.1 * sin(minf(v, 0.86) * PI) + belly * 0.35 * v, 0.0, 1.0)
			if j > NY - 2:  # the border
				p.y -= 0.11 * (j - NY + 2)
				free = belly * 0.45 + 0.06
			st.set_color(Color(dye.r, dye.g, dye.b, free))
			st.set_uv(Vector2(u, v))
			st.set_uv2(Vector2([0.0, 7.0, 13.0][int(c.stripes)], 0))
			st.add_vertex(p)
	for j in NY:
		for i in NX:
			var o := j * (NX + 1) + i
			for x: int in [o, o + 1, o + NX + 2, o, o + NX + 2, o + NX + 1]:
				st.add_index(x)
	st.generate_normals()
	return st.commit()


func water() -> void:
	var p: Dictionary = place.pond
	var q := PlaneMesh.new()
	q.size = Vector2(p.rx, p.rz) * 2.6
	var seen: Dictionary = main.read(DATA + "oasis.json")  # what stands round it, for the mirror
	var trees := PackedVector4Array()
	var tall := PackedFloat32Array()
	for e: Array in seen.trees:
		trees.append(Vector4(e[0] + main.DESERT.x, e[1], e[2] + main.DESERT.z, e[3]))
		tall.append(e[4])
	var ridge := PackedFloat32Array()
	for e: Array in seen.ridge:
		ridge.append_array([e[0], e[1]])
	var line := Image.create_from_data(seen.ridge.size(), 1, false, Image.FORMAT_RGF, ridge.to_byte_array())
	mats.water.set_shader_parameter("crest", ImageTexture.create_from_image(line))
	mats.water.set_shader_parameter("stand", main.picture(DATA + "oasis.png"))
	mats.water.set_shader_parameter("trees", trees)
	mats.water.set_shader_parameter("tall", tall)
	mats.water.set_shader_parameter("pond", Vector4(p.x + main.DESERT.x, p.level, p.z + main.DESERT.z, trees.size()))
	node(q, Transform3D(Basis(), Vector3(p.x, p.level, p.z)), mats.water, false)


func air() -> void:  # sand in the wind, and birds
	mats.plume = mats.drift.duplicate()
	mats.plume.set_shader_parameter("part", 1.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 40
	var o := 0
	for high: float in [0.06, 0.16, 0.30]:
		for j in N + 1:
			for i in N + 1:
				st.add_vertex(Vector3(2.0 * i / N - 1.0, high, 2.0 * j / N - 1.0))
		for j in N:
			for i in N:
				var a := o + j * (N + 1) + i
				for x: int in [a, a + 1, a + N + 2, a, a + N + 2, a + N + 1]:
					st.add_index(x)
		o += (N + 1) * (N + 1)
	var low := node(st.commit(), Transform3D(), mats.drift, false)
	low.custom_aabb = AABB(Vector3(-1100, -10, -1100), Vector3(2200, 120, 2200))
	low.name = "drift"
	var raw := FileAccess.get_file_as_bytes(DATA + "crests.bin").to_float32_array()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The shader projects the whole plume onto one quad and computes density along each viewing ray.
	for corner in [Vector3.ZERO, Vector3.RIGHT, Vector3(1, 1, 0), Vector3.UP]:
		st.add_vertex(corner)
	for index in [0, 1, 2, 0, 2, 3]:
		st.add_index(index)
	var sheet := st.commit()
	var squares := {}
	for i in range(0, raw.size(), 4):
		var c := Vector2i(floori(raw[i] / 256.0), floori(raw[i + 2] / 256.0))
		if not squares.has(c):
			squares[c] = []
		squares[c].append(i)
	for c: Vector2i in squares:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = sheet
		mm.instance_count = squares[c].size()
		for k in squares[c].size():
			var i: int = squares[c][k]
			mm.set_instance_transform(k, Transform3D(Basis(), Vector3(raw[i], raw[i + 1], raw[i + 2])))
			mm.set_instance_custom_data(k, Color(raw[i + 3], fposmod(k * 0.381, 1.0), 0))
		var e := MultiMeshInstance3D.new()
		e.multimesh = mm
		e.material_override = mats.plume
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		e.extra_cull_margin = 16.0
		e.visibility_range_end = 900.0
		add_child(e)
	birds()


func birds() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var one := func(p: Vector3, wing: float) -> void:
		st.set_color(Color(wing, 0, 0))
		st.add_vertex(p)
	for s: float in [-1.0, 1.0]:  # each wing two parts, then half of body and tail
		for t: Array in [
			[Vector3(0, 0, 0.17), Vector3(0, 0, -0.16), Vector3(0.46 * s, 0, 0.16)],
			[Vector3(0, 0, -0.16), Vector3(0.44 * s, 0, -0.08), Vector3(0.46 * s, 0, 0.16)],
			[Vector3(0.46 * s, 0, 0.16), Vector3(0.44 * s, 0, -0.08), Vector3(1.02 * s, 0, -0.12)],
			[Vector3(0, 0.03, 0.40), Vector3(0.075 * s, 0, 0.12), Vector3(0, 0, -0.30)],
			[Vector3(0, 0, -0.20), Vector3(0, 0, -0.50), Vector3(0.13 * s, 0, -0.52)]
		]:
			for p: Vector3 in t:
				one.call(p, absf(p.x))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = st.commit()
	mm.instance_count = 3
	var top := arch() * Vector3(-4, 27.0, 0)
	for i in 3:
		mm.set_instance_transform(i, Transform3D(Basis(), top))
		mm.set_instance_custom_data(i, Color([0.25, 0.65, 0.05][i], [0.2, 0.9, 0.55][i], [0.10, 0.47, 0.70][i], [0.3, 0.8, 0.0][i]))
	var e := MultiMeshInstance3D.new()
	e.multimesh = mm
	e.material_override = mats.bird
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e.custom_aabb = AABB(Vector3(-70, -10, -70), Vector3(140, 30, 140))
	e.custom_aabb.position += top
	add_child(e)


func reach(share: float) -> void:  # on the lower settings each level hands over earlier; nothing ends earlier
	for q: Array in melting:
		var f: Array = q[1]
		var last: bool = f[3] > 75.0 and f[2] > 60.0 and f not in [TREES[1], HOUSES[1]]
		var k := 1.0 if last else share
		q[0].set_shader_parameter("fade", Vector4(f[0] * share, f[1] * share, f[2] * k, f[3] * k))
	for q: Array in parts:
		var f: Array = q[1]
		var k: float = share if q[2] < 2 else 1.0
		var e: MeshInstance3D = q[0]
		e.set_instance_shader_parameter("level", Vector4(f[0] * share, f[1] * share, f[2] * k, f[3] * k))
		e.visibility_range_begin = maxf(f[0] * share - 1.0, 0.0)
		e.visibility_range_end = f[3] * k + 1.0
	at = Vector2i(1 << 30, 0)


func apply(l: Dictionary) -> void:  # look_dune.json
	for n: String in ["rock", "rock_out", "building", "water", "ground", "ground_open", "ground_trail", "plant", "cloth", "drift", "plume"]:
		tell(mats[n], l.ground)
		tell(mats[n], l.get(n.get_slice("_", 0), {}))
	var light := Color(l.sun.color).srgb_to_linear() * float(l.sun.energy) + Color(l.shade.color).srgb_to_linear() * float(l.shade.energy)
	mats.water.set_shader_parameter("plain", Vector4(light.r, light.g, light.b, 1.0))
	for q: Array in melting:
		tell(q[0], l.ground)
		tell(q[0], l.rock)
	for kind: Dictionary in kinds:
		for q: Array in kind.draw:
			tell(q[0].material_override, l.ground)
			tell(q[0].material_override, l.rock)


func tell(m: ShaderMaterial, values: Dictionary) -> void:
	for k: String in values:
		m.set_shader_parameter(k, Color(values[k]) if values[k] is String else values[k])


var near_ := -1  # the village whose fires burn now, and where they are
var fires := PackedVector4Array()

var guest := Vector3.INF  # one small fire that burns instead of the one furthest from it (remembrance/desert.gd); set near_ to -1 with it


func more(places: Array, near: Vector3) -> void:  # small fires of somebody else, from the middle of the desert: they shine with those of the village there, as long as it has fewer than 12
	for c: Dictionary in village.lamps:
		if Vector3(c.middle[0], c.middle[1], c.middle[2]).distance_to(near) < 60.0:
			for p: Vector3 in places:
				if c.at.size() < 12:
					c.at.append([p.x, p.y, p.z])
	near_ = -1  # all of them anew


func lamps(eye: Vector3) -> void:  # eye: from the middle of the desert. The small fires of the nearest village light its walls, its ground and its palms
	var best := -1
	for i in village.lamps.size():
		var g: Array = village.lamps[i].middle
		if Vector3(g[0], g[1], g[2]).distance_to(eye) < 260.0:
			best = i
	if best < 0:
		if near_ >= 0:
			RenderingServer.global_shader_parameter_set("lamps_mid", Vector4())
		near_ = best
		return
	var c: Dictionary = village.lamps[best]
	var strong: float = lerpf(1.0, 0.22, smoothstep(0.25, 0.8, main.day.light))  # by day one hardly sees that they burn
	RenderingServer.global_shader_parameter_set(
		"lamps_mid", Vector4(c.middle[0] + main.DESERT.x, c.middle[1], c.middle[2] + main.DESERT.z, strong)
	)
	if best == near_:
		return
	near_ = best
	var all := PackedVector4Array()
	all.resize(12)
	for i in c.at.size():
		all[i] = Vector4(c.at[i][0] + main.DESERT.x, c.at[i][1] + 0.05, c.at[i][2] + main.DESERT.z, fposmod(i * 0.381 + 0.13, 1.0))
	if guest.is_finite():
		var out := 0
		for i in 12:
			if all[i].w <= 0.0:
				out = i
				break
			var far := Vector3(all[i].x, all[i].y, all[i].z).distance_to(guest + main.DESERT)
			if far > Vector3(all[out].x, all[out].y, all[out].z).distance_to(guest + main.DESERT):
				out = i
		all[out] = Vector4(guest.x + main.DESERT.x, guest.y, guest.z + main.DESERT.z, 0.5)
	fires = all
	for n: String in ["building", "ground", "ground_open", "ground_trail", "cloth", "rock"]:
		mats[n].set_shader_parameter("lamps", all)
	for kind: Dictionary in kinds:
		for q: Array in kind.draw:
			q[0].material_override.set_shader_parameter("lamps", all)


# what one cannot walk through: arches, large stones, houses, trunks. The body in the highland comes last
func solids() -> Array[StaticBody3D]:
	var out: Array[StaticBody3D] = []
	var body := func(at_: Vector3) -> StaticBody3D:
		var b := StaticBody3D.new()
		b.position = at_
		out.append(b)
		return b
	var add := func(b: StaticBody3D, s: Shape3D, t: Transform3D) -> void:
		var c := CollisionShape3D.new()
		c.shape = s
		c.transform = t
		b.add_child(c)
	var r: Resource = file("rocks.res")
	var names: Array = r.get_meta("names")
	var solid: Array = r.get_meta("solid")
	var net := func(faces: PackedVector3Array) -> ConcavePolygonShape3D:
		var s := ConcavePolygonShape3D.new()
		s.set_faces(faces)
		return s
	var gate: ConcavePolygonShape3D = net.call(solid[names.find("gate")])
	add.call(body.call(Vector3.ZERO), gate, gate_at(main.gates[0]))
	var home := gate_at(main.gates[1])
	add.call(body.call(Vector3.ZERO), gate, home)
	add.call(body.call(main.DESERT), net.call(solid[names.find("arch")]), arch())
	var hulls := {}
	var b: StaticBody3D = body.call(main.DESERT)
	for q: Array in rocks.big:
		if not hulls.has(q[0]):
			var m: ArrayMesh = r.get_meta("pieces")[names.find(q[0])]
			hulls[q[0]] = m.create_convex_shape(true, true).points
		var t := big(q)
		var p := PackedVector3Array()
		for v: Vector3 in hulls[q[0]]:  # the engine wants bodies that are not scaled
			p.append(t.basis * v)
		var s := ConvexPolygonShape3D.new()
		s.points = p
		if b.get_child_count() > 400:
			b = body.call(main.DESERT)
		add.call(b, s, Transform3D(Basis(), t.origin))
	var made := {}
	for v: String in place.villages:
		b = body.call(main.DESERT)
		for p: Dictionary in village.pieces:
			if p.village != v or p.piece in ["lamp", "bowl"]:
				continue
			if not made.has(p.piece):
				made[p.piece] = (
					net.call(houses[p.piece].solid)
					if p.piece in TALL
					else (houses[p.piece].levels[0] as ArrayMesh).create_convex_shape(true, true)
				)
				if p.piece in TALL:
					made[p.piece].backface_collision = true
			var shape: Shape3D = made[p.piece]
			if shape is ConvexPolygonShape3D and not is_equal_approx(p.size, 1.0):
				# The body has no scale. Match the individual stall benches and jars to the drawn mesh.
				var scaled := ConvexPolygonShape3D.new()
				scaled.points = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * p.size), Vector3.ZERO) * shape.points
				shape = scaled
			add.call(b, shape, spot(p).orthonormalized())
			if village.stairs.has(p.piece):  # the steps are worn round, a foot would slide off them: a slope lies on their edges
				var q: Array = village.stairs[p.piece]
				var upper := Vector3(q[0] + 0.4, q[2] - 0.07, q[1] + 0.33)
				var lower := Vector3(q[0] + 0.4, -0.07, q[1] + 0.33 + q[3])
				var ramp := BoxShape3D.new()
				ramp.size = Vector3(1.25, 0.2, upper.distance_to(lower))
				var lies := Basis.looking_at(upper - lower)
				add.call(b, ramp, spot(p).orthonormalized() * Transform3D(lies, (upper + lower) * 0.5 - lies.y * 0.1))
	b = body.call(main.DESERT)
	for kind: Dictionary in kinds_of(DATA + "grown.bin"):
		if not TRUNKS.has(kind.name):
			continue
		var v: PackedFloat32Array = kind.rows
		for i in range(0, v.size(), 12):
			var size := Vector3(v[i], v[i + 4], v[i + 8]).length()
			var s := CylinderShape3D.new()
			s.radius = TRUNKS[kind.name][0] * size
			s.height = TRUNKS[kind.name][1] * size
			if b.get_child_count() > 400:
				b = body.call(main.DESERT)
			add.call(b, s, Transform3D(Basis(), Vector3(v[i + 3], v[i + 7] + s.height * 0.5 - 0.1, v[i + 11])))
	return out


func kinds_of(file: String) -> Array:
	var f := FileAccess.open(file, FileAccess.READ)
	var out := []
	for i in f.get_32():
		var n := f.get_buffer(8).get_string_from_ascii()
		out.append({"name": n, "rows": f.get_buffer(f.get_32() * 48).to_float32_array()})
	return out


func leaves(ear: Vector3) -> Vector3:  # the crown nearest to the ear, for the sound of palm leaves; ear: from the middle of the desert
	var best := Vector3.INF
	if crowns.is_empty():
		for kind: Dictionary in kinds_of(DATA + "grown.bin"):
			if kind.name.begins_with("palm"):
				var v: PackedFloat32Array = kind.rows
				for i in range(0, v.size(), 12):
					crowns.append(Vector3(v[i + 3], v[i + 7] + TRUNKS[kind.name][1], v[i + 11]))
	for c in crowns:
		if c.distance_squared_to(ear) < best.distance_squared_to(ear):
			best = c
	return best


var crowns := PackedVector3Array()
