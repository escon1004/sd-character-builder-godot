shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled, shadows_disabled;
stencil_mode write, 0;      // lids and hair in front of an eye hide the iris, see sd_toon_iris
#include "sd_toon.gdshaderinc"

void fragment() {
	vec3 tex = mix(vec3(1.0), texture(base_map, UV).rgb, map_strength);
	vec3 c = tex * base_color.rgb;
	ALBEDO = c * (1.0 - unlit);
	EMISSION = c * unlit;
}
