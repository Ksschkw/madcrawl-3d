shader_type spatial;
// One skull of the title's heap. The holes are painted per pixel from where they sit on the
// bone, so they stay crisp however few triangles the skull has.
render_mode diffuse_toon, specular_disabled;

uniform vec3 bone : source_color = vec3(0.56, 0.50, 0.40);

varying vec3 at;
varying float tone;

void vertex() {
	at = VERTEX;
	tone = fract(sin(dot(MODEL_MATRIX[3].xyz, vec3(12.9, 78.2, 37.7))) * 43758.5453);
}

float inside(float d) {
	float w = fwidth(d) + 0.002;
	return 1.0 - smoothstep(-w, w, d);
}

void fragment() {
	float front = step(0.25, at.z);
	float side = abs(at.x) - 0.39;
	// eyes: hollows cut flat along the top, the cut falling towards the nose
	vec2 e = vec2(side, at.y + 0.05);
	float round_ = length(e / vec2(0.27, 0.23)) - 1.0;
	float brow = e.y - (0.07 + side * 0.55);
	float eye = inside(max(round_ * 0.23, brow));
	float socket = inside(max((length(e / vec2(0.34, 0.30)) - 1.0) * 0.3, brow - 0.07));
	// nose: a pointed notch
	float ny = at.y + 0.42;
	float nose = inside(max(abs(at.x) - (0.09 - ny) * 0.55, max(ny - 0.09, -0.08 - ny)));
	// teeth: the gap between the jaws and the gaps between the teeth
	float band = inside(max(abs(at.y + 0.80) - 0.13, abs(at.x) - 0.36));
	float gaps = inside(min(abs(at.y + 0.80) - 0.018, abs(fract(at.x * 8.0) - 0.5) / 8.0 - 0.013));
	// some are cracked
	float crack = tone > 0.68 ? inside(abs(at.x - 0.22 - 0.06 * abs(fract(at.y * 6.0) - 0.5)) - 0.011) * step(0.34, at.y) * front : 0.0;
	float dark = max(max(max(eye, nose), band * gaps) * front, crack);
	vec3 col = bone * (0.72 + 0.42 * tone);
	col *= 1.0 - 0.28 * socket * front;
	col *= 0.62 + 0.38 * smoothstep(-1.1, 0.2, at.y);      // grubby underneath
	ALBEDO = mix(col, vec3(0.01, 0.005, 0.012), dark);
	ROUGHNESS = 1.0;
}
