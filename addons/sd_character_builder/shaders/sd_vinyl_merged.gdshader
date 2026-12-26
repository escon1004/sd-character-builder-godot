shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled, shadows_disabled;
stencil_mode write, 0;      // lids and hair in front of an eye hide the iris, see sd_toon_iris
#include "sd_vinyl.gdshaderinc"

// The soft look for merged characters. The points carry the colour as sRGB, in alpha how much of the shade shows, and in UV what they are made of.

void vertex() {
	vec3 c = linear_of(COLOR.rgb, !OUTPUT_IS_SRGB);      // the Compatibility renderer takes colours as they are
	SETTLE(vec4(c, 1.0 - COLOR.a), floor(UV.x + 0.5), UV.y)
}

void fragment() {
	made = vec2(shade_at(box, kind), (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	ALBEDO = vec3(1.0 - tint.a);
	EMISSION = output_of(tint.rgb, OUTPUT_IS_SRGB) * tint.a;
}
