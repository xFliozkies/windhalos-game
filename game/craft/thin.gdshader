// A handful of long grass that grows less, blade by blade (craft/twist.gd), or comes out of the ground (craft/pick.gd). Whole, it looks exactly like the thing `long_grass`.
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
#define THIN
#include "../hom/goods.gdshaderinc"
