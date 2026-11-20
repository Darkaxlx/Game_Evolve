shader_type spatial;
render_mode cull_disabled;
// Land plants and undergrowth (LandFlora, LandTerrain): vertex colors (× a MultiMesh instance's
// color, whose alpha fades a plant out of the way), dithered. Undergrowth nearer the camera
// than near_fade is gone and fades back in by twice that; and nothing hides you
// (see_through.gdshaderinc).
#include "res://phases/shared/shaders/see_through.gdshaderinc"

uniform float near_fade = 0.0;

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.85;
	float keep = COLOR.a;
	if (near_fade > 0.0) {
		keep *= clamp((-VERTEX.z - near_fade) / near_fade, 0.0, 1.0);
	}
	keep *= see_through_keep(VERTEX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE);
	if (see_through_drop(keep, FRAGCOORD.xy)) {
		discard;
	}
}
