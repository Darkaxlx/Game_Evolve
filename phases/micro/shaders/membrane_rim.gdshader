// Additive fresnel shell around a cell. Additive blending doesn't depend on draw
// order, so overlapping cells never flicker. The shell is the body mesh pushed out
// along its normals, so it hugs any sculpted shape. Tissue (Tier 5 on) glows less, and the
// shell bends with the body (membrane_bend.gdshaderinc).
shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never;

#include "res://phases/micro/shaders/membrane_bend.gdshaderinc"

uniform vec3 rim_color : source_color = vec3(0.4, 1.0, 0.9);
uniform float intensity = 1.4;
uniform float power = 2.5;
// Shell thickness in body units.
uniform float inflate = 0.09;
uniform float wobble_amount = 0.05;
uniform float wobble_speed = 1.6;
uniform float seed = 0.0;
uniform float tissue = 0.0;

void vertex() {
	// Cells of one kind share this material: their sizes (fixed while they swim) keep them
	// out of step. A world-position term here made swimming speed the wobble up.
	float desync = length(MODEL_MATRIX[0].xyz) * 3.7;
	float t = TIME * wobble_speed + seed + desync;
	float n = sin(VERTEX.x * 5.0 + t) * cos(VERTEX.z * 4.0 - t * 1.3)
		+ 0.5 * sin((VERTEX.x + VERTEX.z) * 7.0 + t * 1.7);
	VERTEX += NORMAL * (inflate * (1.0 - tissue * 0.4) + n * wobble_amount * (1.0 - tissue * 0.7));
	VERTEX.x += bend_offset(VERTEX.z, desync);
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, power);
	ALBEDO = rim_color * intensity * (1.0 - tissue * 0.55);
	ALPHA = rim;
}
