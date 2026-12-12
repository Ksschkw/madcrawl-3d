// A menu conjured in the world (docs/plan/02 §6.1): its content on a dark disc, never cut by
// walls, masked soft at the edge, with rune motes crawling in the dark parts.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D content : source_color, filter_linear;
uniform float opacity = 1.0;
uniform bool circular = false;
uniform vec2 shape = vec2(1.6, 1.0);   // size of the quad

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = (UV - 0.5) * shape;
	float mask;
	if (circular) {
		mask = 1.0 - smoothstep(0.488, 0.5, length(p));
	} else {
		vec2 hs = shape * 0.5;
		float box_d = max(abs(p.x) - hs.x, abs(p.y) - hs.y);
		float oct_d = (abs(p.x) + abs(p.y)) * 0.7071 - ((hs.x + hs.y) * 0.7071 - 0.065);
		float wave = sin(p.x * 26.0 + TIME * 2.0) * sin(p.y * 26.0 - TIME * 1.5) * 0.003;
		mask = 1.0 - smoothstep(-0.01, 0.004, max(box_d, oct_d) + wave);
	}
	vec4 c = texture(content, UV);
	vec3 back = vec3(0.004, 0.003, 0.005);
	float n = hash(floor((UV * shape + vec2(0.0, -TIME * 0.05)) * 70.0));
	back += vec3(0.05, 0.035, 0.015) * step(0.985, n) * (0.5 + 0.5 * sin(TIME * 3.0 + n * 40.0));
	float under = 0.9 * (1.0 - c.a);
	float a = c.a + under;
	ALBEDO = (c.rgb * c.a + back * under) / max(a, 0.001);
	// a flicker as it is conjured
	float flicker = opacity < 0.99 ? 0.75 + 0.25 * hash(vec2(floor(TIME * 60.0), 3.0)) : 1.0;
	ALPHA = a * mask * opacity * flicker;
}
