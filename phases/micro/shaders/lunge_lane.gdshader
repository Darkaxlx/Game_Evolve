// Warning lane for an apex creature's lunge: red chevrons sweeping along the path,
// filling up as the wind-up completes (additive, on the water).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.25, 0.12);
// 0..1 wind-up progress.
uniform float progress = 0.0;

void fragment() {
	// UV.y runs along the lane: 0 at the creature, 1 where the lunge ends.
	float along = UV.y;
	float across = abs(UV.x - 0.5) * 2.0;
	float edge = smoothstep(0.75, 0.95, across) * (1.0 - smoothstep(0.95, 1.0, across));
	float chevron = fract(along * 6.0 - across * 0.6 - TIME * 2.5);
	chevron = smoothstep(0.0, 0.15, chevron) * (1.0 - smoothstep(0.35, 0.5, chevron));
	float filled = 1.0 - smoothstep(progress - 0.05, progress, along);
	float body = (chevron * 0.55 + 0.12) * (1.0 - across * 0.6) * filled;
	float pulse = 0.65 + 0.35 * sin(TIME * 14.0);
	ALBEDO = color * (edge * 0.8 + body) * (0.4 + 0.6 * progress) * pulse;
	ALPHA = 1.0;
}
