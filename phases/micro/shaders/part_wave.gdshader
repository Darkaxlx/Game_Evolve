// Whip-like motion for flagella and cilia. The mesh runs along local Y; the wave grows
// from the base (fixed to the membrane) toward the tip.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform vec3 color : source_color = vec3(0.6, 1.0, 0.9);
uniform float glow = 0.5;
uniform float amplitude = 0.12;
uniform float frequency = 6.0;
uniform float speed = 6.0;
uniform float offset = 0.0;
uniform float half_length = 0.8;

void vertex() {
	float along = clamp((VERTEX.y + half_length) / (2.0 * half_length), 0.0, 1.0);
	// Out of step by the part's own phase and its body's size, not its world position
	// (which made the wave race as the cell swam).
	float phase = offset + length(MODEL_MATRIX[0].xyz) * 4.1;
	VERTEX.x += sin(VERTEX.y * frequency - TIME * speed + phase) * amplitude * along;
}

void fragment() {
	ALBEDO = color;
	EMISSION = color * glow;
}
