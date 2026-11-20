// Opaque cell body: a wobbling membrane with a bright interior and darker edge.
// Paired with membrane_rim.gdshader (additive) for the glow, which avoids
// transparency-sorting problems on the Compatibility renderer.
// From Tier 5 the body is tissue (`tissue`, docs/BODY_PLANS.md §3.1): denser, less glowing,
// a fine mosaic of cells, and it bends as it swims (membrane_bend.gdshaderinc).
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_lambert, specular_disabled;

#include "res://phases/micro/shaders/membrane_bend.gdshaderinc"

uniform vec3 body_color : source_color = vec3(0.08, 0.45, 0.42);
uniform vec3 inner_color : source_color = vec3(0.55, 1.0, 0.85);
uniform float glow = 0.45;
uniform float wobble_amount = 0.05;
uniform float wobble_speed = 1.6;
uniform float seed = 0.0;
// 0..1 red damage flash.
uniform float flash = 0.0;
// 0 a cell's membrane .. 1 tissue (many cells, one body).
uniform float tissue = 0.0;
// Tissue cells across one body unit.
uniform float mosaic_scale = 7.0;

varying vec2 local_xz;

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

// Distance to the nearest cell center (0 in the middle of a cell, about 0.7 at its wall).
float mosaic(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float best = 1.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			best = min(best, length(o + hash2(i + o) - f));
		}
	}
	return best;
}

void vertex() {
	local_xz = VERTEX.xz;
	// Bodies sharing a material still wobble out of sync: phase also depends on position.
	// Cells of one kind share this material: their sizes (fixed while they swim) keep them
	// out of step. A world-position term here made swimming speed the wobble up.
	float desync = length(MODEL_MATRIX[0].xyz) * 3.7;
	float t = TIME * wobble_speed + seed + desync;
	float n = sin(VERTEX.x * 5.0 + t) * cos(VERTEX.z * 4.0 - t * 1.3)
		+ 0.5 * sin((VERTEX.x + VERTEX.z) * 7.0 + t * 1.7);
	VERTEX += NORMAL * n * wobble_amount * (1.0 - tissue * 0.7);
	VERTEX.x += bend_offset(VERTEX.z, desync);
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float edge = pow(1.0 - facing, 1.5);
	vec3 col = mix(inner_color, body_color, edge);
	if (tissue > 0.0) {
		// Cell walls darker, cell middles a little lighter: tissue, seen up close.
		float m = smoothstep(0.2, 0.75, mosaic(local_xz * mosaic_scale));
		vec3 cells = mix(mix(body_color, inner_color, 0.55), body_color * 0.55, m);
		col = mix(col, cells, tissue * 0.75);
	}
	ALBEDO = mix(col, vec3(1.0, 0.25, 0.2), flash * 0.7);
	EMISSION = mix(inner_color * glow * (1.0 - edge * 0.7) * (1.0 - tissue * 0.65), vec3(1.0, 0.2, 0.15), flash * 0.6);
}
