// What flies when a word strikes: dust, splinters of stone, sparks. One mesh, moved by its age alone (cast.gd, _chips()).
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled, skip_vertex_transform;
#include "../shaders/air.gdshaderinc"
#include "../ritual/look.gdshaderinc"
instance uniform float age = 0.0;
instance uniform float size = 1.0;
instance uniform float red = 0.0; // how much of the red land there is here
varying vec4 veil;
varying vec2 at;
varying float kind;
varying float left;
varying vec3 tone;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;

mat3 turned(vec3 axis, float a) {
	float c = cos(a), s = sin(a), t = 1.0 - c;
	vec3 n = normalize(axis);
	return mat3(vec3(t * n.x * n.x + c, t * n.x * n.y + s * n.z, t * n.x * n.z - s * n.y), vec3(t * n.x * n.y - s * n.z, t * n.y * n.y + c, t * n.y * n.z + s * n.x), vec3(t * n.x * n.z + s * n.y, t * n.y * n.z - s * n.x, t * n.z * n.z + c));
}

void vertex() {
	vec3 from = MODEL_MATRIX[3].xyz, eye = CAMERA_POSITION_WORLD, corner = CUSTOM0.xyz, p;
	vec3 way = mat3(MODEL_MATRIX) * VERTEX, out_ = MODEL_MATRIX[1].xyz;
	kind = COLOR.a;
	at = corner.xy;
	vec3 ground = mix(vec3(0.34, 0.29, 0.20), vec3(0.36, 0.17, 0.13), red) * day_tint.rgb;
	if (kind < 0.25) { // dust: fast at first, then the air stops it and the wind takes it
		float life = 1.1 + 1.2 * COLOR.r, slow = 1.0 - exp(-age * 4.5);
		left = smoothstep(0.0, 0.05, age) * pow(clamp(1.0 - age / life, 0.0, 1.0), 1.5);
		p = from + way * (0.9 + 1.8 * COLOR.b) * size * slow + vec3(wind.x, 0.25, wind.y) * age * 0.7;
		float a = COLOR.g * TAU + age * (COLOR.b - 0.5), wide = (0.40 + 0.70 * COLOR.g) * size * (0.35 + 0.9 * slow) * step(0.001, left);
		p += (INV_VIEW_MATRIX[0].xyz * (corner.x * cos(a) - corner.y * sin(a)) + INV_VIEW_MATRIX[1].xyz * (corner.x * sin(a) + corner.y * cos(a))) * wide;
		tone = ground * 1.35 * (0.85 + 0.3 * COLOR.r);
	} else if (kind < 0.75) { // stone: it falls, and is small before it is gone
		float life = 0.55 + 0.75 * COLOR.r;
		left = clamp(1.0 - age / life, 0.0, 1.0);
		p = from + way * (2.6 + 5.0 * COLOR.b) * size * age + vec3(0.0, -6.5 * age * age, 0.0) + out_ * 0.05;
		mat3 spin = turned(vec3(COLOR.r, COLOR.g, COLOR.b) - 0.5, age * (6.0 + 16.0 * COLOR.g) + COLOR.b * 9.0);
		float big = mix(0.022, 0.13, COLOR.g * COLOR.g) * size * smoothstep(0.0, 0.25, left) * step(0.0, age);
		vec3 face = normalize(spin * corner);
		p += spin * corner * big;
		tone = ground * (0.45 + 0.75 * max(dot(face, sun_dir.xyz), 0.0)) + glow_color * 0.9 * exp(-age / 0.12);
	} else { // sparks: the way of one spark during one exposure, so it bends and shows how fast it is
		float life = 0.25 + 0.65 * COLOR.r * COLOR.r, here = max(age - (corner.y * 0.5 + 0.5) * 0.035, 0.0);
		left = clamp(1.0 - age / life, 0.0, 1.0);
		vec3 v = way * (4.0 + 9.0 * COLOR.b) * size;
		p = from + v * 0.3 * (1.0 - exp(-here / 0.3)) + vec3(0.0, -4.0 * here * here, 0.0);
		vec3 go = v * exp(-here / 0.3) + vec3(0.0, -8.0 * here, 0.0);
		float px = 2.0 * distance(p, eye) / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
		p += normalize(cross(go, p - eye) + vec3(1e-5)) * corner.x * max(0.003, 0.95 * px) * 5.0 * step(0.001, left);
		tone = light_color(left * 1.1) * (0.5 + 2.2 * left * left) * min(1.0, 0.006 / max(px, 0.003));
	}
	veil = air(p, eye);
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
}

void fragment() {
	if (kind < 0.25) {
		float n = texture(noise, at * 0.13 + COLOR.rb).r * 0.6 + texture(noise, at * 0.31 + COLOR.bg).r * 0.4;
		float a = smoothstep(0.10, 0.95, (1.0 - length(at)) * (0.1 + 2.0 * n)) * left * 0.42;
		vec4 v = INV_PROJECTION_MATRIX * vec4(0.0, 0.0, texture(depth_map, SCREEN_UV).r, 1.0);
		a *= smoothstep(0.0, 0.55, VERTEX.z - v.z / v.w); // it is flat: no line where it stands in the ground
		ALBEDO = mix(tone * (0.8 + 0.5 * n), veil.rgb, veil.a) * a;
		ALPHA = a;
	} else if (kind < 0.75) {
		ALBEDO = mix(tone, veil.rgb, veil.a);
		ALPHA = 1.0;
	} else {
		float r = abs(at.x) * 5.0;
		ALBEDO = tone * max(1.0 - at.y * at.y, 0.0) * (exp(-r * r) + 0.13 * exp(-r * 0.5) * (1.0 - smoothstep(3.0, 5.0, r))) * (1.0 - veil.a);
		ALPHA = 0.0;
	}
}
