shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled, shadows_disabled;
stencil_mode write, 0;      // lids and hair in front of an eye hide the iris, see sd_toon_iris
#include "sd_toon.gdshaderinc"
#include "sd_worn.gdshaderinc"

// sd_toon_merged with worn-out clothes, see sd_worn.
varying vec4 tone;

// Wear is worked out in linear colours, the Compatibility renderer has them as sRGB.
vec3 wear(vec3 c, float edge, bool srgb) {
	if (!srgb) {
		return worn_color(rest, c, edge);
	}
	c = worn_color(rest, mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)), edge);
	return mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0001)), vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}

void vertex() {
	rest = CUSTOM0;
	tone = COLOR;
	if (!OUTPUT_IS_SRGB) {
		tone.rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb));
	}
}

void fragment() {
	float edge = torn_edge(rest);
	if (edge < 0.0) {
		discard;
	}
	vec3 c = wear(tone.rgb, edge, OUTPUT_IS_SRGB);
	ALBEDO = c * tone.a;
	EMISSION = c * (1.0 - tone.a);
}
