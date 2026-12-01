// Camera-facing shockwave for the impact. `progress` runs 0 -> 1 and drives an
// expanding ring with a hot leading edge and a soft trailing halo.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 ring_color : source_color = vec4(0.30, 0.85, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float progress = 0.0;
uniform float intensity = 0.0;
uniform float thickness = 0.055;
uniform float seed = 0.0;

varying vec2 v_uv;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	v_uv = UV * 2.0 - 1.0;
}

void fragment() {
	float r = length(v_uv);
	float ang = atan(v_uv.y, v_uv.x);
	float radius = mix(0.06, 0.94, progress);

	// Slightly irregular rim so the wave does not read as a perfect circle.
	float wobble = 0.012 * sin(ang * 7.0 + seed * 12.0) + 0.006 * sin(ang * 13.0 - seed * 5.0);
	float d = abs(r - radius - wobble);

	float rim = smoothstep(thickness, 0.0, d);
	float halo = exp(-d * 7.0) * 0.16;
	float inner = exp(-abs(r - radius * 0.55) * 9.0) * 0.10;

	float edge = 1.0 - smoothstep(0.75, 1.0, progress);
	float a = (rim * 1.3 + halo + inner) * intensity * edge;

	vec3 col = mix(ring_color.rgb, core_color.rgb, rim * 0.8);
	ALBEDO = col * a;
	ALPHA = 1.0;
}
