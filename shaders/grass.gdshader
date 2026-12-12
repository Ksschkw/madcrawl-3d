shader_type spatial;
// Grass tufts on crossed cards: blades cut out of each card by a sawtooth, swaying from
// the root. Toon-lit so torchlight lands on them in bands.
render_mode diffuse_toon, specular_disabled, cull_disabled;

uniform vec3 tip : source_color = vec3(0.55, 0.72, 0.22);
uniform vec3 root : source_color = vec3(0.12, 0.2, 0.06);

varying float sway_seed;

void vertex() {
	sway_seed = MODEL_MATRIX[3].x * 0.7 + MODEL_MATRIX[3].z * 1.3;
	float bend = (1.0 - UV.y);
	VERTEX.x += sin(TIME * 1.7 + sway_seed) * 0.06 * bend * bend;
	VERTEX.z += cos(TIME * 1.3 + sway_seed) * 0.04 * bend * bend;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float blades = 7.0;
	float f = fract(UV.x * blades);
	float id = floor(UV.x * blades);
	float h = 0.45 + 0.55 * fract(sin(id * 12.9898 + sway_seed) * 43758.5453);
	float width = (1.0 - (1.0 - UV.y) / h) * 0.5;
	float inside = step(abs(f - 0.5), width) * step(1.0 - UV.y, h);
	if (inside < 0.5) {
		discard;
	}
	ALBEDO = mix(root, tip, 1.0 - UV.y);
}
