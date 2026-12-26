shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled, shadows_disabled;
stencil_mode write, 0;      // lids and hair in front of an eye hide the iris, see sd_toon_iris
#include "sd_vinyl.gdshaderinc"

void vertex() {
	SETTLE(vec4(base_color.rgb, unlit), made_of, baked > 0.5 ? UV.y : 0.0)
}

void fragment() {
	vec3 map = mix(vec3(1.0), texture(base_map, UV).rgb, map_strength);
	made = vec2(shade_at(box, kind), (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	ALBEDO = map * (1.0 - tint.a);
	EMISSION = output_of(tint.rgb, OUTPUT_IS_SRGB) * map * tint.a;
}
