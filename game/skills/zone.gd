extends RefCounted
# A piece of desert for a while, only inside its circle: the land there is sand, a storm turns over it, the light is that of dusk (zone.gdshader), round it runs a wall of sand, and whirlwinds go about in it.
# Call of the Leviathan and, smaller, Sandstorm. It never touches the light, the sky or the weather of the world.
const COMES := 1.3  # seconds until it has run out to its rim
const GOES := 1.6
static var serial := -1000
var effects: Node3D
var token := 0  # its things belong to it, not to the cast: it fades after that has ended
var at := Vector3.ZERO
var wide := 0.0
var blows := 0.0
var t := 0.0
var goes := -1.0
var ground: MeshInstance3D
var walls: Array[MeshInstance3D] = []
var winds := []  # [three funnels, its own number]


func _init(fx: Node3D, mid: Vector3, wide_: float, thick: float, whirls: int) -> void:
	serial -= 1
	token = serial
	effects = fx
	at = mid
	wide = wide_
	blows = thick
	ground = effects.project(token, "desert", at, wide, 1e6, false)
	for i in 2:
		walls.append(effects.project(token, "wall%d" % i, at, wide * [0.99, 0.94][i], 1e6, false))
	for i in whirls:
		var all := []
		for k in 3:
			all.append(effects.solid(token, "funnel-%d" % (k + 1), at, Vector3.ONE, 1e6, Vector3.ZERO, false))
		winds.append([all, i * 2.4 + 0.7])
	for item: Dictionary in effects.active:
		if item.token == token:
			item.node.set_instance_shader_parameter(&"dusk", 1.0)


func ends() -> void:
	if goes < 0.0:
		goes = 0.0


func much() -> float:
	return smoothstep(0.0, COMES, t) * (1.0 - smoothstep(0.0, GOES, maxf(goes, 0.0)))


func holds(p: Vector3) -> bool:
	return Vector2(p.x - at.x, p.z - at.z).length() < wide * much()


func tick(dt: float, clock: float, floor_: Callable) -> bool:  # -> it is still there
	t += dt
	if goes >= 0.0:
		goes += dt
	if goes > GOES:
		effects.cancel(token)
		return false
	var k := maxf(much(), 0.001)
	if ground:
		ground.set_instance_shader_parameter(&"opacity", k)
		ground.set_instance_shader_parameter(&"blows", blows * k)
	for i in walls.size():
		if walls[i]:
			var r: float = wide * [0.99, 0.94][i] * k
			walls[i].scale = Vector3(r, 1.0, r)
			walls[i].set_instance_shader_parameter(&"opacity", k)
	for w: Array in winds:
		var a: float = w[1] * 1.7 + clock * 0.16
		var p: Vector3 = floor_.call(at + Vector3(cos(a), 0, sin(a)) * wide * (0.66 + 0.16 * sin(clock * 0.31 + w[1] * 5.0)))
		var size := 0.8 + 0.35 * sin(w[1] * 9.0)
		for n: MeshInstance3D in w[0]:
			if n:
				n.global_transform = Transform3D(Basis.from_scale(Vector3(1.5, 6.5 * k, 1.5) * size), p + Vector3.DOWN * 0.2)
				n.set_instance_shader_parameter(&"opacity", 0.75 * k)
	return true
