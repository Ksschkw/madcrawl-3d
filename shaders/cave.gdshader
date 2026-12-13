shader_type spatial;
// Living rock. Triplanar noise gives strata, grain and relief with no image files; built
// ruins (COLOR.a near 0) get great irregular ashlar instead. UV/UV2 carry the light baked
// from glowing things (UV = r,g; UV2.x = b) and the crevice darkening (UV2.y). cell_map
// says what lies on the floor: R moss, G scorch, B hay, A wet.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D relief_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D cell_map : filter_linear, repeat_disable;
uniform float map_size = 80.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = VERTEX;
	wnrm = NORMAL;
}

float tri(vec3 p, vec3 w) {
	return texture(noise_tex, p.zy).r * w.x + texture(noise_tex, p.xz).r * w.y + texture(noise_tex, p.xy).r * w.z;
}

// distance to the joint between irregular stone blocks, and the block's own shade
vec2 ashlar(vec2 p) {
	float row = floor(p.y / 0.62);
	float x = p.x / 1.35 + fract(sin(row * 91.7) * 431.3);
	vec2 f = vec2(fract(x), fract(p.y / 0.62));
	float d = min(min(f.x, 1.0 - f.x) * 1.35, min(f.y, 1.0 - f.y) * 0.62);
	return vec2(d, fract(sin(dot(vec2(floor(x), row), vec2(12.99, 78.23))) * 43758.5));
}

void fragment() {
	vec3 n = normalize(wnrm);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);

	float big = tri(wpos * 0.055, w);
	float mid = tri(wpos * 0.19, w);
	// built rooms (COLOR.a near 0) stay dressed masonry all the way up their walls
	float high_dome = smoothstep(7.2, 11.0, wpos.y + (big - 0.5) * 2.0);
	float natural = clamp(COLOR.a * 1.15 + high_dome * step(0.18, COLOR.a), 0.0, 1.0);
	float fine = tri(wpos * 0.74, w);

	vec3 base = COLOR.rgb;
	float strata = sin(wpos.y * 5.2 + big * 12.0 + mid * 2.5) * 0.5 + 0.5;
	float fissure = smoothstep(0.08, 0.0, abs(tri(wpos * 0.13, w) - 0.5));
	vec3 col = base * (0.52 + mid * 0.85);
	// mineral colour drifts through the rock: warm ironstone one way, cool slate/verdigris the other
	col = mix(col, col * vec3(1.32, 0.92, 0.68), smoothstep(0.54, 0.76, big));
	col = mix(col, col * vec3(0.68, 1.04, 1.28), smoothstep(0.46, 0.24, big));
	col *= 0.78 + 0.38 * strata * natural * (1.0 - w.y);
	col = mix(col, col * 0.52, fissure * natural * (1.0 - w.y) * 0.65);
	col *= 0.76 + fine * 0.48;

	float relief = 1.0;
	if (natural < 0.5) {
		vec2 p = w.y > 0.5 ? wpos.xz : vec2(abs(n.x) > abs(n.z) ? wpos.z : wpos.x, wpos.y);
		vec2 a = ashlar(p * 0.85 + (vec2(fine, mid) - 0.5) * 0.12);
		float joint = smoothstep(0.0, 0.055, a.x);
		float band = smoothstep(0.11, 0.0, abs(wpos.y - 2.65)) + smoothstep(0.09, 0.0, abs(wpos.y - 0.95));
		col = base * (0.66 + a.y * 0.38) * (0.68 + fine * 0.62) * (0.76 + mid * 0.48);
		col = mix(col * 0.42, col, joint);
		col = mix(col, base * vec3(1.25, 1.15, 0.95), clamp(band, 0.0, 1.0) * (1.0 - w.y) * 0.65);
		col = mix(col, col * vec3(0.55, 0.85, 0.55), smoothstep(0.58, 0.78, mid) * 0.45);
		relief = 0.4;
		if (w.y > 0.6) {
			// laid floors: square flagstones, a chequer of two shades, dark grout, a worn border
			vec2 g = wpos.xz / 1.5;
			vec2 fr = fract(g);
			float gd = min(min(fr.x, 1.0 - fr.x), min(fr.y, 1.0 - fr.y)) * 1.5;
			float chk = mod(floor(g.x) + floor(g.y), 2.0);
			float seam = smoothstep(0.0, 0.055, gd);
			vec3 tile = base * (0.76 + 0.24 * chk) * (0.68 + fine * 0.64) * (0.74 + mid * 0.46);
			tile = mix(tile * 0.32, tile, seam);
			col = mix(col, tile, 0.94);
			relief = 0.25;
		}
	}

	// veins that catch the glow of whatever grows nearby
	vec3 baked = vec3(UV.x, UV.y, UV2.x);
	// only here and there, in short seams
	float vein = smoothstep(0.012, 0.0, abs(mid - 0.5 - (big - 0.5) * 0.5)) * smoothstep(0.56, 0.7, big) * natural;

	float rough_v = 0.88 - smoothstep(0.55, 0.8, fine) * 0.35;
	float up = smoothstep(0.65, 0.9, n.y);
	if (up > 0.0 && wpos.y < 2.0) {
		vec2 warp = vec2(mid, fine) - 0.5;
		vec4 cm = texture(cell_map, (wpos.xz + warp * 1.4) / map_size);
		float moss = smoothstep(0.35, 0.65, cm.r + (fine - 0.5) * 0.7) * up;
		float straw = smoothstep(0.35, 0.65, cm.b + (fine - 0.5) * 0.8) * up;
		float burnt = smoothstep(0.25, 0.7, cm.g + (mid - 0.5) * 0.6) * up;
		col = mix(col * 0.85, mix(vec3(0.07, 0.17, 0.05), vec3(0.28, 0.4, 0.08), fine), moss);
		col = mix(col, mix(vec3(0.3, 0.18, 0.05), vec3(0.68, 0.52, 0.2), fine), straw);
		col = mix(col, vec3(0.025, 0.02, 0.018) + fine * 0.04, burnt);
		float wet = clamp(cm.a * 1.4, 0.0, 1.0) * up;
		col *= 1.0 - wet * 0.45;
		rough_v = mix(rough_v, 0.15, wet);
	}
	// damp, darker foot of every wall
	col *= 1.0 - (1.0 - smoothstep(-0.3, 1.1, wpos.y)) * (1.0 - up) * 0.16;

	float ao = UV2.y;
	ALBEDO = col * (0.35 + 0.65 * ao);
	ROUGHNESS = rough_v;
	SPECULAR = 0.35;
	// soft shoulder, so many glows together never burn the rock out
	vec3 light = baked / (1.0 + baked * 0.85);
	EMISSION = (col * 1.35 + vec3(0.008)) * light * ao + light * vein * 0.3;

	// relief from a tiling normal map, laid on from three sides
	vec2 nx_ = texture(relief_tex, wpos.zy * 0.31).xy * 2.0 - 1.0;
	vec2 ny_ = texture(relief_tex, wpos.xz * 0.31).xy * 2.0 - 1.0;
	vec2 nz_ = texture(relief_tex, wpos.xy * 0.31).xy * 2.0 - 1.0;
	vec3 bumpn = vec3(0.0, nx_.y, nx_.x) * w.x + vec3(ny_.x, 0.0, ny_.y) * w.y + vec3(nz_.x, nz_.y, 0.0) * w.z;
	vec3 world_n = normalize(n + bumpn * 0.65 * relief);
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);
}
