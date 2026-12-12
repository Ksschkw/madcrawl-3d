// Light hanging in the air (docs/plan/02 §7.1): never cut by walls, with a scanning shimmer.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D content : source_color, filter_linear;
uniform float opacity = 1.0;
uniform float flash = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec4 c = texture(content, UV);
	float scan = 0.92 + 0.08 * sin(UV.y * 130.0 - TIME * 5.0);
	float n = hash(floor(vec2(UV.x * 190.0 - TIME * 9.0, UV.y * 38.0)));
	ALBEDO = c.rgb * (0.93 + 0.14 * n) + vec3(flash) * c.a;
	float a = c.a >= 0.92 ? c.a : c.a * scan;
	ALPHA = a * opacity;
}
