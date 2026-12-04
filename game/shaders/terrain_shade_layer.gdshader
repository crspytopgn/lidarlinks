// The baked hill shade (terrain_shade_bake) laid into GroundShade's map:
// multiplied into the white map like the trees' stamps, so the order they
// are drawn in doesn't matter.
shader_type spatial;
render_mode unshaded, blend_mul, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;

uniform sampler2D shade : source_color, filter_linear, repeat_disable;

void fragment() {
	ALBEDO = texture(shade, UV).rgb;
}
