shader_type canvas_item;
// Full-screen mood post pass (docs/plan/13-art-direction.md §6).
// GL Compatibility + WebGL2 safe: single screen_tex tap, procedural noise, zero loops.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float u_time = 0.0;
uniform float u_reduced = 0.0;

uniform float desat = 0.0;
uniform float ink = 0.0;
uniform float hatch = 0.0;
uniform float edge_ink = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float tint_amount = 0.0;
uniform float posterize = 0.0;
uniform float posterize_amount = 1.0;
uniform float halftone = 0.0;
uniform float speed_lines = 0.0;
uniform float wobble = 0.0;
uniform float hue_shift = 0.0;
uniform float frost = 0.0;
uniform float heat = 0.0;
uniform float paper = 0.0;
uniform float vignette = 0.0;
uniform float comic_border = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float allow_detail = 1.0 - step(0.5, u_reduced);

	float wobble_amt = wobble * allow_detail;
	if (wobble_amt > 0.001) {
		uv += vec2(
			sin(uv.y * 14.0 + u_time * 2.3),
			cos(uv.x * 11.0 + u_time * 1.9)
		) * 0.008 * wobble_amt;
	}

	if (heat > 0.001) {
		float bottom = smoothstep(0.55, 0.98, SCREEN_UV.y);
		float wave = sin(SCREEN_UV.y * 42.0 + u_time * 11.0 + SCREEN_UV.x * 16.0);
		uv.x += wave * 0.007 * heat * bottom;
		uv.y -= abs(cos(SCREEN_UV.x * 28.0 + u_time * 9.0)) * 0.004 * heat * bottom;
	}

	uv = clamp(uv, vec2(0.001), vec2(0.999));
	vec3 col = texture(screen_tex, uv).rgb;

	if (hue_shift > 0.001) {
		float angle = fract(u_time * 0.35) * 6.2831853 * clamp(hue_shift, 0.0, 1.0);
		vec3 k = vec3(0.57735027);
		float c = cos(angle);
		float s = sin(angle);
		col = clamp(col * c + cross(k, col) * s + k * dot(k, col) * (1.0 - c), 0.0, 1.0);
	}

	if (desat > 0.001) {
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(col, vec3(lum), clamp(desat, 0.0, 1.0));
	}

	if (posterize > 1.5 && posterize_amount > 0.001) {
		float lv = max(2.0, posterize);
		vec3 post = floor(col * lv + 0.5) / lv;
		col = mix(col, post, clamp(posterize_amount, 0.0, 1.0));
	}

	if (ink > 0.001) {
		float l = dot(col, vec3(0.299, 0.587, 0.114));
		float q = floor(clamp(l * 1.15, 0.0, 0.999) * 4.0) / 3.0;
		vec3 ink_dark = vec3(0.06, 0.07, 0.10);
		vec3 ink_paper = vec3(0.76, 0.79, 0.84);
		col = mix(col, mix(ink_dark, ink_paper, q), clamp(ink, 0.0, 1.0));
	}

	float hatch_amt = hatch * allow_detail;
	if (hatch_amt > 0.001) {
		float l = dot(col, vec3(0.299, 0.587, 0.114));
		float diag1 = abs(fract((FRAGCOORD.x + FRAGCOORD.y) * 0.125) - 0.5) * 2.0;
		float diag2 = abs(fract((FRAGCOORD.x - FRAGCOORD.y) * 0.125) - 0.5) * 2.0;
		float line1 = smoothstep(0.18, 0.34, diag1);
		float line2 = smoothstep(0.14, 0.30, diag2);
		float shadow1 = smoothstep(0.55, 0.18, l);
		float shadow2 = smoothstep(0.26, 0.06, l);
		float stroke = mix(1.0, line1, shadow1) * mix(1.0, line2, shadow2);
		col *= mix(1.0, mix(0.25, 1.0, stroke), clamp(hatch_amt, 0.0, 1.0));
	}

	float halftone_amt = halftone * allow_detail;
	if (halftone_amt > 0.001) {
		float l = dot(col, vec3(0.299, 0.587, 0.114));
		vec2 cell = fract(FRAGCOORD.xy * 0.14) - 0.5;
		float mid = 1.0 - abs(l - 0.45) * 2.0;
		float radius = clamp(mid, 0.0, 1.0) * 0.42;
		float dot_mask = smoothstep(radius - 0.06, radius + 0.06, length(cell));
		col *= mix(1.0, mix(0.62, 1.05, dot_mask), clamp(halftone_amt, 0.0, 1.0));
	}

	if (paper > 0.001) {
		float grain = vnoise(FRAGCOORD.xy * 0.25) * 0.65 + hash21(FRAGCOORD.xy) * 0.35;
		vec3 paper_tone = vec3(0.94, 0.89, 0.78);
		col = mix(col, col * mix(vec3(0.84), paper_tone * 1.06, grain), clamp(paper, 0.0, 1.0) * 0.55);
	}

	if (tint_amount > 0.001) {
		float lift = 0.08 * (1.0 - dot(col, vec3(0.3333)));
		vec3 tinted = col * tint.rgb + tint.rgb * lift;
		col = mix(col, tinted, clamp(tint_amount, 0.0, 1.0));
	}

	vec2 centered = SCREEN_UV * 2.0 - 1.0;
	float edge_dist = length(centered * vec2(0.95, 1.05));

	if (speed_lines > 0.001) {
		float ang = atan(centered.y, centered.x);
		float streak = vnoise(vec2(ang * 24.0, floor(u_time * 18.0)));
		float mask = smoothstep(0.62, 0.95, streak) * smoothstep(0.55, 1.25, edge_dist);
		col = mix(col, vec3(0.96, 0.94, 0.88), mask * clamp(speed_lines, 0.0, 1.0) * 0.65);
	}

	if (frost > 0.001) {
		float f_amt = clamp(frost, 0.0, 1.0);
		float n = vnoise(SCREEN_UV * 18.0) * 0.6 + vnoise(SCREEN_UV * 46.0) * 0.4;
		float rim = smoothstep(0.65 - f_amt * 0.35, 1.28, edge_dist + (n - 0.5) * 0.45);
		vec3 ice_col = mix(vec3(0.75, 0.91, 1.0), vec3(0.96, 0.99, 1.0), n);
		col = mix(col, ice_col, clamp(rim * f_amt, 0.0, 0.88));
	}

	if (edge_ink > 0.001) {
		float e_amt = clamp(edge_ink, 0.0, 1.0);
		float n = vnoise(SCREEN_UV * 8.0 + vec2(u_time * 0.25, -u_time * 0.18));
		float n2 = vnoise(SCREEN_UV * 22.0 - vec2(u_time * 0.4, u_time * 0.3));
		float creep = edge_dist + (n * 0.65 + n2 * 0.35 - 0.5) * 0.48;
		float ink_mask = smoothstep(1.18 - e_amt * 0.65, 1.32 - e_amt * 0.42, creep);
		col = mix(col, vec3(0.03, 0.025, 0.035), ink_mask);
	}

	if (vignette > 0.001) {
		float vig = smoothstep(0.52, 1.42, edge_dist);
		col *= 1.0 - vig * clamp(vignette, 0.0, 1.0) * 0.82;
	}

	if (comic_border > 0.001) {
		vec2 d = min(SCREEN_UV, 1.0 - SCREEN_UV);
		float border_w = 0.022 * clamp(comic_border, 0.0, 1.0);
		float frame = 1.0 - smoothstep(border_w, border_w + 0.003, min(d.x, d.y));
		col = mix(col, vec3(0.04, 0.03, 0.04), frame);
	}

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
