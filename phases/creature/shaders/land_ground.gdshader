// The ground on land (docs/CREATURE_STAGE.md §5.1, §5.6): each zone's tint comes in through
// the vertex color (blended at zone edges), and how wet it is near the sea through its alpha.
// Its detail is real-sized, in metres (unit_m: metres per world unit): grains and grit, pebbles
// a mouse has to step round, stones, and patches of moss and darker earth metres across. Each
// layer fades out where it's smaller than a few pixels (the screen-space footprint), so a small
// creature sees pebbles and a big one sees the patches, and nothing shimmers. Nothing depends
// on where you stand.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform float unit_m = 0.0303;
uniform float waterline = 0.0;
uniform float wet_band = 4.0;
// 0 (day) .. 1 (night): the ground cools toward blue-grey.
uniform float darkness = 0.0;

varying vec3 world;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

// How much of a feature `size` metres across shows, `px` metres a pixel: none below about two
// pixels, all of it from eight.
float shows(float size, float px) {
	return smoothstep(2.0, 8.0, size / max(px, 1e-6));
}

// Round stones on a lattice `cell` metres apart, `odds` of the cells holding one: -1..1 darker or
// lighter where there's one, 0 elsewhere.
float stones(vec2 m, float cell, float odds) {
	vec2 g = m / cell;
	vec2 c = floor(g);
	vec2 centre = vec2(hash(c + 1.7), hash(c + 9.2)) * 0.6 + 0.2;
	float size = 0.14 + 0.2 * hash(c + 4.4);
	float inside = step(1.0 - odds, hash(c)) * (1.0 - smoothstep(size * 0.7, size, length(fract(g) - centre)));
	return inside * (hash(c + 3.1) * 2.0 - 0.7);
}

void fragment() {
	vec2 m = world.xz * unit_m;
	float px = max(length(fwidth(m)), 1e-6);
	// Broad patches (metres), then finer mottling, then grit (each as far as it shows).
	// (A layer too fine to show is its average, so the ground's brightness holds.)
	float n = noise(m * 0.09) * 0.3 + mix(0.5, noise(m * 0.45), shows(2.0, px)) * 0.25
		+ mix(0.5, noise(m * 2.2), shows(0.45, px)) * 0.25 + mix(0.5, noise(m * 11.0), shows(0.09, px)) * 0.2;
	vec3 col = COLOR.rgb * (0.78 + 0.36 * n);
	// Stones a person steps over, pebbles a mouse steps round, grit.
	float s = stones(m, 1.6, 0.12) * shows(0.3, px) + stones(m, 0.22, 0.16) * shows(0.04, px)
		+ stones(m, 0.035, 0.22) * shows(0.007, px);
	col *= 1.0 - clamp(s, -1.0, 1.0) * 0.3;
	// Ripples on sand (light ground), 6 cm apart; patches of moss on dark ground.
	float light = dot(COLOR.rgb, vec3(0.33));
	float ripple = sin(m.x * 105.0 + noise(m * 8.0) * 6.0) * 0.5 + 0.5;
	col *= mix(1.0, 0.94 + 0.08 * ripple, smoothstep(0.45, 0.7, light) * shows(0.06, px));
	float moss = smoothstep(0.55, 0.8, noise(m * 0.5 + 17.0)) * (1.0 - smoothstep(0.3, 0.55, light));
	col = mix(col, col * vec3(0.75, 1.05, 0.7), moss * 0.6);
	// Slopes: steep ground shows bare, darker earth and stone; the landforms read in any light.
	float steep = 1.0 - clamp(world_normal.y, 0.0, 1.0);
	vec3 bare = col * vec3(0.72, 0.68, 0.64) + vec3(0.03, 0.025, 0.02) * noise(m * 1.3);
	col = mix(col, bare, smoothstep(0.04, 0.22, steep));
	// Wet near the sea (the vertex alpha: 1 at the waterline), and anything under it.
	float wet = max(COLOR.a, 1.0 - smoothstep(waterline - wet_band, waterline, world.y));
	col = mix(col, col * 0.55 + vec3(0.0, 0.015, 0.03), wet);
	col = mix(col, col * vec3(0.55, 0.62, 0.8), darkness * 0.5);
	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.3, wet);
	SPECULAR = mix(0.2, 0.6, wet);
}
