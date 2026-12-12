shader_type spatial;
// Flat cartoon colour with toon light, for placeholder creatures and props built from
// primitives. A little grain keeps big flat areas from looking like plastic.
render_mode diffuse_toon, specular_toon;

uniform vec3 color : source_color = vec3(0.6, 0.6, 0.6);
uniform float grain = 0.12;
uniform float glow = 0.0;
uniform float rim = 0.25;

varying vec3 lpos;

float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }

void vertex() { lpos = VERTEX; }

void fragment() {
	float g = hash(floor(lpos * 40.0)) - 0.5;
	ALBEDO = color * (1.0 + g * grain);
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	RIM = rim;
	RIM_TINT = 0.4;
	EMISSION = color * glow;
}
