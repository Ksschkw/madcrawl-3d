shader_type spatial;
// Painted Meshy models under the same toon light as the primitives (toon_prop).
render_mode diffuse_toon, specular_toon;

uniform sampler2D albedo : source_color, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0, 1.0, 1.0);
uniform float lift = 0.06;      // a little self-light, so faces still read in the dark
uniform float rim = 0.25;
// a borrowed body repainted: rgb, and how far (a). Keeps the painted shading underneath.
uniform vec4 paint : source_color = vec4(0.0);

void fragment() {
	vec3 c = texture(albedo, UV).rgb * tint;
	c = mix(c, paint.rgb * (0.45 + 2.2 * dot(c, vec3(0.3, 0.6, 0.1))), paint.a);
	ALBEDO = c;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	RIM = rim;
	RIM_TINT = 0.4;
	EMISSION = c * lift;
}
