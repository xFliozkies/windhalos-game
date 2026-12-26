extends Node3D
## The light of a shard comes to whoever opens their hands.
## It lives in the stone as a shoal of splinters, each with the shape of the shard. One swims out first and waits between the hands.
## Then the others follow, from the tip downward: they wind round the stone and come in two arms to the hands.
## There the shards of light put themselves together to a new God Shard, the player's own: they gather round the first splinter, each turned as it will lie,
## draw together, the inner ones first, and a wave of light melts them into one. (Idea of the director, 2026-12-25.)
## Afterwards it sinks into the player, and comes out between the hands when they open. A further shard of the same color combines with it:
## it opens like a blossom, the new light fills its middle, and it closes, a little larger. (Decided by the director the same day.)
##   var light := RitualLight.new()
##   add_child(light)
##   light.camera = camera                           only for the player whose own hands are seen: then what is near them has the field of view of the hands
##   light.begin(stone, eye, left, right, holds)     once, when the hands open. stone: the GodShard; left, right: the palms; holds: how many shards the own one is made of, 0: there is none yet
##   light.show_at(t, clock, left, right, eye)       every frame, t from 0 to RitualLight.length(holds). It may stop and run back at any moment.
##                                                   For a further shard one more number: s, how far the own God Shard has come out
##   light.grow()                                    once, when the ritual is done and the player lets go. Then show_own from OWN back to 0: it sinks in
##   light.begin_own(eye, seat, holds)               the own God Shard without a ritual: once, when the hands open
##   light.show_own(s, clock, left, right, eye)      every frame without a ritual, s from 0 (inside the player) to OWN (between the hands), and back
##   WorkerThreadPool.add_task(RitualLight.prepare)  while the world loads: works out everything that does not change, once for all players
## Everything follows from t and s. Nothing is remembered between two frames, so friends who come late see the same.

const Pieces := preload("pieces.gd")
const Gestures := preload("res://figure/gestures.gd")
# The sound hangs on these seconds, and on when the petals close: whoever changes one here changes FIRST and FURTHER in sound/ritual/ritual_sound.gd too.
const LONG := 13.4  # seconds, the whole ritual
const GATHER := Vector2(8.00, 11.05)  # the shards of light arrive: the first one, the last one
const CLOSES := 11.20  # all are there and draw together
const MELTS := 11.52  # the last one has joined; now the wave of light melts them into one
const SKIPS := 1.3  # a further shard: the ritual begins here, because no splinter has to find the way. The own God Shard comes out instead
const OPENS := 4.9  # light runs up its seams, then it opens
const OWN := 2.3  # seconds from inside the player to between the hands
const WITHIN := 1.05  # so long only its light is seen
const WAKES := 0.6  # hands that open begin here: with the beat before it comes
const COUNT := 2000  # splinters in the shoal
const PIECES := 72  # about so many shards of light build the new God Shard; the splinters go up in them
const MORE := 40  # and so many new ones fit into the middle of the own God Shard
const TURNS := 1.5  # so far it turns while it is built
const PETAL := 0.23  # thickness of its petals, in its own space
const RIM := 0.72  # height of the foot in which they stand
const HOMES := 1024  # steps in which it is built
const APART := 0.36  # they float so much farther from the middle than they will lie
const AXIS := Vector3(0.33871, 0.94086, 0.0)
const FOOT := Vector3(-0.298, -0.55, 0.0)
const TALL := 3.7729
const INSIDE := 260
const SPLASH := 34
const WAY := 48  # points of one arm of the stream, the same number as in shoal.gdshaderinc
const TRAIL := 24  # points of the line behind the first splinter
const FIRST_WAY := 64  # points of its way
const FIRST_LANDS := 7.6  # about when the first crystals reach the new shard
const MIDDLE := Vector3(0.404, 1.40, 0.0)  # of the shard, in its own space
const COMES_OUT := 1.15  # the first splinter comes through the skin
const ARRIVES := 3.9  # and is between the hands
const TIMES := Vector4(4.1, 7.5, 1.75, 0.9)  # the others: the first leaves, the last leaves, seconds in the stream, seconds in the whirl
const SMALL := 0.165  # metres, height of the new shard (3 m in its own space), its pointed foot not counted
const HEART := 0.066  # metres, height of the first splinter while it waits in the middle of the new shard
const FIRST := 0.10  # metres, height of the first splinter
const HANDS_FOV := 50.0  # hands.gd
const RING := 1.12  # the ring in which they wind round the stone, as in shoal.gdshaderinc
const LEAVES := 0.90  # height at which they leave it
# The sides of the 3 m shard in its own space, the same as in faces.gdshaderinc and god_shard.gd. The last one is its cut foot in the ground.
const FACES: Array[Plane] = [
	Plane(-0.05619, 0.08276, 0.99498, 0.70317),
	Plane(-0.89667, 0.35492, 0.26461, 0.86925),
	Plane(-0.57977, 0.70860, 0.40218, 1.52278),
	Plane(0.18748, 0.54659, 0.81615, 1.77575),
	Plane(0.88036, -0.10154, 0.46330, 0.87679),
	Plane(-0.77637, 0.23912, -0.58315, 0.73744),
	Plane(0.88908, -0.15780, -0.42970, 0.71582),
	Plane(0.02567, -0.03071, -0.99920, 0.67891),
	Plane(-0.31936, 0.53776, -0.78027, 1.43343),
	Plane(0.88650, 0.22392, 0.40494, 1.52177),
	Plane(0.44453, 0.20517, -0.87195, 1.18293),
	Plane(0.0, -1.0, 0.0, 0.46667)
]

## How high the soil, a root or anything else stands at a place: func(x, z) -> float. The stream stays above it.
var ground := func(_x: float, _z: float) -> float: return 0.0
var camera: Camera3D
## How many of the splinters are there, 0 to 1. For weak graphics chips: the way, the colors and the small shard stay the same.
var part := 1.0:
	set(value):
		part = value
		for i in [1, 2]:
			if i < get_child_count():
				(get_child(i) as MultiMeshInstance3D).multimesh.visible_instance_count = roundi(COUNT * part)

var _here: String = get_script().resource_path.get_base_dir()
var _materials: Array[ShaderMaterial] = []
var _skin: ShaderMaterial
var _glass: ShaderMaterial
var _new: ShaderMaterial
var _worn: ShaderMaterial  # and as they carry it: it can be cracked (life/life.gd)
var wound := 0.0  # how badly, 0 to 1
var fresh := 0.0
var pulse := 0.0  # its beat, while they are hurt or in danger
var _parts: ShaderMaterial
var _front: ShaderMaterial
var _shine: ShaderMaterial
var _line: ShaderMaterial
var _stone: MeshInstance3D
var _seed := MeshInstance3D.new()  # the first splinter
var _own := MeshInstance3D.new()  # the new shard
var _pieces := MeshInstance3D.new()  # the shards of light it is built of
var _near := MeshInstance3D.new()  # when it opens like a blossom: the petals on the side of the eye
var _holds := 0
var _rest := Basis.IDENTITY  # how the own God Shard is turned between the hands; in a ritual before it is built
var _filled := PackedFloat32Array()  # part of the crystals that have landed, at 33 moments
var _filled_from := Vector2(7.5, 9.0)
var _glow := MeshInstance3D.new()
var _trail := MeshInstance3D.new()
var _words: Array[MeshInstance3D] = []  # the word of Kirren on its way to the stone, and behind it three weaker pictures of itself
var _word_look: ShaderMaterial
var _lamp := Lamp.new()
var _first := PackedVector3Array()  # the way of the first splinter, evenly spaced as the player sees it
var _eye := Vector3.ZERO
var _sight := Vector3.FORWARD
var _beside := Vector3.RIGHT
var _turning := 0.0  # part of the first splinter's way where it stops and looks
var _seat0 := Vector3.ZERO
var _deep := Vector3.ZERO
var _exit := Vector3.ZERO
var _face := Vector3.BACK
var _zoom := 1.0
var _settled := false


class Lamp:  # in the game no real light: ritual.gd hands it to the clothes and hands
	extends Node3D
	var light_energy := 0.0


func _init() -> void:
	top_level = true
	visible = false


static var _worked_out := {}  # numbers that do not change
static var _made := {}  # and what is made of them for the graphics card, the same for everybody


## The light between the hands at this moment: its place and how strong it is
func lamp() -> Array:
	return [_lamp.global_position, _lamp.light_energy if visible else 0.0]


## The colors of this God, as in look.gdshaderinc
func dye(colors: Dictionary) -> void:
	for k: String in colors:
		_tell(StringName(k), colors[k])


## Works out everything that does not change. Nothing here speaks to the graphics card, so it may run beside the game;
## if nobody has called it, it happens when the first light is added.
static func prepare() -> void:
	if not _worked_out.is_empty():
		return
	var it := {shoal = _crowd(COUNT, 7, true), inside = _crowd(INSIDE, 11, false), splash = _crowd(SPLASH, 5, false)}
	var sides := _sides()
	var faces := _faces(sides)
	it.sides = PackedVector4Array()
	for p in sides:
		it.sides.append(Vector4(p.x, p.y, p.z, p.d))
	it.solid = _solid(sides, faces)
	it.merge(_count_landings(it.shoal))
	var body: Array = []
	for i in sides.size():
		body.append([sides[i], faces[i]])
	it.first = _cut_pieces(body, it.shoal, it.landings)
	it.further = _cut_blossom(body, it.shoal, it.landings)
	_worked_out = it


## From these numbers to what the card can draw. Only in the main thread.
static func _make() -> void:
	if not _made.is_empty():
		return
	prepare()
	var it := _worked_out
	var square := _mesh(_square())
	var crowds: Array[MultiMesh] = [
		_instances(it.inside, square), _instances(it.shoal, _mesh(_strip(9))), _instances(it.shoal, square), _instances(it.splash, square)
	]
	_made = {crowds = crowds, square = square, trail = _mesh(_strip(TRAIL)), solid = _mesh(it.solid)}
	for ritual: String in ["first", "further"]:
		_made[ritual] = {
			pieces = _mesh(it[ritual].pieces),
			data = ImageTexture.create_from_image(it[ritual].data),
			homes = ImageTexture.create_from_image(it[ritual].homes)
		}


func _ready() -> void:
	_make()
	var everywhere := AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)  # the nodes stay at the origin, the stone is far away
	for i in 4:
		var n := MultiMeshInstance3D.new()
		n.multimesh = _made.crowds[i]
		n.material_override = _material(["inside", "tail", "splinter", "splash"][i], [1, 2, 3, 3][i])
		n.custom_aabb = everywhere
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
	_skin = _material("skin", 0)
	_glass = _material("crystal", -1)
	_parts = _material("piece", 0)
	_front = _material("piece", 1)
	_front.set_shader_parameter(&"only", 2)
	_new = _material("crystal", 1)
	_worn = _material("../life/heart", 1)
	_worn.set_shader_parameter(&"whole", 0.0)
	_shine = _material("glow", 2)
	_line = _material("trail", 2)
	_new.set_shader_parameter(&"whole", 0.0)
	_seed.mesh = _made.solid
	_own.mesh = _made.solid
	_seed.material_override = _glass
	_own.material_override = _new
	_pieces.material_override = _parts
	_near.material_override = _front
	_filled = _worked_out.filled
	_filled_from = _worked_out.filled_from
	_tell(&"sides", _worked_out.sides)
	_tell(&"filled", _filled)
	_tell(&"filled_from", _filled_from)
	_tell(&"opens", OPENS)
	_tell(&"closes", CLOSES)
	_tell(&"apart", APART)
	_glow.mesh = _made.square
	_glow.material_override = _shine
	_trail.mesh = _made.trail
	_trail.material_override = _line
	for n: MeshInstance3D in [_glow, _trail, _seed, _own, _pieces, _near]:
		n.layers = 1 if n in [_glow, _trail] else 2  # their own lamp shines on everything but the shards of light
		n.custom_aabb = everywhere
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
	add_child(_lamp)
	_word_look = _material("word", 2)
	var square := QuadMesh.new()
	for i in 4:
		var n := MeshInstance3D.new()
		n.mesh = square
		n.material_override = _word_look
		n.custom_aabb = everywhere
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visible = false
		add_child(n)
		_words.append(n)
	_take_shape()
	part = part


func _material(name_: String, order: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(_here + "/" + name_ + ".gdshader")
	m.render_priority = order
	_materials.append(m)
	return m


func _tell(what: StringName, value: Variant) -> void:
	for m in _materials:
		m.set_shader_parameter(what, value)


## The middle between the hands, a little above the palms.
static func seat_of(left: Vector3, right: Vector3) -> Vector3:
	return (left + right) * 0.5 + Vector3.UP * 0.045


## How many seconds the ritual takes. holds: how many shards the own God Shard is made of already.
static func length(holds := 0) -> float:
	return LONG - SKIPS if holds else LONG


## The size of an own God Shard that is made of so many. It grows with each, a little less every time: so it always fits between the hands.
static func size_of(holds: int) -> float:
	return 1.0 + 0.62 * (1.0 - exp(-maxf(holds - 1.0, 0.0) / 3.2))


## s: above 0 the own God Shard is out already, then it stays as it lies.
func begin(stone: MeshInstance3D, eye: Vector3, left: Vector3, right: Vector3, holds := 0, s := 0.0) -> void:
	_stone = stone
	if s == 0.0:
		_rest = Basis(Vector3.UP, -TURNS) * stone.global_basis.orthonormalized()  # at the end it is turned like the large one
	_exit = stone.get(&"exit_point")
	_face = stone.get(&"exit_normal")
	_deep = _exit - _face * 0.75 * stone.global_basis.get_scale().y / 1.25
	var veil: Variant = (stone.material_override as ShaderMaterial).get_shader_parameter(&"veil_map")
	_skin.set_shader_parameter(&"veil_map", veil)
	for m: ShaderMaterial in [_glass, _new, _worn, _parts, _front]:
		m.set_shader_parameter(&"veil_map", veil)
	stone.material_overlay = _skin
	_settled = false
	_holds = holds
	_take_shape()
	_lay_ways(eye, left, right)


## The ritual is done: now the own God Shard is made of one more.
func grow() -> void:
	_holds += 1
	_rest = Basis(Vector3.UP, TURNS) * _rest


## The own God Shard without a ritual. seat: between the hands.
func begin_own(eye: Vector3, seat: Vector3, holds: int) -> void:
	var way := seat - eye
	_rest = Basis(Vector3.UP, atan2(-way.x, -way.z) - 0.2)  # its finest side to the player
	_holds = holds
	_zoom = _zoom_now()


func _zoom_now() -> float:
	return tan(deg_to_rad(camera.fov) * 0.5) / tan(deg_to_rad(HANDS_FOV) * 0.5) if camera else 1.0


## Which pieces there are: only new ones, or the petals of the own God Shard and new ones for its middle.
func _take_shape() -> void:
	var it: Dictionary = _made.further if _holds else _made.first
	_pieces.mesh = it.pieces
	_near.mesh = it.pieces
	_tell(&"pieces", it.data)
	_tell(&"homes", it.homes)
	_tell(&"middle_", FOOT + AXIS * RIM if _holds else MIDDLE)
	_tell(&"modest", pow(size_of(_holds + 1), -1.0) if _holds else 1.0)
	_parts.set_shader_parameter(&"only", 1 if _holds else 0)


func _lay_ways(eye: Vector3, left: Vector3, right: Vector3) -> void:
	_zoom = _zoom_now()
	var to := _stone.global_transform
	var inside := to.affine_inverse()
	var f := inside * eye
	var front := Vector2(f.x, f.z).normalized()
	_tell(&"stone", Projection(to))
	_tell(&"leave", inside * _exit)
	_tell(&"face", (inside.basis * _face).normalized())
	_tell(&"from_", _exit)
	_tell(&"out_way", _face)
	_tell(&"front", front)
	_tell(&"times", TIMES)
	_tell(&"zoom", _zoom)
	_tell(&"pour", 0.13 * _zoom * size_of(_holds) if _holds else 0.0)
	_seat0 = seat_of(left, right)
	_eye = eye
	_sight = ((_exit - eye) * Vector3(1.0, 0.0, 1.0)).normalized()
	_beside = _sight.cross(Vector3.UP)  # to the right, as the player sees it
	var places := PackedVector4Array()
	var banks := PackedVector4Array()
	_side_arm(to, front, -1.25, left, places, banks)
	_side_arm(to, front, -0.40, right, places, banks)
	# The last light: straight from the place where the first splinter came out, in a low arc.
	var a := _seen(_exit)
	var z := _seen(_seat0)
	_curve(
		[
			a,
			a.lerp(z, 0.22) + Vector3(0.0, 0.10, 0.0),
			a.lerp(z, 0.55) + Vector3(0.0, 0.13, 0.0),
			a.lerp(z, 0.84) + Vector3(0.0, 0.06, 0.0),
			z
		],
		[0.10, 0.20, 0.15, 0.055 * _zoom, 0.02 * _zoom],
		_seen(_exit + _face * 0.2) - a,
		places,
		banks
	)
	_tell(&"stream", places)
	_tell(&"bank", banks)
	# The first one: out and far to the left, down over the left hand, through between both, up on the other side; there it stops before the face,
	# then it sinks between the hands. In the picture that is one line that turns in on itself.
	var l := _seen(left)
	var r := _seen(right)
	var half := (r.x - l.x) * 0.5
	var line: Array[Vector3] = [
		a,
		Vector3(l.x * 0.55, lerpf(a.y, z.y, -0.08), lerpf(a.z, z.z, 0.24)),
		Vector3(l.x * 0.90, lerpf(a.y, z.y, 0.30), lerpf(a.z, z.z, 0.48)),
		Vector3(z.x - half * 0.35, lerpf(a.y, z.y, 0.86), lerpf(a.z, z.z, 0.70)),
		Vector3(z.x + half * 0.38, lerpf(a.y, z.y, 0.66), lerpf(a.z, z.z, 0.84)),
		Vector3(z.x + half * 0.42, lerpf(a.y, z.y, 0.12), lerpf(a.z, z.z, 0.91)),
		Vector3(z.x + half * 0.10, lerpf(a.y, z.y, 0.02), lerpf(a.z, z.z, 0.95)),
		z
	]
	var curve := Curve3D.new()
	curve.bake_interval = 0.02
	for i in line.size():
		var before := line[maxi(i - 1, 0)]
		var after := line[mini(i + 1, line.size() - 1)]
		var way := (after - before).normalized() if i else Vector3(half * 0.25, half * 0.45, -half * 0.5).normalized()  # it comes out toward the player and swings round
		curve.add_point(line[i], -way * line[i].distance_to(before) * 0.36, way * line[i].distance_to(after) * (0.36 if i else 0.55))
	var length := curve.get_baked_length()
	_turning = curve.get_closest_offset(line[6]) / length
	_first.resize(FIRST_WAY)
	for i in FIRST_WAY:
		_first[i] = _over_ground(_from_seen(curve.sample_baked(length * i / (FIRST_WAY - 1), true)), 0.25)


## A place as the player sees it: to the right and up for one metre of distance, and the distance (half its logarithm).
## A curve that is smooth here is smooth in the picture, wherever the player stands.
func _seen(p: Vector3) -> Vector3:
	var v := p - _eye
	var far := maxf(v.dot(_sight), 0.05)
	return Vector3(v.dot(_beside) / far, v.y / far, 0.5 * log(far))


func _from_seen(q: Vector3) -> Vector3:
	var far := exp(q.z * 2.0)
	return _eye + (_sight + _beside * q.x + Vector3.UP * q.y) * far


func _over_ground(p: Vector3, high: float) -> Vector3:
	return Vector3(p.x, maxf(p.y, ground.call(p.x, p.z) + high), p.z)


## An arm of the stream: from the ring round the stone in a wide arc to the side, over the tips of the fingers, down into the palm and to the middle.
func _side_arm(to: Transform3D, front: Vector2, angle: float, palm: Vector3, places: PackedVector4Array, banks: PackedVector4Array) -> void:
	var across := Vector2(front.y, -front.x)
	var d := front * cos(angle) + across * sin(angle)
	var w := across * cos(angle) - front * sin(angle)
	var from: Vector3 = to * (Vector3(0.36 * LEAVES - 0.10, LEAVES, 0.0) + Vector3(d.x, 0.0, d.y) * RING)
	var way := (to.basis * Vector3(w.x, 0.0, w.y)).normalized()
	var a := _seen(from)
	var h := _seen(palm)
	var z := _seen(_seat0)
	var high := a.y + 0.045
	_curve(
		[
			a,
			Vector3(lerpf(a.x, h.x, 0.62), high, lerpf(a.z, h.z, 0.24)),
			Vector3(h.x * 1.16, high - 0.02, lerpf(a.z, h.z, 0.60)),
			Vector3(h.x * 1.07, lerpf(high, h.y, 0.24), lerpf(a.z, h.z, 0.90)),
			Vector3(h.x * 0.94, h.y + 0.01, h.z - 0.01),
			z - Vector3(0.0, 0.03, 0.0)
		],
		[0.22, 0.30, 0.22, 0.075 * _zoom, 0.040 * _zoom, 0.03 * _zoom],
		_seen(from + way * 0.2) - a,
		places,
		banks
	)


## Knots as the player sees them; the places come out in the world.
func _curve(knots: Array[Vector3], halves: Array[float], start: Vector3, places: PackedVector4Array, banks: PackedVector4Array) -> void:
	var curve := Curve3D.new()
	curve.bake_interval = 0.02
	for i in knots.size():
		var before := knots[maxi(i - 1, 0)]
		var after := knots[mini(i + 1, knots.size() - 1)]
		var way := (after - before).normalized() if i else start.normalized()
		curve.add_point(knots[i], -way * knots[i].distance_to(before) * 0.36, way * knots[i].distance_to(after) * 0.36)
	var length := curve.get_baked_length()
	var passed: Array[float] = []
	for k in knots:
		passed.append(curve.get_closest_offset(k))
	for i in WAY:
		var s := float(i) / (WAY - 1)
		var u := lerpf(s, 1.0 - pow(1.0 - s, 1.6), 0.35) * length  # a little slower before the hands
		var p := _from_seen(curve.sample_baked(u, true))
		var q := _from_seen(curve.sample_baked(minf(u + 0.02, length), true)) - _from_seen(curve.sample_baked(maxf(u - 0.02, 0.0), true))
		var k := 0
		while k < knots.size() - 2 and u > passed[k + 1]:
			k += 1
		var wide: float = lerpf(halves[k], halves[k + 1], smoothstep(passed[k], passed[k + 1], u))
		p = _over_ground(p, 0.08 + wide * 0.6)
		var bank := q.normalized().cross(Vector3.UP).normalized()
		places.append(Vector4(p.x, p.y, p.z, wide))
		banks.append(Vector4(bank.x, bank.y, bank.z, 0.0))


## Where the first splinter is. Before it comes out it is deep in the stone.
func _first_at(t: float, shift: Vector3) -> Vector3:
	if t < COMES_OUT:
		return _deep.lerp(_exit, smoothstep(0.25, COMES_OUT, t) * 0.6 + 0.4 * pow(clampf((t - 0.25) / (COMES_OUT - 0.25), 0.0, 1.0), 2.0))
	var x := clampf((t - COMES_OUT) / (ARRIVES - COMES_OUT), 0.0, 1.0)
	var u := _turning * (0.55 * clampf(x / 0.78, 0.0, 1.0) + 0.45 * smoothstep(0.0, 0.84, x))  # quick, then it slows down and looks
	u += (1.0 - _turning) * smoothstep(0.76, 1.0, x)
	var k := u * (FIRST_WAY - 1)
	var i := clampi(int(k), 1, FIRST_WAY - 3)
	return _first[i].cubic_interpolate(_first[i + 1], _first[i - 1], _first[i + 2], k - i) + shift * smoothstep(0.35, 1.0, u)


## Put a place inside the stone on its face, where the eye sees it through the glass.
func _through_glass(p: Vector3, eye: Vector3) -> Vector3:
	var high := (p - _exit).dot(_face)
	if high >= 0.0:
		return p
	var e := (eye - _exit).dot(_face)
	return eye + (p - eye) * (e / (e - high)) + _face * 0.004


## The hands are drawn with their own field of view: this is where a lamp must be, so that it shines on them from the place where one sees it.
func _beside_hands(p: Vector3) -> Vector3:
	if not camera:
		return p
	var c := camera.global_transform.affine_inverse() * p
	var near := 1.0 - smoothstep(0.8, 1.6, -c.z)
	var k := lerpf(1.0, 1.0 / _zoom, near)
	return camera.global_transform * Vector3(c.x * k, c.y * k, c.z)


## s: how far the own God Shard has come out. If it is left out, it comes out with the beginning of the ritual.
func show_at(t: float, clock: float, left: Vector3, right: Vector3, eye: Vector3, s := -1.0) -> void:
	visible = t > 0.0
	if not visible:
		if _stone:
			_stone.material_overlay = null
		return
	for n in _words:
		n.visible = false
	var further := _holds > 0
	if not _settled and t > (2.2 if further else 0.9):
		_settled = true  # now the hands are where they will stay
		_lay_ways(eye, left, right)
	if not further:
		s = OWN
	elif s < 0.0:
		s = comes_out(t)
	t += SKIPS if further else 0.0  # from here on the clock of the first ritual
	# What has nothing to do at this moment is not drawn.
	_stone.material_overlay = _skin if t < TIMES.y + 0.05 else null
	var shoal := t > TIMES.x - 0.5 and t < _filled_from.x + 32.0 / _filled_from.y + 0.4
	var sparks := absf(t - MELTS - 0.7) < 0.9 or not further and absf(t - COMES_OUT - 0.7) < 0.9
	for i in 4:
		(get_child(i) as Node3D).visible = [t < TIMES.y + 0.05, shoal, shoal, sparks][i]
	var seat := seat_of(left, right)
	var shift := seat - _seat0
	var built := _built(t)
	var landed := 1.0 if further else smoothstep(ARRIVES - 0.8, ARRIVES, t)
	var here := _first_at(t, shift) if t < ARRIVES and not further else seat
	var beat := 0.5 + 0.5 * sin(clock * 2.6)
	var grown := lerpf(size_of(_holds), size_of(_holds + 1), smoothstep(FIRST_LANDS, CLOSES, t)) if further else 1.0
	# The first splinter: it turns while it flies, waits in the middle, and dissolves in the new shard. When that opens, one sees it again.
	var size := lerpf(FIRST, HEART * grown, landed) * _zoom * smoothstep(COMES_OUT - 0.12, COMES_OUT + 0.35, t)
	var axes := Basis(Vector3.UP, TURNS - 3.0 + t * 0.9 + 0.16 * sin(clock * 0.6)) * _rest * Basis(Vector3.BACK, 0.245)
	var gone := smoothstep(MELTS + 0.25, MELTS + 0.7, t)
	_seed.visible = t > (OPENS if further else COMES_OUT - 0.1) and gone < 1.0
	_seed.global_transform = Transform3D(axes.scaled(Vector3.ONE * maxf(size, 0.001) / 3.0), here - axes * MIDDLE * size / 3.0)
	var open := smoothstep(OPENS + 0.3, OPENS + 1.3, t) if further else 0.0
	_glass.set_shader_parameter(&"heart", 0.85 + 0.3 * beat + 1.1 * open)
	_glass.set_shader_parameter(&"there", (1.0 - gone) * (smoothstep(OPENS, OPENS + 0.5, t) if further else 1.0))
	# The new shard: it turns slowly while it is built and comes to rest in the direction of the large one.
	var wave := -1.0
	if t > MELTS:
		wave = lerpf(-0.05, 1.12, clampf((t - MELTS) / 0.75, 0.0, 1.0))
	elif further and t < OPENS + 0.75:
		wave = lerpf(1.12, -0.35, clampf((t - OPENS) / 0.75, 0.0, 1.0))  # from the foot upward: behind it one sees the seams
	var calls := _bump(t, 3.15, 0.16) + _bump(t, ARRIVES + 0.05, 0.16) if further else 0.0  # it calls, the stone answers, then both beat
	calls *= smoothstep(OWN - 0.4, OWN - 0.1, s)
	var own := _put_own(s, clock, seat, eye, grown, TURNS * smoothstep(FIRST_LANDS, MELTS, t), calls)
	_carried(further and t < MELTS)
	_own.visible = t > MELTS or further and t < OPENS + 0.75 and s > WITHIN + 0.02
	_pieces.visible = t > (OPENS if further else TIMES.x) and wave < 1.05
	_near.visible = further and _pieces.visible
	_tell(&"wave", wave)
	for m: ShaderMaterial in [_parts, _front]:
		m.set_shader_parameter(&"heart", 0.85 + 0.3 * beat)
	_new.set_shader_parameter(&"reach", lerpf(0.45, 1.0, smoothstep(MELTS + 0.1, MELTS + 0.9, t)) if t > MELTS else 1.0)
	var last := smoothstep(CLOSES + 0.1, MELTS + 0.1, t) * (1.0 - smoothstep(MELTS + 0.5, LONG, t))
	var full := lerpf(built * 0.6, 1.0, smoothstep(MELTS, MELTS + 0.8, t))
	if further:
		full = maxf(full, 1.0 - smoothstep(OPENS + 0.2, OPENS + 1.2, t))
		last += 1.4 * _bump(t, OPENS + 0.95, 0.30)  # light that was closed in
	if not further or t > OPENS:
		_glow.global_position = _through_glass(here, eye)
		var out := smoothstep(0.35, COMES_OUT + 0.1, t)
		var far := 1.0 - smoothstep(COMES_OUT + 0.6, ARRIVES - 0.4, t)
		_shine.set_shader_parameter(&"before", 0.09 * lerpf(1.0, _zoom, landed))
		_shine.set_shader_parameter(&"radius", lerpf(lerpf(0.42, 0.19 * _zoom, landed), 0.30 * _zoom, full) * grown * lerpf(0.4, 1.0, out))
		_shine.set_shader_parameter(&"strength", out * lerpf(0.55, 2.0, far) * (0.9 + 0.2 * beat) + 0.06 * full + 0.20 * last)
		_shine.set_shader_parameter(&"core", lerpf(0.085, 0.13, far))  # a star in the middle of the glass: the first splinter itself
		var star := lerpf(0.26, 1.5, far * far) * (1.0 - 0.75 * full) * (0.85 + 0.3 * beat) + 0.12 * last + 0.18 * open * (1.0 - full)
		_shine.set_shader_parameter(&"star", out * star)
		_lamp.global_position = _beside_hands(here + Vector3.UP * 0.05)
		_lamp.light_energy = smoothstep(COMES_OUT - 0.2, COMES_OUT + 0.3, t) * lerpf(0.50, 0.52, full) + 0.16 * last
	_trail.visible = t > COMES_OUT and t < ARRIVES + 0.8 and not further
	if _trail.visible:
		var way := PackedVector3Array()
		for i in TRAIL:
			way.append(_first_at(maxf(t - i * 0.034, COMES_OUT), shift))
		_line.set_shader_parameter(&"way", way)
		_line.set_shader_parameter(&"strength", 0.85 * (1.0 - smoothstep(ARRIVES, ARRIVES + 0.8, t)))
	_tell(&"seat", seat)
	_tell(&"seat_turn", own)
	_tell(&"seat_shift", shift)
	_tell(&"now", t)
	_tell(&"clock", clock)
	_tell(&"drain", clampf((t - TIMES.x) / (TIMES.y - TIMES.x), 0.0, 1.0))
	_tell(&"awake", smoothstep(SKIPS, SKIPS + 0.9, t) if further else 1.0)
	_tell(&"out_since", -1.0 if further else t - COMES_OUT)
	_tell(&"joined", t - MELTS + 0.10)
	_tell(&"seat_way", (own * AXIS).normalized())
	_tell(&"answer", t - ARRIVES)


## The word between the hands and on its way. x: seconds since the hands began (WRITES, PUSHES, STRIKES in gestures.gd). After show_seals
func show_word(x: float, stone: MeshInstance3D, left: Vector3, right: Vector3, eye: Vector3) -> void:
	var on := x > Gestures.WRITES and x < Gestures.STRIKES + 0.40
	for n in _words:
		n.visible = on
	if not on:
		return
	visible = true
	for k: StringName in [&"word_map", &"veil_map"]:
		_word_look.set_shader_parameter(k, (stone.material_override as ShaderMaterial).get_shader_parameter(k))
	var goal: Transform3D = stone.word
	goal.origin += goal.basis.z.normalized() * 0.008
	var seat := (left + right) * 0.5 + Vector3.UP * 0.035
	var away := (eye - seat).normalized()
	var side := Vector3.UP.cross(away).normalized()
	var high := 0.17 * _zoom_now() * (0.85 + 0.15 * smoothstep(Gestures.WRITES, Gestures.PUSHES, x))
	var held := Transform3D(Basis(side * high * 140.0 / 240.0, away.cross(side) * high, away), seat)
	var flies := x > Gestures.PUSHES
	var landed := smoothstep(Gestures.STRIKES + 0.02, Gestures.STRIKES + 0.26, x)  # its light goes over into the cut
	for i in 4:
		var u := clampf((x - i * 0.022 - Gestures.PUSHES) / (Gestures.STRIKES - Gestures.PUSHES), 0.0, 1.0)
		var k := flown(u)
		var a := held.basis.orthonormalized().get_rotation_quaternion().slerp(
			goal.basis.orthonormalized().get_rotation_quaternion(), smoothstep(0.1, 1.0, u)
		)
		var size := held.basis.get_scale().lerp(goal.basis.get_scale(), pow(k, 0.8))
		var n := _words[i]
		n.visible = i == 0 or flies and landed == 0.0
		n.global_transform = Transform3D(Basis(a) * Basis.from_scale(Vector3(size.x, size.y, 1.0)), held.origin.lerp(goal.origin, k))
		n.set_instance_shader_parameter(&"written", smoothstep(Gestures.WRITES, Gestures.HELD - 0.02, x))
		n.set_instance_shader_parameter(&"strength", [1.0, 0.45, 0.25, 0.12][i] * (1.0 - landed))
		n.set_instance_shader_parameter(&"moment", x)
	if flies:  # its light flies with it, and bursts on the stone
		var at := _words[0].global_position
		var hit := smoothstep(Gestures.STRIKES - 0.05, Gestures.STRIKES + 0.03, x)
		_glow.visible = true
		_glow.global_position = at
		_shine.set_shader_parameter(&"before", 0.7 * hit)
		_shine.set_shader_parameter(&"radius", lerpf(0.30 * _zoom_now(), 1.9, hit * hit))
		_shine.set_shader_parameter(&"strength", (0.5 + 1.5 * hit) * (1.0 - landed) * (1.0 - landed))
		_shine.set_shader_parameter(&"star", 0.5 * hit * (1.0 - landed))


## Part of its way to the stone that the word has flown, u: part of the seconds of its flight
static func flown(u: float) -> float:
	return u * u * (0.45 + 0.55 * u)


## Before the ritual the hands make their seals: a light between them flashes up with each one. power: 0 to 1
func show_seals(power: float, left: Vector3, right: Vector3) -> void:
	visible = power > 0.01
	if _stone:
		_stone.material_overlay = null
	if not visible:
		return
	for n: Node3D in get_children():
		n.visible = n in [_glow, _lamp]
	_zoom = _zoom_now()
	var seat := (left + right) * 0.5
	_glow.global_position = seat
	_shine.set_shader_parameter(&"before", -0.30)  # behind the hands: it is flat, between them one would see where it cuts through the gloves
	_shine.set_shader_parameter(&"radius", (0.28 + 0.21 * power) * _zoom)
	_shine.set_shader_parameter(&"strength", 1.1 * power)
	_shine.set_shader_parameter(&"core", 0.10)
	_shine.set_shader_parameter(&"star", 0.5 * power * power)
	_lamp.global_position = _beside_hands(seat)
	_lamp.light_energy = 0.2 * power  # it is very near to the palms


## The own God Shard alone. s: 0 it is inside the player and nothing is to be seen, up to WITHIN only its light, OWN: it lies between the hands.
func show_own(s: float, clock: float, left: Vector3, right: Vector3, eye: Vector3) -> void:
	visible = s > 0.0
	if _stone:
		_stone.material_overlay = null
	if not visible:
		return
	for n: Node3D in get_children():
		n.visible = n in [_own, _glow, _lamp]
	_tell(&"wave", 1.12)
	_carried(true)
	_put_own(s, clock, seat_of(left, right), eye, size_of(_holds), 0.0, 0.0)
	_own.visible = s > WITHIN + 0.02


## The shard they carry in the chest, with its cracks; or the one that is just being made of light.
func _carried(yes: bool) -> void:
	var glass: Mesh = load("res://life/glass.gd").made() if yes else _made.solid
	if _own.mesh != glass:
		_own.mesh = glass
		_own.material_override = _worn if yes else _new
	if yes:
		_own.set_instance_shader_parameter(&"wound", wound)
		_own.set_instance_shader_parameter(&"fresh", fresh)
		_own.set_instance_shader_parameter(&"beat", pulse)


## Between the hands it lies, turned like the large one. From there it comes close, its point toward the player, and sinks into the chest; outward it is the same way.
## Its light and its lamp go with it. Returns its axes in its present size.
func _put_own(s: float, clock: float, seat: Vector3, eye: Vector3, grown: float, turned: float, calls: float) -> Basis:
	var x := clampf((OWN - s) / (OWN - WITHIN), 0.0, 1.0)
	var place := seat
	var axes := Basis(Vector3.UP, turned + 0.12 * sin(clock * 0.5)) * _rest * Basis(Vector3.BACK, 0.245)
	if x > 0.0:
		var ahead := ((seat - eye) * Vector3(1.0, 0.0, 1.0)).normalized()
		var chest := eye + ahead * 0.10 + Vector3.DOWN * 0.40
		var leaves := seat + Vector3.UP * 0.05 * _zoom - ahead * 0.02
		place = seat.bezier_interpolate(leaves, chest + ahead * 0.24 + Vector3.UP * 0.20, chest, x * x * (1.9 - 0.9 * x))
		axes = Basis(ahead.cross(Vector3.UP), 1.15 * smoothstep(0.0, 0.8, x)) * axes
	var own := axes.scaled(Vector3.ONE * SMALL * _zoom * grown / 3.0 * lerpf(1.0, 0.5, smoothstep(0.45, 1.0, x)))
	_own.global_transform = Transform3D(own, place - own * MIDDLE)
	var beat := 0.5 + 0.5 * sin(clock * 2.6)
	var inside := beats(s)
	for m: ShaderMaterial in [_new, _worn]:
		m.set_shader_parameter(&"heart", 0.85 + 0.3 * beat + 0.8 * calls + 0.6 * x)
		m.set_shader_parameter(&"there", 1.0 - smoothstep(0.80, 1.0, x))
	_glow.global_position = place
	_shine.set_shader_parameter(&"before", 0.09 * _zoom)
	_shine.set_shader_parameter(&"radius", 0.30 * _zoom * grown)
	var outside := (0.55 * (0.9 + 0.2 * beat) + 0.06) * (1.0 - smoothstep(0.75, 1.0, x))
	_shine.set_shader_parameter(&"strength", outside + 0.25 * calls + 0.9 * inside)
	_shine.set_shader_parameter(&"core", 0.085)
	_shine.set_shader_parameter(&"star", 0.065 * (0.85 + 0.3 * beat) * (1.0 - x) + 0.08 * calls)
	_lamp.global_position = _beside_hands(place + Vector3.UP * 0.05)
	_lamp.light_energy = 0.52 * (1.0 - 0.9 * smoothstep(0.05, 0.7, x)) * (1.0 - smoothstep(0.7, 1.0, x)) + 0.18 * calls + 0.55 * inside
	return own


## How far the own God Shard has come out at the second t of the ritual for a further shard, when it was inside the player before.
static func comes_out(t: float) -> float:
	return minf(WAKES + t * 1.2, OWN)


## Is the own God Shard whole at this second? Then it may sink into the player when they break off.
static func is_closed(t: float) -> bool:
	return t < OPENS - SKIPS


## The heart of the player: two beats of light after the own God Shard has sunk in, the second one weaker. Before it comes out only the strong one.
static func beats(s: float) -> float:
	return _bump(s, 0.90, 0.13) + 0.55 * _bump(s, 0.28, 0.13)


static func _bump(x: float, middle: float, wide: float) -> float:
	return exp(-pow((x - middle) / wide, 2.0))


## How far the stone has turned gray, 0 to 1: for "drain" of the GodShard.
static func drained(t: float, holds := 0) -> float:
	return clampf((t + (SKIPS if holds else 0.0) - TIMES.x) / (TIMES.y - TIMES.x), 0.0, 1.0)


## How much of its light the stone still shows, for "life" of the GodShard: it draws all of it into one point before the first splinter leaves.
static func shown(t: float, holds := 0) -> float:
	return 1.0 if holds else 1.0 - 0.62 * smoothstep(0.10, 0.85, t) * (1.0 - smoothstep(COMES_OUT - 0.05, COMES_OUT + 1.3, t))


## The breath of the stone, -1 to 1: it holds its breath, then draws its light together, and answers when the first splinter has arrived.
static func breath(t: float, holds := 0) -> float:
	if holds:  # it sees the own God Shard, holds its breath, answers its beat, then both beat together
		t += SKIPS
		return -0.6 * smoothstep(1.8, 2.4, t) * (1.0 - smoothstep(2.9, 3.3, t)) + _bump(t, 3.55, 0.17) + _bump(t, ARRIVES + 0.05, 0.18)
	var hush := smoothstep(0.0, 0.45, t) * (1.0 - smoothstep(0.55, 1.1, t))
	var come := smoothstep(0.6, 1.1, t) * (1.0 - smoothstep(1.3, 2.2, t))
	var answer := smoothstep(ARRIVES, ARRIVES + 0.35, t) * (1.0 - smoothstep(ARRIVES + 0.5, ARRIVES + 1.6, t))
	return -0.8 * hush + 0.7 * come + answer


# ---- what the parts are made of
const EACH := 20  # numbers for one instance: three rows of its transform, color, own numbers


## The numbers of a crowd: birth place and way out of the stone in the first two columns, all others are random.
static func _crowd(count: int, from: int, on_stone: bool) -> PackedFloat32Array:
	var all := PackedFloat32Array()
	all.resize(count * EACH)
	var dice := RandomNumberGenerator.new()
	dice.seed = from
	for i in count:
		var born := _on_stone(dice) if on_stone else [Vector3.ZERO, Vector3.UP]
		var k := i * EACH
		for row in 3:
			all[k + row * 4] = born[0][row]
			all[k + row * 4 + 1] = born[1][row]
			all[k + row * 4 + 2] = 1.0
			all[k + row * 4 + 3] = dice.randf()
		for j in 8:
			all[k + 12 + j] = dice.randf()
	return all


static func _birth(crowd: PackedFloat32Array, i: int) -> Vector3:
	return Vector3(crowd[i * EACH], crowd[i * EACH + 4], crowd[i * EACH + 8])


static func _way_out(crowd: PackedFloat32Array, i: int) -> Vector3:
	return Vector3(crowd[i * EACH + 1], crowd[i * EACH + 5], crowd[i * EACH + 9])


static func _four(crowd: PackedFloat32Array, i: int, from: int) -> Color:  # COLOR begins at 12, INSTANCE_CUSTOM at 16
	return Color(crowd[i * EACH + from], crowd[i * EACH + from + 1], crowd[i * EACH + from + 2], crowd[i * EACH + from + 3])


static func _instances(crowd: PackedFloat32Array, mesh: Mesh) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.use_custom_data = true
	m.mesh = mesh
	m.instance_count = crowd.size() / EACH
	m.buffer = crowd
	return m


## A random place on the sides of the stone, everywhere equally thick, and the way out of the stone there.
static func _on_stone(dice: RandomNumberGenerator) -> Array:
	while true:
		var h := dice.randf_range(0.12, 2.92)
		var a := dice.randf_range(0.0, TAU)
		var from := Vector3(0.36 * h - 0.10, h, 0.0)
		var way := Vector3(cos(a), 0.0, sin(a))
		var far := INF
		var face := FACES[0]
		for f in FACES:
			var k := f.normal.dot(way)
			if k > 0.001 and (f.d - f.normal.dot(from)) / k < far:
				far = (f.d - f.normal.dot(from)) / k
				face = f
		if far > 0.0 and dice.randf() * 1.3 < far / maxf(face.normal.dot(way), 0.3):
			return [from + way * far, face.normal]
	return []


## The sides of a shard that floats: the same as the large one, but it ends in a point below too.
static func _sides() -> Array[Plane]:
	var all: Array[Plane] = FACES.slice(0, 11)
	var foot := Vector3(-0.298, -0.55, 0.0)
	for f: Array in [[0.61, 0.70, 0.0], [1.92, 0.66, 0.05], [3.14, 0.73, 0.02], [4.36, 0.64, 0.06], [5.59, 0.71, 0.03]]:  # angle, how far it looks down, how far from the point
		var flat_: float = sqrt(1.0 - f[1] * f[1])
		var n := Vector3(cos(f[0]) * flat_, -f[1], sin(f[0]) * flat_)
		all.append(Plane(n, n.dot(foot) + f[2]))
	return all


## The corners of every face, one polygon for each side.
static func _faces(sides: Array[Plane]) -> Array[PackedVector3Array]:
	var all: Array[PackedVector3Array] = []
	for one in sides:
		var u := one.normal.cross(Vector3.UP if absf(one.normal.y) < 0.9 else Vector3.RIGHT).normalized() * 9.0
		var w := one.normal.cross(u)
		var m := one.normal * one.d
		var face := PackedVector3Array([m + u + w, m + u - w, m - u - w, m - u + w])
		for other in sides:
			if other != one:
				face = Geometry3D.clip_polygon(face, other)
		all.append(face)
	return all


## The body between these sides, every face flat. UV.x: number of the side.
static func _solid(sides: Array[Plane], faces: Array[PackedVector3Array]) -> Array:
	var v := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for k in sides.size():
		var n := sides[k].normal
		var face := faces[k]
		var first := v.size()
		for i in face.size():
			v.append(face[i])
			normals.append(n)
			uv.append(Vector2(k, 0.0))
			if i > 1:
				var back := (face[i - 1] - face[0]).cross(face[i] - face[0]).dot(n) > 0.0  # Godot wants the front clockwise
				ix.append_array([first, first + i, first + i - 1] if back else [first, first + i - 1, first + i])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = ix
	return a


# ---- how the new shard is put together
## Its body is cut into long shards. The inner ones come first, the tip last. Each flies like the splinter of the shoal that arrives at the same moment.
static func _cut_pieces(body: Array, shoal: PackedFloat32Array, landings: PackedVector2Array) -> Dictionary:
	var dice := RandomNumberGenerator.new()
	dice.seed = 23
	var all: Array = []
	for one: Array in Pieces.cut(body, AXIS, PIECES, 5):
		var q: Vector3 = one[1] - MIDDLE
		var up := q.dot(AXIS)
		var top := -INF
		for f: Array in one[0]:
			for p: Vector3 in f[1]:
				top = maxf(top, p.dot(AXIS))
		var is_tip := top > (FOOT.dot(AXIS) + TALL) - 0.02
		one.append(9.0 if is_tip else Vector2(up / 1.9, (q - AXIS * up).length() / 0.85).length() + 0.14 * dice.randf())
		all.append(one)
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[3] < b[3])
	return _tell_pieces(all, [], shoal, landings)


## A further shard: the foot, six petals and the tip are the own God Shard, only its middle is new. The petals are cut off one after the other,
## three wide ones and three narrow ones between them, as in a lily.
static func _cut_blossom(body: Array, shoal: PackedFloat32Array, landings: PackedVector2Array) -> Dictionary:
	var rim := FOOT + AXIS * RIM
	var halves := Pieces.split(body, Plane(AXIS, rim))
	var old: Array = [[halves[0], 3, 0.0, Vector3.ZERO, Vector3.UP, 0.0, 0.70]]  # body, kind, how wide it opens, hinge, which way, how late, when it closes
	var rest: Array = halves[1]
	for k: Array in [[0, 0.4], [5, 0.8], [6, 0.0], [4, 0.2], [1, 0.6], [7, 1.0]]:  # side of the shard, its turn to open
		var side: Plane = FACES[k[0]]
		var wall := Plane(side.normal, side.d - PETAL)
		var way := (side.normal - AXIS * side.normal.dot(AXIS)).normalized()
		halves = Pieces.split(rest, wall)
		rest = halves[0]
		var hinge := rim + way * (-wall.distance_to(rim) / side.normal.dot(way) + 0.06)
		old.append([halves[1], 1, 0.82 if old.size() < 4 else 0.58, hinge, way, k[1], 1.05 - 0.5 * k[1]])
	halves = Pieces.split(rest, Plane((AXIS + Vector3(0.2, 0.0, 0.25)).normalized(), FOOT + AXIS * 2.75))
	old.append([halves[1], 2, 0.85, Vector3.ZERO, Vector3.UP, 0.0, 1.15])
	var dice := RandomNumberGenerator.new()
	dice.seed = 29
	var fresh: Array = []
	for one: Array in Pieces.cut(halves[0], AXIS, MORE, 5):
		var q: Vector3 = one[1] - MIDDLE
		var up := q.dot(AXIS)
		one.append(Vector2(up / 1.6, (q - AXIS * up).length() / 0.6).length() + 0.14 * dice.randf())
		fresh.append(one)
	fresh.sort_custom(func(a: Array, b: Array) -> bool: return a[3] < b[3])
	return _tell_pieces(fresh, old, shoal, landings)


## Everything the shader must know about the pieces. all: the new ones, in the order in which they come. old: those that were there before.
static func _tell_pieces(all: Array, old: Array, shoal: PackedFloat32Array, landings: PackedVector2Array) -> Dictionary:
	var count := all.size()
	var image := Image.create_empty(count + old.size(), 6, false, Image.FORMAT_RGBAF)
	for i in count:
		var c: Vector3 = all[i][1]
		var turn := (i + 0.5) / count
		# Single ones at first, then many, single ones again in the end: the tip is the last.
		var when := lerpf(GATHER.x, GATHER.y, lerpf(turn, 0.5 - sin(asin(1.0 - 2.0 * turn) / 3.0), 0.3))
		var flies := int(landings[clampi(landings.bsearch(Vector2(when, 0.0)), 0, COUNT - 1)].y)
		var born := _birth(shoal, flies)
		var way := _way_out(shoal, flies)
		image.set_pixel(i, 0, Color(c.x, c.y, c.z, when))
		image.set_pixel(i, 1, Color(born.x, born.y, born.z, float(i) / (count - 1) * (0.65 if old else 1.0)))
		image.set_pixel(i, 2, Color(way.x, way.y, way.z))
		image.set_pixel(i, 3, _four(shoal, flies, 16))
		image.set_pixel(i, 4, _four(shoal, flies, 12))
		image.set_pixel(i, 5, _half(all[i][0], 0))
	for k in old.size():
		var one: Array = old[k]
		var c: Vector3 = Pieces.weigh(one[0])[0]
		var hinge: Vector3 = one[3]
		var way: Vector3 = one[4]
		image.set_pixel(count + k, 0, Color(c.x, c.y, c.z, one[2]))
		image.set_pixel(count + k, 1, Color(hinge.x, hinge.y, hinge.z, one[6]))
		image.set_pixel(count + k, 2, Color(way.x, way.y, way.z, one[5]))
		image.set_pixel(count + k, 3, _four(shoal, k, 16))
		image.set_pixel(count + k, 4, _four(shoal, k, 12))
		image.set_pixel(count + k, 5, _half(one[0], one[1]))
	var homes := Image.create_empty(HOMES, 1, false, Image.FORMAT_RGBF)
	var next := 0
	for i in HOMES:  # the splinters go up in the shard that arrives at the same moment
		var now := landings[i * COUNT / HOMES].x
		while next < count - 1 and image.get_pixel(next + 1, 0).a < now:
			next += 1
		var c := image.get_pixel(next, 0)
		homes.set_pixel(i, 0, c)
	return {pieces = Pieces.mesh(all + old), data = image, homes = homes}


static func _half(body: Array, kind: int) -> Color:
	return Color(Pieces.extent(body, Vector3.RIGHT) * 0.5, Pieces.extent(body, AXIS) * 0.5, Pieces.extent(body, Vector3.BACK) * 0.5, kind)


## How many crystals have landed at each moment, the same calculation as begin_fly() in shoal.gdshaderinc.
## It is made once, for a player in front of the stone; whoever stands elsewhere sees the same shard grow at the same speed.
static func _count_landings(shoal: PackedFloat32Array) -> Dictionary:
	var leave := Vector3(0.17, 0.76, 0.65)
	var far := Vector2(1.0, 1.55 * (3.0 - leave.y)).length()
	var landings := PackedVector2Array()  # x: when, y: which one
	for i in COUNT:
		var r := _four(shoal, i, 16)
		var q := _four(shoal, i, 12)
		var birth := _birth(shoal, i)
		var stay := TIMES.z + TIMES.w
		if r.g > 0.84:
			landings.append(Vector2(TIMES.y - 1.1 + 1.5 * (1.0 - sqrt(r.a)) + 0.3 * r.r + 0.05 + TIMES.z * 1.15 + TIMES.w, i))
			continue
		var from := birth - leave
		from.y *= 1.55 if from.y > 0.0 else 0.45
		var edge := clampf(1.0 - (pow(from.length() / far, 0.72) + 0.18) / 1.27, 0.0, 1.0)
		var angle := atan2(birth.x - (0.36 * birth.y - 0.10), birth.z)
		var turns := fposmod((-1.25 if floorf(q.r * 12.0) < 6.0 else -0.40) - angle, TAU)
		if turns < 1.6 * smoothstep(1.5, 2.3, birth.y):
			turns += TAU
		landings.append(Vector2(lerpf(TIMES.x, TIMES.y, edge) + (r.r - 0.5) * 0.24 + 0.75 + turns / (3.1 + 1.5 * edge) - 0.30 + stay, i))
	landings.sort()
	var a := landings[int(COUNT * 0.004)].x
	var b := landings[int(COUNT * 0.996)].x
	var part_ := PackedFloat32Array()
	part_.resize(33)
	for i in 33:
		part_[i] = clampf(float(landings.bsearch(Vector2(lerpf(a, b, i / 32.0), 0.0))) / COUNT, 0.0, 1.0)
	part_[0] = 0.0
	part_[32] = 1.0
	return {landings = landings, filled = part_, filled_from = Vector2(a, 32.0 / (b - a))}


func _built(t: float) -> float:
	var k := clampf((t - _filled_from.x) * _filled_from.y, 0.0, 32.0)
	var i := mini(int(k), 31)
	return lerpf(_filled[i], _filled[i + 1], k - i)


static func _square() -> Array:
	var v := PackedVector3Array([Vector3(-1, -1, 0), Vector3(-1, 1, 0), Vector3(1, 1, 0), Vector3(1, -1, 0)])
	var uv := PackedVector2Array([Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)])
	return _surface(v, uv, PackedInt32Array([0, 1, 2, 0, 2, 3]))


## A strip of so many rows. UV.x: across, UV.y: along.
static func _strip(rows: int) -> Array:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for i in rows:
		for x in 2:
			v.append(Vector3(x, i, 0.0))
			uv.append(Vector2(x, float(i) / (rows - 1)))
		if i:
			var a := i * 2
			ix.append_array([a - 2, a - 1, a, a - 1, a + 1, a])
	return _surface(v, uv, ix)


static func _surface(v: PackedVector3Array, uv: PackedVector2Array, ix: PackedInt32Array) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = ix
	return a


static func _mesh(surface: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	return mesh
