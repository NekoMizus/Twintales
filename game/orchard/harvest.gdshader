shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://landing.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform bool foliage = false;
uniform bool wheat = false;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

void fragment() {
	// The hedge is solid for Pip, but the camera can swing outside it.
	// Cut back the foreground to the focus plane, keeping the full view open.
	if (foliage) {
		vec3 focus = shadow_center + vec3(0., .75, 0.);
		vec3 eye = CAMERA_POSITION_WORLD - focus;
		if (length(eye) < 18. && dot(world - focus, eye) > 0. && distance(world, focus) < length(eye) + 2.) {
			discard;
		}
	}
	vec3 paint = COLOR.rgb;
	vec3 grain = texture(atlas, UV).rgb;
	vec3 color = 1.055 * pow(paint, vec3(1. / 2.4)) - .055;
	color *= OUTPUT_IS_SRGB ? grain : pow(grain, vec3(1. / 2.2));
	if (!wheat && (INV_VIEW_MATRIX * vec4(NORMAL, 0.)).y > .5) {
		color = landing_cues(color);
	}
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
}
