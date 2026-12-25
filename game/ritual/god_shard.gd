extends MeshInstance3D
## Puts the light's exit on the face toward the player and hands it to the shader.
## Ribbons of light start at exit_point (world space), heading along exit_normal.
signal exit_moved(point: Vector3, normal: Vector3)

## World height above the shard's foot at which the light leaves; capped on small shards.
@export var chest_height := 1.3
## World space, read only in effect: set by face_player().
@export var exit_point := Vector3.ZERO
@export var exit_normal := Vector3.FORWARD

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
