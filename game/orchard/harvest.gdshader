shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://landing.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform bool foliage = false;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

void fragment() {
	// Clear only the leaves between the camera and Pip during an orbit or flight.
	if (foliage) {
		vec3 focus = shadow_center + vec3(0., .75, 0.);
		vec3 eye = CAMERA_POSITION_WORLD - focus;
		float t = dot(world - focus, eye) / max(dot(eye, eye), .01);
		if (t > .03 && t < 1. && distance(world, focus + eye * t) < 1.2) {
			discard;
		}
	}
	vec3 paint = COLOR.rgb;
	vec3 grain = texture(atlas, UV).rgb;
	vec3 color = 1.055 * pow(paint, vec3(1. / 2.4)) - .055;
	color *= OUTPUT_IS_SRGB ? grain : pow(grain, vec3(1. / 2.2));
	if (!foliage && (INV_VIEW_MATRIX * vec4(NORMAL, 0.)).y > .5) {
		color = landing_cues(color);
	}
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
}
