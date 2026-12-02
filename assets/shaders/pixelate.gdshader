shader_type canvas_item;
// Pixelový vzhľad celej hry: 3D obraz sa kreslí v nízkom rozlíšení, tu sa mu zníži
// počet farieb s jemným ditheringom. Parameter glitch sa krátko zapne pri chybe (ERROR).

uniform float color_levels = 18.0;
uniform float dither_amount = 0.55;
uniform float glitch : hint_range(0.0, 1.0) = 0.0;

const float BAYER[16] = float[](
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0
);

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

void fragment() {
	vec2 size = vec2(textureSize(TEXTURE, 0));
	vec2 uv = UV;
	vec3 color;
	float alpha = texture(TEXTURE, UV).a;  // vesmír v plnom rozlíšení presvitá cez pozadie levelu
	if (glitch > 0.0) {
		float row = floor(uv.y * size.y / 3.0);
		float n = hash(row * 91.7 + floor(TIME * 24.0) * 13.1);
		if (n < glitch * 0.7) {
			uv.x += (n - 0.35) * 0.09 * glitch;
		}
		float split = 0.007 * glitch;
		color = vec3(
			texture(TEXTURE, uv + vec2(split, 0.0)).r,
			texture(TEXTURE, uv).g,
			texture(TEXTURE, uv - vec2(split, 0.0)).b
		);
	} else {
		color = texture(TEXTURE, uv).rgb;
	}
	ivec2 cell = ivec2(floor(uv * size)) % 4;
	float threshold = BAYER[cell.y * 4 + cell.x] / 16.0 - 0.5;
	color = floor(color * color_levels + 0.5 + threshold * dither_amount) / color_levels;
	color = mix(color, vec3(color.r * 1.6, color.g * 0.4, color.b * 0.5), glitch * 0.35);
	COLOR = vec4(color, alpha);
}
