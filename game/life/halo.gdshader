// The light of the God Shard in the chest: it glows through the body and swells with every beat.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform float own_fov = 50.0;
instance uniform float mine = 0.0;
instance uniform float through = 0.0;
instance uniform float beat = 0.0;
instance uniform float power = 0.0;
instance uniform float burst = 0.0;
varying vec2 on;

void vertex() {
	on = VERTEX.xy * 2.0;
	vec4 at = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	at.xy += VERTEX.xy * length(MODEL_MATRIX[0].xyz) * (1.0 + 2.6 * (1.0 - exp(-burst * 9.0)));
	if (mine > 0.5) {
		at.z -= 0.02; // behind the glass
		float f = 1.0 / tan(radians(own_fov) * 0.5), aspect = PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0];
		PROJECTION_MATRIX[0][0] = f / abs(aspect);
		PROJECTION_MATRIX[1][1] = f * sign(PROJECTION_MATRIX[1][1]);
		Z_CLIP_SCALE = 0.3;
	} else {
		at.xyz *= max(1.0 - through / max(length(at.xyz), 0.01), 0.2);
	}
	VERTEX = at.xyz;
}

void fragment() {
	float r = length(on);
	float soft = max(1.0 - r, 0.0);
	float glow = soft * soft * (0.30 + 0.70 * beat) + 0.9 * exp(-r * r * 9.0) * beat;
	float ring = exp(-pow(abs(r - 0.25 - 0.75 * burst) / 0.10, 2.0)) * soft;
	vec3 red = vec3(1.0, 0.10, 0.06);
	float flash = burst > 0.0 ? exp(-burst / 0.09) * 3.0 : 0.0;
	ALBEDO = red * glow * power * (1.0 - smoothstep(0.0, 0.25, burst)) + mix(red, vec3(1.0, 0.8, 0.7), 0.5) * (flash * soft * soft + ring * step(0.0001, burst) * (1.0 - burst) * 0.6);
}
