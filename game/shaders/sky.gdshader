shader_type spatial;      // a sheet over the whole picture, drawn where nothing else stands
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
#include "air.gdshaderinc"
uniform sampler2D feathers : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 cloud : source_color; uniform vec4 cloud_low : source_color; uniform float amount = 1.0; uniform vec4 lay = vec4(0.30, 0.0, 0.0, 0.0);
varying vec3 dir;
void vertex() { POSITION = vec4(VERTEX.xy, 0.0, 1.0); vec4 v = INV_PROJECTION_MATRIX * vec4(VERTEX.xy, 0.5, 1.0); dir = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 0.0)).xyz; }
float layer(vec3 d, float scale, vec2 off, float turn) {
	vec2 q = d.xz / (d.y + 0.16) * scale; float c = cos(turn), s = sin(turn); q = vec2(q.x * c - q.y * s, q.x * s + q.y * c) + off + wind.xy * wind.w * 0.00045 * scale; return texture(feathers, q).r;
}
void fragment() {
	vec3 d = normalize(dir); vec3 c = sky_color(d);
	float a = layer(d, lay.x, lay.yz, lay.w), b = layer(d, lay.x * 0.62, vec2(0.41, 0.13) - lay.yz, lay.w + 0.5); float veil = 1.0 - (1.0 - a * 0.85) * (1.0 - b * 0.55);
	veil *= smoothstep(0.015, 0.20, d.y) * amount; c = mix(c, mix(cloud_low.rgb, cloud.rgb, smoothstep(0.05, 0.5, d.y)), veil);
	float s = max(dot(d, sun_dir.xyz), 0.0); c += vec3(1.0, 0.93, 0.80) * (pow(s, 6.0) * 0.05 + pow(s, 60.0) * 0.12 + smoothstep(0.99985, 0.99992, s) * 1.5); ALBEDO = c;
}
