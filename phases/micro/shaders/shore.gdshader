// The beach the cell crawls onto at Emergence: dry sand above the water, darker wet
// sand at the waterline, teal-tinted sand with dancing caustics below it, and a
// glowing band at the waterline that guides the cell in.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform vec3 dry_color : source_color = vec3(0.86, 0.76, 0.56);
uniform vec3 wet_color : source_color = vec3(0.42, 0.36, 0.26);
uniform vec3 glow_color : source_color = vec3(0.55, 1.0, 0.9);
uniform vec3 caustic_color : source_color = vec3(0.35, 0.75, 0.7);
// World height of the water surface, and the width of the wet band above it.
uniform float waterline = 0.0;
uniform float wet_band = 2.0;
// Converts world units to pattern units (1 / the cell's radius).
uniform float ripple_scale = 1.0;
uniform float glow = 0.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz * ripple_scale;
	float wet = 1.0 - smoothstep(waterline, waterline + wet_band, world_pos.y);
	float under = 1.0 - smoothstep(waterline - wet_band * 0.4, waterline, world_pos.y);
	// Wind ripples across the sand, and a soft grain.
	float ripple = sin(p.x * 1.7 + sin(p.y * 1.3) * 1.5) * 0.5 + 0.5;
	float grain = sin(p.x * 23.0 + p.y * 7.0) * sin(p.y * 19.0 - p.x * 5.0) * 0.5 + 0.5;
	vec3 col = mix(dry_color, wet_color, wet) * (0.9 + 0.08 * ripple + 0.02 * grain);
	col = mix(col, col * vec3(0.55, 0.85, 0.85), under);
	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.55, wet);
	float c = sin(p.x * 2.1 + TIME * 0.8 + sin(p.y * 1.7 + TIME * 0.3)) * sin(p.y * 2.3 - TIME * 0.6 + sin(p.x * 1.3));
	float caustic = pow(abs(c), 5.0) * under;
	float line = 1.0 - smoothstep(0.0, wet_band * 0.5, abs(world_pos.y - waterline));
	float pulse = 0.75 + 0.25 * sin(TIME * 2.0);
	EMISSION = glow_color * line * glow * pulse + caustic_color * caustic * 0.6;
}
