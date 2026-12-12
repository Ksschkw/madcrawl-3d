shader_type spatial;
// Toon colour from the vertex: what a baked prop or creature uses, so a whole goblin is
// one mesh and one draw. Vertex alpha below 1 means "glows": emission = colour * (1 - a) * 4.
render_mode diffuse_toon, specular_toon;

uniform float grain = 0.12;
uniform float rim = 0.25;

varying vec3 lpos;

float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }

void vertex() { lpos = VERTEX; }

void fragment() {
	float g = hash(floor(lpos * 40.0)) - 0.5;
	ALBEDO = COLOR.rgb * (1.0 + g * grain);
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	RIM = rim;
	RIM_TINT = 0.4;
	EMISSION = COLOR.rgb * (1.0 - COLOR.a) * 4.0;
}
