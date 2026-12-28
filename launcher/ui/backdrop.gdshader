shader_type canvas_item;
// Two pictures of the world, one fading into the other, and the colors of the land's own shade where the words stand.
uniform sampler2D one : source_color, filter_linear_mipmap;
uniform sampler2D two : source_color, filter_linear_mipmap;
uniform float blend = 0.0;
uniform vec4 view_one = vec4(0.0, 0.0, 1.0, 0.0); // shift x, y, zoom
uniform vec4 view_two = vec4(0.0, 0.0, 1.0, 0.0);
uniform vec3 shade : source_color = vec3(0.1, 0.2, 0.28);

vec2 look(vec2 uv, vec4 v) {
	return clamp((uv - 0.5) / v.z + 0.5 + v.xy, 0.0, 1.0);
}

void fragment() {
	vec3 c = mix(texture(one, look(UV, view_one)).rgb, texture(two, look(UV, view_two)).rgb, blend);
	float side = 1.0 - smoothstep(0.02, 0.66, UV.x);
	float foot = smoothstep(0.30, 1.0, UV.y) * (1.0 - smoothstep(0.3, 0.95, UV.x));
	float a = clamp(side * 0.80 + foot * 0.30, 0.0, 0.93);
	c = mix(c, shade * (0.75 + 0.5 * dot(c, vec3(0.3, 0.6, 0.1))), a);
	c *= 1.0 - 0.28 * smoothstep(0.80, 1.0, UV.y);
	COLOR = vec4(c + (fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0, 1.0);
}
