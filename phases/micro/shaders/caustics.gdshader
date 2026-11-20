// Tide-pool floor far below the gameplay plane: animated caustic light, faded by fog.
// Biomes come from the same seamless noise image gameplay samples (BiomeField), so the
// floor tint always matches what spawns above it.
//
// The floor keeps its look at any Size: its patterns come in two layers, one four times
// the other, that cross-fade as you grow (zoom_level), so they never shrink to a fine
// tiling. From Tier 5 (a body big enough to see the pool's real bottom) a seabed of sand
// and pebbles fades in under the light (seabed).
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 deep_color : source_color = vec3(0.02, 0.09, 0.11);
uniform vec3 light_color : source_color = vec3(0.07, 0.27, 0.26);
// World units per pattern unit at the smallest layer (micro_phase.gd FLOOR_UNIT).
uniform float unit = 4.36;
uniform float speed = 0.25;
// log4 of how much bigger the body is than where the floor starts keeping its size: the
// layers are unit × 4^floor(zoom_level) and four times that, weighted by its fraction.
uniform float zoom_level = 0.0;
// Floating-origin offsets, pre-wrapped on the CPU to each layer's period (FLOOR_PERIOD
// pattern units), so they stay precise in float32.
uniform vec2 offset_small = vec2(0.0);
uniform vec2 offset_large = vec2(0.0);
uniform vec2 biome_offset = vec2(0.0);
uniform sampler2D biome_field : repeat_enable, filter_linear;
uniform float biome_tile_size = 400.0;
// Biome field values where one zone hands over to the next (0..1).
uniform float zone_edge_1 = 0.45;
uniform float zone_edge_2 = 0.8;
uniform float blend_width = 0.04;
// Linear multipliers (may exceed 1.0 to brighten a zone).
uniform vec3 tint_inner = vec3(1.0);
uniform vec3 tint_middle = vec3(1.0);
uniform vec3 tint_outer = vec3(1.0);
// An extra band at the bottom of the field (the Warm Shallows, Tier 7): below zone_edge_0
// the floor takes tint_edge. 0 = no band.
uniform float zone_edge_0 = 0.0;
uniform vec3 tint_edge = vec3(1.0);
// 0: open water over the caustic glow; 1: sand and pebbles on the bottom.
uniform float seabed = 0.0;
uniform vec3 sand_color : source_color = vec3(0.2, 0.19, 0.13);
uniform vec3 pebble_color : source_color = vec3(0.19, 0.21, 0.2);

// Pattern period, in pattern units: the caustic repeats every 8, pebble cells every 64.
const float PERIOD = 64.0;

float caustic(vec2 p, float t) {
	vec2 i = p;
	float c = 1.0;
	float inten = 0.005;
	for (int n = 0; n < 4; n++) {
		float tt = t * (1.0 - (3.5 / float(n + 1)));
		i = p + vec2(cos(tt - i.x) + sin(tt + i.y), sin(tt - i.y) + cos(tt + i.x));
		c += 1.0 / length(vec2(p.x / (sin(i.x + tt) / inten), p.y / (cos(i.y + tt) / inten)));
	}
	c /= 4.0;
	c = 1.17 - pow(c, 1.4);
	return pow(abs(c), 8.0);
}

vec2 hash2(vec2 c) {
	c = mod(c, PERIOD);
	vec2 h = vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)));
	return fract(sin(h) * 43758.5453);
}

float hash1(vec2 c) {
	return fract(sin(dot(mod(c, PERIOD), vec2(41.3, 289.1))) * 15731.743);
}

float value_noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash1(i), hash1(i + vec2(1.0, 0.0)), f.x),
		mix(hash1(i + vec2(0.0, 1.0)), hash1(i + vec2(1.0, 1.0)), f.x), f.y);
}

// One layer at pattern position x: its light, the bottom's brightness, and how much of
// the bottom there is stone.
vec3 layer(vec2 x, float t) {
	// The light: as the classic tileable caustic, wrapped, away from its p = 0 saturation.
	vec2 p = mod(x * (6.2831853 / 8.0), 6.2831853) - 250.0;
	float light = clamp(caustic(p, t), 0.0, 1.0);
	if (seabed <= 0.0) {
		return vec3(light, 0.0, 0.0);
	}
	// Pebbles: round stones of all sizes strewn over the sand, some cells bare, with a
	// shadow on the sand beside each.
	vec2 cell = floor(x);
	vec2 f = fract(x);
	float stone = 0.0;
	float rock = 0.0;
	float shade = 1.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 n = vec2(float(i), float(j));
			float h = hash1(cell + n);
			if (h < 0.5) {
				continue;
			}
			vec2 o = hash2(cell + n);
			vec2 at = n + 0.2 + o * 0.6;
			float rad = 0.12 + 0.3 * fract(h * 7.31);
			// A little squashed and turned, so they read as stones, not dots.
			vec2 d = f - at;
			float turn = h * 31.0;
			d = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * d * vec2(1.0, 1.35);
			float e = length(d) / rad;
			float here = 1.0 - smoothstep(0.88, 1.0, e);
			if (here > stone) {
				stone = here;
				// Domed, lit from one side, each stone its own shade.
				float dome = sqrt(max(1.0 - e * e, 0.0));
				float lit = clamp(0.5 - dot(d / rad, vec2(0.45, 0.6)), 0.0, 1.0);
				rock = (0.55 + 0.45 * dome + 0.35 * lit * dome) * (0.75 + 0.5 * fract(h * 13.7));
			}
			shade = min(shade, 0.65 + 0.35 * smoothstep(0.9, 1.5, length(f - at - vec2(0.06, 0.08)) / rad));
		}
	}
	// Sand: ripples bent by noise, and grain.
	float bend = value_noise(x * 0.35) * 4.0;
	float ripple = 0.5 + 0.5 * sin((x.x * 0.8 + x.y * 0.35 + bend) * 6.2831853 * 0.7);
	float grain = value_noise(x * 11.0);
	float sand = (0.75 + 0.3 * ripple * ripple + 0.12 * grain) * shade;
	return vec3(light, mix(sand, rock, stone), stone);
}

void fragment() {
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float level = max(zoom_level, 0.0);
	float k = floor(level);
	float w = fract(level);
	float small_unit = unit * pow(4.0, k);
	float t = TIME * speed;
	vec3 a = layer((world.xz + offset_small) / small_unit, t);
	vec3 b = layer((world.xz + offset_large) / (small_unit * 4.0), t * 0.9);
	// The fading layer goes out as the other comes in, so the total light stays even.
	vec3 m = mix(a, b, smoothstep(0.0, 1.0, w));
	float v = texture(biome_field, (world.xz + biome_offset) / biome_tile_size).r;
	vec3 tint = mix(tint_inner, tint_middle, smoothstep(zone_edge_1 - blend_width, zone_edge_1 + blend_width, v));
	tint = mix(tint, tint_outer, smoothstep(zone_edge_2 - blend_width, zone_edge_2 + blend_width, v));
	if (zone_edge_0 > 0.0) {
		tint = mix(tint_edge, tint, smoothstep(zone_edge_0 - blend_width, zone_edge_0 + blend_width, v));
	}
	vec3 water = deep_color + light_color * m.x;
	vec3 bottom = mix(sand_color, pebble_color, m.z) * m.y;
	vec3 bed = bottom * (0.7 + 1.6 * m.x) + light_color * m.x * 0.35;
	ALBEDO = mix(water, bed, seabed) * tint;
}
