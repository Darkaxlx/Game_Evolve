// Depth of field on land (LandDof): a full-screen quad drawn first in the transparent pass, so
// it blurs everything opaque. The see-through sea is drawn after it and stays sharp. Godot's
// own lens blur is missing from the Compatibility renderer.
// The blur is a lens's: with the focus on you at `focus` and a sharp band of ±`band` around
// it, something at distance z blurs by strength × (1 − (focus + band) / z) behind you and
// strength × ((focus − band) / z − 1) in front, as a share of `max_px`.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float focus = 10.0;
uniform float band = 1.0;
uniform float strength = 1.0;
// The widest blur, in pixels at 1080 lines.
uniform float max_px = 16.0;

// Two rings of taps, outer and inner.
const vec2 DISK[12] = vec2[](
	vec2(0.0, 1.0), vec2(0.866, 0.5), vec2(0.866, -0.5), vec2(0.0, -1.0), vec2(-0.866, -0.5), vec2(-0.866, 0.5),
	vec2(0.25, 0.433), vec2(0.5, 0.0), vec2(0.25, -0.433), vec2(-0.25, -0.433), vec2(-0.5, 0.0), vec2(-0.25, 0.433));

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0);
}

float view_z(vec2 uv, mat4 inv_proj) {
	float d = textureLod(depth_tex, uv, 0.0).r;
	vec4 v = inv_proj * vec4(vec3(uv, d) * 2.0 - 1.0, 1.0);
	return -v.z / v.w;
}

// Blur as a share of max_px (0..1).
float blur(float z) {
	float behind = 1.0 - (focus + band) / z;
	float in_front = (focus - band) / z - 1.0;
	return clamp(strength * max(behind, in_front), 0.0, 1.0);
}

void fragment() {
	float c = blur(view_z(SCREEN_UV, INV_PROJECTION_MATRIX));
	if (c < 0.02) {
		discard;
	}
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float radius = c * max_px * VIEWPORT_SIZE.y / 1080.0;
	// A blurrier mip fills the gaps between taps.
	float lod = log2(max(radius * 0.5, 1.0));
	vec3 sum = textureLod(screen_tex, SCREEN_UV, lod).rgb;
	float w = 1.0;
	for (int i = 0; i < 12; i++) {
		vec2 uv = SCREEN_UV + DISK[i] * radius * px;
		// A sharper neighbour (you) doesn't smear onto the blurred background.
		float wi = clamp(blur(view_z(uv, INV_PROJECTION_MATRIX)) / c, 0.0, 1.0);
		sum += textureLod(screen_tex, uv, lod).rgb * wi;
		w += wi;
	}
	ALBEDO = sum / w;
	ALPHA = smoothstep(0.02, 0.15, c);
}
