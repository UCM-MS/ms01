shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(0.24, 0.91, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.9;

// Rovnaká trojuholníková sieť ako prvý vzor v laboratóriu.
float triangle_edges(vec2 point) {
	vec3 weights = vec3(1.0 - point.x - point.y, point);
	float edge = min(weights.x, min(weights.y, weights.z));
	if (edge < 0.0) {
		return 0.0;
	}
	float lines = 1.0 - smoothstep(0.005, 0.021, edge);
	for (int iteration = 0; iteration < 3; iteration++) {
		float largest = max(weights.x, max(weights.y, weights.z));
		if (largest < 0.5) {
			break;
		}
		vec3 corners = step(vec3(0.5), weights);
		weights = weights * 2.0 - corners;
		edge = min(weights.x, min(weights.y, weights.z));
		lines = max(lines, (1.0 - smoothstep(0.012, 0.040, edge)) * 0.76);
	}
	return lines;
}

void fragment() {
	vec2 p = UV - vec2(0.5);
	float radius = length(p);
	float rings = 1.0 - smoothstep(0.003, 0.009, abs(radius - 0.45));
	float marks = step(0.7, cos(atan(p.y, p.x) * 32.0));
	rings += (1.0 - smoothstep(0.003, 0.008, abs(radius - 0.41))) * marks * 0.65;
	vec2 triangle = vec2(p.x / 0.68 + p.y / 1.2 + 0.333, 0.34 - p.y / 0.60);
	float grid = triangle_edges(triangle);
	float sweep = exp(-12.0 * abs(p.y - sin(TIME * 0.65) * 0.30));
	float halo = exp(-radius * radius * 9.0);
	ALBEDO = tint.rgb * (0.72 + 0.28 * sweep);
	ALPHA = clamp((grid * (0.82 + 0.18 * sweep) + rings * 0.50 + halo * 0.10) * intensity, 0.0, 1.0);
}
