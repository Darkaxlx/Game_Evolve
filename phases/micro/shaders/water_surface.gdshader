// The water surface, seen at Emergence: a translucent, rippling sheet. From below it's
// a bright silvery ceiling; from above it's a clear teal film over the pool.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

uniform vec3 color : source_color = vec3(0.3, 0.7, 0.72);
uniform vec3 sheen : source_color = vec3(0.85, 1.0, 0.97);
uniform float opacity = 0.32;
uniform float fade = 1.0;
uniform float ripple_scale = 0.5;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz * ripple_scale;
	float w = sin(p.x * 1.3 + TIME * 1.1) * sin(p.y * 1.1 - TIME * 0.8)
		+ 0.5 * sin((p.x - p.y) * 2.3 + TIME * 1.7);
	float facing = abs(dot(NORMAL, VIEW));
	float fresnel = pow(1.0 - facing, 3.0);
	bool from_below = !FRONT_FACING;
	vec3 col = color * (0.85 + 0.15 * w) + sheen * fresnel * 0.6;
	if (from_below) {
		col = mix(col, sheen, 0.35 + 0.15 * w);
	}
	ALBEDO = col;
	ALPHA = clamp(opacity + fresnel * 0.5 + (from_below ? 0.2 : 0.0), 0.0, 0.92) * fade;
}
