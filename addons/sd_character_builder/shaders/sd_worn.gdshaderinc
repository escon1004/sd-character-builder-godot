// Worn-out clothes: ragged hems, tears and dirt, worked out from where the cloth lies on the body.
// CUSTOM0 of the mesh, written by SDBodyShape.mark_cloth: xyz = place in the modelled pose (arms straight out, x to the right of the character),
// w = how far the nearest hem is. w above 5: only dirt (shoes); above 50: not cloth.
uniform float worn : hint_range(0.0, 1.0) = 0.0;
varying vec4 rest;

float worn_hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1) * 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float worn_noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(worn_hash(i), worn_hash(i + vec3(1, 0, 0)), f.x), mix(worn_hash(i + vec3(0, 1, 0)), worn_hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(worn_hash(i + vec3(0, 0, 1)), worn_hash(i + vec3(1, 0, 1)), f.x), mix(worn_hash(i + vec3(0, 1, 1)), worn_hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float worn_teeth(float x) {
	return 1.0 - abs(fract(x) * 2.0 - 1.0);
}

// The same list is in SDBodyShape, which leaves the skin behind these places. Chest and hips stay whole.
// Middle, half size (metres); side: 0 front, 1 back, 2 top of the arms; from which wear on; slant; 1 = threads hang across.
const int TEARS = 13;
const vec4 TEAR_AT[13] = {
	vec4(0.058, 0.235, 0.034, 0.022), vec4(-0.064, 0.318, 0.028, 0.013), vec4(-0.056, 0.165, 0.030, 0.016), vec4(0.066, 0.130, 0.020, 0.010),
	vec4(0.062, 0.500, 0.034, 0.016), vec4(-0.105, 0.030, 0.030, 0.018), vec4(0.185, 0.030, 0.032, 0.015), vec4(-0.215, 0.030, 0.026, 0.013),
	vec4(-0.045, 0.565, 0.036, 0.014), vec4(0.060, 0.285, 0.030, 0.014), vec4(-0.060, 0.200, 0.028, 0.015), vec4(0.040, 0.490, 0.026, 0.011),
	vec4(-0.160, 0.600, 0.026, 0.012) };
const vec4 TEAR_HOW[13] = {
	vec4(0.0, 0.10, 0.12, 1.0), vec4(0.0, 0.35, -0.35, 1.0), vec4(0.0, 0.25, 0.30, 0.0), vec4(0.0, 0.60, -0.20, 0.0),
	vec4(0.0, 0.30, 0.55, 0.0), vec4(2.0, 0.15, 0.30, 0.0), vec4(2.0, 0.40, -0.40, 0.0), vec4(2.0, 0.55, 0.35, 0.0),
	vec4(1.0, 0.20, -0.45, 0.0), vec4(1.0, 0.30, 0.25, 1.0), vec4(1.0, 0.45, -0.30, 0.0), vec4(1.0, 0.60, 0.40, 0.0),
	vec4(1.0, 0.50, 0.30, 0.0) };

// Metres to the nearest torn edge; below 0 there is no cloth.
float torn_edge(vec4 at_rest) {
	float edge = 1.0;
	if (at_rest.w > 5.0 || worn <= 0.0) {
		return edge;
	}
	vec3 p = at_rest.xyz;
	// Hems: strips of uneven length around arm, leg or waist.
	bool arm = abs(p.x) > 0.105 && p.y > 0.52;
	float side = arm ? 1.0 : 0.0;
	float round_ = arm ? atan(p.y - 0.605, p.z - 0.03) : atan(p.z - 0.035, abs(p.x) - 0.045);
	round_ = round_ * (arm ? 1.6 : 2.4) + (p.x > 0.0 ? 0.0 : 3.7);
	float own = worn_hash(vec3(floor(round_), side, 3.0));
	float small = worn_hash(vec3(floor(round_ * 3.0), 5.0, side));
	edge = at_rest.w - (arm ? 0.030 : 0.044) * worn * (0.12 + 0.75 * own * worn_teeth(round_) + 0.35 * small * worn_teeth(round_ * 3.0));
	for (int i = 0; i < TEARS; i++) {
		vec4 at = TEAR_AT[i];
		vec4 how = TEAR_HOW[i];
		float grown = clamp((worn - how.y) / 0.45, 0.0, 1.0);
		bool here = how.x < 0.5 ? p.z > 0.045 && !arm : how.x < 1.5 ? p.z < 0.045 : p.y > 0.602 && abs(p.x) > 0.06;
		if (grown <= 0.0 || !here) {
			continue;
		}
		vec2 q = (how.x > 1.5 ? p.xz : p.xy) - at.xy;
		q.y -= q.x * how.z;
		vec2 size = at.zw * (0.45 + 0.55 * grown);
		float across = abs(q.x / size.x);
		float n = float(i);
		float ragged = (worn_teeth(q.x * 95.0 + n * 0.37) - 0.5) * 0.34 + (worn_teeth(q.x * 41.0 + n * 0.71) - 0.5) * 0.30;
		float open = 1.0 - across - abs(q.y / size.y + ragged * (1.0 - across));      // above 0 = torn
		if (how.w > 0.5 && open > 0.0) {
			// A few threads still hold.
			float thread = q.y / 0.0065 + sin(q.x * 70.0 + n) * 0.22;
			if (worn_hash(vec3(floor(thread), n, 1.0)) > 0.45 && abs(fract(thread) - 0.5) < 0.13) {
				edge = min(edge, 0.0005);
				continue;
			}
		}
		edge = min(edge, -open * size.y);
	}
	return edge;
}

// What is left of a colour (linear): faded, with flat patches of dirt and a frayed border.
vec3 worn_color(vec4 at_rest, vec3 col, float edge) {
	if (at_rest.w > 50.0 || worn <= 0.0) {
		return col;
	}
	vec3 p = at_rest.xyz;
	float low = clamp(1.0 - p.y / 0.45, 0.0, 1.0);
	float dirt = worn_noise(p * 21.0) * 0.65 + worn_noise(p * 57.0 + 7.0) * 0.35 + low * 0.13;
	float patches = smoothstep(0.60, 0.615, dirt) * 0.5 + smoothstep(0.70, 0.715, dirt) * 0.5;
	vec3 faded = mix(col, dot(col, vec3(0.3, 0.59, 0.11)) * vec3(1.0, 0.97, 0.88), 0.28 * worn) * (1.0 - 0.10 * worn);
	faded *= mix(vec3(1.0), vec3(0.62, 0.58, 0.48), patches * clamp(worn * 1.2, 0.0, 1.0));
	return edge < 0.0022 ? mix(faded, faded * 0.35 + vec3(0.42, 0.40, 0.35), 0.6) : faded;
}
