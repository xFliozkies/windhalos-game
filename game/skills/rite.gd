extends Node3D
# The ritual before a skill, as everybody sees it: a circle of gold round the feet, on it the words of the invocation in Kirren, standing upright. Word after word lights up, with the seals of the hands (_rite() in figure/gestures.gd).
# It follows the feet and the slope they stand on. For the own eyes the words look inwards, for all others outwards.
# Desert Resonance speaks its two words too, without a circle.
const Catalog := preload("catalog.gd")
const Wheel := preload("../words/wheel.gd")
const WIDE := 1.55  # metres from the feet to the words
const GOES := 0.35  # seconds in which it is gone
static var letters := {}  # word: its mesh. Made behind the loading picture (warm() in show.gd)
var effects: Node3D
var id := 0
var words: PackedStringArray
var each := 0.5
var long := 0.0
var t := 0.0
var over := -1.0  # seconds since it was over or broken off; below 0: it goes on
var well := true  # it was spoken to its end
var inward := false
var signs: Array[MeshInstance3D] = []
var rings: Array[MeshInstance3D] = []


static func letter(word: String) -> TextMesh:
	if not letters.has(word):
		var m := TextMesh.new()
		m.font = Wheel.kirren
		m.text = word
		m.font_size = 64
		m.pixel_size = 0.0066
		m.depth = 0.035
		m.curve_step = 2.0
		letters[word] = m
	return letters[word]


func _init(fx: Node3D, skill: int, own: bool) -> void:
	effects = fx
	id = skill
	inward = own
	words = Catalog.words(id)
	each = Catalog.word(id)
	long = maxf(Catalog.rite(id), words.size() * each)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var gold: Material = effects.cache.things.hoop[1]
	if id != Catalog.RESONANCE:
		for key: String in ["band", "hoop", "hoop", "notches"]:
			rings.append(_piece(effects.cache.things[key][0], gold))
	for i in words.size() * (2 if words.size() > 2 else 3):  # the whole phrase again and again, all the way round
		signs.append(_piece(letter(words[i % words.size()]), gold))


func _piece(mesh: Mesh, look: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = look
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.scale = Vector3.ONE * 0.001
	add_child(n)
	return n


func ends(good: bool) -> void:
	if over < 0.0:
		over = 0.0
		well = good


func spoken() -> int:  # the word that is said now
	return mini(floori(t / each), words.size())


func tick(dt: float, feet: Vector3, lies: Vector3, ahead: float, calm: bool) -> bool:  # lies: the slope below them. ahead: where they look to. -> it is still there
	t += dt
	if over >= 0.0:
		over += dt
	if over > GOES or not feet.is_finite():
		return false
	var gone := maxf(over, 0.0) / GOES
	var side := lies.cross(Vector3.FORWARD.rotated(Vector3.UP, ahead)).normalized() * -1.0
	global_transform = Transform3D(Basis(side, lies, side.cross(lies)).orthonormalized(), feet + Vector3.UP * 0.20)  # above most of the grass
	var opens := smoothstep(0.0, 0.28, t)
	var full := opens * (1.0 + 0.45 * gone if well else 1.0 - gone)  # well done it flies apart, broken it falls together
	var glows := (1.0 - gone) * (0.8 if calm else 1.0)
	var beat := 1.0 - fmod(t, each) / each if spoken() < words.size() else 0.0
	if spoken() >= words.size() and id != Catalog.RESONANCE:  # all is said: it waits, and breathes
		beat = 0.6 if calm else 0.75 + 0.45 * sin(t * 5.0)
	for i in rings.size():
		var wide: float = [WIDE, WIDE * 1.16, WIDE * 0.62, WIDE * 1.08][i] * full
		rings[i].transform = Transform3D(
			Basis(Vector3.UP, t * [0.0, 0.0, 0.0, -0.7][i]).scaled(Vector3(wide, 1.6 if i == 3 else 1.0, wide)), Vector3.UP * 0.05 * gone
		)
		rings[i].set_instance_shader_parameter(&"lit", (0.35 + 0.30 * float(spoken()) / words.size() + 0.35 * beat) * glows)
	for i in signs.size():
		var said := spoken() > i % words.size() or over >= 0.0 and well
		var now := spoken() == i % words.size() and over < 0.0
		var x := clampf(t / each - i % words.size(), 0.0, 1.0)
		var a := (i + 0.5 - words.size() * 0.5) * TAU / signs.size() * (1.0 if inward else -1.0) + (0.0 if inward else PI)
		var out := Vector3(sin(a), 0, -cos(a))
		var up := (
			(0.80 if inward else 0.44)
			+ (0.16 * smoothstep(0.0, 0.5, x) if now or said else 0.0)
			+ 0.02 * sin(t * 3.0 + i)
			+ 0.5 * gone * float(well)
		)
		var size := opens * (1.0 - gone) * (1.18 if now else 1.0)
		signs[i].transform = Transform3D(
			Basis(Vector3.UP, -a if inward else PI - a).scaled(Vector3.ONE * maxf(size, 0.001)),
			out * WIDE * (0.6 + 0.4 * opens + 0.3 * gone * float(well)) + Vector3.UP * up
		)
		signs[i].set_instance_shader_parameter(
			&"lit", (lerpf(0.10, 1.25, smoothstep(0.0, 0.35, x)) if now else 0.95 if said else 0.10) * glows
		)
	return true
