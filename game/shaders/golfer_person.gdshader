shader_type spatial;
// A realistic person's body (tools/golfer/rocketbox.py): skin and clothes
// painted in one photographed texture. The player's colours replace the
// shirt's, trousers' and shoes' (the regions map: R shirt, G trousers,
// B shoes), keeping the cloth's own folds and weave: the new colour is
// scaled by how much lighter or darker each texel is than its garment's
// median (region_means, linear luminance).
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/golfer_occlusion.gdshaderinc"
#include "res://shaders/golfer_flex.gdshaderinc"

uniform sampler2D texture_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D texture_normal : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_normal = false;
// The Rocketbox normal maps are drawn DirectX style, green pointing down
// the texture: read as Godot's (OpenGL style, green up) every crease was lit
// from the wrong side, and the light across trousers and shirts broke into
// ragged lit and shaded tongues instead of folds.
uniform bool normal_green_down = true;
uniform sampler2D regions : hint_default_black, filter_linear_mipmap;
uniform vec4 top : source_color = vec4(1.0);
uniform vec4 bottom : source_color = vec4(1.0);
uniform vec4 shoes : source_color = vec4(1.0);
uniform vec3 region_means = vec3(0.2);
// 0 keeps the person's own clothes, 1 the player's colours.
uniform float recolour = 1.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.85;
uniform float rim = 0.12;
// Soft terminator: light wraps a little past the edge where a surface
// turns from the sun, as it does through cloth fibres and skin, so the lit
// and shaded halves of a shirt meet in a soft band, not a ruled line.
uniform float wrap : hint_range(0.0, 1.0) = 0.3;
// The garments' photographed weave (GolferSurface._set_fabrics), tiled
// over the body texture: repeats a body-texture unit, so a knit cell is a
// millimetre or two and the twill's ribs about 2 mm apart.
uniform bool use_fabric = false;
uniform sampler2D fabric_shirt : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fabric_trousers : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fabric_shoes : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 fabric_tiles = vec3(34.0, 12.0, 14.0);
uniform float fabric_strength = 0.7;

// Tangent-space normals packed 0 to 1, combined so the detail rides on
// the base (reoriented normal mapping).
vec3 blend_normals(vec3 base, vec3 detail) {
	vec3 t = base * vec3(2.0, 2.0, 2.0) + vec3(-1.0, -1.0, 0.0);
	vec3 u = detail * vec3(-2.0, -2.0, 2.0) + vec3(1.0, 1.0, -1.0);
	return normalize(t * dot(t, u) - u * t.z) * 0.5 + 0.5;
}

vec3 dye(vec3 tex, vec3 target, float mean) {
	float lum = dot(tex, vec3(0.2126, 0.7152, 0.0722));
	// Folds and weave as brightness around the new colour, held in a sane
	// range so a seam or a highlight doesn't burn out.
	// 0.8: the creator's cloth texture averages that, so a colour looks the
	// same on both kinds of golfer.
	// 1.3: the folds a little deeper than the source's, as a light colour
	// in the sun otherwise reads flat next to the photographed original.
	// (1.8 made up for the normal maps lighting the creases from the wrong
	// side, and with them right it smeared the scan's baked shade into dark
	// grime on khaki trousers and white shoes.)
	// Light cloth (khaki, stone, white) shows every baked stain and shade
	// of the scan as dirt: pressed tour trousers read clean, their folds
	// coming from the normal map and the light. So the lighter the new
	// colour, the more the scan's brightness is flattened towards even
	// (one-hole 2K25 pass: the khaki trousers looked grimy up close).
	float light = smoothstep(0.12, 0.55, dot(target, vec3(0.2126, 0.7152, 0.0722)));
	float k = mix(1.3, 0.5, light);
	return target * 0.7 * clamp(pow(lum / max(mean, 0.01), k), mix(0.15, 0.62, light), mix(1.8, 1.25, light));
}

// Skin, 1, where the regions map has none of the shirt, trousers or shoes.
float skin_of(vec3 r) {
	return 1.0 - clamp(max(r.r, max(r.g, r.b)) * 2.0, 0.0, 1.0);
}

void vertex() {
	float skin = flex_on > 0.0 ? skin_of(textureLod(regions, UV, 3.0).rgb * recolour) : 0.0;
	flex_v = vec4(UV2.x, UV2.y * skin, COLOR.b * skin, 0.0);
	flex_cs = COLOR.rg * 2.0 - 1.0;
	VERTEX += NORMAL * flex_swell(flex_v, flex_cs);
	occ_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	occ_normal = mat3(MODEL_MATRIX) * NORMAL;
}

varying float rim_amount;

void fragment() {
	vec3 tex = texture(texture_albedo, UV).rgb;
	vec3 m = texture(regions, UV).rgb * recolour;
	vec4 flex = flex_fragment(flex_v * vec4(1.0, skin_of(m), skin_of(m), 1.0), flex_cs, NORMAL, VIEW_MATRIX);
	NORMAL = flex.xyz;
	people_geo = NORMAL;
	vec3 c = tex;
	c = mix(c, dye(tex, top.rgb, region_means.x), m.r);
	c = mix(c, dye(tex, bottom.rgb, region_means.y), m.g);
	c = mix(c, dye(tex, shoes.rgb, region_means.z), m.b);
	// No brighter than real white cloth (GolferSurface.WHITEST): the deep
	// folds' highlights on a light colour otherwise reach pure white.
	c *= min(1.0, 0.8 / max(max(c.r, c.g), max(c.b, 1e-3)));
	float occ = body_occlusion(occ_pos, occ_normal);
	AO = occ * people_fill(occ_normal);
	ALBEDO = c * mix(1.0, occ, contact_share) * flex.w * people_light.x;
	if (flex_debug > 0.0) {
		ALBEDO = flex_debug_colour(flex_v, flex_cs);
	}
	vec3 nm = use_normal ? texture(texture_normal, UV).rgb : vec3(0.5, 0.5, 1.0);
	if (use_normal && normal_green_down) {
		nm.g = 1.0 - nm.g;
	}
	if (use_fabric) {
		float worn = max(m.r, max(m.g, m.b));
		if (worn > 0.01) {
			vec3 d = vec3(0.0);
			d += (texture(fabric_shirt, UV * fabric_tiles.x).rgb * 2.0 - 1.0) * m.r;
			d += (texture(fabric_trousers, UV * fabric_tiles.y).rgb * 2.0 - 1.0) * m.g;
			d += (texture(fabric_shoes, UV * fabric_tiles.z).rgb * 2.0 - 1.0) * m.b;
			d.xy *= fabric_strength / worn;
			d.z = max(d.z / worn, 0.2);
			vec3 dn = normalize(d);
			// The weave's hollows a touch darker too, as real cloth's
			// shadowed fibres are.
			ALBEDO *= mix(1.0, 0.82 + 0.18 * dn.z * dn.z, worn);
			nm = blend_normals(nm, mix(vec3(0.5, 0.5, 1.0), dn * 0.5 + 0.5, worn));
		}
	}
	if (use_normal || use_fabric) {
		NORMAL_MAP = nm;
	}
	EMISSION = people_ground_bounce(ALBEDO, occ_normal, occ) + people_sky_fill(ALBEDO, occ);
	ROUGHNESS = roughness;
	SPECULAR = 0.3;
	// The fibres' rim light shows on dark cloth, but on light cloth only
	// adds a glowing halo round the outline (GolferSurface.cloth_rim).
	rim_amount = rim * (1.0 - 0.75 * clamp(dot(c, vec3(0.2126, 0.7152, 0.0722)) / 0.8, 0.0, 1.0));
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float shade = people_shadow(ATTENUATION, dot(normalize(people_geo), LIGHT)) * people_sky.a;
	float d = clamp((ndl + wrap) / (1.0 + wrap), 0.0, 1.0);
	DIFFUSE_LIGHT += d * shade * LIGHT_COLOR / PI;
	// A faint cloth sheen (GGX, Schlick Fresnel at SPECULAR 0.3).
	float nl = max(ndl, 0.0);
	float nv = max(dot(NORMAL, VIEW), 1e-3);
	vec3 h = normalize(VIEW + LIGHT);
	float nh = max(dot(NORMAL, h), 0.0);
	float a = ROUGHNESS * ROUGHNESS;
	float a2 = a * a;
	float den = nh * nh * (a2 - 1.0) + 1.0;
	float dist = a2 / (PI * den * den);
	float k = a * 0.5;
	float vis = 0.25 / ((nl * (1.0 - k) + k) * (nv * (1.0 - k) + k));
	float f0 = 0.024;
	float fres = f0 + (1.0 - f0) * pow(1.0 - max(dot(LIGHT, h), 0.0), 5.0);
	SPECULAR_LIGHT += nl * dist * vis * fres * shade * LIGHT_COLOR;
	// The fibres' rim, as Godot's RIM with RIM_TINT 0.7.
	float r = pow(1.0 - nv, 4.0) * rim_amount * clamp(ndl + 0.3, 0.0, 1.0);
	DIFFUSE_LIGHT += r * mix(vec3(1.0), ALBEDO, 0.7) / max(ALBEDO, vec3(0.05)) * shade * LIGHT_COLOR / PI;
}
