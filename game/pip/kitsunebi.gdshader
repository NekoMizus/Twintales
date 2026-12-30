shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

instance uniform float age;

void vertex() {
	MODELVIEW_MATRIX = mat4(vec4(1.,0.,0.,0.), vec4(0.,1.,0.,0.),
			vec4(0.,0.,1.,0.), MODELVIEW_MATRIX[3]);
}

// A round ember with a hooked tongue. Taper the sides above its equator.
float flame(vec2 p, float t) {
	float h = max(0.0, p.y);
	p.x += h * (0.28 * sin(5.0*h - t) + 0.11 * sin(9.0*h + t));
	p.y -= h * (0.57 + 0.04 * sin(t));
	return length(p) + h * abs(p.x) * 0.74;
}

void fragment() {
	vec2 p = (vec2(UV.x, 1.0-UV.y) - vec2(0.5, 0.37)) * 2.0;
	float t = floor(age * 24.0) * TAU / 9.0;
	float plume = flame(p, t);
	vec2 curl = vec2(-p.x-0.32, p.y-0.13);
	curl.x += 0.18 * sin(curl.y*5.0 - t);
	float edge = min(plume, flame(curl, t+1.0) + 0.22);
	float glow = max(0.0, 1.0 - length(p));
	ALBEDO = vec3(0.28, 0.17, 1.0);
	ALPHA = glow * glow * 0.85;
	if (edge < 0.46) {
		ALPHA = 1.0;
		ALBEDO = mix(vec3(0.19,0.11,0.74), vec3(0.04,0.48,1.0), step(edge, 0.405));
		if (plume < 0.34) {
			ALBEDO = vec3(0.04,0.98,1.0);
		}
		if (flame(p + vec2(0.,0.06), t+0.45) < 0.22) {
			ALBEDO = vec3(1.0,1.0,0.85);
		}
	}
}
