shader_type canvas_item;
// A burnt-paper iris: everything outside a ragged circle is black, with an ember edge.
// open = 1 shows the whole screen, 0 is black.

uniform float open = 1.0;
uniform vec2 centre = vec2(0.5);
uniform float aspect = 1.6;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - centre) * vec2(aspect, 1.0);
	float reach = length(vec2(aspect, 1.0) * (vec2(0.5) + abs(centre - 0.5))) + 0.2;
	float a = atan(p.y, p.x);
	float ragged = (noise(vec2(a * 9.0, TIME * 2.0)) - 0.5) * 0.09 + (noise(vec2(a * 31.0, 3.0)) - 0.5) * 0.035;
	float d = length(p) + ragged - open * reach;
	float dark = smoothstep(-0.004, 0.004, d);
	float ember = smoothstep(-0.07, 0.0, d) * (1.0 - dark) * step(open, 0.985);
	vec3 col = mix(vec3(1.0, 0.55, 0.12), vec3(0.02, 0.012, 0.016), dark);
	col = mix(col, vec3(1.0, 0.88, 0.45), smoothstep(-0.02, 0.0, d) * (1.0 - dark));
	COLOR = vec4(col, max(dark, ember));
}
