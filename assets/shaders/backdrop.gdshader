shader_type spatial;
// Video za oknom (čierna diera): nesvieti, hmla ho nezakryje, okraje sa strácajú do hviezd oblohy.
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;

uniform sampler2D video : source_color, filter_linear;
uniform float edge = 0.2;

void fragment() {
	vec2 fade = smoothstep(vec2(0.0), vec2(edge), UV) * smoothstep(vec2(0.0), vec2(edge), 1.0 - UV);
	ALBEDO = texture(video, UV).rgb;
	ALPHA = fade.x * fade.y;
}
