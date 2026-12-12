shader_type spatial;
// Cave water: blue, with slow ripples and pale glints. It draws its own light, so it looks the
// same whether the lamps are worked out per pixel or per vertex (the web build's setting).
render_mode unshaded, blend_mix, cull_back, depth_draw_opaque;

uniform vec3 deep : source_color = vec3(0.03, 0.13, 0.29);
uniform vec3 shallow : source_color = vec3(0.07, 0.31, 0.50);
uniform vec3 glint : source_color = vec3(0.52, 0.76, 0.92);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz * 1.6;
	float a = vnoise(p + vec2(TIME * 0.3, TIME * 0.2));
	float b = vnoise(p * 1.7 - vec2(TIME * 0.25, -TIME * 0.15));
	vec3 c = mix(deep, shallow, smoothstep(0.3, 0.75, a * 0.6 + b * 0.4));
	// bright threads where the two sets of ripples cross
	c = mix(c, glint, smoothstep(0.05, 0.0, abs(a - b)) * 0.5);
	// far water sinks into the dark of the cave
	ALBEDO = c * mix(1.0, 0.4, smoothstep(5.0, 18.0, length(VERTEX)));
	ALPHA = 0.87;
}
