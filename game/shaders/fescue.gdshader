// Tall fescue on the hills (FescueField): out-of-play deep rough grown as
// tufts of fine grey-green grass 40 to 75 cm tall with pale seed heads
// standing above it, from the fescue atlas (tools/grass/fescue_atlas.py). Each
// instance is three crossed cards; INSTANCE_CUSTOM.rgb is the ground's
// colour under it (sRGB) and .a picks the tuft and the sway phase. Fades in
// past the near 3D tufts (so a ball in the rough by the camera stays in
// view) and sinks into the ground towards the far edge. Normals point up
// so the tufts take the ground's light. Forward+ and Compatibility.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 camera_pos;
uniform float near_start = 15.0;
uniform float near_end = 45.0;
uniform float far_start = 120.0;
uniform float far_end = 160.0;
uniform float brightness = 1.0;
// Lowered for Compatibility (FescueField.material), where the golden
// drifts drew as orange blobs.
uniform float saturation = 1.0;
// How far a tuft's colour is pulled towards the ground's: 1 for the drawn
// fescue atlas, less for scanned plant cards, which keep their own colour
// (FescueField.CARD_GROUND_PULL).
uniform float ground_pull = 1.0;
// The tufts' colour cast: warm and dry for fescue (FescueField's sward
// sets a cooler one on Forward+).
uniform vec3 warmth = vec3(1.04, 1.0, 0.9);
global uniform vec2 wind_vector;

#include "res://shaders/ground_shade.gdshaderinc"
#include "res://shaders/long_grass.gdshaderinc"

varying vec3 base_color;
varying vec2 root_xz;
varying float height_up;
varying float distant; // 0 near, 1 far off, where a tuft is a few pixels
// A far tuft's brightness against a near one's, and the colour a bank of
// long grass reads at a distance (linear; dry olive, as the deep rough's
// photo texture reads on screen): far tufts sit on their ground rather
// than standing out from it. FescueField sets the gain per renderer.
uniform float far_gain = 0.75;
uniform vec3 far_bank = vec3(0.15, 0.17, 0.13);
// FescueField.NORMAL_LEAN.
const float NORMAL_LEAN = 0.01;
// How much wider a tuft grows towards the far edge.
const float SPREAD_FAR = 2.6;
// Metres over which a tuft takes on the far look.
const float DISTANT_START = 25.0;
const float DISTANT_END = 90.0;
varying flat float cell;
varying vec3 ground_normal; // world space, from the card's lean (FescueField.NORMAL_LEAN)

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	root_xz = root.xz;
	float dist = distance(root.xz, camera_pos.xz);
	// The ring sinks away by the eye's straight-line distance, so seen
	// from above (a flyover, a high camera) the chunks under the camera
	// don't show as a square brown patch of cards in the ground.
	float dist_eye = distance(root, camera_pos);
	float grow = 1.0 - smoothstep(far_start, far_end, dist_eye);
	// Coming in from the near edge a tuft rises out of the ground, its
	// sparse tips first, rather than growing squashed: a card squashed to a
	// few centimetres packs its dense, shaded base into a flat dark
	// rectangle, and the rough 15 to 25 m out drew as rows of bricks
	// (one-hole 2K25 pass). Sunk by its height and a little more, so a
	// tuft on a slope is under the ground on its downhill side too.
	float rise = smoothstep(near_start, near_end, dist);
	float card_h = MODEL_MATRIX[1].y;
	float sink_by = (1.0 - rise) * (card_h + 0.25 * length(MODEL_MATRIX[0].xyz));
	float phase = INSTANCE_CUSTOM.a * 37.7;
	float gust = 0.6 + 0.4 * sin(TIME * 1.3 + phase + dot(root.xz, vec2(0.13, 0.11)));
	float up = 1.0 - UV.y; // 0 at the root, 1 at the top of the card
	height_up = up;
	distant = smoothstep(DISTANT_START, DISTANT_END, dist);
	vec2 bend = wind_vector * 0.02 * gust + vec2(sin(TIME * 1.7 + phase), cos(TIME * 1.4 + phase)) * 0.03;
	VERTEX.xz += bend * up * up * length(MODEL_MATRIX[1].xyz);
	// Further off the tufts spread wider, so they close up into a bank
	// instead of standing apart as clumps with bare ground between them.
	VERTEX.xz = root.xz + (VERTEX.xz - root.xz) * mix(1.0, SPREAD_FAR, smoothstep(near_end, far_start, dist));
	VERTEX.y = root.y + (VERTEX.y - root.y - sink_by) * grow;
	NORMAL = vec3(0.0, 1.0, 0.0);
	vec2 lean = MODEL_MATRIX[1].xz / max(MODEL_MATRIX[1].y * NORMAL_LEAN, 1e-5);
	ground_normal = vec3(lean.x, sqrt(max(1.0 - dot(lean, lean), 0.0)), lean.y);
	vec3 c = INSTANCE_CUSTOM.rgb;
	base_color = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
	cell = floor(fract(INSTANCE_CUSTOM.a * 4.0) * 4.0);
}

void fragment() {
	vec2 uv = (vec2(mod(cell, 2.0), floor(cell / 2.0)) + clamp(UV, vec2(0.004), vec2(0.996))) * 0.5;
	vec4 t = texture(atlas, uv);
	// Smaller mips thin the blades out under the alpha test: hold them up a
	// little, but not so much that a far tuft closes into a solid blob.
	vec2 texels = vec2(textureSize(atlas, 0)) * 0.5;
	float lod = log2(max(max(length(dFdx(UV) * texels), length(dFdy(UV) * texels)), 1.0));
	// From a few mips down a tuft's blades blur into a smooth alpha that,
	// cut at one level, drew each tuft as a solid flat-topped block: a row
	// of golden hay bales along a wood's edge 40 m off (round 6). There the
	// cut wanders per texel of that mip (fixed to the card, so it doesn't
	// crawl), so a tuft covers about its blades' share of itself and stays
	// wispy, as long grass is.
	float stipple = smoothstep(1.5, 3.5, lod);
	vec2 cell_uv = floor(uv * vec2(textureSize(atlas, 0)) / exp2(floor(lod)));
	float cut_at = mix(0.5, 0.12 + 0.76 * fract(sin(dot(cell_uv, vec2(12.9898, 78.233))) * 43758.5453), stipple);
	if (t.a * mix(1.0 + lod * 0.04, 1.15, stipple) < cut_at) {
		discard;
	}
	// The blades' own grey-green and straw, pulled towards the ground's
	// colour, so a hillside of fescue sits on its rough rather than pasted
	// on; further off (higher mips) more of the ground's, as the thin
	// blades and the grass between them blur into one.
	float far = clamp(lod / 4.0, 0.0, 1.0);
	float warm = smoothstep(0.0, 0.06, base_color.r - base_color.g);
	vec3 c = mix(t.rgb * 0.85, base_color * 1.05, (mix(0.4, 0.65, far) + warm * 0.3) * ground_pull) * warmth;
	// Each tuft a little lighter or darker, greener or drier, so a slope is
	// patchy as real long grass is.
	float v = fract(cell * 0.37 + root_xz.x * 0.173 + root_xz.y * 0.291);
	c *= mix(0.8, 1.08, v) * mix(vec3(1.0), vec3(1.05, 1.02, 0.9), step(0.75, v));
	// Far off, where a tuft is a few pixels, it takes the ground's hue and
	// a little under its own brightness, so the bank reads as one soft
	// texture rather than separate bright blobs: from the tee a hillside
	// of fescue read as yellow polka dots on darker ground.
	float luma_c = dot(c, vec3(0.2126, 0.7152, 0.0722));
	// Golden native drifts (FescueField.native_at: a warm base, red over
	// green) keep their own straw far off rather than going olive.
	float gold = smoothstep(0.0, 0.06, base_color.r - base_color.g);
	vec3 bank = mix(base_color, far_bank, 0.85 * (1.0 - gold));
	vec3 hue = bank / max(dot(bank, vec3(0.2126, 0.7152, 0.0722)), 0.001);
	// Its brightness follows the long grass's clumps and swathes at its
	// root, the same tone the ground between the tufts carries
	// (long_grass.gdshaderinc): with the old even +-10% a far hill of
	// fescue drew exactly as the bare ground did, smooth felt.
	vec3 tone = long_grass_tone(root_xz, 0.0) * mix(0.94, 1.06, v);
	c = mix(c, hue * luma_c * far_gain * tone, distant);
	// A bank of long grass is dark inside: the blades shade each other, so
	// only the upper blades and seed heads catch the sun.
	c *= mix(mix(0.6, 1.15, smoothstep(0.0, 0.85, height_up)), mix(0.8, 1.15, height_up), distant);
	c = mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, saturation);
	vec3 albedo = min(c * brightness, vec3(0.7));
	ALBEDO = albedo * shade_fill.a * ground_shading(root_xz, length(VERTEX));
	EMISSION = albedo * shade_fill.rgb;
	// Lit as the slope under it is lit, so a sunlit or shaded bank keeps
	// its tufts the ground's brightness; near, half way to straight up.
	vec3 n = normalize(mix(vec3(0.0, 1.0, 0.0), ground_normal, mix(0.5, 1.0, distant)));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
