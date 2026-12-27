extends SkeletonModifier3D
# The figure rides: it sits with spread legs on a broad back, the coat lies on that back and falls over its sides. Runs after the movement and changes it.
# In the space of the skeleton: +z ahead, +x its left, y up. The seat lies under the hips.
const SEAT := 0.13  # metres from the joint of the hips down to the back
const HALF := 0.70  # half as wide is the back
var much := 0.0  # 0 not at all, 1 sits
var leans := Vector2.ZERO  # ahead, to its left: the rider gives way to the walk
var _chains := []  # coat and stole: their bones, one after the other
var _limbs := []
var _n := {}
var _ways := {}  # where each bone of the coat points, worked out once


func _find(s: Skeleton3D) -> void:
	for i in s.get_bone_count():
		_n[String(s.get_bone_name(i))] = i
	for l: String in ["Left", "Right"]:
		var m := 1.0 if l == "Left" else -1.0
		_limbs.append([l + "UpperLeg", l + "LowerLeg", Vector3(m * 0.80, -0.13, 0.62)])
		_limbs.append([l + "LowerLeg", l + "Foot", Vector3(m * 0.52, -0.80, -0.16)])
		_limbs.append([l + "Foot", l + "Toes", Vector3(m * 0.40, -0.42, 0.82)])
		_limbs.append([l + "UpperArm", l + "LowerArm", Vector3(m * 0.30, -0.83, 0.46)])
		_limbs.append([l + "LowerArm", l + "Hand", Vector3(m * -0.16, -0.42, 0.88)])
		_limbs.append([l + "Hand", l + "MiddleProximal", Vector3(m * -0.10, -0.40, 0.90)])
		for c: String in ["Edge", "Inner", "Front", "Outer", "Side", "Rear", "Back", "Vent"]:
			_chains.append(range(1, 6).map(func(k: int) -> int: return _n[l + "Coat" + c + str(k)]))
	for c: String in ["FrontIn", "FrontMid", "FrontOut", "BackIn", "BackMid", "BackOut"]:
		_chains.append(range(1, 7 if c.begins_with("Front") else 6).map(func(k: int) -> int: return _n["Stole" + c + str(k)]))


func _process_modification_with_delta(_dt: float) -> void:
	if much <= 0.0:
		return
	var s := get_skeleton()
	if _n.is_empty():
		_find(s)
	_turn(s, "Spine", Basis(Vector3.RIGHT, 0.10 + leans.x * 0.5) * Basis(Vector3.BACK, -leans.y * 0.5))
	_turn(s, "Chest", Basis(Vector3.RIGHT, 0.06 + leans.x * 0.5) * Basis(Vector3.BACK, -leans.y * 0.5))
	_turn(s, "Neck", Basis(Vector3.RIGHT, -0.10 - leans.x * 0.7) * Basis(Vector3.BACK, leans.y * 0.7))
	for l: Array in _limbs:
		_aim(s, _n[l[0]], s.get_bone_global_pose(_n[l[1]]).origin, (l[2] as Vector3).normalized())
	var hips := s.get_bone_global_pose(_n.Hips).origin
	for c: Array in _chains:
		_drape(s, c, hips)


func _turn(s: Skeleton3D, n: String, b: Basis) -> void:
	var p := s.get_bone_global_pose(_n[n])
	s.set_bone_global_pose(_n[n], Transform3D(Basis().slerp(b.orthonormalized(), much) * p.basis, p.origin))


func _aim(s: Skeleton3D, i: int, to: Vector3, way: Vector3) -> void:
	var p := s.get_bone_global_pose(i)
	var was := (to - p.origin).normalized()
	var q := Quaternion(was, way)
	s.set_bone_global_pose(i, Transform3D(Basis(Quaternion().slerp(q, much)) * p.basis, p.origin))


func _under(p: Vector3) -> float:  # how high something has to lie at this place, counted from the hips
	var x := absf(p.x)
	var back := -SEAT - 0.16 * (x / HALF) ** 2 if x < HALF else -SEAT - 0.16 - (x - HALF) * 5.0
	# over the thighs
	var along := clampf(Vector2(x - 0.09, p.z).dot(Vector2(0.79, 0.61)), 0.0, 0.43)
	var off := Vector2(x - 0.09, p.z).distance_to(Vector2(0.79, 0.61) * along)
	var thigh := -0.13 * along + 0.10 - off * off * 7.0
	return maxf(back + 0.035, thigh)


func _drape(s: Skeleton3D, chain: Array, hips: Vector3) -> void:  # each piece hangs down as steeply as what lies under it lets it
	var known := _ways.has(chain[0])
	if not known:
		_ways[chain[0]] = []
		var p := s.get_bone_global_pose(chain[0]).origin - hips
		var out := Vector3(p.x, 0, p.z)
		var stole := p.y > 0.2
		if stole:
			out = Vector3(p.x * 0.4, 0, signf(p.z))
		out = out.normalized()
		for k in chain.size():
			var here := s.get_bone_global_pose(chain[k]).origin
			var long := here.distance_to(s.get_bone_global_pose(chain[k + 1]).origin) if k + 1 < chain.size() else 0.12
			var best := out
			for a in range(88, -60, -4):
				var w := out * cos(deg_to_rad(a)) + Vector3.DOWN * sin(deg_to_rad(a))
				var q := p + w * long
				if q.y >= _under(q):
					best = w
					break
			_ways[chain[0]].append(best)
			p += best * long
	for k in chain.size():
		var here := s.get_bone_global_pose(chain[k])
		var to := (
			s.get_bone_global_pose(chain[k + 1]).origin
			if k + 1 < chain.size()
			else here.origin * 2.0 - s.get_bone_global_pose(chain[k - 1]).origin
		)
		if k + 1 < chain.size() or true:
			_aim(s, chain[k], to, _ways[chain[0]][k])
