// A giant on the deep background plane: soft-edged, hazy and translucent, so it reads
// as blurred and far away (the Compatibility renderer has no depth of field).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;

uniform vec3 body_color : source_color = vec3(0.3, 0.2, 0.1);
uniform vec3 inner_color : source_color = vec3(1.0, 0.7, 0.4);
uniform vec3 haze_color : source_color = vec3(0.03, 0.1, 0.11);
// 0 = fully hazy and faint (deep), 1 = crisp (risen to the player's plane).
uniform float clarity = 0.0;
uniform float fade = 1.0;
uniform float wobble_amount = 0.05;
uniform float wobble_speed = 1.1;
uniform float seed = 0.0;

void vertex() {
	float t = TIME * wobble_speed + seed;
	float n = sin(VERTEX.x * 4.0 + t) * cos(VERTEX.z * 3.0 - t * 1.2)
		+ 0.5 * sin((VERTEX.x + VERTEX.z) * 5.0 + t * 1.5);
	VERTEX += NORMAL * n * wobble_amount;
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float edge = pow(1.0 - facing, 1.2);
	vec3 col = mix(inner_color, body_color, edge);
	col = mix(col, haze_color, 0.55 * (1.0 - clarity));
	ALBEDO = col;
	// Soft silhouette: fades out toward the rim, sharpening as clarity rises.
	float soft = smoothstep(0.0, mix(0.75, 0.15, clarity), facing);
	ALPHA = mix(0.45, 1.0, clarity) * soft * fade;
}
