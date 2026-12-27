// A frame round the hole that looks back at the land (space.gd): nothing behind it has to be drawn, the void covers it anyway.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

void vertex() {
	POSITION = vec4(VERTEX.x, VERTEX.y * sign(PROJECTION_MATRIX[1][1]), 0.9999, 1.0);
}

void fragment() {
	ALBEDO = vec3(0.0);
}
