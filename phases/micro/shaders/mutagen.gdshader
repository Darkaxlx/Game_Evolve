// Mutagen: an iridescent, hue-cycling shell (additive, so it never sorts wrong).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;

uniform float intensity = 1.4;

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, 1.4);
	vec3 rainbow = 0.5 + 0.5 * cos(6.28318 * (TIME * 0.35 + rim * 0.8 + vec3(0.0, 0.33, 0.67)));
	ALBEDO = rainbow * intensity * (0.35 + rim);
	ALPHA = 0.85;
}
