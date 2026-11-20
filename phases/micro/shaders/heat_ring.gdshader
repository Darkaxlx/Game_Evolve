// Heat Burst warning (Thermal Vents): a flickering orange ring whose inside fills as the
// burst builds, then a white-hot flash when it goes off (additive, on the water).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.42, 0.08);
uniform vec3 flash_color : source_color = vec3(1.0, 0.85, 0.55);
// 0..1 build-up, then 0..1 flash (fading).
uniform float progress = 0.0;
uniform float burst = 0.0;

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float inside = 1.0 - step(1.0, d);
	float edge = smoothstep(0.86, 0.95, d) * (1.0 - smoothstep(0.95, 1.0, d));
	float flicker = 0.65 + 0.35 * sin(TIME * (10.0 + 20.0 * progress));
	float fill = (1.0 - smoothstep(progress - 0.06, progress, d)) * (0.12 + 0.3 * progress);
	vec3 col = color * (edge * flicker * (0.5 + progress) + fill);
	col += flash_color * burst * (1.0 - d * 0.6) * 1.6;
	ALBEDO = col * inside;
	ALPHA = 1.0;
}
