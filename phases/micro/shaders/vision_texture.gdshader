// Sight over a viewport's picture (the Evolution Editor's preview of your cell), so you
// never see your body more clearly than the world. The work is in
// vision_common.gdshaderinc.
shader_type canvas_item;
render_mode unshaded;

#include "res://phases/micro/shaders/vision_common.gdshaderinc"

void fragment() {
	COLOR = see(TEXTURE, UV, TEXTURE_PIXEL_SIZE);
}
