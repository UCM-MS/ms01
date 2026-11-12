shader_type spatial;
// Prekryv pre nepriateľov: poškodené opravárske roboty s posúvajúcimi sa
// pruhmi a trhaním geometrie. Kreslí sa navrch pôvodného materiálu modelu.
render_mode unshaded, blend_add, depth_draw_never, cull_back, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.1, 0.65, 1.0);
uniform float strength = 0.16;
uniform float flash = 0.0;
uniform float tear = 1.0;

varying float world_y;

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	float band = step(0.94, hash(floor(world_y * 9.0) + floor(TIME * 7.0) * 3.7));
	VERTEX.x += band * tear * 0.05 * sin(TIME * 45.0);
}

void fragment() {
	float scan = 0.55 + 0.45 * sin(world_y * 26.0 - TIME * 5.0);
	ALBEDO = tint.rgb * strength * scan + vec3(flash);
}
