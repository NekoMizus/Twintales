shader_type spatial;
render_mode unshaded, cull_disabled;

void vertex() {
	float size = 1.0 - INSTANCE_CUSTOM.y;
	vec2 axis = vec2(cos(INSTANCE_CUSTOM.x), sin(INSTANCE_CUSTOM.x)) * size;
	MODELVIEW_MATRIX[0] = vec4(axis, 0., 0.);
	MODELVIEW_MATRIX[1] = vec4(-axis.y, axis.x, 0., 0.);
}

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float edge = p.x + p.y + 3.0 * p.x * p.y;
	if (edge > 1.0) discard;
	ALBEDO = mix(vec3(1., 1., .8), vec3(1., .65, .02), smoothstep(.35, .7, edge));
}
