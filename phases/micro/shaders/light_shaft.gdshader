// Sunbeam: one ray of light standing on the water (a camera-facing quad; additive).
// Brightest where it meets the water, fading upward and toward its edges, flickering
// slowly.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.95, 0.7);
uniform float strength = 0.45;
uniform float fade = 1.0;
uniform float phase = 0.0;

void fragment() {
	// QuadMesh UV: y = 0 at the top, 1 at the water.
	float down = pow(UV.y, 1.6);
	float across = sin(UV.x * PI);
	float flicker = 0.7 + 0.3 * sin(TIME * 0.9 + phase);
	ALBEDO = color * strength * fade * down * across * across * flicker;
}
