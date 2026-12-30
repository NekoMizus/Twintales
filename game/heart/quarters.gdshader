shader_type canvas_item;

instance uniform int hp = 4;

void fragment() {
	// The still is the top-left cell of the 4 × 4 turn. Fill the lower row first.
	vec2 cell = UV * 4.0;
	int quarter = (cell.y < 0.5 ? 2 : 0) + (cell.x < 0.5 ? 1 : 2);
	if (quarter > hp) {
		float shade = dot(COLOR.rgb, vec3(0.45, 0.40, 0.15));
		COLOR.rgb = shade * vec3(0.42, 0.43, 0.60);
	}
	// A one-pixel seam inside the silhouette keeps all four units visible at full HP.
	vec2 distance_to_seam = abs(cell - 0.5) / fwidth(cell);
	if (min(distance_to_seam.x, distance_to_seam.y) < 0.5) {
		COLOR.rgb *= 0.2;
	}
}
