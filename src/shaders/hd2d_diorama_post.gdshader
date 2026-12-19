shader_type canvas_item;
// SHIFTWARD — Phase 1 HD-2D Tactical Diorama Post-Processing Shader
// Inspired by Triangle Strategy & Octopath Traveler II, anchored on VESPERA (Obsidian Eclipse):
// 1. Exact nearest-neighbor texel lock across the entire 6x6 tactical diamond (0% blur on slabs/units/UI!).
// 2. Selective Outer Tilt-Shift Depth of Field strictly in distant upper canyon & lower foreground fringes.
// 3. Selective Threshold-Gated Warm Lantern & Arcane Violet Emissive Bloom (zero full-screen haze!).
// 4. Restrained Gothic Obsidian Vignette & WebGL2-safe quality/accessibility fallbacks.

uniform vec2 tex_size = vec2(640.0, 360.0);
uniform vec2 board_center_uv = vec2(0.50, 0.43);
uniform vec2 board_radii_uv = vec2(0.39, 0.31);
uniform float dof_strength : hint_range(0.0, 1.0) = 0.72;
uniform float bloom_strength : hint_range(0.0, 1.0) = 0.42;
uniform float vignette_strength : hint_range(0.0, 0.6) = 0.24;
uniform float wave_mood = 0.0;

// Extract ONLY true high-luminance emissive accents (warm lantern flames, Sanctuary Core gold,
// arcane violet/cyan/pyro focal peaks) so dark obsidian stone and shadows stay razor-clean.
vec3 extract_selective_emissive(vec3 c) {
	float max_c = max(c.r, max(c.g, c.b));
	float min_c = min(c.r, min(c.g, c.b));
	float sat = (max_c - min_c) / (max_c + 0.001);
	// Gate 1: Warm amber lantern / brazier fire / burnished gold core
	float warm_flame = smoothstep(0.68, 0.94, c.r) * smoothstep(0.36, 0.72, c.g) * smoothstep(0.18, 0.46, c.r - c.b);
	// Gate 2: Arcane violet / crimson / elemental emissive peaks
	float arcane_peak = smoothstep(0.70, 0.96, max_c) * smoothstep(0.34, 0.68, sat);
	float gate = max(warm_flame * 1.15, arcane_peak * 0.85);
	return c * gate;
}

void fragment() {
	vec2 safe_sz = max(tex_size, vec2(64.0, 64.0));
	vec2 inv_tex = vec2(1.0) / safe_sz;
	// Exact integer texel center for razor-sharp nearest-neighbor pixel art!
	vec2 snap_uv = (floor(UV * safe_sz) + vec2(0.5)) * inv_tex;
	vec4 base_sample = texture(TEXTURE, snap_uv);
	vec3 col = base_sample.rgb;

	// Normalized isometric diamond distance around the 6x6 viaduct playfield
	vec2 rel = (UV - board_center_uv) / max(board_radii_uv, vec2(0.12, 0.12));
	float diamond_d = abs(rel.x) + abs(rel.y);
	float vert_fringe = smoothstep(0.24, 0.48, abs(UV.y - board_center_uv.y));

	// 1. Selective Outer Tilt-Shift Depth of Field (strictly 0.0 across all 36 slabs & focal units!)
	float dof_mask = smoothstep(1.18, 1.68, diamond_d) * vert_fringe * dof_strength;
	if (dof_mask > 0.01) {
		vec2 r_dof = inv_tex * (1.55 + 0.65 * dof_mask);
		vec3 blur_sum = col * 0.28;
		blur_sum += texture(TEXTURE, clamp(UV + vec2(-r_dof.x, -r_dof.y), vec2(0.002), vec2(0.998))).rgb * 0.18;
		blur_sum += texture(TEXTURE, clamp(UV + vec2( r_dof.x, -r_dof.y), vec2(0.002), vec2(0.998))).rgb * 0.18;
		blur_sum += texture(TEXTURE, clamp(UV + vec2(-r_dof.x,  r_dof.y), vec2(0.002), vec2(0.998))).rgb * 0.18;
		blur_sum += texture(TEXTURE, clamp(UV + vec2( r_dof.x,  r_dof.y), vec2(0.002), vec2(0.998))).rgb * 0.18;
		col = mix(col, blur_sum, clamp(dof_mask * 0.78, 0.0, 0.78));
	}

	// 2. Selective High-Threshold Warm Lantern & Arcane Emissive Bloom (4 tight cross taps + center)
	if (bloom_strength > 0.005) {
		vec2 b1 = inv_tex * 2.1;
		vec2 b2 = inv_tex * 4.2;
		vec3 em = extract_selective_emissive(col) * 0.24;
		em += extract_selective_emissive(texture(TEXTURE, clamp(snap_uv + vec2( b1.x,  0.0), vec2(0.002), vec2(0.998))).rgb) * 0.14;
		em += extract_selective_emissive(texture(TEXTURE, clamp(snap_uv + vec2(-b1.x,  0.0), vec2(0.002), vec2(0.998))).rgb) * 0.14;
		em += extract_selective_emissive(texture(TEXTURE, clamp(snap_uv + vec2( 0.0,  b1.y), vec2(0.002), vec2(0.998))).rgb) * 0.14;
		em += extract_selective_emissive(texture(TEXTURE, clamp(snap_uv + vec2( 0.0, -b1.y), vec2(0.002), vec2(0.998))).rgb) * 0.14;
		em += extract_selective_emissive(texture(TEXTURE, clamp(snap_uv + vec2( b2.x,  b2.y), vec2(0.002), vec2(0.998))).rgb) * 0.05;
		em += extract_selective_emissive(texture(TEXTURE, clamp(snap_uv + vec2(-b2.x,  b2.y), vec2(0.002), vec2(0.998))).rgb) * 0.05;
		em += extract_selective_emissive(texture(TEXTURE, clamp(snap_uv + vec2( b2.x, -b2.y), vec2(0.002), vec2(0.998))).rgb) * 0.05;
		em += extract_selective_emissive(texture(TEXTURE, clamp(snap_uv + vec2(-b2.x, -b2.y), vec2(0.002), vec2(0.998))).rgb) * 0.05;
		// Warm-gold / arcane shoulder roll-off so emissive blooms glow silkily without chalky clipping
		col += em * bloom_strength * 0.68;
	}

	// 3. Subtle Gothic Sanctuary Rim Vignette (grounds diorama corners, keeps board luminance pure)
	vec2 vc = (UV - vec2(0.5)) * vec2(1.12, 1.04);
	float vig = smoothstep(0.46, 0.88, length(vc));
	float m2 = clamp(wave_mood - 1.0, 0.0, 1.0);
	vec3 vig_tint = mix(vec3(0.03, 0.04, 0.08), vec3(0.07, 0.02, 0.06), m2);
	col = mix(col, vig_tint, vig * vignette_strength);

	// Soft highlight shoulder above 0.94 to preserve lantern core saturation
	vec3 over = max(col - vec3(0.94), vec3(0.0));
	col = min(col, vec3(0.94)) + over / (1.0 + over * 2.4);

	COLOR = vec4(clamp(col, 0.0, 1.0), base_sample.a * COLOR.a);
}
