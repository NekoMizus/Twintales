shader_type spatial;
render_mode unshaded, depth_draw_never;

float shade(vec2 p, vec2 center, vec2 radius) {
	return 1. - smoothstep(.68, 1., length((p - center) / radius));
}

void fragment() {
	// Low, soft contact shadows on the unlit meadow.
	vec2 p = (UV - .5) * vec2(10., 9.);
	float base = shade(p, vec2(0., -.58), vec2(4.65, 3.55));
	float tails = shade(vec2(abs(p.x), p.y), vec2(2.58, 1.02), vec2(2.28, 1.96));
	float stones = shade(p, vec2(.05, 2.4), vec2(1.22, 2.03));
	float post = shade(p, vec2(1.42, 3.58), vec2(.62, .66));
	ALBEDO = vec3(.16, .08, .21);
	ALPHA = max(.37 * max(base, tails), .29 * max(stones, post));
}
