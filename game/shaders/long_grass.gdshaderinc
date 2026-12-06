// Long grass seen from afar: the texture a bank of uncut grass keeps at
// 40 to 200 m, where its single blades are far below a pixel but its
// clumps are not. Real long grass is tussocks about a metre or two across,
// their sunlit tops pale and the gaps between them dark, laid into lighter
// and darker swathes by the wind; from the tee a hillside of it reads as a
// coarse, mottled pile. Our far fescue tufts had been flattened to the
// ground's own colour (so they would not read as polka dots) and the
// ground under them had no texture left past the near photo's fade, so a
// whole hill of deep rough drew as smooth green felt, with or without the
// fescue on it (one-hole 2K25 pass, round 5).
//
// One tone, used by both the ground (terrain.gdshader, on the deep rough)
// and the far fescue tufts (fescue.gdshader, at each tuft's root), so the
// tufts and the ground between them carry the same clumps and swathes and
// never read as separate dots. Change both users together.

float lg_hash(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float lg_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(lg_hash(i), lg_hash(i + vec2(1.0, 0.0)), u.x),
		mix(lg_hash(i + vec2(0.0, 1.0)), lg_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Clumps about this many metres across, and the wind-laid swathes'
// length and width (m): long and narrow, all lying roughly one way.
const float LG_CLUMP_M = 1.8;
const vec2 LG_SWATHE_M = vec2(22.0, 7.0);
// How far each layer moves the brightness either way.
const float LG_CLUMP = 0.2;
const float LG_FINE = 0.14;
const float LG_SWATHE = 0.12;

// The long grass's colour scale at `p` (world x, z). `pixel_m` is how many
// metres one pixel covers there (0 for a tuft's root, which is one sample
// per tuft): a layer finer than a couple of pixels fades out, as it would
// only shimmer. Lighter swathes are also drier and greyer (laid grass
// shows its pale stems), darker ones a lusher green.
vec3 long_grass_tone(vec2 p, float pixel_m) {
	vec2 sw = vec2(dot(p, vec2(0.8, 0.6)), dot(p, vec2(-0.6, 0.8))) / LG_SWATHE_M;
	float swathe = lg_noise(sw + vec2(3.7, 8.1)) * 0.7 + lg_noise(sw * 2.3 + vec2(1.3, 5.9)) * 0.3;
	// Tussocks have crisp dark gaps between rounded tops, not a soft
	// wash: the noise is sharpened so most of the ground is lit tops and
	// the low cells drop into shade.
	float clump = smoothstep(0.2, 0.75, lg_noise(p / LG_CLUMP_M + vec2(11.3, 2.9)));
	float fine = smoothstep(0.15, 0.85, lg_noise(p / (LG_CLUMP_M * 0.33) + vec2(4.1, 17.7)));
	float clump_keep = 1.0 - smoothstep(0.25, 0.7, pixel_m / LG_CLUMP_M);
	float fine_keep = 1.0 - smoothstep(0.25, 0.7, pixel_m / (LG_CLUMP_M * 0.33));
	float t = 1.0 + (swathe - 0.5) * 2.0 * LG_SWATHE + (clump - 0.5) * 2.0 * LG_CLUMP * clump_keep
		+ (fine - 0.5) * 2.0 * LG_FINE * fine_keep;
	float dry = smoothstep(0.5, 0.8, swathe);
	return vec3(t) * mix(vec3(0.97, 1.01, 0.98), vec3(1.05, 1.03, 0.9), dry);
}
