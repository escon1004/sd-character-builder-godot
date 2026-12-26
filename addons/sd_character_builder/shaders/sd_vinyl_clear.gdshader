shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled, shadows_disabled, blend_mix, depth_draw_never;
#include "sd_vinyl.gdshaderinc"

void vertex() {
	SETTLE(vec4(base_color.rgb, unlit), made_of, baked > 0.5 ? UV.y : 0.0)
}

void fragment() {
	vec4 map = texture(base_map, UV);
	made = vec2(shade_at(box, kind), (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	ALBEDO = map.rgb * (1.0 - tint.a);
	EMISSION = output_of(tint.rgb, OUTPUT_IS_SRGB) * map.rgb * tint.a;
	ALPHA = map.a * base_color.a;
}
