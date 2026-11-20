// A window round you (the user, 2026-10-30: "a radius around the creature that makes objects in
// the way transparent"): what's nearer the camera than you, within see_radii of your size of you
// on screen, dithers away, soft at the edge. SeeThrough sets these on every material using it.
uniform vec3 see_world = vec3(0.0);
// Your size (world units); 0: no window.
uniform float see_size = 0.0;
uniform float see_radii = 1.8;

// Whether a pixel at `frag` (FRAGCOORD.xy) of something `keep` (0..1) there is dropped: an
// ordered 4×4 dither (the Compatibility renderer doesn't dither a shader's ALPHA itself).
bool see_through_drop(float keep, vec2 frag) {
	if (keep >= 0.999) {
		return false;
	}
	ivec2 p = ivec2(mod(frag, 4.0));
	int i = p.x + p.y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return keep <= (m[i] + 0.5) / 16.0;
}

// How much of a fragment at `view_pos` (view space) to keep, 0..1.
float see_through_keep(vec3 view_pos, mat4 view_matrix, mat4 inv_view_matrix, mat4 projection_matrix, vec2 viewport) {
	if (see_size <= 0.0) {
		return 1.0;
	}
	vec4 you_view = view_matrix * vec4(see_world, 1.0);
	float you_depth = -you_view.z;
	// Only what's nearer the camera than your middle (a frond growing round you hides you too).
	if (you_depth <= 0.0 || -view_pos.z > you_depth) {
		return 1.0;
	}
	vec4 you_clip = projection_matrix * you_view;
	vec4 frag_clip = projection_matrix * vec4(view_pos, 1.0);
	vec2 aspect = vec2(viewport.x / max(viewport.y, 1.0), 1.0);
	vec2 offset = (frag_clip.xy / frag_clip.w - you_clip.xy / you_clip.w) * aspect;
	// The window's edge: a point beside you, across the view (in world units: the camera rig
	// is scaled as you grow, so view space isn't).
	vec3 across = normalize(inv_view_matrix[0].xyz);
	vec4 edge_clip = projection_matrix * view_matrix * vec4(see_world + across * see_size * see_radii, 1.0);
	float window = length((edge_clip.xy / edge_clip.w - you_clip.xy / you_clip.w) * aspect);
	float r = length(offset) / max(window, 1e-5);
	return smoothstep(0.6, 1.0, r);
}
