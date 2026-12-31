shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://landing.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear, repeat_disable;
uniform bool steam = false;
uniform bool steps = false;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

void fragment() {
	// DenShade stores linear shading, with a separate polished / luminous mask.
	vec3 paint = COLOR.rgb;
	float glow = 0.0;
	if (!steam) {
		vec3 texel = texture(atlas, UV).rgb;
		if (OUTPUT_IS_SRGB) {
			texel = mix(texel / 12.92, pow((texel + .055) / 1.055, vec3(2.4)), step(vec3(.04045), texel));
		}
		paint *= texel * 2.2;
		glow = step(.8, COLOR.a);
	}
	vec3 n = normalize(NORMAL);
	float key = smoothstep(-.48, .98, dot(n, normalize(vec3(-.5, .78, .66))));
	float rim = max(0., dot(n, normalize(vec3(.63, .78, -.22))));
	vec3 lit = paint * (vec3(.48, .42, .55) + key * vec3(.64, .64, .55)
		+ rim * rim * vec3(.52, .41, .31) + 1.15 * glow);
	if (!steam && COLOR.a > .4) {
		lit += vec3(.55, .43, .34) * pow(max(0., dot(n, normalize(vec3(-.34, .5, .8)))), 18.);
	}
	ALBEDO = OUTPUT_IS_SRGB ? mix(lit * 12.92, 1.055 * pow(lit, vec3(1. / 2.4)) - .055,
		step(vec3(.0031308), lit)) : lit;
	if (steps) { ALBEDO = landing_cues(ALBEDO); }
}
