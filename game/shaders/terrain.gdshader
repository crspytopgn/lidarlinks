// Ground shading for course terrain. The mesh carries the surface colour per
// vertex (fairway, rough, sand...); this adds large-scale colour variation
// and close-up grain so the ground doesn't look flat-shaded. With the free
// photo textures (FreeAssets) the grain and bumps come from them instead:
// UV2 holds the rough and sand weights per vertex, grass is the rest, and
// each texture is divided by its mean colour so the vertex colour still sets
// the tone. Works in both Forward+ and Compatibility (the web build).
shader_type spatial;
render_mode cull_back;

uniform float variation = 0.16; // large patches of lighter and darker grass
uniform float grain = 0.12; // fine detail near the camera
uniform float grain_fade_start = 15.0;
uniform float grain_fade_end = 70.0;
uniform float bump = 0.35; // strength of the close-up normal detail

#include "res://shaders/ground_shade.gdshaderinc"
#include "res://shaders/turf_tone.gdshaderinc"
#include "res://shaders/mow_sheen.gdshaderinc"
#include "res://shaders/rock_strata.gdshaderinc"
#include "res://shaders/long_grass.gdshaderinc"

uniform bool textured = false;
uniform sampler2D grass_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_normal : filter_linear_mipmap, repeat_enable;
uniform sampler2D rough_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rough_normal : filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_normal : filter_linear_mipmap, repeat_enable;
// Linear mean colour of each albedo texture.
uniform vec3 grass_mean = vec3(0.5);
uniform vec3 rough_mean = vec3(0.5);
uniform vec3 sand_mean = vec3(0.5);
// Height maps of the grass and rough scans (sand has none, to stay inside
// WebGL 2's sixteen textures): near the camera the ground shifts with the
// view (parallax) and its low parts darken, so turf has depth.
uniform sampler2D grass_height : filter_linear_mipmap, repeat_enable;
uniform sampler2D rough_height : filter_linear_mipmap, repeat_enable;
uniform bool has_height = false;
uniform float grass_height_mean = 0.5;
uniform float rough_height_mean = 0.5;
uniform float relief_metres = 0.03;
uniform float cavity = 1.1;
uniform float texture_metres = 2.5; // one tile of the near texture
uniform float texture_strength = 0.85;
// How much of the photo's own colour shows through (at the vertex colour's
// brightness), which tames the flat, saturated surface colours.
uniform float photo_mix = 0.5;

uniform float stripe_metres = 7.0; // width of one mowing stripe
uniform float stripe_strength = 0.07;
// The sand colour the mesh uses (sRGB), to undo its blend into the grass:
// the bunker edge is drawn crisp from the sand weight instead.
uniform vec3 sand_vertex = vec3(0.74, 0.72, 0.65);

// Splat map (designed and real courses, DesignedTerrain): the surface
// raster itself, one Surface.Type per texel (R8), so each surface's edge is
// drawn where it really is instead of blended over a 2 m grid cell. The
// mesh then carries in COLOR the course photo's colour at each vertex (a:
// 1 where it tints, DesignedTerrain.mesh_color), and the tint is put on
// per pixel by the raster's own surfaces (surface_tint): tinted per vertex,
// each surface by its own share, the tint changed from vertex to vertex
// along every fairway and bunker edge and drew the 2 m triangles there as
// stair steps (West Essex, 2026-11-23).
uniform bool has_splat = false;
uniform float surface_tint[11]; // DesignedTerrain.PHOTO_TINT per splat code
// The ground's finishes (DesignedTerrain.Finish, the splat code's high four
// bits): photoscans of what bare ground is where it isn't turf, in one
// array (FreeAssets.finish_array): albedo layers 0 beach sand, 1 pine
// straw, 2 mud, 3 desert hardpan, 4 bare rock, then their normal maps in
// the same order. One sampler for all, as Compatibility has few.
uniform bool has_finish = false;
uniform sampler2DArray finish_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float finish_metres[5]; // one tile of each finish
uniform vec3 finish_tint[5]; // each finish's colour scale (linear)
uniform float finish_luma[5]; // each photo's mean luminance (linear)
// Steep, unmown banks steeper than this (the normal's y) show bare rock.
uniform float rock_from_up = 0.62;
uniform sampler2D splat_tex : filter_nearest, repeat_disable;
uniform vec2 splat_origin = vec2(0.0); // world x, z of the raster's corner
uniform vec2 splat_size = vec2(1.0); // metres it covers
// Where set, the codes fill only the top-left splat_codes texels, and
// beside or below them two blocks of green_edge_size texels
// (green_edge_texel metres each) hold the signed distance to the nearest
// green's or tee's, and the nearest bunker's, outline: 0..1 is
// -green_edge_range..+green_edge_range metres, positive inside.
uniform ivec2 splat_codes = ivec2(0);
uniform ivec2 green_edge_size = ivec2(1);
// Where block 0 starts in splat_tex, and the step to the next block (beside
// the codes or below them, side by side or stacked: DesignedTerrain picks).
uniform ivec2 green_edge_origin = ivec2(0);
uniform ivec2 green_edge_step = ivec2(0);
uniform vec2 green_edge_texel = vec2(1.0);
uniform float green_edge_range = 2.0;
// The first cut's width round each fairway (DesignedTerrain.FIRST_CUT_WIDTH;
// 0 where there is none): its outer edge is drawn from the fairway's line.
uniform float first_cut_width = 0.0;
// The fairways' and fringes' edge block (DesignedTerrain EDGE_BLOCKS' third),
// placed on its own where there was room, at its own texel size.
uniform bool fairway_edge = false;
uniform ivec2 fairway_edge_origin = ivec2(0);
uniform ivec2 fairway_edge_size = ivec2(1);
uniform vec2 fairway_edge_texel = vec2(1.0);
// By Surface.Type, plus 9 for the first cut of rough beside the fairway
// and 10 for the collar round a green.
uniform vec3 surface_colors[11]; // sRGB
uniform vec2 surface_weights[11]; // rough and sand weight
// 1 for bare ground (Biome: desert hardpan, snow): drawn with the sand
// texture under the surface's own colour, with no bunker edge, lip or damp.
uniform float surface_bare[11];
// Biomes with bare ground (desert, snow): where it is steep it is rock, as
// real slickrock domes, fins and cliffs are (Biome.LAND rock colours).
uniform bool rock_slopes = false;
// How bare ground is finished (Biome): 0 plain, 1 desert hardpan (gravel,
// crust and varnished patches), 2 lava (rough black a'a clinker).
uniform int bare_style = 0;
uniform vec3 slope_rock : source_color = vec3(0.52, 0.2, 0.1);
uniform vec3 slope_rock2 : source_color = vec3(0.66, 0.34, 0.18);
uniform float surface_mown[11]; // 1 where the surface gets mowing stripes
// How closely each surface is cut (Materials.terrain_cut): the green's
// turf is finer, denser and smoother than the fairway's, the collar
// between the two, so a green reads as a green up close.
uniform float surface_cut[11];
uniform float splat_stripe_metres = 6.0;
// Stripe width per surface (the mower's cut), where set: wide fairway
// units, narrower tee mowers, walk-behind greens mowers. 0 keeps
// splat_stripe_metres.
uniform float surface_stripe_metres[11];

varying vec3 world_pos;
varying vec2 weights; // rough, sand
varying vec2 stripes; // across the hole (m), stripe strength
varying float ground_up; // the world normal's y: 1 flat, less on a bank

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		sum += amp * value_noise(p);
		p = p * 2.03 + vec2(17.1, 9.7);
		amp *= 0.5;
	}
	return sum;
}

// FescueField.native_at: how much (x, z) is a golden native drift, 0 to 1.
// Change both together.
const float NATIVE_SCALE = 70.0;
const float NATIVE_FROM = 0.5;
const float NATIVE_EDGE = 0.12;
const float NATIVE_SLOPE = 1.6;
float native_at(vec2 p, float up) {
	vec2 q = p / NATIVE_SCALE;
	float v = 0.65 * value_noise(q) + 0.35 * value_noise(q * 2.03 + vec2(17.1, 9.7)) + NATIVE_SLOPE * (1.0 - up);
	return smoothstep(NATIVE_FROM, NATIVE_FROM + NATIVE_EDGE, v);
}
uniform vec3 native_ground = vec3(0.24, 0.19, 0.09); // linear straw
uniform float native_ground_strength = 0.65;
// Long grass's far texture (long_grass.gdshaderinc) on the deep rough, and
// the plain rough's share of it (cut shorter, so calmer). Scaled by the
// biome's wild grass (DesignedTerrain): none on snow or desert ground.
uniform float long_grass = 1.0;
const float LONG_GRASS_ROUGH = 0.35;
// Mown turf's brightest blades against the lawn scan's mean (the
// textured branch clips the rest: no straw on a fairway).
const float MOWN_CLIP = 1.08;
// Bunker sand is washed silica, pale and nearly neutral (2K25 and tour
// photos: saturation about 0.1), but the sand scan is a tan beach. Keep
// this share of the scan's colour in bunkers; bare ground (desert, snow),
// drawn with the same scan under its own tint, keeps all of it.
const float BUNKER_SAND_KEEP = 0.35;
// Where it comes in (m): nearer, the photo texture and the 3D tufts are
// the texture.
const vec2 LONG_GRASS_FROM = vec2(14.0, 40.0);

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ground_up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
	weights = UV2;
	stripes = vec2(UV.x, clamp(-UV.y, 0.0, 1.0));
}

// The raster's colour and weights at ground point p, blended over a
// fraction of a texel with a ragged, natural line.
void splat_add(ivec2 t, ivec2 size, float a, inout vec3 col, inout vec2 w, inout float mown, inout float stripe_m, inout float cut, inout vec2 green, inout float deep, inout float bare, inout vec3 fin, inout float tint, inout mat4 grp) {
	int raw = int(texelFetch(splat_tex, clamp(t, ivec2(0), size - 1), 0).r * 255.0 + 0.5);
	int s = clamp(raw & 15, 0, 10);
	int f = raw >> 4;
	fin += vec3(f == 1 ? a : 0.0, f == 2 ? a : 0.0, f == 3 ? a : 0.0); // beach, pine straw, mud
	green += vec2(s == 3 ? a : 0.0, s == 0 ? a : 0.0); // Surface.Type.GREEN, TEE
	deep += s == 5 ? a : 0.0; // Surface.Type.DEEP_ROUGH
	bare += surface_bare[s] * a;
	col += surface_colors[s] * a;
	w += surface_weights[s] * a;
	mown += surface_mown[s] * a;
	stripe_m += (surface_stripe_metres[s] > 0.0 ? surface_stripe_metres[s] : splat_stripe_metres) * a;
	cut += surface_cut[s] * a;
	tint += surface_tint[s] * a;
	// The mown ground (fairway, fringe) and the unmown turf (rough, deep
	// rough, out of bounds, first cut) apart, for the fairway's line.
	if (s == 1 || s == 2) {
		grp[0] += vec4(surface_colors[s], 1.0) * a;
		grp[1] += vec4(surface_cut[s], surface_mown[s], surface_weights[s]) * a;
	} else if (s == 4 || s == 5 || s == 8 || s == 9) {
		grp[2] += vec4(surface_colors[s], 1.0) * a;
		grp[3] += vec4(surface_cut[s], surface_mown[s], surface_weights[s]) * a;
	}
}

// Metres from p to the nearest edge of block k's surfaces (0 green or
// tee, 1 bunker, 2 fairway or fringe; see fairway_edge), positive inside (bilinear between the baked texels,
// so the line is one smooth curve).
float baked_edge(vec2 p, int k) {
	bool fw = k == 2;
	vec2 q = (p - splat_origin) / (fw ? fairway_edge_texel : green_edge_texel) - 0.5;
	ivec2 i = ivec2(floor(q));
	vec2 f = q - floor(q);
	ivec2 top = fw ? fairway_edge_origin : green_edge_origin + green_edge_step * k;
	ivec2 hi = (fw ? fairway_edge_size : green_edge_size) - 1;
	float a = texelFetch(splat_tex, clamp(i, ivec2(0), hi) + top, 0).r;
	float b = texelFetch(splat_tex, clamp(i + ivec2(1, 0), ivec2(0), hi) + top, 0).r;
	float c = texelFetch(splat_tex, clamp(i + ivec2(0, 1), ivec2(0), hi) + top, 0).r;
	float d = texelFetch(splat_tex, clamp(i + ivec2(1, 1), ivec2(0), hi) + top, 0).r;
	return (mix(mix(a, b, f.x), mix(c, d, f.x), f.y) * 2.0 - 1.0) * green_edge_range;
}

// How near (metres) the fairway's baked line must be for a pixel to be
// drawn from it rather than from the surface codes.
const float FAIRWAY_LINE_REACH = 2.0;

// baked_edge for the fairway's line (block 2), read through a cubic
// B-spline over the 4x4 texels round p instead of bilinear. Its texels are
// 2 m: bilinear makes the line straight across each one and bends it at
// every texel edge, which up close read as a jagged, stepped fairway edge
// (2026-12-14). The B-spline is smooth through the texel edges, so the
// line is one even curve. Only on edge pixels, so the 16 reads are cheap.
float fairway_edge_smooth(vec2 p) {
	vec2 q = (p - splat_origin) / fairway_edge_texel - 0.5;
	ivec2 i = ivec2(floor(q));
	vec2 f = q - floor(q);
	vec2 f2 = f * f;
	vec2 f3 = f2 * f;
	vec2 w0 = (1.0 - 3.0 * f + 3.0 * f2 - f3) / 6.0;
	vec2 w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0;
	vec2 w2 = (1.0 + 3.0 * f + 3.0 * f2 - 3.0 * f3) / 6.0;
	vec2 w3 = f3 / 6.0;
	vec4 wx = vec4(w0.x, w1.x, w2.x, w3.x);
	vec4 wy = vec4(w0.y, w1.y, w2.y, w3.y);
	ivec2 hi = fairway_edge_size - 1;
	float sum = 0.0;
	for (int y = 0; y < 4; y++) {
		vec4 row;
		for (int x = 0; x < 4; x++) {
			row[x] = texelFetch(splat_tex, clamp(i + ivec2(x - 1, y - 1), ivec2(0), hi) + fairway_edge_origin, 0).r;
		}
		sum += dot(row, wx) * wy[y];
	}
	return (sum * 2.0 - 1.0) * green_edge_range;
}

// The surface code (low four bits) of the splat texel nearest p.
int splat_code_at(vec2 p) {
	ivec2 size = splat_codes.x > 0 ? splat_codes : textureSize(splat_tex, 0);
	vec2 q = (p - splat_origin) / splat_size * vec2(size) - 0.5;
	return int(texelFetch(splat_tex, clamp(ivec2(floor(q + 0.5)), ivec2(0), size - 1), 0).r * 255.0 + 0.5) & 15;
}

// `green` is the share of green and of tee in the blend; `deep` the deep rough's.
void splat_at(vec2 p, out vec3 col, out vec2 w, out float mown, out float stripe_m, out float cut, out vec2 green, out float deep, out float bare, out vec3 fin, out float tint, out mat4 grp, out bool at_edge) {
	ivec2 size = splat_codes.x > 0 ? splat_codes : textureSize(splat_tex, 0);
	// A slow wobble, so an edge wanders a little like a mower's line
	// rather than following the raster.
	vec2 wobble = vec2(value_noise(p * 1.3), value_noise(p * 1.3 + vec2(41.0, 17.0))) - 0.5;
	vec2 q = (p - splat_origin) / splat_size * vec2(size) - 0.5;
	// Not round a green and its collar, a tee or a bunker, though: they
	// are cut with a steady hand in one smooth curve, and the wobble
	// scalloped the edge.
	int here = int(texelFetch(splat_tex, clamp(ivec2(floor(q + 0.5)), ivec2(0), size - 1), 0).r * 255.0 + 0.5) & 15;
	// (Where the edges are baked, the rough's too: the fairway and bunker
	// lines are drawn from their baked distance where the codes say they
	// are near, and a wide wobble here left those lines without the codes
	// beside them, cutting them off in steps.)
	q += wobble * (here == 3 || here == 10 || here == 0 || here == 6 ? 0.15 : (splat_codes.x > 0 ? 0.4 : 1.2));
	col = vec3(0.0);
	w = vec2(0.0);
	mown = 0.0;
	stripe_m = 0.0;
	cut = 0.0;
	green = vec2(0.0);
	deep = 0.0;
	bare = 0.0;
	fin = vec3(0.0);
	tint = 0.0;
	grp = mat4(0.0);
	at_edge = false;
	// Away from edges the nearest texel is the answer. On an edge, a
	// quadratic B-spline over the 3x3 texels round it: its contours are
	// smooth curves, where a bilinear blend of a 0.5 m raster draws stair
	// steps and the old fine wobble tore them into a ragged fringe.
	ivec2 c = ivec2(floor(q + 0.5));
	vec2 t = q - vec2(c);
	int s0 = int(texelFetch(splat_tex, clamp(c, ivec2(0), size - 1), 0).r * 255.0 + 0.5);
	ivec2 d = ivec2(t.x < 0.0 ? -1 : 1, t.y < 0.0 ? -1 : 1);
	bool edge = int(texelFetch(splat_tex, clamp(c + ivec2(d.x, 0), ivec2(0), size - 1), 0).r * 255.0 + 0.5) != s0
		|| int(texelFetch(splat_tex, clamp(c + ivec2(0, d.y), ivec2(0), size - 1), 0).r * 255.0 + 0.5) != s0
		|| int(texelFetch(splat_tex, clamp(c + d, ivec2(0), size - 1), 0).r * 255.0 + 0.5) != s0;
	if (!edge) {
		splat_add(c, size, 1.0, col, w, mown, stripe_m, cut, green, deep, bare, fin, tint, grp);
		return;
	}
	at_edge = true;
	vec3 bx = vec3(0.5 * (0.5 - t.x) * (0.5 - t.x), 0.75 - t.x * t.x, 0.5 * (0.5 + t.x) * (0.5 + t.x));
	vec3 by = vec3(0.5 * (0.5 - t.y) * (0.5 - t.y), 0.75 - t.y * t.y, 0.5 * (0.5 + t.y) * (0.5 + t.y));
	for (int j = 0; j < 3; j++) {
		for (int i = 0; i < 3; i++) {
			splat_add(c + ivec2(i - 1, j - 1), size, bx[i] * by[j], col, w, mown, stripe_m, cut, green, deep, bare, fin, tint, grp);
		}
	}
	// The stripe width is the nearest texel's, never a blend: the stripe
	// coordinate is metres across the whole hole, so dividing it by a width
	// that drifts over half a metre drew dense fingerprint rings along
	// every surface edge.
	s0 = clamp(s0 & 15, 0, 10);
	stripe_m = surface_stripe_metres[s0] > 0.0 ? surface_stripe_metres[s0] : splat_stripe_metres;
}

// Finish layer k's colour (linear) and its normal map's tilt (x, z), at
// two scales so its repeat is hard to see.
// They're sampled inside branches, so with the ground point's own
// derivatives (dx, dy: taken where every pixel of the quad runs).
vec3 finish_albedo(int k, vec2 p, vec2 dx, vec2 dy) {
	float m = finish_metres[k];
	vec3 a = mix(textureGrad(finish_tex, vec3(p / m, float(k)), dx / m, dy / m).rgb,
		textureGrad(finish_tex, vec3(p * 0.29 / m + vec2(0.31, 0.71), float(k)), dx * 0.29 / m, dy * 0.29 / m).rgb, 0.2);
	return a * finish_tint[k];
}
vec2 finish_tilt(int k, vec2 p, vec2 dx, vec2 dy) {
	float m = finish_metres[k];
	vec3 n = textureGrad(finish_tex, vec3(p / m, float(k + 5)), dx / m, dy / m).rgb * 2.0 - 1.0;
	return vec2(n.x, -n.y);
}

// Takes surface k's share out of the splat blend and puts surface k back
// by its crisp line instead; with no other surface in the blend (where the
// line and the 0.5 m codes disagree), surface lone_k's.
void by_line(int k, float share, float line, int lone_k, inout vec3 crisp, inout float cut, inout float mown) {
	float rest = 1.0 - share;
	bool lone = rest < 0.02;
	vec3 o_col = lone ? surface_colors[lone_k] : (crisp - surface_colors[k] * share) / rest;
	float o_cut = lone ? surface_cut[lone_k] : (cut - surface_cut[k] * share) / rest;
	float o_mown = lone ? surface_mown[lone_k] : (mown - surface_mown[k] * share) / rest;
	crisp = mix(o_col, surface_colors[k], line);
	cut = mix(o_cut, surface_cut[k], line);
	mown = mix(o_mown, surface_mown[k], line);
}

// Turf laid in patches. Real turf is never one carpet: each patch of a
// fairway or rough is a slightly different mix of grasses, so the scan is
// read twice, once as it is and once turned half round (PATCH_TURN: 180
// degrees, so a normal map's slopes just change sign) at another scale,
// and the two meet in soft-edged patches a few metres across. Every patch
// repeats on its own lattice, which hides the one tile's repeat that a
// read at two scales alone still showed down a long fairway. One extra read per
// map; no new textures (WebGL 2 allows sixteen).
const float PATCH_SCALE = 1.29;
const vec2 PATCH_SHIFT = vec2(0.53, 0.19);

// How far a point is into the scan's turned patches (0..1).
float turf_patch(vec2 p) {
	float n = 0.7 * value_noise(p * 0.13 + vec2(3.7, 8.1)) + 0.3 * value_noise(p * 0.47 + vec2(11.3, 2.9));
	return smoothstep(0.38, 0.62, n);
}

// A texture read at two scales (so its repeat is hard to see) and in the
// patches: `normal_map` turns the turned read's slopes round too.
vec4 two_scale_patched(sampler2D tex, vec2 uv, vec2 dx, vec2 dy, float tpatch, bool normal_map) {
	vec4 a = textureGrad(tex, uv, dx, dy);
	if (tpatch > 0.001) {
		vec4 b = textureGrad(tex, -uv * PATCH_SCALE + PATCH_SHIFT, -dx * PATCH_SCALE, -dy * PATCH_SCALE);
		if (normal_map) {
			b.xy = 1.0 - b.xy;
		}
		a = mix(a, b, tpatch);
	}
	return mix(a, textureGrad(tex, uv * 0.137 + vec2(0.31, 0.71), dx * 0.137, dy * 0.137), 0.35);
}

// A height map's read in the same patches, so the relief and cavities
// stay under the blades they belong to.
// The turf's height (relief) at uv with only its fine detail kept: the
// blades and clumps a few centimetres across. The scans also carry slow
// swells a tile wide (grass_height: a quarter of its contrast), and every
// 2.5 m tile repeated them, so cut turf showed a lattice of dark blotches
// from above and in the distance (2026-12-15). Each read has the tile's
// own blur (a mip a 32nd of the tile across, about 8 cm) taken off, so
// the result is zero on average and has no shape bigger than a clump.
float height_fine(sampler2D tex, vec2 uv, vec2 dx, vec2 dy) {
	float lod = log2(max(float(textureSize(tex, 0).x) / 32.0, 1.0));
	return textureGrad(tex, uv, dx, dy).r - textureLod(tex, uv, lod).r;
}

float height_patched(sampler2D tex, vec2 uv, vec2 dx, vec2 dy, float tpatch) {
	float h = height_fine(tex, uv, dx, dy);
	if (tpatch > 0.001) {
		h = mix(h, height_fine(tex, -uv * PATCH_SCALE + PATCH_SHIFT, -dx * PATCH_SCALE, -dy * PATCH_SCALE), tpatch);
	}
	return h;
}

// A texture sampled at two scales with the screen-space gradients given (dx, dy of uv), for use
// where a surface has no share and the samples are skipped: implicit
// gradients are undefined in a branch that neighbouring pixels skip.
vec4 two_scale_grad(sampler2D tex, vec2 uv, vec2 dx, vec2 dy) {
	return mix(textureGrad(tex, uv, dx, dy), textureGrad(tex, uv * 0.137 + vec2(0.31, 0.71), dx * 0.137, dy * 0.137), 0.35);
}

void fragment() {
	vec2 p = world_pos.xz;
	// Derivatives in uniform control flow, before any branch.
	vec2 p_dx = dFdx(p);
	vec2 p_dy = dFdy(p);
	// The bare rock's photo lies on the slope: across and up the bank.
	vec2 pr = vec2(world_pos.x + world_pos.z, world_pos.y * 1.6);
	vec2 pr_dx = dFdx(pr);
	vec2 pr_dy = dFdy(pr);
	vec2 uv_dx = p_dx / texture_metres;
	vec2 uv_dy = p_dy / texture_metres;
	vec2 hole_mow_line = mow_line_from(stripes.x, p);
	float mow_seam = 1.0 - smoothstep(1.3, 2.0, mow_rate(stripes.x, p));
	vec3 from_eye = world_pos - CAMERA_POSITION_WORLD;
	// Rake marks in the sand: soft, wandering furrows about 30 cm apart,
	// fading out once they get finer than a few pixels.
	float rake_v = (p.x * 0.8 + p.y * 0.6 + 0.35 * sin(p.y * 0.9) + 0.25 * sin(p.x * 0.53)) / 0.3;
	float rake = sin(rake_v * 6.28318) * (1.0 - smoothstep(0.15, 0.45, fwidth(rake_v)));
	float patches = fbm(p * 0.035) - 0.5;
	// Where the mower stripes are seen from: per pixel far off, but near
	// the camera the view's own heading, so on a tee or green a few metres
	// away a stripe keeps one tone along its length instead of swapping
	// light for dark as the wide lens turns, which read as soft blotches.
	vec3 view_fwd = -INV_VIEW_MATRIX[2].xyz;
	vec3 sheen_eye = mix(view_fwd * length(from_eye), from_eye, smoothstep(8.0, 30.0, length(from_eye)));
	float close_up = 1.0 - smoothstep(grain_fade_start, grain_fade_end, length(VERTEX));
	float fine = (value_noise(p * 2.7) - 0.5) + 0.5 * (value_noise(p * 7.3) - 0.5);

	// The bunker's edge: the vertex sand weight blends over a whole grid
	// cell, so sharpen it to a trimmed, slightly ragged line, take the sand
	// colour back out of the grass beside it, and shade a lip of turf
	// where the bank drops into the bunker.
	float wy = clamp(weights.y, 0.0, 1.0);
	float edge_noise = value_noise(p * 1.7) - 0.5;
	float sand = smoothstep(0.42, 0.5, wy + edge_noise * 0.12);
	vec3 c = COLOR.rgb;
	float w_rough_in = weights.x;
	float cut = 0.0;
	float lip_w = wy;
	float deep_rough = 0.0; // the deep rough's share here (splat map only)
	float bare = 0.0; // bare ground's share here (splat map only)
	vec3 fin = vec3(0.0); // the finishes' shares here: beach, pine straw, mud
	float mown_here = 0.0;
	vec2 sq = (p - splat_origin) / splat_size;
	bool on_splat = has_splat && all(greaterThanEqual(sq, vec2(0.0))) && all(lessThanEqual(sq, vec2(1.0)));
	if (on_splat) {
		// Trimmed edges are sharp up close, widening with distance so they
		// don't shimmer.
		// Never narrower than about a pixel's footprint on the ground,
		// though: on a far or grazing edge a narrower one fell between
		// pixels and drew it as a staircase of whole pixels (no MSAA in
		// the browser).
		float aa_edge = max(0.05 + 0.004 * length(VERTEX), 0.4 * (length(p_dx) + length(p_dy)));
		vec3 crisp;
		vec2 w;
		float mown;
		float stripe_m;
		vec2 green;
		float tint;
		mat4 grp;
		bool at_edge;
		splat_at(p, crisp, w, mown, stripe_m, cut, green, deep_rough, bare, fin, tint, grp, at_edge);
		mown_here = clamp(mown, 0.0, 1.0);
		bool baked = splat_codes.x > 0;
		// The fairway's (and fringe's) edge against the rough: from the
		// baked distance to its outline, one smooth curve that wanders a
		// little, as a mower's line does, instead of the 0.5 m codes' stair
		// steps. The mown and unmown shares of the blend are dealt out
		// again by the line; greens, tees, sand and water keep theirs.
		float m_share = grp[0].a;
		float u_share = grp[2].a;
		// Not only where the codes change (at_edge): the codes' 0.5 m steps
		// stray up to a texel or so from the line, and where the line ran
		// outside their edge band the codes drew it instead, as a saw-tooth
		// of steps along a straight fairway edge (2026-12-14). So wherever
		// the cheap bilinear distance says the line is near.
		// Round greens and tees (within the baked range of their outline)
		// the fringe ring and collar meet the line: there it keeps to the
		// codes' edge band and their own blend, as before, which drew
		// that ring cleanly; the reading across the line below scalloped it.
		bool near_green = baked && baked_edge(p, 0) > 0.05 - green_edge_range;
		if (baked && fairway_edge && m_share + u_share > 0.0
				&& (at_edge || (!near_green && abs(baked_edge(p, 2)) < max(FAIRWAY_LINE_REACH, first_cut_width + 1.0)))) {
			float fw_d = fairway_edge_smooth(p) + (value_noise(p * 0.3 + vec2(7.0, 3.0)) - 0.5) * 0.35;
			float fw_line = smoothstep(-aa_edge * 2.0, aa_edge * 2.0, fw_d);
			float total = m_share + u_share;
			// Each side's surface is read from the codes across the line
			// (along the distance's slope, a metre past it), not from the
			// codes' own blend round p: that blend follows their 0.5 m steps,
			// and a fixed stand-in (first cut, fairway) where they held one
			// side differed from the real neighbour, so every edge of the
			// codes' band showed as a hard step: square patches along the
			// fairway (2026-12-15).
			vec2 g = vec2(baked_edge(p + vec2(0.5, 0.0), 2) - baked_edge(p - vec2(0.5, 0.0), 2),
				baked_edge(p + vec2(0.0, 0.5), 2) - baked_edge(p - vec2(0.0, 0.5), 2));
			vec2 inward = dot(g, g) > 1e-8 ? normalize(g) : vec2(0.0);
			int m_s = splat_code_at(p + inward * (max(-fw_d, 0.0) + 1.0));
			// (Across the line may be a green's collar or a path: then the
			// codes' own blend round p, or the fairway.)
			bool m_read = !near_green && (m_s == 1 || m_s == 2);
			// The first cut is a ring of first_cut_width round the fairway:
			// its outer edge is the same line moved out, where the middle of
			// the ring is first cut in the codes (not round cart paths, which
			// the fairway's line also goes round).
			bool ring = first_cut_width > 0.0 && !near_green
				&& splat_code_at(p - inward * (fw_d + first_cut_width * 0.5)) == 9;
			float out_d = fw_d + (ring ? first_cut_width : 0.0);
			int u_s = splat_code_at(p - inward * (max(out_d, 0.0) + 1.0));
			bool u_read = !near_green && (u_s == 4 || u_s == 5 || u_s == 8 || u_s == 9);
			if (!u_read) {
				u_s = near_green ? 9 : 4;
			}
			if (!m_read) {
				m_s = 1;
			}
			float fc = ring ? smoothstep(-aa_edge * 2.0, aa_edge * 2.0, out_d) : 0.0;
			bool u_blend = !u_read && u_share > 0.001;
			bool m_blend = !m_read && m_share > 0.001;
			vec3 u_col = mix(u_blend ? grp[2].rgb / u_share : surface_colors[u_s], surface_colors[9], fc);
			vec4 u_aux = mix(u_blend ? grp[3] / u_share : vec4(surface_cut[u_s], surface_mown[u_s], surface_weights[u_s]),
				vec4(surface_cut[9], surface_mown[9], surface_weights[9]), fc);
			vec3 m_col = m_blend ? grp[0].rgb / m_share : surface_colors[m_s];
			vec4 m_aux = m_blend ? grp[1] / m_share : vec4(surface_cut[m_s], surface_mown[m_s], surface_weights[m_s]);
			float m_new = total * fw_line;
			float u_new = total - m_new;
			crisp += m_col * m_new + u_col * u_new - grp[0].rgb - grp[2].rgb;
			cut += m_aux.x * m_new + u_aux.x * u_new - grp[1].x - grp[3].x;
			mown += m_aux.y * m_new + u_aux.y * u_new - grp[1].y - grp[3].y;
			w += m_aux.zw * m_new + u_aux.zw * u_new - grp[1].zw - grp[3].zw;
			// The photo tint's share too (it differs by surface), or the codes'
			// steps showed through it.
			tint = tint * (1.0 - total) + surface_tint[m_s] * m_new + mix(surface_tint[u_s], surface_tint[9], fc) * u_new;
			// And the mown share that darkens and clips the cut turf (MOWN_CLIP)
			// follows the line, not the codes' steps.
			mown_here = clamp(mown, 0.0, 1.0);
		}
		// The green's edge is a mown line too: crisp, like the bunker's,
		// so the darker collar reads as a clean ring round it.
		// (From the baked distance to the outline where there is one.)
		float green_line = baked ? smoothstep(-aa_edge, aa_edge, baked_edge(p, 0)) : smoothstep(0.5 - aa_edge, 0.5 + aa_edge, green.x);
		if (green.x > 0.0 && green.x < 1.0 || (green.x >= 1.0 && green_line < 1.0)) {
			by_line(3, green.x, green_line, 10, crisp, cut, mown);
		}
		// So is a tee's: a straight or gently curved line round the box.
		float tee_line = baked ? (green.y > 0.0 ? smoothstep(-aa_edge, aa_edge, baked_edge(p, 0)) : 0.0) : smoothstep(0.5 - aa_edge, 0.5 + aa_edge, green.y);
		if (green.y > 0.0 && green.y < 1.0 || (green.y >= 1.0 && tee_line < 1.0)) {
			by_line(0, green.y, tee_line, 4, crisp, cut, mown);
		}
		// A bunker's edge is a trimmed line, not a blur or a torn one:
		// sharp up close, widening with distance so it doesn't shimmer.
		// From the baked distance where there is one (the raster's 0.5 m
		// cells drew it as a wavy, scalloped line), only where the raster
		// has sand near (water painted over a bunker stays water).
		float sand_d = baked ? baked_edge(p, 1) : 0.0;
		// The turf lip: a band of shaded turf half a metre wide along the
		// line, from the same distance (or the raster's blend), not the 2 m
		// mesh, whose triangles drew it as a row of dark teeth.
		// (From the distance alone: gated by the codes' sand share, it was
		// cut off in steps where that share ran out half a metre out.)
		lip_w = baked ? clamp(1.0 + sand_d / 0.5, 0.0, 1.0) * step(sand_d, 0.5) : w.y;
		if (baked) {
			// The way into the bunker, along the distance's slope; only
			// read where a probe across the line needs it.
			bool lone_side = w.y > 0.85;
			bool outside_codes = w.y <= 0.0 && sand_d > -aa_edge;
			vec2 inward = vec2(0.0);
			if (lone_side || outside_codes) {
				vec2 g = vec2(baked_edge(p + vec2(0.5, 0.0), 1) - baked_edge(p - vec2(0.5, 0.0), 1),
					baked_edge(p + vec2(0.0, 0.5), 1) - baked_edge(p - vec2(0.0, 0.5), 1));
				inward = dot(g, g) > 1e-8 ? normalize(g) : vec2(0.0);
			}
			// Sand only where the codes have the bunker: near the line, or
			// just across it (water painted over a bunker stays water).
			bool sand_ok = w.y > 0.0 || (outside_codes && splat_code_at(p + inward * (max(-sand_d, 0.0) + 0.75)) == 6);
			sand = sand_ok ? smoothstep(-aa_edge, aa_edge, sand_d) : 0.0;
			// Every share of the codes' blend is dealt out again by the
			// line, not the colour alone: the rough's share (rough texture),
			// the mown share (stripes, MOWN_CLIP), the cut, the photo tint,
			// the deep rough and bare ground all followed the 0.5 m codes
			// round the bunker, and drew its edge as a staircase of square
			// steps and notches (2026-12-15). The turf side is the blend
			// without its sand; where the blend is nearly all sand but the
			// line says turf, the turf's surface is read a little way out
			// across the line (rough if that is sand or water too).
			if (w.y > 0.0 || sand > 0.0) {
				float rest = max(1.0 - w.y, 0.02);
				float lone = smoothstep(0.85, 0.98, w.y);
				int o = 4;
				if (lone > 0.0) {
					int q = splat_code_at(p - inward * (max(sand_d, 0.0) + 0.75));
					o = q == 6 || q == 7 ? 4 : q;
				}
				vec3 t_col = mix(max(crisp - surface_colors[6] * w.y, vec3(0.0)) / rest, surface_colors[o], lone);
				float t_cut = mix(max(cut - surface_cut[6] * w.y, 0.0) / rest, surface_cut[o], lone);
				float t_mown = mix(max(mown - surface_mown[6] * w.y, 0.0) / rest, surface_mown[o], lone);
				float t_tint = mix(max(tint - surface_tint[6] * w.y, 0.0) / rest, surface_tint[o], lone);
				vec2 t_w = mix(max(w - surface_weights[6] * w.y, vec2(0.0)) / rest, surface_weights[o], lone);
				float t_deep = mix(deep_rough / rest, o == 5 ? 1.0 : 0.0, lone);
				float t_bare = mix(max(bare - surface_bare[6] * w.y, 0.0) / rest, surface_bare[o], lone);
				crisp = mix(t_col, sand_vertex, sand);
				cut = mix(t_cut, surface_cut[6], sand);
				mown = mix(t_mown, surface_mown[6], sand);
				tint = mix(t_tint, surface_tint[6], sand);
				w = mix(t_w, surface_weights[6], sand);
				deep_rough = t_deep * (1.0 - sand);
				bare = mix(t_bare, surface_bare[6], sand);
				mown_here = clamp(mown, 0.0, 1.0);
			}
		} else {
			sand = smoothstep(0.5 - aa_edge, 0.5 + aa_edge, w.y);
			// The blended colour carries a share of sand wherever the raster
			// has any nearby, which drew a pale, torn fringe out into the
			// turf: take that share out and put the sand back by the line
			// (rough where the blend is all sand but the line says turf).
			vec3 turf = max(crisp - sand_vertex * w.y, vec3(0.0)) / max(1.0 - w.y, 0.05);
			turf = mix(turf, surface_colors[4], smoothstep(0.85, 0.98, w.y));
			crisp = mix(turf, sand_vertex, sand);
		}
		// The photo's tint, as DesignedTerrain._photo_tinted does it, here
		// per pixel: toward the photo's colour at about the surface's own
		// brightness, by the surface's share.
		float photo_l = dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722));
		vec3 real = COLOR.rgb * clamp(dot(crisp, vec3(0.2126, 0.7152, 0.0722)) / max(photo_l, 0.1), 0.75, 1.35);
		c = mix(crisp, real, clamp(tint * COLOR.a, 0.0, 1.0));
		w_rough_in = w.x;
		// Mowing stripes cut with the surface, alternately lighter and
		// darker: along each hole where the mesh says which way it runs
		// (UV.x metres across it), else one way over the whole course.
		bool along_hole = stripes.y > 0.0;
		mown *= along_hole ? mow_seam : 1.0;
		float band = mow_band((along_hole ? stripes.x : p.x + p.y * 0.15) / stripe_m, MOW_SOFT);
		c *= 1.0 + (band - 0.5) * 0.09 * mown * mow_sheen(along_hole ? hole_mow_line : vec2(-0.15, 1.0), sheen_eye);
	} else if (wy > 0.0 && wy < 0.97) {
		vec3 turf = (c - sand_vertex * wy) / (1.0 - wy);
		c = mix(turf, sand_vertex, sand);
	}
	float lip = smoothstep(0.02, 0.4, lip_w) * (1.0 - sand);
	// The mesh colours are authored in sRGB; lighting works in linear.
	vec3 base = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
	// Close-cut turf is one even sward: a green has none of the fairway's
	// wide light and dark patches (they read as blotches), a tee few.
	vec3 col = base * (1.0 + patches * variation * 2.0 * (1.0 - 0.75 * cut));
	// Uncut ground also wanders in hue over a hundred metres or so: lusher,
	// bluer green in the damp hollows and drainage lines, drier and
	// yellower on the tops, as on any real course from the tee. One even
	// tone over the big hills read as a smooth painted plain (2K25 quality
	// pass, 2026-11-17).
	float lush = smoothstep(0.3, 0.7, fbm(p * 0.011 + vec2(17.3, 4.1)));
	col *= mix(vec3(1.0), mix(vec3(1.07, 1.01, 0.84), vec3(0.88, 1.03, 0.95), lush), (1.0 - cut) * 0.85);
	// Golden native drifts on the deep rough (FescueField.native_at, same
	// noise): the ground under the drift's long grass goes straw too, so a
	// drift reads as one field of seed heads rather than tufts on lawn.
	// Near the camera, where the drift's tall tufts haven't grown in yet
	// (FescueField near_start), bare straw under the short 3D blades read
	// as a dry, yellow lawn: keep it mostly green there.
	float drift_near = mix(0.4, 1.0, smoothstep(12.0, 40.0, length(from_eye)));
	// Real native grass is never one flat straw: seed heads lie over a
	// grey-green base that shows through in clumps, wind lays swathes of
	// it lighter or darker, and the tone wanders from pale straw to olive
	// and russet. One flat colour read from the tee as a painted hillside.
	float clump = value_noise(p * 0.45) * 0.6 + value_noise(p * 1.9 + vec2(3.1, 7.7)) * 0.4;
	float swathe = value_noise(vec2(p.x * 0.06 + p.y * 0.03, p.y * 0.11 - p.x * 0.02) + vec2(5.3, 1.9));
	vec3 straw = native_ground * (0.78 + 0.45 * swathe + 0.3 * patches);
	straw = mix(straw, straw * vec3(0.82, 0.9, 0.72), smoothstep(0.35, 0.75, value_noise(p * 0.13 + vec2(9.2, 4.4))));
	float through = mix(0.55, 1.0, smoothstep(0.3, 0.7, clump));
	col = mix(col, straw, deep_rough * (1.0 - bare) * native_at(p, ground_up) * native_ground_strength * drift_near * through);
	// Uncut grass keeps its clumps and swathes out to the horizon
	// (long_grass.gdshaderinc), so a hill of deep rough is a mottled pile,
	// not felt; the far fescue tufts carry the same tone.
	float lg_share = (deep_rough + LONG_GRASS_ROUGH * max(clamp(w_rough_in, 0.0, 1.0) - deep_rough, 0.0))
		* (1.0 - cut) * (1.0 - clamp(bare, 0.0, 1.0)) * long_grass
		* smoothstep(LONG_GRASS_FROM.x, LONG_GRASS_FROM.y, length(from_eye));
	float pixel_m = max(length(p_dx), length(p_dy));
	col *= mix(vec3(1.0), long_grass_tone(p, pixel_m), lg_share);
	// Close-cut turf: dense, fine blades, a touch cooler, and smoother.
	col *= mix(vec3(1.0), vec3(0.97, 1.0, 0.98), cut);
	// Grass is matt: a mown blade has a faint sheen, but a sward of them
	// scatters it, so even cut turf must not glint like a wet floor when
	// looking into a low sun (it did at 0.72 with dawn and sunset); but
	// a little sheen keeps cut turf crisp and green rather than flat.
	ROUGHNESS = mix(0.95, 0.8, cut);
	SPECULAR = 0.08;

	if (textured) {
		vec2 uv = p / texture_metres;
		float w_sand = max(sand, clamp(bare, 0.0, 1.0));
		float w_rough = clamp(w_rough_in, 0.0, 1.0) * (1.0 - w_sand);
		float w_grass = 1.0 - w_sand - w_rough;
		float dist = length(VERTEX);
		float shade_relief = 1.0;
		// Patches only where the turf isn't cut to a green's few
		// millimetres (a green is one even sward).
		float tpatch = turf_patch(p) * (1.0 - cut);
		if (has_height && dist < 110.0) {
			vec3 view = normalize(CAMERA_POSITION_WORLD - world_pos);
			float turf = w_grass + w_rough;
			// (Each surface's maps are read only where it has a share.)
			float h = 0.0;
			if (w_grass > 0.0) {
				h += w_grass * (height_patched(grass_height, uv, uv_dx, uv_dy, tpatch));
			}
			if (w_rough > 0.0) {
				h += w_rough * (height_patched(rough_height, uv, uv_dx, uv_dy, tpatch));
			}
			// Greens and tees are cut to a few millimetres: little relief.
			float near_relief = (1.0 - smoothstep(10.0, 35.0, dist)) * (1.0 - 0.75 * cut);
			// One parallax step: blades and clumps stand up near the camera.
			uv -= view.xz / max(view.y, 0.3) * (relief_metres / texture_metres) * h * near_relief;
			h = 0.0;
			if (w_grass > 0.0) {
				h += w_grass * (height_patched(grass_height, uv, uv_dx, uv_dy, tpatch));
			}
			if (w_rough > 0.0) {
				h += w_rough * (height_patched(rough_height, uv, uv_dx, uv_dy, tpatch));
			}
			shade_relief = mix(1.0, clamp(1.0 + h * 2.0 * cavity, 0.3, 1.4), turf * (1.0 - smoothstep(25.0, 110.0, dist)) * (1.0 - 0.7 * cut));
		}
		// The green's blades are a few millimetres long: the lawn scan
		// much smaller and calmer there, so it reads as a fine, smooth
		// surface (coarser on the collar and tee, which are cut longer).
		vec2 uv_g = uv * mix(1.0, 5.0, cut);
		vec2 uv_g_dx = uv_dx * mix(1.0, 5.0, cut);
		vec2 uv_g_dy = uv_dy * mix(1.0, 5.0, cut);
		vec3 g = two_scale_patched(grass_albedo, uv_g, uv_g_dx, uv_g_dy, tpatch, false).rgb;
		// The scan's pale, dry blades drew white scratches across a green
		// up close; a green's sward is dense and even, with no dead blades
		// lying on top, so clip its highlights on close-cut turf.
		g = mix(g, min(g, grass_mean * 1.2), cut * cut);
		// A fairway is cut every day or two and the clippings boxed off: no
		// straw lying on top either. The lawn scan's pale dead blades drew
		// the approach as scratchy hay beside 2K25's dense, even sward
		// (round 6), so mown turf clips them too.
		g = mix(g, min(g, grass_mean * MOWN_CLIP), mown_here * (1.0 - cut));
		// Most of the ground is one surface: the rough's and the sand's
		// textures are read only where they have a share (the same
		// result, fewer samples).
		vec3 r = rough_mean;
		vec3 rn = vec3(0.5, 0.5, 1.0);
		if (w_rough > 0.0) {
			r = two_scale_patched(rough_albedo, uv, uv_dx, uv_dy, tpatch, false).rgb;
			rn = two_scale_patched(rough_normal, uv, uv_dx, uv_dy, tpatch, true).rgb;
		}
		const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
		vec3 s = sand_mean;
		vec3 sn = vec3(0.5, 0.5, 1.0);
		vec3 s_mean = sand_mean;
		if (w_sand > 0.0) {
			s = two_scale_grad(sand_albedo, uv, uv_dx, uv_dy).rgb;
			sn = two_scale_grad(sand_normal, uv, uv_dx, uv_dy).rgb;
			float wash = (1.0 - BUNKER_SAND_KEEP) * sand / w_sand;
			s = mix(s, vec3(dot(s, LUMA)), wash);
			s_mean = mix(sand_mean, vec3(dot(sand_mean, LUMA)), wash);
		}
		vec3 detail = w_grass * g / max(grass_mean, vec3(0.02)) + w_rough * r / max(rough_mean, vec3(0.02))
			+ w_sand * s / max(s_mean, vec3(0.02));
		vec3 photo = w_grass * g + w_rough * r + w_sand * s;
		vec3 photo_mean = w_grass * grass_mean + w_rough * rough_mean + w_sand * s_mean;
		vec3 photo_toned = photo * dot(col, LUMA) / max(dot(photo_mean, LUMA), 0.02);
		// Far away the texture only adds noise and shows its repeat.
		float strength = texture_strength * mix(0.35, 1.0, 1.0 - smoothstep(40.0, 250.0, length(VERTEX))) * (1.0 - 0.4 * cut);
		col = mix(col * mix(vec3(1.0), detail, strength), photo_toned, photo_mix * strength);
		col *= shade_relief;
		vec3 n = w_grass * two_scale_patched(grass_normal, uv_g, uv_g_dx, uv_g_dy, tpatch, true).rgb + w_rough * rn + w_sand * sn;
		n = n * 2.0 - 1.0;
		// The textures lie flat on the ground: u along +x, v along +z. The
		// maps are OpenGL style (green points up the image, toward -v).
		vec3 tilt = (VIEW_MATRIX * vec4(n.x, 0.0, -n.y, 0.0)).xyz;
		NORMAL = normalize(NORMAL + tilt * strength);
	} else {
		col *= 1.0 + fine * grain * close_up;
		// Close-up bumpiness from the slope of the fine noise.
		float e = 0.15;
		float hx = value_noise((p + vec2(e, 0.0)) * 2.7) - value_noise((p - vec2(e, 0.0)) * 2.7);
		float hz = value_noise((p + vec2(0.0, e)) * 2.7) - value_noise((p - vec2(0.0, e)) * 2.7);
		vec3 tilt = (VIEW_MATRIX * vec4(-hx, 0.0, -hz, 0.0)).xyz;
		NORMAL = normalize(NORMAL + tilt * bump * close_up);
	}
	// Mowing stripes along the hole, alternately lighter and darker, as the
	// mower lays the grass one way and then the other; which is the light
	// one, and how strongly, depends on where you look from.
	// (Outside the branch: its derivatives need every pixel of the quad.)
	float hole_band = mow_band(stripes.x / stripe_metres, MOW_SOFT);
	if (stripes.y > 0.0 && !on_splat) {
		col *= 1.0 + (hole_band * 2.0 - 1.0) * stripe_strength * stripes.y * mow_seam * mow_sheen(hole_mow_line, sheen_eye);
	}
	col *= 1.0 - 0.35 * lip;
	// Sand is darker and damp where it meets the turf (the bank sheds
	// water and shade into it), and a touch less bright overall, so a
	// bunker reads as a hollow, not a white decal.
	float damp = sand * (1.0 - smoothstep(0.55, 0.98, sand + edge_noise * 0.2));
	col *= mix(1.0, 0.9 - 0.22 * damp, sand);
	col *= 1.0 + 0.07 * rake * sand * (0.6 + 0.4 * value_noise(p * 0.4));
	vec3 albedo = clamp(tone_turf(col), vec3(0.0), vec3(1.0));
	// The finishes: beach sand on mapped beaches and dunes, pine straw
	// under the conifers, mud along the water, bare rock on banks too steep
	// for turf. Each only where the ground isn't mown turf (beach sand only
	// where it is sand), with a ragged edge.
	if (has_finish) {
		float unmown = (1.0 - mown_here) * (1.0 - cut) * (1.0 - sand);
		float rag = (value_noise(p * 0.9) - 0.5) * 0.5 + (value_noise(p * 3.1 + vec2(5.1, 2.7)) - 0.5) * 0.25;
		vec4 fw = vec4(fin.x * sand,
			smoothstep(0.35, 0.65, fin.y + rag) * unmown,
			smoothstep(0.3, 0.6, fin.z + rag) * unmown,
			rock_slopes ? 0.0 : smoothstep(rock_from_up + 0.06, rock_from_up - 0.06, ground_up + rag * 0.08) * unmown * (1.0 - fin.y));
		float near_f = 1.0 - smoothstep(30.0, 200.0, length(VERTEX));
		vec2 tilt_f = vec2(0.0);
		if (fw.x > 0.001) {
			albedo = mix(albedo, finish_albedo(0, p, p_dx, p_dy), fw.x);
			tilt_f += finish_tilt(0, p, p_dx, p_dy) * fw.x;
		}
		if (fw.y > 0.001) {
			albedo = mix(albedo, finish_albedo(1, p, p_dx, p_dy), fw.y);
			tilt_f += finish_tilt(1, p, p_dx, p_dy) * fw.y;
		}
		if (fw.z > 0.001) {
			albedo = mix(albedo, finish_albedo(2, p, p_dx, p_dy), fw.z);
			tilt_f += finish_tilt(2, p, p_dx, p_dy) * fw.z;
		}
		if (fw.w > 0.001) {
			albedo = mix(albedo, finish_albedo(4, pr, pr_dx, pr_dy), fw.w);
			tilt_f += finish_tilt(4, pr, pr_dx, pr_dy) * fw.w;
		}
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tilt_f.x, 0.0, tilt_f.y, 0.0)).xyz * mix(0.35, 0.9, near_f));
	}
	// Bare ground as it really lies: one tinted sand texture read as a
	// smooth painted floor (desert as pink felt, lava as chocolate).
	float bare_w = clamp(bare, 0.0, 1.0);
	if (bare_style > 0 && bare_w > 0.0) {
		float dist_b = length(VERTEX);
		float near_b = 1.0 - smoothstep(15.0, 60.0, dist_b);
		float big_b = fbm(p * 0.025);
		float mid_b = value_noise(p * 0.31 + vec2(2.3, 8.1));
		float small_b = value_noise(p * 2.9 + vec2(7.7, 1.3));
		vec3 styled = albedo;
		float bump_b = 0.0;
		if (bare_style == 1) {
			// Hardpan: paler wind-blown sand in swales, darker gravel and
			// varnished crust between, and scattered dark stones up close.
			styled *= 0.8 + 0.35 * big_b + 0.12 * (mid_b - 0.5);
			float gravel = smoothstep(0.45, 0.7, fbm(p * 0.09 + vec2(4.0, 1.0)));
			styled = mix(styled, styled * vec3(0.72, 0.68, 0.66), gravel * 0.6);
			// Small stones and grit: tiny, crisp, and only a little darker
			// (bigger, softer ones read as oil stains).
			float stone = smoothstep(0.86, 0.9, value_noise(p * 11.0)) * near_b;
			float grit = (value_noise(p * 23.0) - 0.5) * near_b;
			styled *= 1.0 + 0.12 * grit;
			styled = mix(styled, styled * 0.62, stone * 0.55);
			bump_b = 0.35 * gravel + 0.5 * stone;
			// The photoscanned hardpan's crust and grit, toned to the
			// course's own ground colour.
			if (has_finish) {
				float hp = dot(finish_albedo(3, p, p_dx, p_dy) / max(finish_tint[3], vec3(0.01)), vec3(0.2126, 0.7152, 0.0722)) / max(finish_luma[3], 0.02);
				styled *= mix(1.0, hp, 0.7 * mix(0.4, 1.0, near_b));
				vec2 ht = finish_tilt(3, p, p_dx, p_dy);
				NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(ht.x, 0.0, ht.y, 0.0)).xyz * 0.6 * bare_w);
			}
		} else {
			// A'a: black clinker, rusty where it has weathered, pitted and
			// rough at every scale, so it catches the light in crumbs.
			float rust = smoothstep(0.5, 0.75, big_b + 0.25 * (mid_b - 0.5));
			// Fresh basalt's albedo is about 0.06 to 0.1: at 0.035 the
			// lava came out pure black on the web renderer, a hole in the
			// picture with no slope or ball lie to read.
			styled = mix(vec3(0.065, 0.06, 0.055), vec3(0.12, 0.08, 0.055), rust);
			styled *= 0.6 + 0.6 * small_b * (0.7 + 0.6 * mid_b);
			bump_b = 1.0;
		}
		// Rough at the scale of stones: a bumped normal from the slope of
		// the fine noise, strongest up close.
		float e_b = 0.1;
		float sx = value_noise((p + vec2(e_b, 0.0)) * 2.9 + vec2(7.7, 1.3)) - value_noise((p - vec2(e_b, 0.0)) * 2.9 + vec2(7.7, 1.3));
		float sz = value_noise((p + vec2(0.0, e_b)) * 2.9 + vec2(7.7, 1.3)) - value_noise((p - vec2(0.0, e_b)) * 2.9 + vec2(7.7, 1.3));
		vec3 tilt_b = (VIEW_MATRIX * vec4(-sx, 0.0, -sz, 0.0)).xyz;
		NORMAL = normalize(NORMAL + tilt_b * bump_b * bare_w * mix(0.6, 2.2, near_b));
		albedo = mix(albedo, styled, bare_w);
	}
	if (rock_slopes) {
		float steep = smoothstep(0.97, 0.86, ground_up) * clamp(bare, 0.0, 1.0);
		if (steep > 0.0) {
			vec3 rn = vec3(0.0, ground_up, sqrt(max(1.0 - ground_up * ground_up, 0.0)));
			vec3 rock = strata_color(world_pos, rn, slope_rock, slope_rock2, 1.0);
			rock *= 0.9 + 0.2 * value_noise(world_pos.xz * 0.7);
			albedo = mix(albedo, rock, steep);
		}
	}
	ALBEDO = albedo * shade_fill.a * ground_shading(p, length(VERTEX));
	EMISSION = albedo * shade_fill.rgb;
}
