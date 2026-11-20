// Sight over the 3D world (VisionFilter): drawn on a full-screen rect between the world
// and the HUD. The work is in vision_common.gdshaderinc.
shader_type canvas_item;
render_mode unshaded;

#include "res://phases/micro/shaders/vision_common.gdshaderinc"

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;

void fragment() {
	COLOR = see(screen, SCREEN_UV, SCREEN_PIXEL_SIZE);
}
