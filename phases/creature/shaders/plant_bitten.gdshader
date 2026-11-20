shader_type spatial;
render_mode cull_disabled;
// A plant being browsed (PlantMeals): its own copy, drawn apart from the island's MultiMeshes.
// Each vertex's UV is (organ, along) from LandPlants: the organ it's part of (a stem, a frond:
// -1 for wood, never eaten) and how far along it (0 where it grows from, 1 at its tip).
// Inside a bite (plant units: center xyz, radius w) the organs are gone, and so is each organ
// beyond its cut (what a bite cut off falls away with it).
uniform vec4 bites[32];
uniform int bite_count = 0;
// The cut along each organ (4 to a vec4; 2.0: uncut).
uniform vec4 cuts[24];
// Fading out of the way of the camera (LandFlora.fade_between), dithered. (Plants you can bite
// don't, nor open SeeThrough's window: you'd lose sight of how much of one you've eaten.)
uniform float fade = 0.0;
#include "res://phases/shared/shaders/see_through.gdshaderinc"

varying vec3 local_pos;
varying vec2 tag;

void vertex() {
	local_pos = VERTEX;
	tag = UV;
}

void fragment() {
	if (tag.x > -0.5) {
		int o = int(tag.x + 0.5) % 1000;  // LandPlants.BRANCH: what grows off the spine
		if (tag.y > cuts[o / 4][o % 4] + 0.0001) {
			discard;
		}
		for (int i = 0; i < 32; i++) {
			if (i >= bite_count) {
				break;
			}
			if (distance(local_pos, bites[i].xyz) < bites[i].w) {
				discard;
			}
		}
	}
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.85;
	if (see_through_drop(1.0 - fade, FRAGCOORD.xy)) {
		discard;
	}
}
