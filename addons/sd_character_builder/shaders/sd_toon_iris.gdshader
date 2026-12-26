shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled, shadows_disabled, depth_draw_never;
stencil_mode read, compare_equal, 1;
#include "sd_toon.gdshaderinc"

// The iris is a whole disc that shows only on the white of the eye, so it can move behind the lids.
// Godot allows this check only for materials that leave the depth alone; those are drawn after all solid ones.

void vertex() {
	// A little nearer to the camera at the same place of the picture, so the white never cuts into an iris that has moved.
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (PROJECTION_MATRIX[3][3] == 0.0) {
		v.xyz -= normalize(v.xyz) * 0.006;
	} else {
		v.z += 0.006;
	}
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec3 c = texture(base_map, UV).rgb * base_color.rgb;
	ALBEDO = c * (1.0 - unlit);
	EMISSION = c * unlit;
}
