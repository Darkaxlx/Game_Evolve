// Sunbeam: the pool of light it casts on the water (additive), rippling slowly.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.95, 0.7);
uniform float strength = 0.35;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p);
	float disc = 1.0 - smoothstep(0.5, 1.0, d);
	float edge = smoothstep(0.86, 0.95, d) * (1.0 - smoothstep(0.95, 1.0, d));
	float ripple = 0.75 + 0.25 * sin(p.x * 9.0 + TIME * 1.1) * sin(p.y * 8.0 - TIME * 0.8);
	ALBEDO = color * strength * (disc * ripple + edge * 0.8);
}
