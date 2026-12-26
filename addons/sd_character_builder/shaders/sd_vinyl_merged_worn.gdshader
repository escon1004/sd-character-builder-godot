shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled, shadows_disabled;
stencil_mode write, 0;      // lids and hair in front of an eye hide the iris, see sd_toon_iris
#define WORN
#include "sd_vinyl.gdshaderinc"
#include "sd_worn.gdshaderinc"

// sd_vinyl_merged with worn-out clothes, see sd_worn.

void vertex() {
	vec3 c = linear_of(COLOR.rgb, !OUTPUT_IS_SRGB);      // the Compatibility renderer takes colours as they are
	SETTLE(vec4(c, 1.0 - COLOR.a), floor(UV.x + 0.5), UV.y)
	rest = CUSTOM0;
}

void fragment() {
	float edge = torn_edge(rest);
	if (edge < 0.0) {
		discard;
	}
	rag = worn_color(rest, tint.rgb, edge);
	made = vec2(shade_at(box, kind), (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	ALBEDO = vec3(1.0 - tint.a);
	EMISSION = output_of(rag, OUTPUT_IS_SRGB) * tint.a;
}
