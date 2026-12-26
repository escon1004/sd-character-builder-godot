// The second look: a soft vinyl figure. Takes the same colours as the toon look, no pictures, one pass.
// What a surface is made of (made_of: 0 cloth, 1 skin, 2 hair, 3 glossy, 4 white of the eye, 5 iris) picks its shade colour,
// softness, sheen and rim; all of that is settled per point, not per pixel.
uniform vec4 base_color : source_color = vec4(1.0);
uniform sampler2D base_map : source_color, hint_default_white, filter_linear_mipmap, repeat_disable;
uniform float map_strength : hint_range(0.0, 1.0) = 1.0;
uniform float unlit : hint_range(0.0, 1.0) = 0.0;
uniform float made_of = 0.0;
// Merged characters: UV x = made of, y = how much of the light hair and chin take away.
uniform float baked = 0.0;
// Others look it up in a small volume around the head, made by SDVinylLook.
uniform float contact = 0.0;
uniform sampler3D contact_map : filter_linear, repeat_disable;
uniform mat4 head_box;      // from the skeleton into the volume, 0 to 1

varying vec4 tint;          // own colour, a = 1 where no light shows
varying vec4 deep;          // colour in the shade, a = how far the light wraps around
varying vec4 shine;         // strength and tightness of the sheen, rim, glow through the edge of the shade
varying vec4 box;           // place in the volume, a = shade from the mesh
varying flat float kind;
varying vec2 made;          // for the light: how much shade lies here, how far the surface looks up
#ifdef WORN
varying vec3 rag;           // own colour with wear and dirt
#endif

// The look is worked out in linear colours. The Compatibility renderer takes light that way, but ALBEDO and EMISSION as sRGB.
vec3 linear_of(vec3 c, bool srgb) {
	return srgb ? mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)) : c;
}

vec3 output_of(vec3 c, bool srgb) {
	return srgb ? mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0001)), vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c)) : c;
}

vec4 deep_of(float what, vec3 base) {
	// Purer than the colour itself: yellow goes to orange, pink to red, grey stays grey.
	vec3 pure = base / max(max(base.r, base.g), max(base.b, 0.004));
	if (what < 0.5) { return vec4(base * mix(vec3(1.0), pure, 0.6) * vec3(0.60, 0.52, 0.52), 0.55); }
	if (what < 1.5) { return vec4(base * vec3(0.78, 0.36, 0.29), 0.60); }
	if (what < 2.5) { return vec4(base * pure * vec3(0.60, 0.38, 0.36), 0.25); }
	if (what < 3.5) { return vec4(base * mix(vec3(1.0), pure, 0.3) * 0.36, 0.30); }
	return vec4(base * vec3(0.62, 0.50, 0.56), 0.80);
}

vec4 shine_of(float what) {
	return what < 0.5 ? vec4(0.03, 5.0, 0.10, 0.0) : what < 1.5 ? vec4(0.10, 6.0, 0.16, 0.08) : what < 2.5 ? vec4(0.20, 11.0, 0.14, 0.03) : what < 3.5 ? vec4(0.55, 50.0, 0.22, 0.0) : vec4(0.0, 1.0, 0.0, 0.0);
}

float lift_of(float what) {
	return what > 3.5 ? 0.006 : what > 1.5 && what < 2.5 ? 0.012 : 0.013;
}

float shade_at(vec4 where, float what) {
	if (contact < 0.5) {
		return where.w;
	}
	vec4 near = textureLod(contact_map, where.xyz, 0.0);
	return what > 3.5 ? max(near.r, near.a) : what > 1.5 && what < 2.5 ? near.b : max(near.r, near.g);
}

// For vertex(): Godot lets only that function itself fill these.
#define SETTLE(tone, what, shade) \
	kind = what; \
	tint = tone; \
	tint.rgb = linear_of(tint.rgb, OUTPUT_IS_SRGB); \
	if (kind > 3.5) { tint.a = 0.0; } \
	deep = deep_of(kind, tint.rgb); \
	shine = shine_of(kind); \
	box = vec4((head_box * vec4(VERTEX + NORMAL * lift_of(kind), 1.0)).xyz, shade);

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 own = tint.rgb;
		vec3 dark = deep.rgb;
#ifdef WORN
		own = rag;
		dark *= rag / max(tint.rgb, vec3(0.02));
#endif
		float shade = made.x;
		float lit = clamp((dot(NORMAL, LIGHT) + deep.a) / (1.0 + deep.a), 0.0, 1.0);
		float hair = kind > 1.5 && kind < 2.5 ? 1.0 : 0.0;
		float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		lit *= 1.0 - 0.55 * hair * (1.0 - face) * (1.0 - face);      // locks turn deeper towards their edges
		// Hair: the shade near the head only deepens what is dark already, further off that gets lighter; the lit side stays clean.
		dark = mix(dark, mix(mix(dark, own, 0.08), dark * 0.62, shade), hair);
		shade *= 1.0 - hair * lit;
		lit = lit * (2.0 - lit) * (1.0 - shade);
		vec3 col = mix(dark, own, lit);
		col.r += shine.w * lit * (1.0 - lit) * 4.0 * own.r;
		float open = 1.0 - shade;
		float edge = 1.0 - face;
		edge *= edge * edge;
		col += shine.x * pow(clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0001, 1.0), shine.y) * open * (0.3 + 0.7 * own);
		col += shine.z * edge * (made.y * 0.5 + 0.5) * open * (0.35 + 0.65 * own);
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, col);
	}
}
