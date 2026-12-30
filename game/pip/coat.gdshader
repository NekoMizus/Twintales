shader_type spatial;
render_mode unshaded;

uniform sampler2D coat : source_color, filter_linear, repeat_disable;
uniform sampler2D spots : filter_linear, repeat_disable;
// Negative for the original coat and for parts without markings.
instance uniform vec2 spot_offset = vec2(-1.0);
uniform sampler2D features : source_color, filter_linear, repeat_disable;
uniform bool head = false;
uniform vec4 lids_brows;
uniform float mouth;
uniform float lip_curl;
uniform vec4 gaze;

// The Compatibility renderer works in sRGB. Forward+ decodes source_color.
vec3 linear_rgb(vec3 c) {
	if (!OUTPUT_IS_SRGB) { return c; }
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

vec4 sprite(vec2 p, vec2 center, vec2 size, float slot, float top, float height) {
	vec2 extent = vec2(32.0, height);
	vec2 start = vec2(mod(slot, 4.0), floor(slot * 0.25)) * extent + vec2(0.0, top);
	vec2 q = (p - center) / size * vec2(1.0, -1.0) + 0.5;
	vec2 pixel = clamp(q * extent, vec2(0.5), extent - 0.5);
	vec4 ink = texture(features, (start + pixel) / vec2(128., 192.));
	return vec4(linear_rgb(ink.rgb), ink.a);
}

vec3 eye_over(vec3 base, vec2 p, float side, vec2 look, float lid, float arch) {
	float c = 0.5 + 0.105 * side;
	vec4 eye = sprite(p, vec2(c, 0.444), vec2(0.2125 * side, 0.286), lid, 0., 32.);
	vec2 center = vec2(c - 0.01125 * side, 0.434) + look * vec2(0.04125, 0.052);
	vec4 pupil = sprite(p, center, vec2(0.17875, 0.266), 3., 160., 32.);
	float mask = clamp(1.06 * eye.r - 0.045, 0., 1.);
	// Ink-only cells have no iris, even on partially covered edge texels.
	if (lid == 2. || lid == 3. || lid == 6. || lid == 7.) { mask = 0.; }
	eye.rgb = mix(eye.rgb, pupil.rgb, pupil.a * mask);
	vec4 brow = sprite(p, vec2(c, 0.584), vec2(0.13125 * side, 0.104), arch, 64., 16.);
	return mix(mix(base, eye.rgb, eye.a), brow.rgb, brow.a);
}

void fragment() {
	vec3 paint = linear_rgb(texture(coat, UV).rgb);
	if (spot_offset.x >= 0.0) {
		float coverage = texture(spots, UV + spot_offset / 256.0).r;
		// Carry the original painted highlights into the black fur.
		vec3 ink = vec3(0.003, 0.001, 0.004) + vec3(0.024, 0.016, 0.028) * paint.g;
		paint = mix(paint, ink, coverage);
	}
	paint *= COLOR.rgb;
	if (head) {
		vec2 p = vec2(UV2.x, 1. - UV2.y);
		paint = eye_over(paint, p, 1., gaze.xy, lids_brows.x, lids_brows.z);
		paint = eye_over(paint, p, -1., gaze.zw, lids_brows.y, lids_brows.w);
		vec2 lip = p;
		lip.y += lip_curl * (0.015 + (p.x - 0.5) * 0.18);
		vec2 size = vec2(0.19125, 0.17) + lip_curl * vec2(0.065, 0.095);
		vec4 lips = sprite(lip, vec2(0.5, 0.236), size, mouth, 96., 32.);
		paint = mix(paint, lips.rgb, lips.a);
	}
	// Broad portrait key and cool fill keep the painted planes legible in orbit.
	vec3 n = normalize(NORMAL);
	float key = smoothstep(-0.42, 0.98, dot(n, normalize(vec3(-0.48, 0.77, 0.64))));
	float rim = max(0., dot(n, normalize(vec3(0.63, 0.78, -0.22))));
	vec3 lit = paint * (vec3(0.46, 0.42, 0.53) + key * vec3(0.65, 0.63, 0.54)
		+ rim * rim * vec3(0.50, 0.40, 0.31));
	ALBEDO = OUTPUT_IS_SRGB ? mix(lit * 12.92, 1.055 * pow(lit, vec3(1. / 2.4)) - 0.055,
		step(vec3(0.0031308), lit)) : lit;
}
