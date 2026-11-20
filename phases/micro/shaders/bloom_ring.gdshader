// Nutrient Bloom marker: a soft pulsing ring of light on the water (additive).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 color : source_color = vec3(0.7, 1.0, 0.45);
uniform float strength = 0.6;

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float ring = smoothstep(0.78, 0.93, d) * (1.0 - smoothstep(0.93, 1.0, d));
	float fill = (1.0 - smoothstep(0.0, 0.95, d)) * 0.12;
	float pulse = 0.75 + 0.25 * sin(TIME * 3.0);
	ALBEDO = color * (ring + fill) * strength * pulse;
	ALPHA = 1.0;
}
