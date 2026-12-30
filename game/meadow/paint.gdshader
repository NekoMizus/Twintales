shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://landing.gdshaderinc"

uniform bool grass = false;
uniform sampler2D tile : source_color, filter_linear_mipmap, repeat_enable;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

void fragment() {
	// Blender exports linear paint. Match the sRGB palette used by the course effects.
	vec3 color = 1.055 * pow(COLOR.rgb, vec3(1.0 / 2.4)) - 0.055;
	if (grass) {
		vec3 texel = texture(tile, UV).rgb;
		color *= OUTPUT_IS_SRGB ? texel : pow(texel, vec3(1.0 / 2.2));
		color = landing_cues(color);
	}
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
}
