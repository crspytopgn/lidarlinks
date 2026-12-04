// Baked hill shadows and sky occlusion of the ground itself (GroundShade):
// drawn once per hole into a small off-screen map, one pixel per height
// sample. Each pixel looks along the ground's height map towards the sun
// for the highest horizon there (a hill, a bank, a dune between it and the
// sun: hill shadow, with a soft edge as wide as the sun's glow), and round
// eight directions for how much of the sky the land around leaves open
// (hollows, valleys, the foot of a bank and a bunker's face read darker,
// as under a real sky). The real-time sun shadow only reaches a short way
// in the browser; past it this is what lets the far hills shade each other.
// Out: G the sky the land leaves open, B the hill's sun shadow (R is left
// white for the trees' stamps).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;

uniform sampler2D heights : filter_nearest, repeat_disable;
uniform vec4 rect; // x, z, width, depth the heights cover
uniform vec2 grid = vec2(1.0); // height samples across and down
uniform vec2 sun_dir = vec2(0.0, 1.0); // across the ground, towards the sun
uniform float sun_tan = 0.6; // the sun's height, rise over run
uniform float softness = 0.05; // half the soft edge, rise over run
uniform float reach = 600.0; // metres looked along towards the sun
uniform float sky_reach = 120.0; // metres looked round for the sky
uniform float sky_strength = 0.65;

float height(vec2 p) {
	vec2 g = (p - rect.xy) / rect.zw * grid - 0.5;
	g = clamp(g, vec2(0.0), grid - 1.0);
	ivec2 m = ivec2(grid) - 1;
	ivec2 i = min(ivec2(floor(g)), m);
	vec2 f = g - vec2(i);
	float a = texelFetch(heights, i, 0).r;
	float b = texelFetch(heights, min(i + ivec2(1, 0), m), 0).r;
	float c = texelFetch(heights, min(i + ivec2(0, 1), m), 0).r;
	float d = texelFetch(heights, min(i + ivec2(1, 1), m), 0).r;
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 cell = rect.zw / grid;
	vec2 p = rect.xy + UV * rect.zw;
	float h0 = height(p) + 0.25;
	float first = max(cell.x, cell.y) * 1.5;

	// The highest horizon towards the sun, as rise over run.
	float top = -10.0;
	float r = first;
	for (int k = 0; k < 56; k++) {
		top = max(top, (height(p + sun_dir * r) - h0) / r);
		r *= 1.11;
		if (r > reach) {
			break;
		}
	}
	float sun = smoothstep(-softness, softness, sun_tan - top);

	// The open sky round eight directions: 1 - sin(horizon angle) each.
	float open = 0.0;
	for (int d = 0; d < 8; d++) {
		float a = float(d) * 0.7853982 + 0.3;
		vec2 dir = vec2(cos(a), sin(a));
		float t = 0.0;
		float s = first;
		for (int k = 0; k < 14; k++) {
			t = max(t, (height(p + dir * s) - h0) / s);
			s *= 1.3;
			if (s > sky_reach) {
				break;
			}
		}
		open += 1.0 - t * inversesqrt(1.0 + t * t);
	}
	open /= 8.0;
	ALBEDO = vec3(1.0, mix(1.0, open, sky_strength), sun);
}
