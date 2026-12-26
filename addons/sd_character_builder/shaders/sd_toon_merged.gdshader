shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled, shadows_disabled;
stencil_mode write, 0;      // lids and hair in front of an eye hide the iris, see sd_toon_iris
#include "sd_toon.gdshaderinc"

// The toon look for merged characters. The points carry the colour as sRGB, and in alpha how much of the shade shows: 0 = always bright.
varying vec4 tone;

void vertex() {
	tone = COLOR;
	if (!OUTPUT_IS_SRGB) {      // the Compatibility renderer takes colours as they are, the others want them linear
		tone.rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb));
	}
}

void fragment() {
	ALBEDO = tone.rgb * tone.a;
	EMISSION = tone.rgb * (1.0 - tone.a);
}
