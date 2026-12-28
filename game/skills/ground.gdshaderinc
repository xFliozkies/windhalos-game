uniform sampler2D heights : filter_linear, repeat_disable;
uniform vec4 map_bounds;

void project_ground(inout vec3 point, mat4 model) {
	vec2 xz = (model * vec4(point, 1.0)).xz;
	float h = textureLod(heights, (xz - map_bounds.xy) * map_bounds.zw, 0.0).r;
	point.y = (map_bounds.z == 0.0 ? 0.0 : h - model[3].y) + 0.045;
}
