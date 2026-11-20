// Food items drawn with a MultiMesh. Per-instance color comes in through COLOR;
// each instance gets its own spin and bob phase from its instance id.
// `dim` greys out food the player's diet can't digest (one material per food type).
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

uniform float glow = 0.6;
uniform float bob_height = 0.25;
uniform float dim = 0.0;
// 0 for food attached to plants: no spin, a gentle sway instead.
uniform float spin_speed = 1.0;

float hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void vertex() {
	float ph = hash(float(INSTANCE_ID)) * 6.28318;
	float spin = (TIME * (0.4 + hash(float(INSTANCE_ID) + 7.0)) + ph) * spin_speed
		+ sin(TIME * 0.9 + ph) * 0.12 * (1.0 - spin_speed);
	float c = cos(spin);
	float s = sin(spin);
	VERTEX.xz = mat2(vec2(c, s), vec2(-s, c)) * VERTEX.xz;
	VERTEX.y += sin(TIME * 1.3 + ph) * bob_height * spin_speed;
}

void fragment() {
	float grey = dot(COLOR.rgb, vec3(0.3, 0.55, 0.15));
	vec3 col = mix(COLOR.rgb, vec3(grey) * 0.4, dim);
	ALBEDO = col;
	EMISSION = col * glow * (1.0 - dim * 0.8);
}
