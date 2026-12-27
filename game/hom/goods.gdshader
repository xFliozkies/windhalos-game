// Things that can be carried (goods.gd): sun and air as everywhere. The void can pull them: every point runs to the tear, the nearest first, so that a thing grows long and thin and is swallowed.
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
#include "../shaders/air.gdshaderinc"
#include "../shaders/place.gdshaderinc"
uniform sampler2D base : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable; // normal x, normal y, roughness
uniform float metal = 0.0;
instance uniform vec4 pull = vec4(0.0); // where the tear is; w: how far the thing has been drawn into it, 0 to 1
instance uniform vec4 axis = vec4(0.0, 1.0, 0.0, 1.0); // the long way of the tear; w: metres from the middle of the thing to its farthest point
instance uniform float inside = 0.0; // it floats in the void: no sun there
instance uniform float chosen = 0.0; // the eyes rest on it
varying vec3 world;

vec3 drawn(vec3 p) {
	vec3 to = pull.xyz - p;
	float away = length(to) / (2.0 * axis.w);
	float u = clamp(pull.w * 2.1 - 1.1 * smoothstep(0.0, 0.8, away), 0.0, 1.0); // what is near goes first
	u = u * u * (3.0 - 2.0 * u);
	vec3 off = -to, along = axis.xyz * dot(off, axis.xyz), side = off - along;
	float a = u * u * 3.4; // it winds round the tear
	side = side * cos(a) + cross(axis.xyz, side) * sin(a);
	return pull.xyz + along * pow(1.0 - u, 0.8) * (1.0 + 0.7 * u) + side * pow(1.0 - u, 1.7);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (pull.w > 0.0) {
		world = drawn(world);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	}
}

void fragment() {
	vec4 m = texture(relief, UV);
	vec3 c = texture(base, UV).rgb * COLOR.rgb;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), dx = dFdx(world), dy = dFdy(world);
	vec2 ux = dFdx(UV), uy = dFdy(UV);
	vec3 px = cross(dy, n), py = cross(n, dx), T = px * ux.x + py * uy.x, B = px * ux.y + py * uy.y;
	float s = sign(dot(dx, px)) * inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-20)); // without the sign every dent is a bump
	vec2 q = m.xy * 2.0 - 1.0;
	vec3 w = normalize((T * q.x - B * q.y) * s + n * sqrt(max(1.0 - dot(q, q), 0.05))), v = normalize(CAMERA_POSITION_WORLD - world);
	NORMAL = normalize((VIEW_MATRIX * vec4(w, 0.0)).xyz);
	ALBEDO = c;
	ROUGHNESS = clamp(m.b, 0.15, 1.0);
	float open = COLOR.a, edge = 1.0 - max(dot(w, v), 0.0), rim = edge * edge * edge;
	vec3 r = reflect(-v, w);
	vec3 sky = mix(sky_color(vec3(r.x, max(r.y, 0.0), r.z)) * smoothstep(-0.4, 0.3, r.y), ambient(r), ROUGHNESS);
	EMISSION = (c * ambient(w) + sky * mix(vec3(0.04 + 0.5 * rim * (1.0 - ROUGHNESS)) * 0.5, c, metal * 0.7)) * open;
	EMISSION += vec3(0.72, 0.86, 1.0) * (chosen * (1.0 - inside) * (0.015 + 0.30 * rim) + 0.7 * pull.w * rim) * (0.25 + 0.75 * day_tint.g);
	FOG = air(world, CAMERA_POSITION_WORLD);
	if (inside > 0.5) { // the light of the tear from above, cold light from behind
		vec3 e = (VIEW_MATRIX * vec4(w, 0.0)).xyz;
		float key = clamp(dot(e, normalize(vec3(-0.35, 0.75, 0.55))) * 0.6 + 0.4, 0.0, 1.0);
		float lamp = mix(0.42, 0.95, chosen);
		EMISSION = c * open * (key * vec3(1.0, 0.97, 0.92) + vec3(0.05, 0.07, 0.11)) * lamp + vec3(0.45, 0.66, 1.0) * rim * mix(0.16, 0.24, chosen);
		ALBEDO = vec3(0.0);
		FOG = vec4(0.0);
	}
}

void light() {
	float land = sunlit(textureLod(fine_sun, on(fine_map, world.xz), 0.0).ra) * (1.0 - inside), c = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += c * ATTENUATION * land * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float a = ROUGHNESS * ROUGHNESS, a2 = a * a, nh = max(dot(NORMAL, h), 0.0), d = nh * nh * (a2 - 1.0) + 1.0;
	SPECULAR_LIGHT += mix(vec3(0.03), ALBEDO, metal) * min(a2 / (PI * d * d), 12.0) * 0.25 * c * ATTENUATION * land * LIGHT_COLOR;
}
