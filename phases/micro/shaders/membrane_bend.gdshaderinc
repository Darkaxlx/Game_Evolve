// Shared by membrane_core and membrane_rim (they must move together, or the glow shell
// drifts off the body): a body plan's swimming wave (docs/BODY_PLANS.md §6.2). A sideways
// wave runs from head to tail, growing toward the tail, so a worm or a fish bends as it
// swims. 0 amplitude (a cell) leaves the body as it was.

// Sideways sway at the tail, in body units.
uniform float bend = 0.0;
// Where the wave is (radians): a body driven from script (the player) sets it each frame;
// shared bodies (a species) leave it and swim at bend_speed.
uniform float bend_phase = 0.0;
uniform float bend_speed = 0.0;
// The body's front (z, body units) and its length: the head holds still, the tail swings.
uniform float bend_front = 1.0;
uniform float bend_length = 2.0;
// Waves along the body (a worm ~1.5, a fish ~0.8).
uniform float bend_waves = 1.0;
// 1: shared bodies swim out of step by size. 0: a body whose parts ride the wave from
// script (the player), which must match CellBody._bend_at exactly.
uniform float bend_desync = 1.0;

float bend_back(float z) {
	return clamp((bend_front - z) / max(bend_length, 0.01), 0.0, 1.0);
}

// How far a point at `z` is pushed sideways (x).
float bend_offset(float z, float desync) {
	float back = bend_back(z);
	float phase = bend_phase + TIME * bend_speed + desync * bend_desync;
	return bend * back * back * sin(back * bend_waves * 6.2831853 - phase);
}
