// A tool in the player's own hand (craft/held.gd): the skin of the goods, seen as the hands are seen (shaders/figure.gdshaderinc, HANDS).
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
#define HELD
#include "../hom/goods.gdshaderinc"
