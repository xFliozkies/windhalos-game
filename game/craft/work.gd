extends Node3D
# One movement of both hands on things that lie before the knees, worked out beforehand (../tools/craft/): NAME.json what belongs to it, NAME.bin every moment. craft.gd kneels down and lets it run; what is seen under the hands is here.
# axe.gd: the stone axe. twist.gd: cord.
const Goods := preload("../hom/goods.gd")
const FOLDER := "res://craft/"
var craft: Node3D
var what := ""  # the thing that comes out of it
var book := {}
var moments := PackedFloat32Array()
var wide := 0  # numbers of a moment
var lean := 0  # which of them says how far one bends forward
var parts: Array[MeshInstance3D] = []
var rope := MeshInstance3D.new()
var strand := ImmediateMesh.new()


func _init(c: Node3D, n: String) -> void:
	craft = c
	what = n
	name = n.capitalize()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	book = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + what + ".json"))
	wide = int(book.columns)
	var many := int(book.moments)
	var all := FileAccess.get_file_as_bytes(FOLDER + what + ".bin").to_float32_array()
	craft.main.me.hands.gestures.works[what] = all.slice(0, many * 62)
	moments = all.slice(many * 62, many * (62 + wide))
	craft.main.me.hands.gestures.chests[what] = all.slice(many * (62 + wide))
	rope.mesh = strand
	rope.top_level = true
	rope.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	add_child(rope)
	_starts()


# ---- what each of them does in its own way
func _starts() -> void:
	pass


func wanted(_m: PackedFloat32Array, _eye: Transform3D) -> Array[Transform3D]:  # where the hands have or want each part
	return []


func show_(_m: PackedFloat32Array, _eye: Transform3D, _done: bool) -> void:
	pass


func finish(_m: PackedFloat32Array, _eye: Transform3D) -> void:  # what lay under the hands is a thing of the world from now on
	pass


func rests(_at: Array[Transform3D], _m: PackedFloat32Array) -> void:  # they get up with the work half done
	pass


func hears(_was: float) -> void:
	pass


func quiet() -> void:
	pass


# ---- the same for all
static func _lies(m: PackedFloat32Array, o: int) -> Transform3D:
	return Transform3D(Basis(Quaternion(m[o + 3], m[o + 4], m[o + 5], m[o + 6]).normalized()), Vector3(m[o], m[o + 1], m[o + 2]))


func hide_() -> void:
	for p in parts:
		p.visible = false
	strand.clear_surfaces()


func warm(ahead: Vector3) -> void:  # behind the loading picture: every part of it is drawn once
	for p in parts:
		p.visible = true
		p.global_transform = Transform3D(Basis(), ahead)
	strand.clear_surfaces()
	_draw_rope(PackedVector3Array([ahead, ahead + Vector3.UP * 0.1]), ahead + Vector3(0.0, 0.0, 1.0))


func _part(mesh: Mesh, skin: Material) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = skin
	m.top_level = true
	m.visible = false
	m.extra_cull_margin = 2.0
	add_child(m)
	parts.append(m)


static func _along(line: PackedVector4Array, at: float) -> Vector3:  # the point of a line at so many metres
	var lo := 0
	var hi := line.size() - 1
	while hi - lo > 1:
		@warning_ignore("integer_division")
		var k := (lo + hi) / 2
		if line[k].w <= at:
			lo = k
		else:
			hi = k
	var a := line[lo]
	var b := line[hi]
	var u := clampf((at - a.w) / maxf(b.w - a.w, 1e-6), 0.0, 1.0)
	return Vector3(a.x, a.y, a.z).lerp(Vector3(b.x, b.y, b.z), u)


const THICK := 0.0039  # metres, half as thick as the cord


func _draw_rope(way: PackedVector3Array, eye: Vector3) -> void:
	strand.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_tube(strand, way, eye, THICK, Vector2(0.0, 0.25), 6.1)
	strand.surface_end()


static func _tube(
	into: ImmediateMesh, way: PackedVector3Array, eye: Vector3, thick: float, strip: Vector2, often: float, begins := 0.0
) -> void:  # strip: which part of the picture lies round it, from and how wide; often: how many pictures on a metre; begins: at which height of it
	var long := 0.0
	var ring := []
	for i in way.size():
		var d := (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]).normalized()
		var x := d.cross(eye - way[i]).normalized()
		var y := x.cross(d)
		if i:
			long += way[i].distance_to(way[i - 1])
		var here := []
		for k in 7:
			var a := k * TAU / 6.0
			var n := x * cos(a) + y * sin(a)
			here.append([way[i] + n * thick, n, Vector2(strip.x + strip.y * k / 6.0, begins + long * often)])
		if i:
			for k in 6:
				for q: Array in [ring[k], ring[k + 1], here[k], ring[k + 1], here[k + 1], here[k]]:  # seen from outside they run with the clock
					into.surface_set_color(Color(0.74, 0.74, 0.73))
					into.surface_set_normal(q[1])
					into.surface_set_uv(q[2])
					into.surface_add_vertex(q[0])
		ring = here
