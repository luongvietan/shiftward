shader_type canvas_item;
// SHIFTWARD — Selective Balatro-Inspired Gothic Astral Swirl Shader
// STRICTLY restricted to Overclock Cut-In ribbon & Booster Pack / Legendary reveals
// (NEVER used as default gameplay backdrop!).
// 0 texture samples, pure analytic polar vortex, 100% WebGL2 / GL Compatibility safe.

uniform float swirl_time = 0.0;
uniform float swirl_intensity = 0.85;
uniform float reduce_motion = 0.0;
uniform float diagonal_skew = 0.08;
uniform vec3 accent_color = vec3(0.62, 0.31, 0.87); // Vespera Arcane Violet (#9D4EDD)
uniform vec3 gold_color = vec3(0.84, 0.65, 0.26);   // Burnished Antique Gold (#C89B3C)

void fragment() {
	vec2 uv = UV;
	// Optional ceremonial diagonal slash edge clipping when diagonal_skew > 0
	float edge_mask = 1.0;
	if (diagonal_skew > 0.001) {
		float top_e = diagonal_skew * (1.0 - uv.x);
		float bot_e = 1.0 - diagonal_skew * uv.x;
		edge_mask = smoothstep(top_e - 0.008, top_e + 0.008, uv.y)
		          * (1.0 - smoothstep(bot_e - 0.008, bot_e + 0.008, uv.y));
		if (edge_mask < 0.004) {
			discard;
		}
	}

	vec2 p = (uv - vec2(0.5)) * vec2(2.6, 1.0);
	float r = length(p);
	float ang = atan(p.y, p.x);

	vec3 col_void = vec3(0.032, 0.038, 0.068);
	vec3 col_crimson = vec3(0.42, 0.09, 0.22);

	if (reduce_motion > 0.5 || swirl_intensity < 0.05) {
		// Calm WCAG-safe static obsidian-violet sanctuary gradient
		float grad = smoothstep(0.0, 1.35, 1.0 - r * 0.55);
		vec3 calm = mix(col_void, mix(accent_color * 0.34, gold_color * 0.22, uv.x), grad * 0.65);
		COLOR = vec4(calm, COLOR.a * edge_mask);
	} else {
		float t = swirl_time * 1.35;
		// Analytic domain-warped Balatro astral spiral (zero loops, zero texture samples!)
		float twist = ang + r * 3.4 - t * 1.45;
		float w1 = sin(twist * 3.0 + cos(r * 5.2 - t * 1.8) * 1.3);
		float w2 = cos(twist * 5.0 - sin(p.x * 4.5 + p.y * 3.5 + t * 1.1) * 1.4);
		float rib = 0.5 + 0.5 * (w1 * 0.62 + w2 * 0.38);

		float violet_band = smoothstep(0.32, 0.86, rib);
		float gold_vein = smoothstep(0.84, 0.98, rib) * (1.0 - smoothstep(0.25, 1.55, r));
		float crimson_band = smoothstep(0.18, 0.64, 0.5 + 0.5 * sin(twist * 2.0 + r * 2.8 + t * 0.9));

		vec3 col = mix(col_void, col_crimson * 0.65, crimson_band * 0.42);
		col = mix(col, accent_color * 0.68, violet_band * 0.56 * swirl_intensity);
		col += gold_color * gold_vein * 0.62 * swirl_intensity;

		// Soft horizontal framing falloff so typography pops cleanly across the ribbon
		float vignette = 1.0 - smoothstep(0.42, 1.52, r) * 0.44;
		col *= vignette;
		COLOR = vec4(clamp(col, 0.0, 1.0), COLOR.a * edge_mask);
	}
}
