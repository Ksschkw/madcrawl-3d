shader_type spatial;
// A shaft of light falling through a crack in the roof: additive, soft at the edges, with
// slow motes drifting down it.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 tint : source_color = vec3(0.75, 0.85, 1.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), VIEW)), 2.0);
	float streak = vnoise(vec2(UV.x * 38.0, UV.y * 2.0 - TIME * 0.07));
	float fade = smoothstep(0.0, 0.2, UV.y) * smoothstep(1.0, 0.55, UV.y);
	ALBEDO = tint * edge * fade * (0.45 + streak) * 0.2;
}
