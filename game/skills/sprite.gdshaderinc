uniform sampler2D picture : source_color, repeat_disable, filter_linear_mipmap;
#include "ground.gdshaderinc"
#ifdef EARTH
global uniform vec4 day_tint;
#endif
uniform bool projected = false;
instance uniform bool face_camera = false;
instance uniform float opacity : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	if (projected) {
		project_ground(VERTEX, MODEL_MATRIX);
	} else if (face_camera) {
		mat4 view = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		view[0] *= length(MODEL_MATRIX[0].xyz);
		view[1] *= length(MODEL_MATRIX[1].xyz);
		MODELVIEW_MATRIX = view;
	}
}

void fragment() {
	vec4 texel = texture(picture, UV);
	vec2 edge = min(UV, 1.0 - UV);
	ALBEDO = texel.rgb;
	float mask = smoothstep(0.0, 0.09, min(edge.x, edge.y));
	if (face_camera && !projected)
		mask *= 1.0 - smoothstep(0.72, 1.0, length(2.0 * UV - 1.0));  // no corners
#ifdef EARTH
	// Fade the pale matte of the supplied dust and stone textures.
	mask *= 1.0 - smoothstep(0.26, 0.88, min(texel.r, min(texel.g, texel.b)));
	if (projected || !face_camera)
		mask *= 1.0 - smoothstep(0.72, 1.0, length(2.0 * UV - 1.0));
#endif
#ifdef EARTH
	ALBEDO *= clamp(day_tint.rgb, 0.0, 1.0);  // dust does not shine at night
#endif
	if (!projected)
		mask *= smoothstep(0.5, 2.6, -VERTEX.z);  // nothing sticks to the eyes
	ALPHA = texel.a * opacity * mask;
}
