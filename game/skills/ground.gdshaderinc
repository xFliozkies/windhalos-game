uniform sampler2D heights : filter_linear, repeat_disable;
uniform vec4 map_bounds;

void project_ground(inout vec3 point, mat4 model) {
	vec2 xz = (model * vec4(point, 1.0)).xz;
	float h = textureLod(heights, (xz - map_bounds.xy) * map_bounds.zw, 0.0).r;
	point.y = (map_bounds.z == 0.0 ? 0.0 : h - model[3].y) + 0.045;
}

uniform vec4 bodies[16];  // the feet of everybody near: nothing that is laid over the land colors their legs. show.gd says it
uniform int many_bodies = 0;

float body_at(vec3 world, float wide) {  // 1 where something of a body may be
	float body = 0.0;
	for (int i = 0; i < many_bodies; i++) {
		vec3 off = world - bodies[i].xyz;
		body = max(body, (1.0 - smoothstep(0.75, 1.0, length(off.xz) / wide)) * step(-0.3, off.y) * step(off.y, 2.4));
	}
	return body;
}
