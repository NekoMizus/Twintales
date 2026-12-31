shader_type spatial;

#include "res://landing.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear, repeat_disable;
varying vec3 room;

void vertex() {
	room = VERTEX + vec3(0., 2.5, 0.);
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

void fragment() {
	// Use the same painted timber as the recess in the temporary room.
	bool floorboard = room.y < .001;
	vec2 p = abs(room.x) > 4.999 ? room.zy : room.xy;
	if (floorboard) { p = room.xz; }
	vec2 uv = vec2(p.x * 1.65, p.y * .32);
	vec3 wood = texture(atlas, (vec2(67.5, 131.5) + 57. * fract(uv)) / 256.).rgb;
	wood *= .79 + .21 * smoothstep(.0, .05, abs(fract(uv.x + .5) - .5));
	vec3 color = wood;
	if (floorboard) {
		float beam = 1. - smoothstep(1., 1.22, abs(room.x) / (1. + .08 * (room.z + 5.5)));
		color *= 1.15 + .7 * beam * (1. - smoothstep(-5., 0., room.z));
		color += vec3(.36, .23, .1) * beam * (1. - smoothstep(-5.5, .6, room.z));
		color = landing_cues(color);
	} else if (room.y > .32 && room.y < 4.2 && abs(fract(p.x * .25 + .5) - .5) < .46) {
		color = mix(wood, vec3(.98, .67, .39), .65);
	}
	if (!floorboard && room.z < -5.499) {
		float arch = length(vec2(room.x, max(room.y - 1.33, 0.)));
		if (arch < 1.21) { color = wood * .63; }
		if (arch < 1.11) { color = wood * .22 + vec3(.13, .57, .4); }
		if (arch < .9) {
			color = mix(vec3(.7, .93, .39), vec3(.99, .97, .77), smoothstep(.05, .5, room.y));
			color = mix(color, vec3(.44, .8, 1.), smoothstep(.5, 2.1, room.y));
			EMISSION = color * .85;
		}
	}
	ALBEDO = color * .85;
}
