// Additive star flare / emitter. Always faces the camera; the quad is
// billboarded in the vertex shader, so it works for any beam orientation or
// camera. `style` selects the emitter silhouette:
//   0 Star, 1 Ring, 2 Vortex, 3 Cross, 4 Burst, 5 Halo, 6 clean disc
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 flare_color : source_color = vec4(0.25, 0.80, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float intensity = 2.4;
uniform float core_energy = 4.0;
uniform float spikes = 6.0;
uniform float sharpness = 26.0;
uniform float roll = 0.0;
uniform int style = 0;

varying vec2 v_uv;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	vec2 p = UV * 2.0 - 1.0;
	float c = cos(roll);
	float s = sin(roll);
	v_uv = vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

void fragment() {
	float r = length(v_uv);
	float ang = atan(v_uv.y, v_uv.x);

	float core = exp(-r * r * 26.0);
	float halo = exp(-r * 4.2) * 0.32;
	float ray = pow(abs(cos(ang * spikes * 0.5)), sharpness) * exp(-r * 2.1);
	float streak = exp(-abs(v_uv.y) * 16.0) * exp(-abs(v_uv.x) * 1.5) * 0.55;

	float ring = exp(-abs(r - 0.46) * 26.0) * 0.85;
	float halo_ring = exp(-abs(r - 0.46) * 6.0) * 0.22;
	float arms = pow(0.5 + 0.5 * sin(ang * 3.0 + log(max(r, 0.03)) * 7.0 + roll * 2.0), 8.0);
	arms *= exp(-r * 2.4) * smoothstep(0.02, 0.18, r);
	float cross = pow(abs(cos(ang * 2.0)), 90.0) * exp(-r * 2.6);
	float burst = pow(0.5 + 0.5 * sin(ang * 9.0 + r * 13.0 - roll * 3.0), 14.0);
	burst *= exp(-r * 2.8) * smoothstep(0.02, 0.14, r);

	float a = core * core_energy + halo * intensity;
	if (style == 0) {
		a += ray * intensity * 1.1 + streak * intensity * 0.5;
	} else if (style == 1) {
		a += ring * intensity * 1.5 + halo_ring * intensity + core * 1.4;
	} else if (style == 2) {
		a += arms * intensity * 1.5 + ray * intensity * 0.35;
	} else if (style == 3) {
		a += cross * intensity * 1.8 + core * 2.2;
	} else if (style == 4) {
		a += burst * intensity * 1.2 + ring * intensity * 0.5;
	} else if (style == 5) {
		a += halo * intensity * 0.9;
	} else {
		a += exp(-r * 3.0) * intensity * 0.5;
	}
	a *= smoothstep(1.0, 0.55, r);

	vec3 col = mix(flare_color.rgb, core_color.rgb, clamp(core * 1.4 + ring * 0.35, 0.0, 1.0));
	ALBEDO = col * a;
	ALPHA = 1.0;
}
