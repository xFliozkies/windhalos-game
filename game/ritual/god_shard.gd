extends MeshInstance3D
## Puts the light's exit on the face toward the player and hands it to the shader.
## Ribbons of light start at exit_point (world space), heading along exit_normal.
signal exit_moved(point: Vector3, normal: Vector3)

## World height above the shard's foot at which the light leaves; capped on small shards.
@export var chest_height := 1.3
## World space, read only in effect: set by face_player().
@export var exit_point := Vector3.ZERO
@export var exit_normal := Vector3.FORWARD
## From a square of 1 (x to the right as one reads it, y up, z out of the stone) to the word in the world.
var word := Transform3D.IDENTITY

const GRIT := 110  # crumbs that jump out of the strokes at the blow
const MOTES := 26  # and motes that sink from them while the word stands there
const BREATH := 0.22  # breaths a second while it sleeps, the same as pulse_speed in the shader. The sound breathes on it too
const RUNS := 0.43  # seconds the ring of light needs through the stone: at 5.60 it is at the tip and at the foot
var _grit := MultiMeshInstance3D.new()
var _grit_look := ShaderMaterial.new()
var _word_at := Vector3.ZERO  # in the shard's own space
var _word_out := Vector3.BACK
var slept := 0.0  # how strongly it breathes in its sleep
var dyed := false

# Same faces as shard_shape.gdshaderinc, in the 3 m shard's own space.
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
	Plane(0.00000, -1.00000, -0.00000, 0.46667)
]


## Call when the ritual starts, or while the player moves. World space; only the direction matters.
func face_player(player: Vector3) -> void:
	var size := global_basis.get_scale().y
	var h := minf(chest_height / size, 1.75)
	var core := Vector3(0.36 * h - 0.10, h, 0.0)  # middle of the leaning body at this height
	var way := to_local(player) - core
	way.y = 0.0
	way = way.normalized() if way.length() > 0.01 else Vector3.BACK
	var far := INF
	var face := FACES[0]
	for f in FACES:
		var k := f.normal.dot(way)
		if k > 0.001:
			var t := (f.d - f.normal.dot(core)) / k
			if t < far:
				far = t
				face = f
	exit_point = to_global(core + way * far)
	exit_normal = (global_basis * face.normal).normalized()
	set_instance_shader_parameter(&"exit_point", exit_point)
	exit_moved.emit(exit_point, exit_normal)


## Where the word of Kirren is cut in: on the same face through which the light leaves. Call after face_player().
func place_word() -> void:
	var out := (global_basis.orthonormalized().transposed() * exit_normal).normalized()
	var face := FACES[0]
	for f in FACES:
		if f.normal.dot(out) > face.normal.dot(out):
			face = f
	var n := face.normal
	var side := Vector3.UP.cross(n).normalized()
	var up := n.cross(side)
	var high := 0.0  # its picture is 140 wide and 240 high
	var middle := to_local(exit_point)
	for i in 15:  # the height at which the largest word fits on this face, above the plates of the crust that stand round the foot
		var p := to_local(exit_point) + up * (0.30 + 0.05 * i)
		for half: float in [0.35, 0.45, 0.55, 0.65, 0.75]:
			var left := -9.0
			var right := 9.0
			for y: float in [-half * 0.85, 0.0, half * 0.85]:
				var q := p + up * y
				for f in FACES:
					var k := f.normal.dot(side)
					if f != face:
						var gap := f.d - f.normal.dot(q)
						if k > 0.001:
							right = minf(right, gap / k)
						elif k < -0.001:
							left = maxf(left, gap / k)
						elif gap < 0.0:
							right = -9.0
			var fits := minf((right - left) * 1.55, 2.0 * half)
			if p.y - half > 0.55 and fits > high + 0.02:
				high = fits
				middle = p + side * (left + right) * 0.5
	high = maxf(high, 0.4)
	word = global_transform * Transform3D(Basis(side * high * 140.0 / 240.0, up * high, n), middle)
	_word_at = middle
	_word_out = n
	var m: ShaderMaterial = material_override
	m.set_shader_parameter(&"word_at", middle)
	m.set_shader_parameter(&"word_far", middle.distance_to(Vector3(0.98, 3.0, 0.0)))  # the tip
	m.set_shader_parameter(&"word_side", side / (high * 140.0 / 240.0))
	m.set_shader_parameter(&"word_up", up / high)
	m.set_shader_parameter(&"word_out", n)


func _ready() -> void:  # it stands in the scene from the start, or its first use would stutter
	var from: Image = (material_override as ShaderMaterial).get_shader_parameter(&"word_map").get_image()
	if from.is_compressed():
		from.decompress()
	var r := RandomNumberGenerator.new()
	r.seed = 23
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = QuadMesh.new()
	many.instance_count = GRIT + MOTES
	for i in GRIT + MOTES:
		var at := Vector2(0.5, 0.5)
		for k in 400:  # a place inside a stroke
			at = Vector2(r.randf(), r.randf())
			if from.get_pixel(int(at.x * from.get_width()), int(at.y * from.get_height())).r > 0.51:
				break
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(at.x - 0.5, 0.5 - at.y, 0.0 if i < GRIT else 1.0)))
		many.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), r.randf()))
	_grit_look.shader = load("res://ritual/grit.gdshader")
	_grit_look.render_priority = 2
	_grit.multimesh = many
	_grit.material_override = _grit_look
	_grit.custom_aabb = AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)
	_grit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grit.top_level = true
	add_child(_grit)


## The colors of its God, as in ritual/look.gdshaderinc
func dye(colors: Dictionary) -> void:
	dyed = true
	for k: String in colors:
		_grit_look.set_shader_parameter(StringName(k), colors[k])


## The word comes, strikes, and puts the stone to sleep. since: seconds since the blow, below 0 before it; far: metres the word still has to fly;
## calm: how strongly it sleeps, 0 to 1; clock: the shared time, on which it breathes while t stands still
func sleep(since: float, far: float, calm: float, clock: float) -> void:
	var m: ShaderMaterial = material_override
	var runs := calm > 0.0 and since > 0.0
	slept = calm * smoothstep(0.1, 0.5, since)
	m.set_shader_parameter(&"word_ran", 1.0 - pow(1.0 - clampf(since / RUNS, 0.0, 1.0), 1.35) if runs else 0.0)
	m.set_shader_parameter(&"word_ring", 1.0 - smoothstep(RUNS * 0.70, RUNS + 0.08, since) if runs else 0.0)
	m.set_shader_parameter(&"word_calm", calm)
	m.set_shader_parameter(&"word_lamp", _word_at + _word_out * (far + 0.12) / global_basis.get_scale().y)
	m.set_shader_parameter(&"word_shines", calm * smoothstep(2.6, 0.2, far) * (1.0 - smoothstep(0.0, 0.12, since)))
	_grit.visible = runs
	if runs:
		_grit_look.set_shader_parameter(&"place", Projection(word))
		_grit_look.set_shader_parameter(&"since", since)
		_grit_look.set_shader_parameter(&"calm", slept)
		_grit_look.set_shader_parameter(&"clock", clock)


## The breath of the sleeping stone, -1 to 1. The word breathes half a second later: so long its light needs from the middle of the stone
static func breath(clock: float) -> float:
	return sin(TAU * BREATH * clock)


## cut: how deep it is, 0 to 1. hot: how much it still glows
func write(cut: float, hot: float) -> void:
	var m: ShaderMaterial = material_override
	m.set_shader_parameter(&"word_cut", cut)
	m.set_shader_parameter(&"word_hot", hot)
