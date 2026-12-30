shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never;

uniform sampler2D frames : source_color, filter_linear, repeat_disable;
instance uniform float progress = 0.0;

void vertex() {
	// Turn face-on and lift the flash clear of Pip's feet.
	float size = 1.0 + 0.28 * sin(progress * PI);
	MODELVIEW_MATRIX = mat4(vec4(size, 0., 0., 0.), vec4(0., size, 0., 0.),
			vec4(0., 0., 1., 0.), MODELVIEW_MATRIX[3]);
	VERTEX.y += progress * 0.24;
}

void fragment() {
	vec4 heart = texture(frames, UV * 0.25);
	// Break into chunky flecks, with a brief gold glint on each one.
	vec2 cell = floor(UV * 12.0);
	float noise = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	float life = 0.12 + noise * 0.88 - progress;
	ALBEDO = mix(heart.rgb, vec3(1., 0.82, 0.33), 1.0 - smoothstep(0., 0.4, life));
	ALPHA = heart.a * step(0., life);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
