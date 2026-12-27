extends CanvasLayer
# What one can do with the thing one looks at from near. So far: E opens and shuts whatever hangs on a hinge (leaves.gd). A small sign says so.
# While something is at hand, E belongs to it and not to one's own God Shard (ritual/ritual.gd asks walker.at_hand).
const NEAR := 2.5
var main: Node3D
var town: Node3D
var sign_ := Label.new()
var door := {}  # or a lid, a shutter ...
var down := false
var shown := 0.0


func _init(m: Node3D, t: Node3D) -> void:
	main = m
	town = t
	layer = 40
	sign_.add_theme_font_override("font", main.menu.font)
	sign_.add_theme_font_size_override("font_size", 24)
	sign_.add_theme_color_override("font_color", Color(0.97, 0.95, 0.90, 0.95))
	sign_.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	sign_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(sign_)
	sign_.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 150)
	sign_.grow_horizontal = Control.GROW_DIRECTION_BOTH
	sign_.modulate.a = 0.0


func tick(dt: float) -> void:
	var w: CharacterBody3D = main.walker
	if w == null:
		return
	var free: bool = not w.held and w.rides == null and not w.rooted and not main.menu.open and not main.menu.typing
	var e: bool = w.key(KEY_E) > 0.0
	if not down:  # the key stays with the door it went down for
		door = find(w.cam.global_position, -w.cam.global_basis.z) if free else {}
	if e and not down and not door.is_empty():
		town.leaves.want(door, 0.0 if door.to > 0.5 else 1.0)
	down = e and (down or not door.is_empty())
	w.at_hand = not door.is_empty() or down
	if not door.is_empty():
		sign_.text = {"wheel": "E   spin", "cradle": "E   rock", "bellows": "E   blow"}.get(
			door.kind, "E   shut" if door.to > 0.5 else "E   open"
		)
	shown = move_toward(shown, 1.0 if free and not door.is_empty() else 0.0, dt * 6.0)
	sign_.modulate.a = shown


func find(eye: Vector3, way: Vector3) -> Dictionary:
	var best := {}
	var far := NEAR
	for one: Dictionary in town.seen:
		for d: Dictionary in one.doors + one.leaves + one.shutters:
			if (d.at as Transform3D).origin.distance_to(eye) > NEAR + 2.0:
				continue
			if d.get("pumps", "") == "heat":
				continue  # coals are no handle
			var solid: bool = d.hinge != null
			for shut: bool in [false, true]:  # the leaf, or the opening it belongs to
				if shut and (d.kind == "casement" and d.share > 0.5 or d.kind == "curtain"):
					continue  # through an open window one reaches the shutters
				var at: Transform3D = d.at if shut else town.leaves.pose(d, d.share)
				var back := at.affine_inverse()
				var hit: Variant = null
				for box: AABB in town.leaves.reaches(d):
					if hit == null:
						hit = box.grow(0.02).intersects_ray(back * eye, back.basis * way)
				if hit == null:
					continue
				var p: Vector3 = at * (hit as Vector3)
				var through := 0.12 if solid else 0.60 if d.kind in ["shutter", "casement"] and (shut or d.share == 0.0) else 0.20  # a shutter also through its window
				if p.distance_to(eye) < far and clear(eye, p, d.hinge, through):
					far = p.distance_to(eye)
					best = d
	return best


func clear(eye: Vector3, to: Vector3, hinge: Node3D, through: float) -> bool:  # no wall between
	var q := PhysicsRayQueryParameters3D.create(eye, to, main.ROCK)
	var hit := (town as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hinge != null and hit.collider == hinge or hit.position.distance_to(to) < through
