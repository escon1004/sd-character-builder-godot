shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled, shadows_disabled;
#include "sd_toon.gdshaderinc"

void fragment() {
	vec3 c = texture(base_map, UV).rgb * base_color.rgb;
	ALBEDO = c * (1.0 - unlit);
	EMISSION = c * unlit;
}
