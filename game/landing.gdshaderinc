uniform vec3 shadow_center;
uniform float impact = 1.0;
varying vec3 world;

float band(float x, float at, float width) {
	float aa = max(0.001, fwidth(x) * 0.55);
	return 1. - smoothstep(width - aa, width + aa, abs(x - at));
}

vec3 landing_cues(vec3 color) {
	vec3 ink = vec3(.235, .179, .344);
	vec3 chalk = vec3(1., .974, .895);
	vec3 coral = vec3(1., .39, .255);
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
	return color;
}
