// The skin's code, shared by skin.gdshader and skin_bitten.gdshader (a carcass).

uniform vec4 back_color : source_color = vec4(0.25, 0.55, 0.5, 1.0);
uniform vec4 belly_color : source_color = vec4(0.85, 0.9, 0.78, 1.0);
uniform vec4 rim_color : source_color = vec4(0.55, 1.0, 0.9, 1.0);
uniform float rim_strength = 0.3;
// Per slot: tint (rgb) and glow (a).
uniform vec4 mat_tint[8];
// Per slot: pattern id, pattern scale, pattern strength, roughness.
uniform vec4 mat_look[8];
// Per slot: specular.
uniform float mat_specular[8];
// 0..1: a white flash (hit, heartbeat).
uniform float flash = 0.0;
// The world → the body's own space (CreatureBody sets it each frame): the torso and every
// limb, wherever its mesh lives, share one pattern and one sense of up and down.
uniform mat4 to_body = mat4(1.0);
// The body's own space → the world (to_body's inverse; CreatureBody sets both).
uniform mat4 from_body = mat4(1.0);
// A bite (CreatureBody.bite_at): the front of the body bends down about bend_pivot (body
// space), turned bend_angle radians nose-down about the body's side axis. The bend fades in
// from bend_span.x to bend_span.y along the body (z), and nothing below bend_floor (y: the
// legs, the belly) bends, so a neck curves down and a stubby snout nods. It turns bend_turn
// radians to the side as well (toward +x), to meet what it bites.
uniform vec3 bend_pivot = vec3(0.0);
uniform float bend_angle = 0.0;
uniform float bend_turn = 0.0;
uniform vec2 bend_span = vec2(0.0, 1.0);
uniform float bend_floor = -10.0;
#ifdef BITTEN
// Bites taken out of a carcass (CarcassField): center in the body's own space (xyz) and
// radius (w). The skin inside one is gone; through the hole you see the crater's wall, solid
// flesh (traced through the bites from the camera, with its own depth).
uniform vec4 bites[32];
uniform int bite_count = 0;
uniform vec4 flesh_color : source_color = vec4(0.62, 0.16, 0.13, 1.0);
// 0..1: how dead it looks (the colors dull).
uniform float dead = 1.0;
#endif

varying vec3 body_pos;
varying vec3 body_normal;
varying vec4 w_a;
varying vec4 w_b;

void vertex() {
	body_pos = (to_body * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	body_normal = normalize(mat3(to_body) * (MODEL_NORMAL_MATRIX * NORMAL));
	w_a = COLOR;
	w_b = vec4(UV, UV2);
	if (abs(bend_angle) > 0.0001 || abs(bend_turn) > 0.0001) {
		float w = smoothstep(bend_span.x, bend_span.y, body_pos.z) * smoothstep(bend_floor - 0.25, bend_floor + 0.25, body_pos.y);
		float a = bend_angle * w;
		float c = cos(a);
		float s = sin(a);
		float ct = cos(bend_turn * w);
		float st = sin(bend_turn * w);
		vec3 d = body_pos - bend_pivot;
		d = vec3(d.x, d.y * c - d.z * s, d.y * s + d.z * c);
		d = vec3(d.x * ct + d.z * st, d.y, -d.x * st + d.z * ct);
		vec3 bent = bend_pivot + d;
		mat4 to_model = inverse(MODEL_MATRIX) * from_body;
		VERTEX = (to_model * vec4(bent, 1.0)).xyz;
		vec3 n = mat3(to_body) * mat3(MODEL_MATRIX) * NORMAL;
		n = vec3(n.x, n.y * c - n.z * s, n.y * s + n.z * c);
		n = vec3(n.x * ct + n.z * st, n.y, -n.x * st + n.z * ct);
		NORMAL = normalize(mat3(to_model) * n);
	}
}

float hash1(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

vec3 hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash1(i + vec3(0, 0, 0)), hash1(i + vec3(1, 0, 0)), f.x),
			mix(hash1(i + vec3(0, 1, 0)), hash1(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash1(i + vec3(0, 0, 1)), hash1(i + vec3(1, 0, 1)), f.x),
			mix(hash1(i + vec3(0, 1, 1)), hash1(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// Distance to the nearest cell edge (x) and to its center (y), for scales and plates.
vec2 cells(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int z = -1; z <= 1; z++) {
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec3 g = vec3(float(x), float(y), float(z));
				vec3 r = g + hash3(i + g) - f;
				float d = dot(r, r);
				if (d < d1) {
					d2 = d1;
					d1 = d;
				} else if (d < d2) {
					d2 = d;
				}
			}
		}
	}
	return vec2(sqrt(d2) - sqrt(d1), sqrt(d1));
}

// One material's color at this point: the body's color, tinted and patterned.
vec3 shade(int pattern, vec3 base, float scale, float strength, vec3 p, float up) {
	vec3 c = base;
	if (pattern == 0) { // smooth skin, lightly mottled along the back
		float n = noise(p * scale) * 0.65 + noise(p * scale * 2.3) * 0.35;
		c = mix(c, c * 0.62, smoothstep(0.55, 0.68, n) * strength * up);
	} else if (pattern == 1) { // scales: small cells with dark seams and a lighter middle
		vec2 e = cells(p * scale);
		c *= mix(0.55, 1.08, smoothstep(0.0, 0.18, e.x)) * mix(1.06, 0.92, e.y);
		c = mix(base, c, strength);
	} else if (pattern == 2) { // plates: big flat plates, deep seams
		vec2 e = cells(p * scale);
		c *= mix(0.35, 1.0, smoothstep(0.0, 0.09, e.x));
		c = mix(base, c, strength);
	} else if (pattern == 3) { // fur: fine streaks running along the body
		float s = noise(vec3(p.x * scale * 6.0, p.y * scale * 6.0, p.z * scale * 0.8));
		c *= mix(0.72, 1.12, s);
		c = mix(base, c, strength);
	} else if (pattern == 4) { // hide: leathery wrinkles
		float r = 1.0 - abs(noise(p * scale) * 2.0 - 1.0);
		c *= mix(1.0, 0.7, pow(r, 6.0) * strength);
	} else if (pattern == 5) { // shell: growth bands
		float b = sin(length(p.xz) * scale * 3.0 + noise(p * 3.0) * 2.0);
		c *= mix(0.78, 1.1, smoothstep(-0.4, 0.4, b) * strength + (1.0 - strength) * 0.7);
	} else if (pattern == 6) { // spots: bold round patches
		float n = noise(p * scale);
		c = mix(c, c * 0.35 + vec3(0.04), smoothstep(0.6, 0.66, n) * strength);
	} else if (pattern == 7) { // glow: bright veins
		float v = 1.0 - abs(noise(p * scale) * 2.0 - 1.0);
		c = mix(c, c * 1.2, pow(v, 8.0) * strength);
	}
	return c;
}

void fragment() {
#ifdef BITTEN
	// Ragged-edged bites: gone inside them, raw at their rims.
	float wound = 1.0e9;
	for (int i = 0; i < bite_count; i++) {
		vec4 b = bites[i];
		float ragged = b.w * (0.8 + 0.4 * noise(body_pos * (5.0 / max(b.w, 0.01)) + vec3(float(i) * 7.3)));
		float d = length(body_pos - b.xyz) - ragged;
		if (d < 0.0) {
			discard;
		}
		wound = min(wound, d / max(b.w, 0.01));
	}
#endif
	float up = smoothstep(-0.55, 0.45, body_normal.y);
	vec3 base = mix(belly_color.rgb, back_color.rgb, up);
	float w[8] = float[8](w_a.r, w_a.g, w_a.b, w_a.a, w_b.x, w_b.y, w_b.z, w_b.w);
	float total = 0.0;
	for (int i = 0; i < 8; i++) {
		total += w[i];
	}
	if (total < 0.001) {
		w[0] = 1.0;
		total = 1.0;
	}
	vec3 col = vec3(0.0);
	float rough = 0.0;
	float spec = 0.0;
	float glow = 0.0;
	for (int i = 0; i < 8; i++) {
		float k = w[i] / total;
		if (k < 0.01) {
			continue;
		}
		vec4 tint = mat_tint[i];
		vec4 look = mat_look[i];
		col += shade(int(look.x + 0.5), base * tint.rgb, look.y, look.z, body_pos, up) * k;
		rough += look.w * k;
		spec += mat_specular[i] * k;
		glow += tint.a * k;
	}
	if (glow > 0.0) {
		float v = 1.0 - abs(noise(body_pos * 4.0 + vec3(0.0, TIME * 0.3, 0.0)) * 2.0 - 1.0);
		col += rim_color.rgb * glow * (0.35 + 0.65 * pow(v, 6.0));
	}
#ifdef BITTEN
	col = mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))) * 0.75, dead * 0.45);
	glow *= 1.0 - dead;
	vec3 flesh = flesh_color.rgb * (0.65 + 0.35 * noise(body_pos * 11.0));
	col = mix(flesh, col, smoothstep(0.0, 0.18, wound));
	DEPTH = FRAGCOORD.z;
	if (!FRONT_FACING) {
		// The far skin's inside, seen through a bite: the ray from the camera went into the
		// bites' hollow through the hole; where it leaves the hollow (into flesh) is the
		// crater's wall. Out the far side through another bite: a hole right through.
		vec3 cam = (to_body * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
		vec3 ray = body_pos - cam;
		float t_back = length(ray);
		ray /= max(t_back, 1e-5);
		float t_out = -1.0;
		int wall = -1;
		// Into the hollow: the first bite the ray meets...
		float t_in = 1.0e9;
		for (int i = 0; i < bite_count; i++) {
			vec3 oc = cam - bites[i].xyz;
			float rr = bites[i].w * 1.1;
			float bb = dot(oc, ray);
			float h = bb * bb - (dot(oc, oc) - rr * rr);
			if (h > 0.0) {
				float far_t = -bb + sqrt(h);
				if (far_t > 0.0 && -bb - sqrt(h) < t_in) {
					t_in = max(-bb - sqrt(h), 0.0);
				}
			}
		}
		// ...and out of it, through every bite that overlaps along the way.
		t_out = t_in;
		for (int pass = 0; pass < 4; pass++) {
			for (int i = 0; i < bite_count; i++) {
				vec3 oc = cam - bites[i].xyz;
				float rr = bites[i].w * 1.1;
				float bb = dot(oc, ray);
				float h = bb * bb - (dot(oc, oc) - rr * rr);
				if (h > 0.0) {
					float a0 = -bb - sqrt(h);
					float a1 = -bb + sqrt(h);
					if (a0 <= t_out + 1e-4 && a1 > t_out) {
						t_out = a1;
						wall = i;
					}
				}
			}
		}
		if (wall >= 0 && t_out >= t_back - 0.002) {
			discard;
		}
		vec3 p = body_pos;
		float deep = 0.0;
		if (wall >= 0) {
			p = cam + ray * t_out;
			vec3 n_body = normalize(bites[wall].xyz - p);
			NORMAL = normalize((VIEW_MATRIX * from_body * vec4(n_body, 0.0)).xyz);
			vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * from_body * vec4(p, 1.0);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
			DEPTH = clip.z / clip.w * 0.5 + 0.5;
#else
			DEPTH = clip.z / clip.w;
#endif
			deep = clamp((t_out - t_in) / max(bites[wall].w * 2.2, 1e-4), 0.0, 1.0);
		}
		// Raw flesh, darker and wetter deeper in, with fibres.
		float fibre = noise(p * 14.0) * 0.6 + noise(p * 31.0) * 0.4;
		col = flesh_color.rgb * mix(1.05, 0.55, deep) * (0.7 + 0.45 * fibre);
		col = mix(col, vec3(0.92, 0.85, 0.78), smoothstep(0.72, 0.8, noise(p * 9.0)) * 0.35);
		rough = 0.35;
		spec = 0.55;
	}
#endif
	ALBEDO = mix(col, vec3(1.0), flash * 0.6);
	ROUGHNESS = rough;
	SPECULAR = spec;
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = rim_color.rgb * fresnel * rim_strength + rim_color.rgb * glow * 0.6 + vec3(flash * 0.35);
#ifdef BITTEN
	if (!FRONT_FACING) {
		EMISSION = vec3(0.0);
	}
#endif
}
