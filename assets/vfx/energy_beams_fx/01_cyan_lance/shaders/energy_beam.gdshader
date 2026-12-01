// Procedural energy beam. Additive, unshaded, no textures.
// Geometry is a tapered open tube along -Z; UV.y runs from muzzle (0) to tip (1).
// The cross-section comes from the view-facing term, so the tube reads
// volumetric from any angle without billboards. The whole tube can bend in the
// vertex stage (wave / arc / helix / coil / whip), so the silhouette is never
// a straight cylinder.
shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 beam_color : source_color = vec4(0.22, 0.80, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float intensity = 1.4;
uniform float core_energy = 0.35;
uniform float beam_length = 6.0;
uniform float pattern_scale = 1.6;
uniform float flow_speed = 2.0;
uniform float anim_time = 0.0;
uniform float seed = 0.0;
uniform float thickness_power = 2.2;
uniform int style = 0;

// 0 straight, 1 wave, 2 arc, 3 helix, 4 coil, 5 whip
uniform int motion_style = 0;
uniform float wave_amp = 0.0;
uniform float wave_freq = 1.6;
uniform float wave_speed = 1.2;
uniform float twist = 1.0;
uniform float motion_phase = 0.0;

// Radial pulses that travel down the beam, plus breathing ends.
uniform float pulse_amp = 0.0;
uniform float pulse_freq = 2.0;
uniform float pulse_speed = 1.4;
uniform float head_swell = 1.0;
uniform float tip_swell = 1.0;

varying float v_u;

float hash11(float p) {
	p = fract(p * 0.1031 + seed * 0.731);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * vnoise(p);
		p = p * 2.07 + vec2(17.3, 9.1);
		amp *= 0.5;
	}
	return v;
}

float hex_dist(vec2 p) {
	p = abs(p);
	return max(p.x * 0.866025 + p.y * 0.5, p.y);
}

vec4 hex_coords(vec2 uv) {
	vec2 r = vec2(1.0, 1.7320508);
	vec2 h = r * 0.5;
	vec2 a = mod(uv, r) - h;
	vec2 b = mod(uv - h, r) - h;
	vec2 gv = dot(a, a) < dot(b, b) ? a : b;
	return vec4(gv, uv - gv);
}

vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 0.6666666, 0.3333333)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

void vertex() {
	v_u = UV.y;
	float t = UV.y;
	vec3 p = VERTEX;
	float env = sin(t * 3.14159265);
	float wave = t * wave_freq * 6.2831853 - anim_time * wave_speed + motion_phase;

	if (motion_style == 1) {
		// Wave: a travelling S-curve, anchored at both ends.
		p.x += sin(wave) * wave_amp * env;
		p.y += cos(wave * 1.27 + 0.6) * wave_amp * 0.55 * env;
	} else if (motion_style == 2) {
		// Arc: bow the body upward and let it settle at the tip.
		p.y += t * t * wave_amp;
		p.x += sin(t * 3.14159265) * wave_amp * 0.18;
	} else if (motion_style == 3) {
		// Helix: the whole axis spirals away from the muzzle.
		p.x += cos(wave) * wave_amp * t;
		p.y += sin(wave) * wave_amp * t;
	} else if (motion_style == 4) {
		// Coil: rotate the cross-section along the length.
		float a = t * twist * 6.2831853 - anim_time * wave_speed * 0.5 + motion_phase;
		p.xy = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * p.xy;
	} else if (motion_style == 5) {
		// Whip: a growing wave that drags the tip around.
		p.x += sin(wave) * wave_amp * t;
		p.y += sin(wave * 0.7 + 1.2) * wave_amp * 0.6 * t;
	}

	// Travelling radial pulses: sharp bulges that run from the muzzle to the tip.
	float pulse = 0.5 + 0.5 * sin(t * pulse_freq * 6.2831853 - anim_time * pulse_speed + motion_phase);
	float radial = 1.0 + pulse_amp * 1.35 * pow(pulse, 7.0);

	// Both ends swell into a hot bulb: the muzzle breathes and the tip grows
	// where the beam hits its target. The bell keeps the middle untouched and
	// stays short, so the tip reads as an impact bulge instead of a wide disc.
	float head_bell = exp(-pow(t / 0.070, 2.0));
	float tip_bell = exp(-pow((1.0 - t) / 0.075, 2.0));
	radial *= 1.0 + head_bell * (head_swell - 1.0);
	radial *= 1.0 + tip_bell * (tip_swell - 1.0);

	p.x *= radial;
	p.y *= radial;

	VERTEX = p;
}

void fragment() {
	float u = v_u;
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float s = 1.0 - facing;

	float body = pow(facing, thickness_power);
	float core = pow(facing, 18.0);
	float ends = smoothstep(0.0, 0.02, u) * (1.0 - smoothstep(0.978, 1.0, u));

	// Bright contact caps: the muzzle and the impact point burn hotter than the body.
	float head_cap = exp(-pow(u / 0.075, 2.0));
	float tip_cap = exp(-pow((1.0 - u) / 0.085, 2.0));

	float along = u * beam_length * pattern_scale;
	float t = anim_time * flow_speed;

	float mask = 1.0;
	vec3 tint = beam_color.rgb;
	vec3 hot = core_color.rgb;

	if (style == 0) {
		// Clean: barely-there energy ripple.
		mask = 0.88 + 0.12 * sin(along * 2.0 - t * 1.5);
	} else if (style == 1) {
		// Bands: wide travelling rings.
		float b = 0.5 + 0.5 * sin(along * 2.2 - t * 2.0);
		mask = 0.32 + 1.25 * pow(b, 5.0);
	} else if (style == 2) {
		// Electric: broken high-contrast filaments.
		float n = fbm(vec2(along * 1.3 - t * 1.6, s * 3.0 + seed * 3.0));
		float arc = pow(max(n - 0.40, 0.0) * 2.6, 2.0);
		mask = 0.26 + 2.7 * arc;
		tint = mix(beam_color.rgb, core_color.rgb, clamp(arc * 0.55, 0.0, 0.75));
	} else if (style == 3) {
		// Hex: a honeycomb shell with glowing seams.
		vec2 p = vec2(along * 1.35 - t * 0.7, s * 6.0);
		vec4 hc = hex_coords(p);
		float edge = smoothstep(0.27, 0.48, hex_dist(hc.xy));
		float pulse = 0.55 + 0.45 * sin(t * 2.0 + hash21(hc.zw) * 6.283);
		mask = 0.22 + 1.7 * edge * pulse;
	} else if (style == 4) {
		// Cells: broad energy segments that pulse in sequence.
		float cell = 0.5 + 0.5 * sin(floor(along * 1.8) * 2.1 + t * 3.0);
		mask = 0.24 + 1.65 * pow(cell, 4.0);
	} else if (style == 5) {
		// Crystal: hard angular facets with a travelling glint.
		float f = fract(along * 0.9);
		float id = floor(along * 0.9);
		float facet = pow(0.5 + 0.5 * cos(f * 6.2831 + hash11(id) * 6.2831), 3.0);
		mask = 0.30 + 1.55 * facet;
		tint = mix(beam_color.rgb, core_color.rgb, facet * 0.35);
	} else if (style == 6) {
		// Prism: hue sweep along the beam, white core.
		tint = hsv2rgb(vec3(fract(u * 0.95 + anim_time * 0.06 + seed * 0.11), 0.90, 1.0));
		mask = 0.92 + 0.08 * sin(along * 4.0 - t * 2.0);
	} else if (style == 7) {
		// Plasma: turbulent cells, white-hot pockets.
		float n = fbm(vec2(along * 0.8 - t * 0.9, s * 2.6 + seed * 4.0));
		float n2 = fbm(vec2(along * 2.8 + t * 2.1, s * 7.5 - seed));
		float plasma = clamp(n * 0.72 + n2 * 0.5, 0.0, 1.0);
		mask = 0.20 + 2.1 * pow(plasma, 1.7);
		tint = mix(beam_color.rgb, core_color.rgb, clamp(n2 * 0.7, 0.0, 0.6));
	} else if (style == 8) {
		// Spiral: helical stripes around the tube.
		float sp = 0.5 + 0.5 * sin(along * 2.7 + s * 9.0 - t * 3.4);
		mask = 0.28 + 1.65 * pow(sp, 3.0);
	} else {
		// Beads: bright packets racing down a thin line.
		float b = pow(0.5 + 0.5 * sin(along * 3.6 - t * 5.0), 22.0);
		mask = 0.18 + 3.0 * b;
	}

	// A bright ring travels with every radial bulge, so the pulse reads even on
	// styles that already have their own pattern.
	float pulse_ring = pow(0.5 + 0.5 * sin(u * pulse_freq * 6.2831853 - anim_time * pulse_speed + motion_phase), 14.0);
	float ring_gain = clamp(pulse_amp, 0.0, 1.5) * 2.6;
	mask += pulse_ring * ring_gain;
	tint = mix(tint, hot, pulse_ring * 0.55);

	float flick = 0.94 + 0.06 * sin(anim_time * 21.0 + seed * 8.0);
	float lum = intensity * ends * flick * (1.0 + 1.5 * head_cap + 1.9 * tip_cap);

	vec3 col = tint * body * mask * lum;
	col += hot * core * core_energy * ends * (0.65 + 0.35 * mask);

	ALBEDO = col;
	EMISSION = vec3(0.0);
	ALPHA = 1.0;
}
