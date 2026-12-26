shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled, shadows_disabled, depth_draw_never;
stencil_mode read, compare_equal, 1;
#include "sd_vinyl.gdshaderinc"

// The iris as a whole disc that shows only on the white of the eye, see sd_toon_iris.

void vertex() {
	SETTLE(vec4(base_color.rgb, unlit), made_of, 0.0)
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (PROJECTION_MATRIX[3][3] == 0.0) {
		v.xyz -= normalize(v.xyz) * 0.006;
	} else {
		v.z += 0.006;
	}
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	// The bands of the picture melt into each other, the white glint stays sharp.
	vec3 map = linear_of(texture(base_map, UV).rgb, OUTPUT_IS_SRGB);
	vec3 soft = linear_of(textureLod(base_map, UV, 6.0).rgb, OUTPUT_IS_SRGB);
	float up = 1.0 - UV.y;
	float glint = smoothstep(0.75, 0.95, min(map.r, map.g));
	vec3 e = mix(map, soft, 0.85) * mix(1.0, 0.62, smoothstep(0.25, 0.95, up));
	vec2 q = (vec2(UV.x, up) - vec2(0.66, 0.74)) * vec2(1.0, 1.25);      // window light on the wet surface
	e += 0.16 * (1.0 - smoothstep(0.10, 0.20, length(q))) * smoothstep(0.55, 0.85, up);
	made = vec2(0.0);
	ALBEDO = vec3(0.0);
	EMISSION = output_of(mix(e * (1.0 - 0.45 * shade_at(box, kind)), map, glint) * tint.rgb, OUTPUT_IS_SRGB);
}
