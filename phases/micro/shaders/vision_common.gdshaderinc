// Sight (GDD §4.0), shared by the world filter (vision.gdshader, the screen) and the
// Evolution Editor's preview (vision_texture.gdshader, its viewport texture): coarse
// "sight pixels" (each the average of what's under it), a few shades of gray with ordered
// dithering, then posterized color, then nothing at all. VisionFilter sets these.

// One sight pixel, in pixels of the source (1 = full detail).
uniform float block = 1.0;
// Shades of gray (2 = black and white; 0 = keep color).
uniform float shades = 0.0;
// Steps per color channel once color is back (0 = smooth).
uniform float color_steps = 0.0;
uniform float saturation = 1.0;
uniform float contrast = 1.0;
uniform float brightness = 0.0;
uniform float dither = 0.0;
// 1 = nothing seen at all.
uniform float blackout = 0.0;
// How much of this applies (0 = the image as it is).
uniform float strength = 1.0;

const float BAYER[16] = {0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0};

float bayer(vec2 cell) {
	int x = int(mod(cell.x, 4.0));
	int y = int(mod(cell.y, 4.0));
	return BAYER[x + y * 4] / 16.0 - 0.47;
}

// The image at `uv` as the cell sees it. `pixel` is one source pixel in UV units.
vec4 see(sampler2D tex, vec2 uv, vec2 pixel) {
	vec2 px = uv / pixel;
	vec2 cell = floor(px / block);
	vec2 center = (cell + 0.5) * block;
	vec2 o = vec2(block * 0.25);
	vec3 c = texture(tex, (center + vec2(-o.x, -o.y)) * pixel).rgb;
	c += texture(tex, (center + vec2(o.x, -o.y)) * pixel).rgb;
	c += texture(tex, (center + vec2(-o.x, o.y)) * pixel).rgb;
	c += texture(tex, (center + vec2(o.x, o.y)) * pixel).rgb;
	c *= 0.25;
	vec4 original = texture(tex, uv);
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	l = clamp((l - 0.5) * contrast + 0.5 + brightness, 0.0, 1.0);
	float d = bayer(cell) * dither;
	vec3 seen;
	if (shades > 0.5) {
		float steps = max(shades - 1.0, 1.0);
		seen = vec3(floor(clamp(l + d / steps, 0.0, 1.0) * steps + 0.5) / steps);
	} else {
		vec3 col = clamp((c - 0.5) * contrast + 0.5 + brightness, 0.0, 1.0);
		col = mix(vec3(l), col, saturation);
		if (color_steps > 0.5) {
			col = floor(clamp(col + d / color_steps, 0.0, 1.0) * color_steps + 0.5) / color_steps;
		}
		seen = col;
	}
	seen *= 1.0 - blackout;
	return vec4(mix(original.rgb, seen, strength), mix(original.a, 1.0, strength));
}
