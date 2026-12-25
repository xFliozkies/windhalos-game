shader_type spatial;  // only throws the shadow of the crown
render_mode cull_disabled, unshaded;
uniform sampler2D detail : filter_linear_mipmap, repeat_disable;
void fragment() {
    ALPHA = texture(detail, UV).a;
    ALPHA_SCISSOR_THRESHOLD = 0.5;
}
