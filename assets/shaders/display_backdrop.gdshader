shader_type canvas_item;

uniform vec2 light_position = vec2(0.74, 0.52);
uniform vec4 light_color : source_color = vec4(0.10, 0.27, 0.36, 1.0);

void fragment() {
	vec2 p = (UV - light_position) * vec2(1.5, 1.0);
	float light = exp(-dot(p, p) * 5.2);
	vec2 grid = UV * vec2(40.0, 22.5);
	vec2 edges = min(fract(grid), 1.0 - fract(grid));
	float dots = 1.0 - smoothstep(0.02, 0.055, length(edges));
	vec3 color = mix(vec3(0.022, 0.029, 0.062), light_color.rgb, light * 0.68);
	color += vec3(0.09, 0.20, 0.24) * dots * (0.14 + light * 0.35);
	COLOR = vec4(color, 1.0);
}
