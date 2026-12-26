shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled, shadows_disabled;
#include "sd_toon.gdshaderinc"

// The toon look for merged characters: the vertices carry the colour (rgb) and whether they are shaded (a = 0) or always bright (a = 1).
// Points without a picture have UV.x below -8.
varying vec4 tone;

void vertex() {
	tone = COLOR;
	if (!OUTPUT_IS_SRGB) {      // the Compatibility renderer takes colours as they are, the others want them linear
		tone.rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb));
	}
}

void fragment() {
	vec3 c = tone.rgb * mix(texture(base_map, UV).rgb, vec3(1.0), step(UV.x, -8.0));
	ALBEDO = c * (1.0 - tone.a);
	EMISSION = c * tone.a;
}
