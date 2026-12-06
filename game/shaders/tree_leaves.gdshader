// Leaf cards of the 3D trees (TreeFactory). Each card holds a grid of
// leaves, each turned and picked at random, from the free leaf texture
// (a 3 x 2 set of photographed leaves with an opacity map) or, without it,
// simple leaf shapes; pine cards draw needle sprigs. Mesh normals point out
// from the middle of the crown, so both faces of a card take the crown's
// light. COLOR: r random tint, g how far out in the crown (inner leaves are
// shaded), b how much the card sways. With `bake` on, the plain albedo goes
// out as emission for the impostor atlas.
// No specular_disabled: in Compatibility it drops the sun (see grass).
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D leaf_color : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D leaf_opacity : filter_linear_mipmap, repeat_disable;
uniform bool has_texture = false;
// Photo leaf sprays (tools/trees/leaf_spray.py, built from the leaf set):
// 2 x 2 branch sprays with twigs and leaves of real size, overlapping and
// self-shaded. A broadleaf card shows one of them whole (picked and
// mirrored at random) in place of the grid of single leaves below.
uniform sampler2D leaf_spray : source_color, filter_linear_mipmap, repeat_disable;
uniform bool has_spray = false;
// Photoscanned fir sprigs (Poly Haven's fir_tree_01 twig atlas, with its
// alpha map) for the needle cards.
uniform sampler2D twig_color : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D twig_opacity : filter_linear_mipmap, repeat_disable;
uniform bool has_twig = false;
uniform vec3 twig_tint = vec3(0.62, 0.72, 0.6);
uniform bool needles = false;
// A photoscanned tree (ScannedTree): each card is one scanned leaf or
// sprig, UV straight into its own photo and opacity.
uniform bool scanned = false;
uniform sampler2D scan_color : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D scan_opacity : filter_linear_mipmap, repeat_enable;
// The scans' photos are true colour in flat light; this brings them to the
// crown greens measured from golf photos (with the grade below).
uniform vec3 scan_tint = vec3(0.55, 0.9, 0.45);
uniform bool bake = false;
// With `bake`: the normal (camera space, 0..1) goes out instead of the
// colour, for the impostors' normal atlas.
uniform bool bake_normal = false;
// Drawn in a MultiMesh of a course's trees: beyond tree_impostor_distance
// from the camera an instance collapses to a point and its impostor shows.
uniform bool instanced = false;
uniform vec2 leaf_grid = vec2(3.0, 2.0); // leaves in the leaf texture
// Leaves across a card: with TreeFactory's cards of 1.4 to 2 m, a leaf
// is 20 to 30 cm.
uniform float leaf_cells = 7.0;
uniform vec3 leaf_tint = vec3(0.54, 0.64, 0.4);
uniform float fill = 0.12; // TreeFactory raises it for Compatibility
// The leaves' saturation (TreeFactory lowers it for Compatibility, whose
// plainer tonemap drew browser crowns lime green).
uniform float saturation = 1.0;
// Sky light coming through the leaves (Forward+ only, set by TreeFactory):
// in shade a real crown stays green, as the leaves pass on yellow-green
// light, where sky ambient alone turned it blue-grey.
uniform float transmit = 0.0;
const vec3 TRANSMIT_TINT = vec3(0.7, 1.1, 0.6);
// How light the leaves inside the crown are (1 as lit as the outside).
// Forward+ darkens them more: its sky light would otherwise flatten the
// crown into one bright mass, where a real one has deep shade inside.
uniform float inner_shade = 0.58;
uniform vec3 leaf_dark : source_color = vec3(0.16, 0.27, 0.08);
uniform vec3 leaf_light : source_color = vec3(0.36, 0.47, 0.16);
uniform vec3 needle_dark : source_color = vec3(0.07, 0.17, 0.08);
uniform vec3 needle_light : source_color = vec3(0.16, 0.29, 0.12);

global uniform vec2 wind_vector;
global uniform float foliage_sway;
global uniform float tree_snow;
// Scanned trees in a MultiMesh draw in bands (TreeFactory.LITE_DISTANCE):
// 0 every distance up to the impostors, 1 the full mesh up to
// tree_lite_distance, 2 the lite mesh from there to the impostors.
uniform int band = 0;
#include "res://shaders/tree_lod.gdshaderinc"
// This instance's LOD span (tree_lod.gdshaderinc).
varying vec2 lod_span;

varying vec4 info;
varying vec3 tint;
// How far up the leaf faces out of its crown (world y of the card normal,
// which TreeFactory points away from the crown's centre): -1 underneath,
// 1 on top.
varying float crown_up;
// Light the crown's own leaves keep from the leaf: 0 = none. Leaves on a
// crown's underside see the ground, not the sky, and the sun reaches them
// through every other leaf, so in photos the bottom of a tree is a deep
// green-black under a bright top.
uniform float underside_shade = 0.55;
// How far a scanned card's normal tilts its own way off the crown's. At 0.9
// each card lit as one flat patch, lime or dark, and crowns read as oil
// paint dabs (one-hole 2K25 pass, round 3); the card's photo already holds
// its leaves' own light and shade.
const float SCAN_CARD_TILT = 0.4;

#include "res://shaders/tree_wind.gdshaderinc"
#include "res://shaders/tree_tint.gdshaderinc"

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Sun through the crown: in the sun's shadow pass, whether a leaf at world
// position `w` lets the sunlight by. A real crown is not a solid roof: the
// sun comes through its gaps and lays flecks of light, a few tens of
// centimetres to a metre across, over the ground, the trunks and anyone standing in
// its shade. The gaps run along the sun's rays (the pattern is taken across
// the light's own view, `right` and `up`), so a gap opens through every
// layer of leaves at once, as a real one does; they bunch in patches a few
// metres wide and drift a little as the leaves move in the wind.
// sun_gap_share is the share of the crown's shadow that is open (0 none).
const float SUN_GAP_SHARE = 0.2;
bool sun_gap(vec3 w, vec3 right, vec3 up, float sway) {
	vec2 p = vec2(dot(w, right), dot(w, up));
	p += vec2(sin(TIME * 1.3 + p.y * 0.4), cos(TIME * 1.1 + p.x * 0.4)) * 0.04 * sway;
	float clump = value_noise(p * 0.45 + vec2(17.3, 4.1));
	float fine = value_noise(p * 1.7) * 0.65 + value_noise(p * 4.3 + vec2(3.7, 9.1)) * 0.35;
	// Open where the fine noise clears a threshold that the patches move:
	// more gaps in the thin parts of a crown, almost none in the thick.
	float open = SUN_GAP_SHARE * mix(0.3, 1.9, clump);
	return fine > 1.0 - open * 1.6;
}

// A lite card (ScannedTree.build): its cluster's rect in the atlas and how
// many times the grown card repeats it each way (0 or 1: no repeat).
varying vec4 card_rect;
varying float card_tiles;
// Crown self-shade (see light()): the leaf's place in its crown as a unit
// ball (camera space: the card's out-from-the-middle normal times how far
// out it sits), how strongly the analytic shade applies here, and a lumpy
// offset so lobes of the crown each have a sunlit and a shaded side.
varying vec3 crown_rel;
varying float self_shade;
varying float crown_lump;
// Sun through a broadleaf crown: how fast it dies out (per crown radius
// of leaves crossed) and the least it keeps. A tree with no sun shadow of
// its own (the lite level from TreeFactory.LITE_DISTANCE, 35 m, to the
// impostors) was lit only by the soft wrap round its crown, so every leaf
// card took nearly one light and mid-distance crowns read as flat green
// brush strokes, below Ultra most of all, where that band starts nearer
// the camera's usual frame. Near trees cast real shadows into their own
// leaves; they keep a little of this so the switch doesn't show.
const float CROWN_ABSORB = 1.15;
const float CROWN_FLOOR = 0.14;
const float SELF_SHADE_NEAR = 0.35;
const float CROWN_LUMP = 0.55;

void vertex() {
	info = COLOR;
	card_rect = CUSTOM0;
	card_tiles = UV2.x;
	crown_up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
	tint = bake ? vec3(1.0) : crown_tint(MODEL_MATRIX[3].xyz);
	float cam_d = distance(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	crown_rel = normalize(MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz * clamp(COLOR.g, 0.0, 1.0);
	float lite_from = tree_lite_distance > 0.0 ? tree_lite_distance : 35.0;
	self_shade = needles || bake ? 0.0 : mix(SELF_SHADE_NEAR, 1.0, smoothstep(lite_from * 0.9, lite_from * 1.1, cam_d));
	vec3 wv = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	crown_lump = (value_noise(wv.xz * 0.55 + vec2(wv.y * 0.4, 3.1)) - 0.5) * 2.0 * CROWN_LUMP;
	lod_span = instanced ? tree_lod_band(cam_d, band) : vec2(1.0, 0.0);
	if (tree_lod_hidden(lod_span)) {
		VERTEX = vec3(0.0);
	}
	if (!bake && foliage_sway > 0.0) {
		vec3 root = MODEL_MATRIX[3].xyz;
		float phase = dot(root.xz, vec2(0.37, 0.23)) + COLOR.r * 6.28;
		float speed = min(length(wind_vector), 15.0);
		// The whole tree leans and rocks (as the bark does); each card
		// also flutters on its own, more at the outside of the crown.
		VERTEX += tree_bend(VERTEX, MODEL_MATRIX, foliage_sway, wind_vector, TIME);
		vec3 flutter = vec3(sin(TIME * 2.7 + phase), sin(TIME * 3.1 + phase * 1.3), cos(TIME * 2.3 + phase));
		VERTEX += flutter * (0.02 + speed * 0.006) * COLOR.b * foliage_sway;
	}
}

void fragment() {
	if (tree_lod_discard(lod_span, FRAGCOORD.xy)) {
		discard;
	}
	float cells = needles ? 1.0 : (info.a < 0.5 ? leaf_cells * 3.0 : leaf_cells);
	vec2 g = UV * cells;
	vec2 cell = floor(g);
	float h = hash(cell + info.r * 17.0);
	float h2 = hash(cell.yx + h * 9.1);
	vec3 col;
	float alpha;
	bool core = info.a < 0.5;
	// How far below a few pixels a leaf cell has shrunk (0 near, 1 when a
	// cell is about 4 px): see the leaves below.
	float far = 0.0;
	if (scanned) {
		// A lite card, grown to cover for the cards left out, repeats its
		// cluster so each leaf keeps its real size (sampled with the
		// unwrapped gradients, so the repeats' seams pick no wrong mip).
		vec2 suv = UV;
		vec2 gx = dFdx(UV);
		vec2 gy = dFdy(UV);
		if (card_tiles > 1.5) {
			vec2 span = card_rect.zw - card_rect.xy;
			vec2 t = (UV - card_rect.xy) / span * card_tiles;
			suv = card_rect.xy + fract(t) * span;
			gx *= card_tiles;
			gy *= card_tiles;
		}
		vec4 sc = textureGrad(scan_color, suv, gx, gy);
		float o = textureGrad(scan_opacity, suv, gx, gy).r;
		// Smaller mips thin the leaves under the alpha test: hold them up.
		vec2 texels = vec2(textureSize(scan_opacity, 0));
		float lod = log2(max(max(length(gx * texels), length(gy * texels)), 1.0));
		alpha = o * (1.0 + lod * 0.3);
		// Each scanned card is a cluster of leaves turned its own way: some
		// face the sun, some the sky, some are deep in the crown. 0.85 to
		// 1.1 left a crown one flat, brush-stroked mass (2K25 quality pass).
		col = sc.rgb * scan_tint * mix(0.68, 1.2, info.r);
		// The atlas is about 256 px a cluster, so close up each leaf is a
		// flat smear of one green: break it into the light and dark of
		// separate leaves and veins at about 1/40 of a card, fading out as
		// the card shrinks (mip level) so far crowns don't shimmer.
		vec2 q = UV * 40.0 + info.r * 53.0;
		vec2 qi = floor(q);
		vec2 qf = fract(q);
		qf = qf * qf * (3.0 - 2.0 * qf);
		float n = mix(mix(hash(qi), hash(qi + vec2(1.0, 0.0)), qf.x), mix(hash(qi + vec2(0.0, 1.0)), hash(qi + vec2(1.0, 1.0)), qf.x), qf.y);
		col *= 1.0 + (n - 0.5) * 0.45 * (1.0 - clamp(lod / 3.0, 0.0, 1.0));
	} else if (core && has_spray && !needles) {
		// The crown's shaded middle: solid inside a round outline that the
		// spray's leaves make ragged.
		vec2 quarter = vec2(floor(fract(info.r * 7.31) * 2.0) * 0.5);
		vec4 sp = texture(leaf_spray, UV * 0.5 + quarter);
		float r = length(UV - 0.5);
		alpha = r < 0.3 || (r < 0.5 && sp.a > 0.4) ? 1.0 : 0.0;
		// The spray is black between its leaves, and the solid middle
		// (r < 0.3) drew those gaps as black, square-stepped holes in the
		// crown. Show deeper leaves there instead: the spray again, shifted
		// and in shade, over a dark leaf green, as when you look into a crown.
		vec4 avg = textureLod(leaf_spray, quarter + 0.25, 8.0);
		vec4 deep = texture(leaf_spray, fract(UV * 1.7 + 0.31) * 0.5 + quarter);
		vec3 behind = mix(avg.rgb / max(avg.a, 0.2) * 0.3, deep.rgb / max(deep.a, 0.3) * 0.55, smoothstep(0.2, 0.6, deep.a));
		vec3 leaf = mix(behind, sp.rgb / max(sp.a, 0.3), smoothstep(0.2, 0.6, sp.a));
		col = leaf * leaf_tint * 2.0;
	} else if (core && needles) {
		// Core cards: a solid, shaded mass inside the crown, so the gaps
		// between needles show foliage rather than sky.
		vec2 q = UV - 0.5;
		alpha = length(q) < 0.47 - 0.06 * hash(floor(UV * 6.0) + h) ? 1.0 : 0.0;
		// With the photo sprigs, the shaded inside takes their (darkened) green.
		col = has_twig ? textureLod(twig_color, vec2(0.6, 0.3), 9.0).rgb * twig_tint * (0.42 + 0.12 * h) : needle_dark * (0.55 + 0.2 * h);
	} else if (needles && has_twig) {
		// Sprigs from the photo atlas, two across and three along the card
		// (a sprig 40 to 55 cm long on a pine's cards), each one of four
		// sprigs, tip towards v = 0 as on the branch.
		vec2 grid = vec2(2.0, 3.0);
		vec2 gc = UV * grid;
		vec2 sc = floor(gc);
		vec2 sf = fract(gc);
		float pick = hash(sc + info.r * 11.0);
		// The sprigs' boxes in the 1024 px atlas (x, y, w, h, in pixels).
		vec4 box = pick < 0.25 ? vec4(192.0, 48.0, 256.0, 272.0)
			: pick < 0.5 ? vec4(656.0, 32.0, 304.0, 352.0)
			: pick < 0.75 ? vec4(304.0, 300.0, 368.0, 500.0)
			: vec4(640.0, 448.0, 352.0, 384.0);
		// Overlap the neighbours a little, so the sprigs knit together.
		vec2 q = (sf - 0.5) * vec2(0.85, 0.8) + 0.5;
		bool flip = hash(sc.yx + info.r * 3.1) > 0.5;
		q.x = flip ? 1.0 - q.x : q.x;
		vec2 tuv = (box.xy + q * box.zw) / 1024.0;
		vec2 dx = dFdx(UV) * grid * box.zw / 1024.0;
		vec2 dy = dFdy(UV) * grid * box.zw / 1024.0;
		float o = textureGrad(twig_opacity, tuv, dx, dy).r;
		vec2 texels = vec2(textureSize(twig_opacity, 0));
		float lod = log2(max(max(length(dx * texels), length(dy * texels)), 1.0));
		o *= 1.0 + lod * 0.35;
		alpha = o;
		col = textureGrad(twig_color, tuv, dx, dy).rgb * twig_tint * mix(0.8, 1.1, info.r);
	} else if (needles) {
		// A sprig along v: a stem with needles slanting towards the tip,
		// shortening towards it.
		vec2 p = UV;
		float across = abs(p.x - 0.5) * 2.0;
		float envelope = (1.0 - p.y * 0.55) * 0.95;
		float needle = fract(p.y * 30.0 + across * 2.2 + step(0.5, p.x) * 0.5);
		alpha = (needle < 0.6 && across < envelope) || across < 0.05 ? 1.0 : 0.0;
		col = mix(needle_dark, needle_light, fract(info.r * 7.0 + p.y * 0.6));
	} else if (has_spray && !core) {
		// One whole spray from the atlas: its leaves sit where a twig
		// carries them, so there is no grid to beat into dots, and the
		// mipmaps average leaves and gaps as a camera does.
		float pick = floor(fract(info.r * 7.31) * 4.0);
		vec2 q = vec2(UV.x, UV.y);
		q.x = fract(info.r * 13.7) > 0.5 ? 1.0 - q.x : q.x;
		vec2 suv = (vec2(mod(pick, 2.0), floor(pick / 2.0)) + clamp(q, vec2(0.004), vec2(0.996))) * 0.5;
		vec4 sp = texture(leaf_spray, suv);
		// Smaller mips thin the leaves out under the alpha test: hold the
		// coverage up with distance, as for the single leaves.
		vec2 texels = vec2(textureSize(leaf_spray, 0)) * 0.5;
		float lod = log2(max(max(length(dFdx(UV) * texels), length(dFdy(UV) * texels)), 1.0));
		alpha = sp.a * (1.0 + lod * 0.22);
		// The spray's light and dark leaves give the crown its texture;
		// keep a slow per-card shift so neighbouring cards differ.
		// The hazel photo leaves are yellow-green; crowns in sun read a
		// deeper, bluer green (as the 2K25 and golf-course references).
		col = sp.rgb * leaf_tint * mix(0.8, 1.1, info.r) * vec3(0.84, 1.0, 0.95);
		// A card seen edge-on smears its leaves into streaks (the painted
		// look): fade it out, the cards behind it fill in.
		vec3 card_n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		float facing = abs(dot(card_n, normalize(VERTEX)));
		alpha *= smoothstep(0.12, 0.45, facing);
		far = clamp(lod * 0.25 - 0.5, 0.0, 1.0);
	} else {
		// A clump of leaves: one per cell, nudged off the cell's middle
		// and dropped more often towards the card's rim, so a card reads
		// as a round, ragged spray of leaves, not a square.
		float h3 = hash(cell * 1.7 + info.r * 5.3 + 0.37);
		float rim = length((cell + 0.5) / cells - 0.5) * 2.0;
		// Once a leaf is only a few pixels across, single leaves on their
		// grid read as a dot matrix: grow them into each other so a crown
		// further off reads as solid, ragged foliage (the rim still thins out,
		// or the cards show as squares).
		float per_px = max(length(dFdx(UV)), length(dFdy(UV))) * cells;
		far = clamp(per_px * 7.0 - 0.6, 0.0, 1.0);
		// Core cards (the crown's shaded middle) are packed full of leaves
		// inside their round outline.
		bool keep = core ? rim < 0.95 - 0.15 * h3 : h3 > smoothstep(0.3, 1.05, rim) * 0.95 + 0.06;
		vec2 jitter = (vec2(h3, fract(h3 * 13.7)) - 0.5) * 0.16;
		vec2 f = fract(g) - 0.5 - jitter;
		float a = h * 6.2831;
		float k = (1.08 + h2 * 0.3) / mix(1.0, 1.25, far);
		mat2 turn = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * k;
		vec2 luv = turn * f + 0.5;
		bool inside = keep && all(greaterThanEqual(luv, vec2(0.0))) && all(lessThanEqual(luv, vec2(1.0)));
		float idx = floor(h2 * leaf_grid.x * leaf_grid.y);
		vec2 slot = vec2(mod(idx, leaf_grid.x), floor(idx / leaf_grid.x));
		vec2 auv = (slot + clamp(luv, vec2(0.01), vec2(0.99))) / leaf_grid;
		// Gradients from the card's own (continuous) UV: the turned cells
		// jump at their borders, and implicit derivatives there pick wild
		// mip levels, which showed as white sparkles in Compatibility.
		vec2 dx = turn * dFdx(UV) * cells / leaf_grid;
		vec2 dy = turn * dFdy(UV) * cells / leaf_grid;
		vec3 photo = textureGrad(leaf_color, auv, dx, dy).rgb;
		float o = textureGrad(leaf_opacity, auv, dx, dy).r;
		// The leaf photo is black round each leaf, and filtering blends that
		// in at the edges, which drew every leaf with a dark outline (the
		// "cut-out" look). Undo it: divide by the filtered coverage.
		photo /= max(o, 0.3);
		// Smaller mips average the leaf with the gaps around it, so an alpha
		// test eats the leaves away with distance; hold them up.
		vec2 texels = vec2(textureSize(leaf_opacity, 0));
		float lod = log2(max(max(length(dx * texels), length(dy * texels)), 1.0));
		o *= 1.0 + lod * 0.3;
		// The shaded middle of the crown fills in solid with distance.
		o = core ? max(o, far) : o;
		// Further off, the gaps between a card's leaves (one per cell, on
		// a regular grid) read as a halftone dot pattern once a cell is a
		// few pixels: fill each kept cell instead, with the leaf's average
		// colour, as a camera's pixel averages leaves and gaps. Which cells
		// are kept is random, so the edge stays ragged without a grid.
		vec2 mid = (slot + 0.5) / leaf_grid;
		vec3 avg = textureLod(leaf_color, mid, 4.0).rgb / max(textureLod(leaf_opacity, mid, 4.0).r, 0.3);
		photo = mix(photo, avg, far);
		o = keep ? max(o, far) : o;
		inside = inside || (keep && far > 0.5);
		if (has_texture) {
			// The photo is of single leaves in flat light; in a crown they
			// read darker and greener.
			col = photo * leaf_tint * mix(0.75, 1.1, info.r);
			alpha = inside ? o : 0.0;
		} else {
			vec2 q = (luv - 0.5) * vec2(2.4, 1.8);
			alpha = inside && length(q) < 1.0 ? 1.0 : 0.0;
			col = mix(leaf_dark, leaf_light, h * 0.6 + info.r * 0.4);
		}
		// Each leaf faces its own way, so leaves next to each other catch
		// the light differently; a few are yellower or bluer.
		// That per-leaf variety is one value per cell, so once a cell is
		// only a few pixels it beats with the pixel grid into a regular,
		// halftone-like dot pattern: fade it to its average with distance,
		// as a camera's pixel would average the leaves.
		col *= mix(0.965, mix(0.68, 1.25, h3), 1.0 - far);
		col *= mix(vec3(1.0), h2 > 0.85 ? vec3(1.12, 1.08, 0.75) : vec3(0.92, 1.0, 1.06), step(0.7, fract(h2 * 7.3)) * (1.0 - far));
	}
	// Measured against 60 sunny golf-course photos (median foliage Lab
	// L 29, a -10, b 16): less chroma and a cooler lift brings our crowns
	// (with the outline fix above) from 19/-9/14 to about 28/-12/19.
	col = mix(vec3(dot(col, vec3(0.2126, 0.7152, 0.0722))), col, 0.7) * vec3(1.05, 1.13, 1.32);
	col *= tint;
	col = mix(vec3(dot(col, vec3(0.2126, 0.7152, 0.0722))), col, saturation);
	// Inner leaves sit in the crown's own shade.
	col *= core ? (needles ? 1.0 : 0.62) : mix(inner_shade, 1.0, info.g * info.g);
	col *= 1.0 - underside_shade * (1.0 - smoothstep(-0.75, 0.55, crown_up)) * (core ? 0.5 : 1.0);
	// Snow on the crowns' upper faces (snow courses): lying in clumps, so
	// some pads hold more than others.
	if (tree_snow > 0.0 && !bake) {
		float lie = smoothstep(0.05, 0.55, crown_up + (h - 0.5) * 0.5) * tree_snow;
		col = mix(col, vec3(0.78, 0.81, 0.86) * (core ? 0.8 : 1.0), lie);
	}
	if (bake) {
		ALBEDO = vec3(0.0);
		// A pine's pads shade the pads below them far more than a broadleaf
		// crown's leaves do, which the impostor's single quad can't show:
		// measured against the full pines at the switch distance, its
		// needles came out about a third too light.
		EMISSION = needles ? col * 0.68 : col;
	} else {
		ALBEDO = col;
		// Light from the sky and through neighbouring leaves, which the
		// renderer's ambient misses (Compatibility has no sky fill), so a
		// crown's shaded side stays green instead of black.
		EMISSION = col * fill + col * transmit * TRANSMIT_TINT;
	}
	// The sun's shadow pass is the only orthographic view the leaves are
	// drawn in outside the impostor bake (main and photo cameras are
	// perspective).
	if (!bake && !bake_normal && PROJECTION_MATRIX[3][3] > 0.5) {
		vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		if (sun_gap(w, INV_VIEW_MATRIX[0].xyz, INV_VIEW_MATRIX[1].xyz, foliage_sway)) {
			alpha = 0.0;
		}
	}
	ALPHA = alpha;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 1.0;
	SPECULAR = 0.15;  // leaves seen from afar: soft, no glints
	// Godot flips the normal on back faces; keep the crown's normal.
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	// Each leaf (cell) tilts its own way off the crown's normal, so in
	// sun the leaves catch it unevenly, bright and dim side by side, as in
	// photos of sunlit trees, rather than shading as one smooth blob.
	// (Not on the sprays: their leaves are not on the cell grid, and their
	// photo already holds the light and dark leaves.)
	if (!core && !scanned && !(has_spray && !needles)) {
		// Faded with distance like the leaf shading above (dot pattern).
		NORMAL = normalize(NORMAL + (vec3(h, h2, fract(h * 7.31 + h2)) - 0.5) * 1.1 * (1.0 - far));
	}
	if (scanned && !bake) {
		// A scanned card is one leaf cluster: tilt it its own way off the
		// crown's normal (from its own random value), so sunlit crowns
		// break into lit and shaded clusters like a photo, not one smooth
		// painted blob.
		float r = info.r;
		NORMAL = normalize(NORMAL + (vec3(fract(r * 7.31), fract(r * 13.17), fract(r * 3.71)) - 0.5) * SCAN_CARD_TILT);
	}
	if (bake_normal) {
		ALBEDO = vec3(0.0);
		EMISSION = normalize(NORMAL) * 0.5 + 0.5;
	}
}

// Soft foliage light instead of Godot's: wrapped diffuse (a crown is never
// lit hard edge-on) plus light coming through the leaves when the sun is
// behind them, and no specular highlights, which sparkled on the leaf
// edges.
void light() {
	float ndl = dot(NORMAL, LIGHT);
	float wrap = clamp((ndl + 0.5) / 1.5, 0.0, 1.0);
	// Sun through the leaves: thin leaves glow yellow-green when the sun is
	// behind them, over a broad cone (a whole backlit crown edge lights up).
	float through = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 2.0) * 0.7 + clamp(-ndl, 0.0, 1.0) * 0.25;
	vec3 glow = vec3(0.95, 1.05, 0.85);
	// Crown self-shade from the sun (directional light only): how much
	// crown lies between this leaf and the sun, for a unit ball crown,
	// made lumpy, and the light that gets through it.
	float crown = 1.0;
	if (LIGHT_IS_DIRECTIONAL && self_shade > 0.0) {
		float b = dot(crown_rel, LIGHT);
		float t = max(-b + sqrt(max(b * b - dot(crown_rel, crown_rel) + 1.0, 0.0)) + crown_lump, 0.0);
		crown = mix(1.0, mix(CROWN_FLOOR, 1.0, exp(-CROWN_ABSORB * t)), self_shade);
	}
	DIFFUSE_LIGHT += (wrap * crown + through * glow * mix(1.0, crown, 0.5)) * ATTENUATION * LIGHT_COLOR / PI;
}
