shader_type spatial;
render_mode unshaded;

uniform float flash : hint_range(0.0, 1.0);

void fragment() {
	vec3 n = normalize(NORMAL);
	float key = smoothstep(-0.55, 0.96, dot(n, normalize(vec3(-0.48, 0.77, 0.64))));
	float rim = max(0., dot(n, normalize(vec3(0.63, 0.78, -0.22))));
	vec3 lit = COLOR.rgb * (vec3(0.52, 0.48, 0.61) + key * vec3(0.71, 0.66, 0.62)
		+ rim * rim * vec3(0.59, 0.49, 0.47));
	lit = mix(lit, vec3(1.0, 0.91, 0.67), flash);
	ALBEDO = OUTPUT_IS_SRGB ? mix(lit * 12.92, 1.055 * pow(lit, vec3(1. / 2.4)) - 0.055,
		step(vec3(0.0031308), lit)) : lit;
}
