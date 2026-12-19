shader_type canvas_item;
// SHIFTWARD — HD-2D Gothic Obsidian Sanctuary Gorge & Terraced Viaduct Surround
// Combines Nano Banana 3 Painted HD-2D Sanctuary Backdrop + 1:1 Pixel-Aligned Depth Map +
// Tangent-Space Normal Map with real-time dynamic HD-2D atmosphere:
//  - Depth-gated living moonlit river ripples & dynamic slab-shift shockwave wind-eye ripples
//  - Normal-mapped warm corner-brazier & combat firelight bounce (V = m / (1 + 0.68 * m))
//  - Depth-aware chasm twilight mist & NW crimson-violet Siege Dread pooling near Spawn
//  - Smooth 3-stage Wave Mood grading (Moonlit Sanctuary -> Tectonic Dusk -> Crimson Eclipse)
//  - Integer-snapped 2.5D parallax & calm outer sanctuary framing vignette
// 100% WebGL2 / GL Compatibility safe (no unguarded pow(), no dynamic loops, edge0 < edge1).

uniform sampler2D bg_albedo_tex : filter_linear, repeat_disable;
uniform sampler2D bg_depth_tex : filter_linear, repeat_disable;
uniform sampler2D bg_normal_tex : filter_linear, repeat_disable;
uniform float use_bg_tex = 0.0;

uniform vec2 world_size = vec2(640.0, 360.0);
uniform float sim_time = 0.0;
// 0.0 = Moonlit Obsidian Sanctuary (W1-2), 1.0 = Tectonic Amber Dusk (W3-4), 2.0 = Crimson Eclipse (W5/Boss)
uniform float wave_mood = 0.0;
// 1.0 on WebGL2 LOW preset: skips normal-mapped torch loops, cloud noise & mist banks for high FPS!
uniform float low_quality = 0.0;

uniform vec2 board_origin = vec2(320.0, 39.5);
uniform float tile_w = 78.0;
uniform float tile_h = 35.0;
uniform vec2 camera_parallax = vec2(0.0, 0.0);

uniform vec4 wind_eye_0 = vec4(-999.0, -999.0, 1.0, 0.0);
uniform vec4 wind_eye_1 = vec4(-999.0, -999.0, 1.0, 0.0);
uniform vec4 wind_eye_2 = vec4(-999.0, -999.0, 1.0, 0.0);
uniform vec4 wind_eye_3 = vec4(-999.0, -999.0, 1.0, 0.0);

uniform vec4 fire_light_0 = vec4(-999.0, -999.0, 1.0, 0.0);
uniform vec4 fire_light_1 = vec4(-999.0, -999.0, 1.0, 0.0);
uniform vec4 fire_light_2 = vec4(-999.0, -999.0, 1.0, 0.0);
uniform vec4 fire_light_3 = vec4(-999.0, -999.0, 1.0, 0.0);

uniform vec4 brazier_light_0 = vec4(-999.0, -999.0, 1.0, 0.0);
uniform vec4 brazier_light_1 = vec4(-999.0, -999.0, 1.0, 0.0);
uniform vec4 brazier_light_2 = vec4(-999.0, -999.0, 1.0, 0.0);
uniform vec4 brazier_light_3 = vec4(-999.0, -999.0, 1.0, 0.0);

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float bayer4(vec2 px) {
	int x = int(mod(floor(px.x), 4.0));
	int y = int(mod(floor(px.y), 4.0));
	int idx = y * 4 + x;
	if (idx == 0) return 0.0 / 16.0;
	if (idx == 1) return 8.0 / 16.0;
	if (idx == 2) return 2.0 / 16.0;
	if (idx == 3) return 10.0 / 16.0;
	if (idx == 4) return 12.0 / 16.0;
	if (idx == 5) return 4.0 / 16.0;
	if (idx == 6) return 14.0 / 16.0;
	if (idx == 7) return 6.0 / 16.0;
	if (idx == 8) return 3.0 / 16.0;
	if (idx == 9) return 11.0 / 16.0;
	if (idx == 10) return 1.0 / 16.0;
	if (idx == 11) return 9.0 / 16.0;
	if (idx == 12) return 15.0 / 16.0;
	if (idx == 13) return 7.0 / 16.0;
	if (idx == 14) return 13.0 / 16.0;
	return 5.0 / 16.0;
}

float cloud_shadow_at(vec2 px, float t) {
	vec2 cp = px * 0.0070 + vec2(-t * 0.042, t * 0.016);
	float n = value_noise(cp) * 0.68 + value_noise(cp * 2.05 + vec2(4.7, 1.9)) * 0.32;
	return step(0.62, n);
}

float eval_mist_bank(vec2 px, float t, vec2 scale_xy, vec2 drift, vec2 seed_off, float band_lo, float band_hi) {
	vec2 mp = px * scale_xy + drift * t + seed_off;
	float n1 = value_noise(mp);
	float n2 = value_noise(mp * 1.85 + vec2(6.3, 2.7));
	return smoothstep(band_lo, band_hi, n1 * 0.68 + n2 * 0.32);
}

vec3 eval_wind_eye(vec2 px, vec4 eye, float t) {
	if (eye.w <= 0.005) {
		return vec3(0.0);
	}
	vec2 dvec = px - eye.xy;
	vec2 iso_d = vec2(dvec.x, dvec.y * 1.85);
	float dist = length(iso_d);
	float r = max(1.0, eye.z);
	if (dist > r * 1.6) {
		return vec3(0.0);
	}
	vec2 dir = dist > 0.01 ? (iso_d / dist) : vec2(1.0, 0.0);
	vec2 swirl = vec2(-dir.y, dir.x) * 0.42 + dir * 0.88;
	float w_u = (dist - r * 0.82) / max(5.2, r * 0.22);
	float ring_band = exp(-(w_u * w_u)) * eye.w;
	float ripple = sin(dist * 0.48 - t * 14.0) * 0.5 + 0.5;
	return vec3(swirl * ring_band, ring_band * (1.0 + ripple * 0.35));
}

float eval_firelight(vec2 px, vec4 fl) {
	if (fl.w <= 0.005) {
		return 0.0;
	}
	vec2 d = (px - fl.xy) * vec2(1.0, 1.72);
	float dist = length(d);
	float r = max(1.0, fl.z);
	float falloff = clamp(1.0 - dist / r, 0.0, 1.0);
	return falloff * falloff * fl.w;
}

float eval_normal_light(vec2 px, vec3 nrm, vec4 fl) {
	if (fl.w <= 0.005) {
		return 0.0;
	}
	vec2 d = fl.xy - px;
	vec3 ldir = normalize(vec3(d.x, -d.y, 44.0));
	float ndl = clamp(dot(nrm, ldir) * 0.5 + 0.5, 0.25, 1.0);
	return eval_firelight(px, fl) * ndl;
}

void fragment() {
	vec2 px_board = floor(UV * world_size);
	vec2 p_off = floor(camera_parallax);
	vec2 px = px_board + p_off;
	float t = sim_time;
	float bayer = bayer4(px);
	float m1 = clamp(wave_mood, 0.0, 1.0);
	float m2 = clamp(wave_mood - 1.0, 0.0, 1.0);
	float half_th = max(4.0, tile_h * 0.5);
	float half_tw = max(4.0, tile_w * 0.5);

	// 1. Sample Painted Gothic Sanctuary Backdrop + Depth & Normal Maps
	// Map full padded quad UV cleanly inside [0.015, 0.985] even at Title 0.86x zoom & 1280x800 (zero edge-clamp streaks!)
	vec2 quad_span = (world_size + vec2(256.0)) / max(world_size, vec2(1.0));
	vec2 cover_uv = (UV - vec2(0.5)) / max(quad_span, vec2(1.0)) + vec2(0.5);
	vec2 parallax_uv = p_off / max(world_size, vec2(1.0)) * 0.25;
	vec2 bg_uv = clamp((cover_uv - vec2(0.5)) * 0.94 + vec2(0.5) + parallax_uv, vec2(0.012), vec2(0.988));
	vec3 col = vec3(0.045, 0.058, 0.098);
	float depth_val = 0.5;
	vec3 bg_nrm = vec3(0.0, 0.0, 1.0);

	if (use_bg_tex > 0.5) {
		col = texture(bg_albedo_tex, bg_uv).rgb;
		col *= 0.86;
		// Preserve warm golden lantern windows & torches with gentle warmth lift
		float warm_lantern = smoothstep(0.18, 0.48, col.r - col.b) * smoothstep(0.32, 0.72, col.r);
		float lan_flick = 0.94 + 0.06 * sin(t * 5.8 + bg_uv.x * 23.0 + bg_uv.y * 17.0);
		col += vec3(0.24, 0.14, 0.04) * warm_lantern * lan_flick;

		// 3-Stage Wave Mood Color Grading (Moonlit Obsidian -> Tectonic Dusk -> Crimson Eclipse)
		vec3 mood_tint = mix(
			mix(vec3(0.96, 1.00, 1.08), vec3(1.12, 0.94, 0.84), m1),
			vec3(1.10, 0.80, 0.96),
			m2
		);
		col *= mood_tint;

		// Fast path on WebGL2 LOW preset: skip depth/normal fetches, noise mist & 8-light loops!
		if (low_quality <= 0.5) {
			depth_val = texture(bg_depth_tex, bg_uv).r;
			vec3 raw_n = texture(bg_normal_tex, bg_uv).rgb * 2.0 - 1.0;
			bg_nrm = normalize(vec3(raw_n.xy * 1.25, max(raw_n.z, 0.28)));
		}
	}

	if (low_quality > 0.5) {
		vec2 vig_lo = clamp((cover_uv - vec2(0.5)) * 2.0, vec2(-1.0), vec2(1.0));
		float vig_lt = max(max(abs(vig_lo.x), abs(vig_lo.y)), length(vig_lo) * 0.72);
		col *= mix(1.0, 0.68, smoothstep(0.56, 1.10, vig_lt));
		COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
	} else {

	// 2. Depth-Gated Living Moonlit Canyon River Shimmer & Wind-Eye Ripples (strictly inside deep river chasm!)
	float in_river = 1.0 - smoothstep(0.18, 0.30, depth_val);
	if (in_river > 0.02) {
		float flow_a = value_noise(vec2(px.x * 0.08 + px.y * 0.05, px.y * 0.07 - t * 1.15));
		float flow_b = value_noise(vec2(px.x * 0.14 - px.y * 0.06 + 4.3, px.y * 0.11 - t * 1.65));
		float shimmer = smoothstep(0.64, 0.90, flow_a * 0.62 + flow_b * 0.38);
		vec3 water_hi = mix(mix(vec3(0.28, 0.42, 0.64), vec3(0.56, 0.38, 0.26), m1), vec3(0.46, 0.22, 0.52), m2);
		col = mix(col, col + water_hi * 0.32, shimmer * in_river * 0.72);

		vec3 e0 = eval_wind_eye(px_board, wind_eye_0, t);
		vec3 e1 = eval_wind_eye(px_board, wind_eye_1, t);
		vec3 e2 = eval_wind_eye(px_board, wind_eye_2, t);
		vec3 e3 = eval_wind_eye(px_board, wind_eye_3, t);
		float eye_e = clamp(length(e0.xy) + length(e1.xy) + length(e2.xy) + length(e3.xy), 0.0, 1.4);
		float eye_c = clamp(e0.z + e1.z + e2.z + e3.z, 0.0, 1.4);
		if (eye_e > 0.06) {
			float rip = step(0.60, (0.5 + 0.5 * sin((px.x * 0.26 + px.y * 0.46) + eye_c * 5.0 - t * 13.0)) * eye_e);
			col = mix(col, vec3(0.52, 0.78, 0.88), rip * in_river * 0.45);
		}
	}

	// 3. Stepped Drifting Cloud Shadows (keeps world and board units locked in one shared sky!)
	float cloud = cloud_shadow_at(px, t);
	col *= mix(vec3(1.0), vec3(0.82, 0.85, 0.94), cloud * 0.55);

	// 4. Depth-Aware Chasm Twilight Mist & NW Siege Dread Pooling Near Spawn
	vec2 board_center = board_origin + vec2(0.0, 3.0 * tile_h);
	vec2 bd = (px_board - board_center) / vec2(max(20.0, tile_w * 3.08), max(36.0, tile_h * 3.1));
	float board_d = abs(bd.x) + abs(bd.y);
	float outside_board = smoothstep(0.84, 1.32, board_d);

	float mist_a = eval_mist_bank(px, t, vec2(0.0074, 0.016), vec2(-0.044, -0.008), vec2(2.1, 7.4), 0.48, 0.84);
	float mist_q = floor(mist_a * 4.0) / 4.0;
	float chasm_w = clamp((1.0 - smoothstep(0.20, 0.56, depth_val)) * 0.78 + outside_board * 0.35, 0.0, 1.0);
	vec3 mist_col = mix(mix(vec3(0.11, 0.13, 0.24), vec3(0.22, 0.14, 0.18), m1), vec3(0.24, 0.08, 0.22), m2);
	col = mix(col, mist_col, mist_q * chasm_w * mix(0.32, 0.48, m2));

	// Creeping The Last Spell Crimson-Violet Siege Mist outside NW Spawn Portal
	vec2 spawn_mist_p = board_origin + vec2(-half_tw * 1.45, half_th * 1.05);
	float sm_rad = length((px_board - spawn_mist_p) / vec2(half_tw * 2.6, half_th * 2.2));
	float sm_outer = (1.0 - smoothstep(0.30, 1.15, sm_rad)) * smoothstep(0.76, 1.18, board_d);
	if (sm_outer > 0.01) {
		float sm_n = floor(eval_mist_bank(px, t, vec2(0.013, 0.024), vec2(-0.038, 0.014), vec2(9.1, 4.3), 0.36, 0.82) * 4.0) / 4.0;
		vec3 siege_col = mix(vec3(0.34, 0.10, 0.38), vec3(0.50, 0.08, 0.24), 0.40 + 0.40 * m2);
		col = mix(col, siege_col, sm_outer * (0.28 + 0.38 * sm_n));
	}

	// 5. Normal-Mapped Warm Corner-Brazier & Dynamic Combat/Overclock Firelight (V = m / (1 + 0.68 * m))
	float m_braz = eval_normal_light(px_board, bg_nrm, brazier_light_0)
	             + eval_normal_light(px_board, bg_nrm, brazier_light_1)
	             + eval_normal_light(px_board, bg_nrm, brazier_light_2)
	             + eval_normal_light(px_board, bg_nrm, brazier_light_3);

	float m_dyn = eval_normal_light(px_board, bg_nrm, fire_light_0)
	            + eval_normal_light(px_board, bg_nrm, fire_light_1)
	            + eval_normal_light(px_board, bg_nrm, fire_light_2)
	            + eval_normal_light(px_board, bg_nrm, fire_light_3);

	if (m_braz > 0.012) {
		float vb = m_braz / (1.0 + 0.58 * m_braz);
		float dither_b = step(bayer * 0.72, clamp(vb * 0.90, 0.0, 1.0));
		vec3 braz_col = mix(vec3(0.78, 0.44, 0.14), vec3(1.0, 0.76, 0.32), smoothstep(0.24, 0.72, vb));
		col += braz_col * mix(vb * 0.24, vb * 0.42, dither_b);
	}

	if (m_dyn > 0.02) {
		float v = m_dyn / (1.0 + 0.68 * m_dyn);
		float dither_hi = step(bayer, clamp(v * 1.04, 0.0, 1.0));
		vec3 fire_col = mix(vec3(0.92, 0.68, 0.28), vec3(0.96, 0.42, 0.22), m2 * 0.42);
		col += fire_col * dither_hi * clamp(v * 0.62, 0.0, 0.72);
	}

	// 6. Subtle Viaduct Rim Aura on Dusk / Eclipse Waves
	float b_u = (board_d - 1.05) / 0.22;
	float rim_band = exp(-(b_u * b_u));
	float rim_pulse = 0.88 + 0.12 * sin(t * 1.8 + px_board.x * 0.028);
	col += vec3(0.76, 0.48, 0.18) * (m1 * (1.0 - m2) * 0.14 * rim_band);
	col += vec3(0.64, 0.16, 0.26) * (m2 * 0.30 * rim_band * rim_pulse);

	// 7. Calm Outer Sanctuary Framing Vignette (keeps focus razor-locked on central 6x6 board)
	vec2 vig_uv = clamp((UV - vec2(0.5)) * 2.0, vec2(-1.0), vec2(1.0));
	float vig_t = max(max(abs(vig_uv.x), abs(vig_uv.y)), length(vig_uv) * 0.72);
	float edge_vig = smoothstep(0.58, 1.12, vig_t);
	col *= mix(1.0, 0.66, edge_vig);

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
	}
}
