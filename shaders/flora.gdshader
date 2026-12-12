shader_type spatial;
// Everything that grows in or was built into the caves, merged per chunk. Vertex colour is
// the colour; alpha below 1 glows. UV.x says how much a vertex sways (hanging things),
// UV.y is a phase so neighbours do not move together.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

void vertex() {
	float s = UV.x;
	VERTEX.x += sin(TIME * 0.9 + UV.y * 6.28) * 0.09 * s;
	VERTEX.z += cos(TIME * 0.7 + UV.y * 4.1) * 0.07 * s;
}

void fragment() {
	float glow = 1.0 - COLOR.a;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	float pulse = 0.85 + 0.15 * sin(TIME * 1.4 + UV.y * 20.0);
	ALBEDO = COLOR.rgb * (1.0 - glow * 0.6);
	ROUGHNESS = 0.7;
	SPECULAR = 0.3;
	EMISSION = COLOR.rgb * glow * 2.6 * pulse * (0.65 + rim * 1.2) + COLOR.rgb * rim * 0.06;
}
