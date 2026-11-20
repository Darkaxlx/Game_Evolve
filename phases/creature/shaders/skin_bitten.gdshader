// A carcass's skin (CarcassField): the creature's own (skin.gdshaderinc), dulled, with the
// bites eaten out of it. Both sides are drawn, so a bite shows the flesh inside.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled;

#define BITTEN
#include "res://phases/creature/shaders/skin.gdshaderinc"
