shader_type spatial;
render_mode unshaded;

uniform sampler2D frames : source_color, filter_linear, repeat_disable;
uniform float frame_rate = 10.0;
uniform float gray_brightness = 1.0;
instance uniform bool grayed_out = false;

void vertex() {
	// Keep the card's center and size while aligning its axes to the screen.
	MODELVIEW_MATRIX = mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, 1.0, 0.0),
		MODELVIEW_MATRIX[3]
	);

	float frame = mod(floor(TIME * frame_rate), 16.0);
	UV = (UV + vec2(mod(frame, 4.0), floor(frame / 4.0))) / 4.0;
}

void fragment() {
	vec4 pixel = texture(frames, UV);
	ALBEDO = pixel.rgb;
	if (grayed_out) {
		ALBEDO = vec3(dot(pixel.rgb, vec3(0.45, 0.40, 0.15)) * gray_brightness);
	}
	ALPHA = pixel.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
