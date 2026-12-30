shader_type spatial;
render_mode unshaded, cull_disabled;

varying float age;

void vertex() {
	// Face the camera and roll each puff around its own center.
	age = INSTANCE_CUSTOM.y;
	float angle = INSTANCE_CUSTOM.x;
	vec2 axis = vec2(cos(angle), sin(angle));
	float swell = 0.38 + 0.62 * smoothstep(0.0, 0.31, age);
	float size = length(MODEL_MATRIX[0].xyz) * swell;
	MODELVIEW_MATRIX[0] = vec4(axis * size, 0., 0.);
	MODELVIEW_MATRIX[1] = vec4(vec2(-axis.y, axis.x) * size, 0., 0.);
}

void fragment() {
	// The three lobes separate as the cloud disperses.
	vec2 p = UV * 2.0 - 1.0;
	float split = smoothstep(0.30, 1.0, age);
	float d = length(p - vec2(-0.07, -0.14 - 0.35 * split)) - 0.51;
	d = min(d, length(p - vec2(0.40 + 0.28 * split, 0.13)) - 0.39);
	d = min(d, length(p - vec2(-0.41 - 0.26 * split, 0.23)) - 0.34);
	d += 0.33 * split;
	float shade = smoothstep(-0.27, 0.32, p.y + 0.16 * p.x + d * 0.7);
	vec3 color = mix(vec3(1.0, 0.99, 0.94), vec3(0.69, 0.57, 0.70), shade);
	color += 0.06 * smoothstep(-0.07, 0.0, d);
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
	ALPHA = (1.0 - smoothstep(-0.12, 0.10, d)) * (1.0 - smoothstep(0.34, 1.0, age));
}
