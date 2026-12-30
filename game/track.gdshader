shader_type spatial;
render_mode unshaded;
uniform int section = 0;
uniform vec3 shadow_center;
uniform float impact = 1.0;
varying vec3 world;
varying vec3 normal;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	normal = MODEL_NORMAL_MATRIX * NORMAL;
}

float band(float x, float at, float width) {
	float aa = max(0.001, fwidth(x) * 0.55);
	return 1. - smoothstep(width - aa, width + aa, abs(x - at));
}

void fragment() {
	vec3 ink = vec3(.235, .179, .344);
	vec3 grape = vec3(.43, .343, .62);
	vec3 chalk = vec3(1., .974, .895);
	vec3 coral = vec3(1., .39, .255);
	vec3 mint = vec3(.36, .87, .744);
	vec3 color;
	float x = abs(world.x);
	float z = world.z;
	float h = world.y;
	float across = abs(normal.x) > .5 ? z : world.x;
	if (section == 3) {
		// Open a small sightline only through wall fragments in front of Pip.
		vec3 center = shadow_center + vec3(0.,.7,0.);
		vec3 axis = normalize(CAMERA_POSITION_WORLD - center);
		float depth = dot(world - center, axis);
		float radius = length(world - center - axis * depth);
		float border = mod(FRAGCOORD.x + FRAGCOORD.y,2.) * .07;
		float behind = center.x < 1.7 ? CAMERA_POSITION_WORLD.x - 1.7 : 2. - CAMERA_POSITION_WORLD.x;
		float cut = smoothstep(0., .86, behind);
		if (depth > .05 && radius < (.88 + border) * cut) { discard; }
		color = mix(ink, grape, .3 + .7 * h / 2.);
		float diag = step(.5, fract((across - h * .68) * 1.9));
		color = mix(color, mix(mint, ink, diag), band(h, 1.46, .10));
		color = mix(color, mint, band(h, .12, .04));
		if (h > 1.63) { color = mint; }
		if (normal.y > .5) { color = vec3(.74,.985,.87); }
	} else if (normal.y < .5) {
		color = mix(ink, grape, clamp(h + 1., 0., 1.));
		color = mix(color, ink, band(fract(across * .5), .5, .008)*.5);
		color = mix(color, vec3(.65,.59,.83), band(h, -.125,.035));
		color = mix(color, section == 1 ? coral : mint, band(h, 0., .075));
	} else if (section == 0) {
		float alternate = mod(floor(world.x) + floor(z), 2.);
		color = mix(vec3(.565,.55,.75),vec3(.605,.588,.785),alternate);
		float rim = max(x - 2., min(abs(z + 8.8) - .8, 0.));
		color *= .78 + .22 * smoothstep(0.,1.05, rim);
	} else {
		float lip = section == 1 ? z + 8. : -z - 9.6;
		vec3 accent = section == 1 ? coral : mint;
		color = section == 1 ? vec3(.868,.829,.937) : vec3(.81,.886,.924);
		color -= .04 * smoothstep(1.53,1.57,x);
		float line = band(z, round(z), .009);
		color = mix(color, grape, .24 * line);
		color = mix(color, grape, .38 * band(x, .81, .095) * band(z, round(z*2.)*.5,.024));
		color = mix(color, chalk, band(x, 1.55,.035));
		color = mix(color, grape, band(x, 1.89,.044));
		color = mix(color, grape, .48 * band(x, 1.72,.07) * band(z,round(z),.185));
		if (lip < 1.38 && x < 1.48) {
			float arrow = lip - abs(mod(world.x+.375,.75)-.375)*.52;
			color = mix(color, accent, max(band(arrow,.55,.083),band(arrow,.9,.065)));
		}
		color = mix(color, chalk, band(lip,.24,.056));
		color = mix(color, accent, band(lip,0.,.20));
		if (abs(z + 14.) < .5 || abs(z - 1.5) < .25) {
			float check = mod(floor(world.x * 4.)+floor(z * 4.), 2.);
			color = mix(color, mix(chalk, grape, check), step(x,1.52));
		}
	}
	if (normal.y > .5) {
		float d = max(0.,shadow_center.y - world.y);
		float r = length((world.xz - shadow_center.xz) * vec2(2.6, 3.65)) / (1. + d * .12);
		// Keep the landing spot legible from the top of a flight.
		float shadow = (1. - smoothstep(.45,1.,r)) / (1. + min(d, 1.) * 1.75);
		color = mix(color, ink, .46 * shadow * step(world.y-.01, shadow_center.y));
		// The ring ends before the shoes plant and movement resumes.
		if (impact < 1. && abs(shadow_center.y - world.y) < .01) {
			float t = 1. - impact;
			float radius = 1.14 - .79 * t * t;
			float dist = length(world.xz - shadow_center.xz);
			color = mix(color, coral, band(dist, radius, .13 * t) * t);
			color = mix(color, chalk, band(dist, radius + .04 * t, .075 * t) * sqrt(t));
		}
	}
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
}
