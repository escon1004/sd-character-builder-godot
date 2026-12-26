shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled, shadows_disabled, blend_mix, depth_draw_never;
#include "sd_toon.gdshaderinc"

void fragment() {
	vec4 c = texture(base_map, UV) * base_color;
	ALBEDO = c.rgb * (1.0 - unlit);
	EMISSION = c.rgb * unlit;
	ALPHA = c.a;
}
