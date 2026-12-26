shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled, shadows_disabled;
stencil_mode write, 1;
#include "sd_toon.gdshaderinc"

// The white of the eye. It marks where the iris may show.

void fragment() {
	vec3 c = texture(base_map, UV).rgb * base_color.rgb;
	ALBEDO = c * (1.0 - unlit);
	EMISSION = c * unlit;
}
