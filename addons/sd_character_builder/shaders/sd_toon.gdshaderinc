// Flat colour with one soft-edged step of shade from the directional light.
uniform vec4 base_color : source_color = vec4(1.0);
uniform sampler2D base_map : source_color, hint_default_white, filter_linear_mipmap, repeat_disable;      // blush lies on a larger piece of the face than its picture
// Godot takes defaults as linear values: this is (0.80, 0.74, 0.84) in the colour picker.
uniform vec4 shade_tint : source_color = vec4(0.6038, 0.5071, 0.6739, 1.0);
uniform float shade_step : hint_range(-1.0, 1.0) = -0.05;
uniform float shade_soft : hint_range(0.001, 0.5) = 0.06;
uniform float unlit : hint_range(0.0, 1.0) = 0.0;
uniform float map_strength : hint_range(0.0, 1.0) = 1.0;

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = smoothstep(shade_step - shade_soft, shade_step + shade_soft, dot(NORMAL, LIGHT));
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, mix(shade_tint.rgb, vec3(1.0), lit));
	}
}
