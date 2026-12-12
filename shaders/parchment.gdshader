shader_type canvas_item;
// Old paper: deckled edge, mottling, fibres, a water stain with its tide line, browned
// margins and the two creases from being folded away.

uniform vec2 px = vec2(620.0, 800.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.07 + vec2(3.1, 1.7);
		a *= 0.5;
	}
	return v / 0.9375;
}

void fragment() {
	vec2 p = UV * px;
	float d = min(min(p.x, px.x - p.x), min(p.y, px.y - p.y));
	float rag = (fbm(p * 0.05) - 0.5) * 18.0 + (noise(p * 0.33) - 0.5) * 3.0;
	float edge = d - 10.0 + rag;

	vec3 col = vec3(0.845, 0.775, 0.605);
	col *= 0.90 + 0.20 * fbm(p * 0.011);
	col *= 0.965 + 0.07 * noise(p * vec2(0.55, 0.09));
	col *= 0.975 + 0.05 * noise(p * vec2(0.08, 0.6) + 11.0);
	col += (noise(p * 0.8) - 0.5) * 0.055;

	float s = fbm(p * 0.0075 + 7.3);
	col = mix(col, vec3(0.66, 0.52, 0.31), smoothstep(0.56, 0.70, s) * 0.32);
	col = mix(col, vec3(0.47, 0.33, 0.18), (1.0 - smoothstep(0.0, 0.018, abs(s - 0.605))) * 0.22);
	float fox = smoothstep(0.80, 0.93, noise(p * 0.055 + 23.0)) * smoothstep(0.45, 0.7, noise(p * 0.009 + 5.0));
	col = mix(col, vec3(0.48, 0.29, 0.13), fox * 0.25);

	float brown = 1.0 - smoothstep(0.0, 85.0, edge + (fbm(p * 0.03) - 0.5) * 60.0);
	col = mix(col, vec3(0.40, 0.25, 0.11), brown * brown * 0.72);
	col = mix(col, vec3(0.22, 0.13, 0.06), (1.0 - smoothstep(0.0, 5.0, edge)) * 0.6);

	float fy = p.y - px.y * 0.5 + (noise(vec2(p.x * 0.02, 1.0)) - 0.5) * 4.0;
	float fx = p.x - px.x * 0.5 + (noise(vec2(p.y * 0.02, 9.0)) - 0.5) * 4.0;
	col *= 1.0 - 0.09 * (1.0 - smoothstep(0.0, 2.5, abs(fy))) - 0.05 * (1.0 - smoothstep(0.0, 2.5, abs(fx)));
	col += 0.035 * (1.0 - smoothstep(0.0, 7.0, abs(fy - 6.0))) + 0.022 * (1.0 - smoothstep(0.0, 7.0, abs(fx + 6.0)));
	col *= 1.0 - 0.035 * smoothstep(-200.0, 200.0, fy);

	COLOR = vec4(col, COLOR.a * smoothstep(0.0, 1.6, edge));
}
