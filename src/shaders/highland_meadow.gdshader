shader_type canvas_item;
// SHIFTWARD — Twilight Emerald-Slate Sanctuary Meadow, Moonlit Mountain Stream,
// Sculpted Mossy Basalt Riverbanks, Ancient Viaduct Flagstone Approaches,
// Layered Drifting Volumetric Mist / Cloud Banks, Concentric Bad-North Shoreline Foam,
// Unified Vector Wind Field, World-Locked 4x4 Bayer Firelight & Corner Brazier Glow,
// 2.5D Depth Parallax, and Sanctuary Framing Vignette.
// 100% WebGL2 / GL Compatibility safe (no unguarded pow(), no dynamic loops, edge0 < edge1).

uniform vec2 world_size = vec2(640.0, 360.0);
uniform float sim_time = 0.0;
// 0.0 = Sunlit Morning (W1-2), 1.0 = Golden Tectonic Dusk (W3-4), 2.0 = Obsidian Crimson Eclipse (W5/Boss)
uniform float wave_mood = 0.0;

// Dynamic camera/viaduct projection uniforms (keeps flagstone, stream & rim glow locked to pitch angle!)
uniform vec2 board_origin = vec2(320.0, 39.5);
uniform float tile_w = 78.0;
uniform float tile_h = 35.0;
// Subtle integer-snapped 2.5D depth parallax offset (shifts valley behind viaduct cleanly!)
uniform vec2 camera_parallax = vec2(0.0, 0.0);

// Dynamic Shockwave Wind Eyes: xy = logical pixel pos, z = radius, w = strength (0..1)
uniform vec4 wind_eye_0 = vec4(-999.0, -999.0, 1.0, 0.0);
uniform vec4 wind_eye_1 = vec4(-999.0, -999.0, 1.0, 0.0);
uniform vec4 wind_eye_2 = vec4(-999.0, -999.0, 1.0, 0.0);
uniform vec4 wind_eye_3 = vec4(-999.0, -999.0, 1.0, 0.0);

// Dynamic Fire / Overclock Light Sources: xy = logical pixel pos, z = radius, w = intensity
uniform vec4 fire_light_0 = vec4(-999.0, -999.0, 1.0, 0.0);
uniform vec4 fire_light_1 = vec4(-999.0, -999.0, 1.0, 0.0);
uniform vec4 fire_light_2 = vec4(-999.0, -999.0, 1.0, 0.0);
uniform vec4 fire_light_3 = vec4(-999.0, -999.0, 1.0, 0.0);

// 4 Persistent Corner Sanctuary Fire-Braziers: warm torchlight vs cool twilight valley contrast!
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

// World-locked 4x4 Bayer Ordered Dithering Matrix (Zero shimmer on video compression!)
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

// Scenic diagonal highland mountain stream centerline locked dynamically beneath the viaduct waterfall culvert
float stream_center_x(float y, vec2 bo, float tw, float th) {
	float wf_x = bo.x - tw * 1.475;
	float wf_y = bo.y + th * 4.525 + 53.0;
	float wave_off = sin(y * 0.024 + 0.4) * 20.0 + cos(y * 0.013) * 10.0;
	float wave_ref = sin(wf_y * 0.024 + 0.4) * 20.0 + cos(wf_y * 0.013) * 10.0;
	return wf_x + (wf_y - y) * 0.66 + (wave_off - wave_ref);
}

float stream_half_width(float y) {
	return 27.0 + sin(y * 0.041) * 4.5 + cos(y * 0.019) * 2.4;
}

// Stepped drifting highland cloud shadow field (0.0 = sunlit, 1.0 = inside crisp cloud shadow)
float cloud_shadow_at(vec2 px, float t) {
	vec2 cp = px * 0.0070 + vec2(-t * 0.042, t * 0.016);
	float n = value_noise(cp) * 0.68 + value_noise(cp * 2.05 + vec2(4.7, 1.9)) * 0.32;
	return step(0.62, n);
}

// Broad slow-drifting volumetric valley mist / cloud bank layer (Isle of Arrows benchmark!)
float eval_mist_bank(vec2 px, float t, vec2 scale_xy, vec2 drift, vec2 seed_off, float band_lo, float band_hi) {
	vec2 mp = px * scale_xy + drift * t + seed_off;
	float n1 = value_noise(mp);
	float n2 = value_noise(mp * 1.85 + vec2(6.3, 2.7));
	float fbm = n1 * 0.68 + n2 * 0.32;
	return smoothstep(band_lo, band_hi, fbm);
}

// Evaluate one dynamic shockwave wind eye (returns vec3(wind_x, wind_y, ring_crest))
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
	float inner_depress = (1.0 - smoothstep(r * 0.20, r * 0.92, dist)) * eye.w;
	float w_u = (dist - r * 0.82) / max(5.2, r * 0.22);
	float ring_band = exp(-(w_u * w_u)) * eye.w;
	float ripple = sin(dist * 0.48 - t * 14.0) * 0.5 + 0.5;
	return vec3(swirl * (inner_depress + ring_band * 1.25), ring_band * 1.15 - inner_depress * 0.85 + ring_band * ripple * 0.35);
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

// Ultra-restrained outer-corner sanctuary firefly / dust glint (at most 4-6 soft specks far from board!)
float eval_outer_glint(vec2 px, float t, vec2 cell_sz, vec2 drift, vec2 seed_off, float density_thr) {
	vec2 moved = px + floor(drift * t);
	vec2 cell_id = floor(moved / cell_sz);
	float h = hash21(cell_id + seed_off);
	float alive = step(density_thr, h);
	vec2 local = mod(moved, cell_sz);
	vec2 base_pos = floor(vec2(
		hash21(cell_id + seed_off + vec2(3.7, 9.1)),
		hash21(cell_id + seed_off + vec2(11.3, 2.9))
	) * (cell_sz - vec2(12.0))) + vec2(6.0);
	vec2 bob = floor(vec2(
		sin(t * 0.65 + h * 19.0) * 1.8,
		cos(t * 0.82 + h * 27.0) * 1.4
	));
	vec2 target = clamp(base_pos + bob, vec2(0.0), cell_sz - vec2(1.0));
	float dx = step(abs(local.x - target.x), 0.25);
	float dy = step(abs(local.y - target.y), 0.25);
	float pulse = smoothstep(0.35, 0.95, 0.5 + 0.5 * sin(t * 1.35 + h * 43.0));
	return alive * dx * dy * pulse;
}

void fragment() {
	vec2 px_board = floor(UV * world_size);
	// Integer-snapped parallax keeps every background pixel razor crisp (zero shimmer!)
	vec2 p_off = floor(camera_parallax);
	vec2 px = px_board + p_off;
	float t = sim_time;
	float bayer = bayer4(px);
	float m1 = clamp(wave_mood, 0.0, 1.0);
	float m2 = clamp(wave_mood - 1.0, 0.0, 1.0);
	float half_th = max(4.0, tile_h * 0.5);
	float half_tw = max(4.0, tile_w * 0.5);

	// 1. Unified Vector Wind Field (Rolling Highland Breeze + 4 Live Shockwave Wind Eyes)
	float breeze_phase = px.x * 0.021 + px.y * 0.016 - t * 2.15;
	float breeze_wave = 0.5 + 0.5 * sin(breeze_phase + value_noise(px * 0.024) * 2.0);
	vec2 wind_vec = vec2(1.0, 0.28) * (0.42 + 0.68 * breeze_wave);
	float eye_crest = 0.0;
	float eye_energy = 0.0;

	vec3 e0 = eval_wind_eye(px_board, wind_eye_0, t);
	vec3 e1 = eval_wind_eye(px_board, wind_eye_1, t);
	vec3 e2 = eval_wind_eye(px_board, wind_eye_2, t);
	vec3 e3 = eval_wind_eye(px_board, wind_eye_3, t);
	wind_vec += e0.xy + e1.xy + e2.xy + e3.xy;
	eye_crest = clamp(e0.z + e1.z + e2.z + e3.z, -1.0, 1.35);
	eye_energy = clamp(length(e0.xy) + length(e1.xy) + length(e2.xy) + length(e3.xy), 0.0, 1.5);

	// 2. Strict Water Mask: Zero grass in water, zero water on banks!
	float scx = stream_center_x(px.y, board_origin, tile_w, tile_h);
	float shw = stream_half_width(px.y);
	float bank_jitter = (value_noise(floor(px * 0.107) + vec2(1.7, 3.3)) - 0.5) * 6.6;
	float sdist = abs(px.x - scx) + bank_jitter;
	float in_water = step(sdist, shw);
	float water_depth = clamp(1.0 - sdist / max(1.0, shw), 0.0, 1.0);
	float on_bank = step(shw, sdist) * step(sdist, shw + 6.5);

	// 3. Stepped Drifting Cloud Shadow
	float cloud = cloud_shadow_at(px, t);

	vec3 col = vec3(0.0);

	if (in_water > 0.5) {
		// === 5-LAYER MOONLIT MOUNTAIN STREAM WITH CONCENTRIC SHORELINE FOAM ===
		vec2 peb_cell = floor(px / vec2(7.5, 4.5));
		float peb_h = hash21(peb_cell + vec2(2.3, 4.1));
		vec2 peb_local = fract(px / vec2(7.5, 4.5)) - 0.5;
		float is_pebble = step(length(peb_local), 0.34) * step(0.56, peb_h);

		vec3 col_deep = mix(mix(vec3(0.039, 0.102, 0.141), vec3(0.055, 0.064, 0.102), m1), vec3(0.028, 0.032, 0.078), m2);
		vec3 col_mid = mix(mix(vec3(0.070, 0.178, 0.228), vec3(0.110, 0.114, 0.145), m1), vec3(0.058, 0.058, 0.120), m2);
		vec3 col_shallow = mix(mix(vec3(0.112, 0.262, 0.314), vec3(0.185, 0.165, 0.162), m1), vec3(0.106, 0.088, 0.162), m2);
		vec3 col_peb_dark = mix(mix(vec3(0.062, 0.112, 0.135), vec3(0.080, 0.078, 0.095), m1), vec3(0.044, 0.042, 0.088), m2);
		vec3 col_peb_warm = mix(mix(vec3(0.135, 0.222, 0.242), vec3(0.220, 0.176, 0.140), m1), vec3(0.106, 0.092, 0.156), m2);

		float deep_blend = smoothstep(0.18, 0.44, water_depth);
		float core_blend = smoothstep(0.56, 0.80, water_depth);
		col = mix(col_shallow, col_mid, deep_blend);
		col = mix(col, col_deep, core_blend);
		vec3 peb_col = mix(col_peb_warm, col_peb_dark, smoothstep(0.28, 0.64, water_depth));
		col = mix(col, peb_col, is_pebble * mix(0.36, 0.22, water_depth));

		// Smooth silky downstream moonlit ripples
		float flow_x = (px.x - scx) * 0.175;
		float flow_y = px.y * 0.064 - t * 1.35;
		float streak_a = value_noise(vec2(flow_x, flow_y));
		float streak_b = value_noise(vec2(flow_x * 1.7 + 4.3, flow_y * 1.3 - 1.9));
		float streak_line = smoothstep(0.68, 0.90, streak_a * 0.65 + streak_b * 0.35);
		float fine_ripple = step(0.68, sin(px.y * 0.23 - t * 1.9 + streak_a * 4.8 + (px.x - scx) * 0.047));
		vec3 streak_col = mix(mix(vec3(0.36, 0.56, 0.62), vec3(0.62, 0.44, 0.26), m1), vec3(0.36, 0.24, 0.44), m2);
		float in_stream_body = smoothstep(0.14, 0.32, water_depth);
		col = mix(col, streak_col, streak_line * in_stream_body * 0.32);
		col = mix(col, streak_col, fine_ripple * streak_line * in_stream_body * 0.20);

		// Soft pale-gold moonlit reflection on the upper gorge bend
		float moon_v = (1.0 - smoothstep(15.0, 138.0, px.y)) * smoothstep(0.24, 0.72, water_depth);
		float moon_wave = value_noise(vec2((px.x - scx) * 0.11, px.y * 0.095 - t * 0.8));
		float moon_band = smoothstep(0.58, 0.84, moon_wave) * moon_v;
		vec3 moon_col = mix(mix(vec3(0.68, 0.76, 0.72), vec3(0.76, 0.56, 0.32), m1), vec3(0.44, 0.32, 0.54), m2);
		col = mix(col, moon_col, moon_band * 0.28);

		// Bad North concentric shoreline foam ripples along mossy basalt banks!
		float shore_n = value_noise(vec2(px.y * 0.08, px.x * 0.055 - t * 0.25)) * 0.08;
		float foam_outer = step(water_depth, 0.095 + 0.025 * sin(px.y * 0.175 - t * 2.1));
		float ripple_phase = sin((water_depth + shore_n) * 30.0 + t * 1.9);
		float foam_ring1 = smoothstep(0.78, 0.96, ripple_phase) * step(0.10, water_depth) * (1.0 - smoothstep(0.18, 0.30, water_depth));
		float foam_ring2 = smoothstep(0.84, 0.98, sin((water_depth + shore_n) * 26.0 + t * 1.5 - 2.1)) * step(0.20, water_depth) * (1.0 - smoothstep(0.32, 0.44, water_depth));
		vec3 foam_col = mix(mix(vec3(0.52, 0.76, 0.80), vec3(0.66, 0.52, 0.38), m1), vec3(0.48, 0.34, 0.54), m2);
		vec3 foam_soft_col = mix(mix(vec3(0.32, 0.52, 0.58), vec3(0.52, 0.40, 0.30), m1), vec3(0.36, 0.26, 0.44), m2);
		col = mix(col, foam_col, foam_outer * 0.58);
		col = mix(col, foam_soft_col, foam_ring1 * 0.46);
		col = mix(col, foam_soft_col, foam_ring2 * 0.26);

		// Dynamic Wind-Eye Concentric Silky Ripples
		vec3 ripple_col = mix(mix(vec3(0.48, 0.72, 0.78), vec3(0.82, 0.64, 0.40), m1), vec3(0.60, 0.46, 0.72), m2);
		if (eye_energy > 0.08) {
			float ripple_wave = 0.5 + 0.5 * sin((px.x * 0.30 + px.y * 0.50) + eye_crest * 6.0 - t * 14.0);
			float ripple_mask = step(0.62, ripple_wave * eye_energy);
			col = mix(col, ripple_col, ripple_mask * 0.54);
		}

		vec3 water_cloud_tint = mix(mix(vec3(0.70, 0.78, 0.88), vec3(0.66, 0.62, 0.76), m1), vec3(0.66, 0.62, 0.78), m2);
		col *= mix(vec3(1.0), water_cloud_tint, cloud);
	} else if (on_bank > 0.5) {
		// Sculpted dark mossy basalt cliff banks
		float bank_t = clamp((sdist - shw) / 6.5, 0.0, 1.0);
		vec2 boulder_id = floor(px / vec2(6.0, 4.5));
		float bh = hash21(boulder_id + vec2(3.1, 8.7));
		float rock_n = value_noise(px * 0.145 + vec2(1.4, 5.9));
		vec3 b_slate = mix(mix(vec3(0.078, 0.102, 0.138), vec3(0.106, 0.094, 0.102), m1), vec3(0.052, 0.050, 0.094), m2);
		vec3 b_hi = mix(mix(vec3(0.142, 0.184, 0.230), vec3(0.198, 0.162, 0.136), m1), vec3(0.102, 0.088, 0.150), m2);
		vec3 b_moss = mix(mix(vec3(0.102, 0.205, 0.182), vec3(0.150, 0.126, 0.098), m1), vec3(0.064, 0.058, 0.114), m2);
		float is_upper_side = step(px.x, scx) * 0.22 + smoothstep(0.45, 0.85, rock_n) * 0.65;
		col = mix(b_slate, b_hi, clamp(is_upper_side * step(0.32, bh), 0.0, 1.0));
		float moss_mask = smoothstep(0.52, 0.86, bank_t) * step(0.38, rock_n);
		col = mix(col, b_moss, moss_mask * 0.85);
		col *= mix(0.66, 1.0, smoothstep(0.0, 0.34, bank_t));
		vec3 bank_cloud_tint = mix(mix(vec3(0.70, 0.76, 0.84), vec3(0.66, 0.62, 0.72), m1), vec3(0.66, 0.62, 0.74), m2);
		col *= mix(vec3(1.0), bank_cloud_tint, cloud);
	} else {
		// === CALM TWILIGHT EMERALD-SLATE SANCTUARY MEADOW (Low-Frequency Organic Contours!) ===
		float col_phase = floor(hash21(vec2(floor(px.x * 0.34), 1.0)) * 3.0);
		float blade_row = mod(px.y + col_phase, 3.0);
		vec2 sway_px = px - floor(wind_vec * (blade_row * 0.62));

		float macro_hill = value_noise(px * 0.0107 + vec2(3.1, 7.4));
		float med_contour = value_noise(px * 0.028 + vec2(11.3, 2.7));
		float soft_patch = value_noise(sway_px * 0.064 + vec2(5.2, 8.9));
		float micro_tuft = hash21(floor(sway_px / vec2(3.0, 1.5)) + vec2(17.1, 4.3));

		vec3 c_root_dark = mix(mix(vec3(0.052, 0.106, 0.112), vec3(0.066, 0.072, 0.092), m1), vec3(0.034, 0.038, 0.074), m2);
		vec3 c_teal_back = mix(mix(vec3(0.046, 0.094, 0.118), vec3(0.056, 0.064, 0.094), m1), vec3(0.028, 0.034, 0.070), m2);
		vec3 c_mid_green = mix(mix(vec3(0.086, 0.168, 0.158), vec3(0.138, 0.118, 0.100), m1), vec3(0.064, 0.060, 0.116), m2);
		vec3 c_lit_green = mix(mix(vec3(0.136, 0.242, 0.214), vec3(0.224, 0.172, 0.122), m1), vec3(0.104, 0.082, 0.156), m2);
		vec3 c_kajiya_gold = mix(mix(vec3(0.420, 0.378, 0.222), vec3(0.640, 0.430, 0.190), m1), vec3(0.520, 0.190, 0.230), m2);

		float contour = macro_hill * 0.56 + med_contour * 0.30 + soft_patch * 0.14;
		float mid_t = smoothstep(0.30, 0.54, contour);
		float hi_t = smoothstep(0.60, 0.80, contour);
		col = mix(c_root_dark, c_mid_green, mid_t);
		col = mix(col, c_lit_green, hi_t);
		float rim_step = step(0.47, contour) * step(contour, 0.495);
		col = mix(col, c_root_dark, rim_step * 0.24);

		// Very soft sparse texture variation (calm matte ground vs high-contrast viaduct!)
		float tuft_lit = step(0.88, micro_tuft) * step(1.5, blade_row);
		col = mix(col, c_lit_green, tuft_lit * 0.10);

		float bank_ao = smoothstep(shw + 6.5, shw + 33.0, sdist);
		col *= mix(0.76, 1.0, bank_ao);

		// Ancient Weathered Mossy Flagstone Viaduct Approaches (locked to live board_origin, tile_w & tile_h!)
		vec2 rel_b = px_board - board_origin;
		float g_fx = (rel_b.x / half_tw + rel_b.y / half_th) * 0.5;
		float g_fy = (rel_b.y / half_th - rel_b.x / half_tw) * 0.5;
		float app_noise = (value_noise(vec2(g_fx, g_fy) * 1.25 + vec2(3.7, 9.2)) - 0.5) * 0.90;
		float nw_away = max(0.0, -g_fx);
		float se_away = max(0.0, g_fx - 6.0);
		float nw_half_w = max(0.35, 1.38 - nw_away * 0.32);
		float se_half_w = max(0.35, 1.38 - se_away * 0.32);
		float nw_dist = length(vec2(max(0.0, max(g_fx + 0.05, -2.55 - g_fx)), max(0.0, abs(g_fy - 3.0) - nw_half_w) * 1.25));
		float se_dist = length(vec2(max(0.0, max(5.95 - g_fx, g_fx - 8.55)), max(0.0, abs(g_fy - 3.0) - se_half_w) * 1.25));
		float in_nw = (1.0 - smoothstep(0.0, 1.28, nw_dist + nw_away * 0.48 + max(0.0, app_noise)));
		float in_se = (1.0 - smoothstep(0.0, 1.28, se_dist + se_away * 0.48 + max(0.0, app_noise)));
		float on_approach = clamp(in_nw + in_se, 0.0, 1.0);
		if (on_approach > 0.02) {
			vec2 uv_warp = (vec2(
				value_noise(vec2(g_fx, g_fy) * 2.1 + vec2(1.3, 4.7)),
				value_noise(vec2(g_fx, g_fy) * 2.1 + vec2(8.2, 2.5))
			) - 0.5) * 0.24;
			vec2 tile_uv = vec2(g_fx * 2.0, g_fy * 2.0) + uv_warp;
			vec2 st_id = floor(tile_uv);
			float stagger = step(0.5, mod(st_id.y, 2.0)) * 0.5;
			vec2 tile_uv_s = vec2(tile_uv.x + stagger, tile_uv.y);
			vec2 st_id_s = floor(tile_uv_s);
			vec2 st_f_s = fract(tile_uv_s);
			float st_hash = hash21(st_id_s + vec2(6.4, 2.1));
			float rock_var = value_noise(vec2(g_fx, g_fy) * 4.5 + vec2(5.1, 2.3));
			float stone_d = length(max(abs(st_f_s - vec2(0.5)) - vec2(0.30, 0.26), vec2(0.0)));
			float stone_body = 1.0 - smoothstep(0.04, 0.19, stone_d);
			vec3 flag_dark = mix(mix(vec3(0.084, 0.114, 0.150), vec3(0.114, 0.100, 0.094), m1), vec3(0.056, 0.054, 0.090), m2);
			vec3 flag_lit = mix(mix(vec3(0.128, 0.166, 0.208), vec3(0.170, 0.142, 0.122), m1), vec3(0.092, 0.084, 0.128), m2);
			vec3 flag_moss = mix(c_root_dark, flag_dark, 0.32);
			vec3 stone_c = mix(flag_dark, flag_lit, clamp(st_hash * 0.65 + rock_var * 0.35, 0.0, 1.0));
			float bevel_hi = (1.0 - smoothstep(0.12, 0.34, st_f_s.y)) * stone_body * 0.07;
			stone_c += vec3(bevel_hi * 0.72, bevel_hi * 0.80, bevel_hi * 0.90);
			vec3 flag_c = mix(flag_moss, stone_c, stone_body * 0.86);
			float path_blend = smoothstep(0.04, 0.78, on_approach) * (0.58 + 0.32 * smoothstep(0.22, 0.82, rock_var));
			col = mix(col, flag_c, path_blend);
		}

		// Rolling Breeze + Dynamic Wind Eye Restrained Warm Lantern-Gold Crests
		float kajiya_signal = breeze_wave * 0.50 + eye_crest * 0.84;
		if (eye_crest < -0.25) {
			float flat_m = step(bayer * 0.78, clamp(-eye_crest, 0.0, 1.0));
			col = mix(col, c_teal_back, flat_m * 0.72);
		} else if (kajiya_signal > 0.80 && blade_row >= 1.0) {
			float crest_m = step(bayer * 0.68, clamp((kajiya_signal - 0.78) * 1.8, 0.0, 1.0));
			col = mix(col, c_kajiya_gold, crest_m * 0.44 * (1.0 - on_approach * 0.88));
		}

		// Very sparse muted wildflower tufts strictly in outer meadow banks (zero confetti!)
		vec2 flw_cell = floor(sway_px / vec2(9.0, 7.5));
		float flw_seed = hash21(flw_cell + vec2(19.3, 47.1));
		vec2 in_cl = mod(sway_px, vec2(9.0, 7.5));
		if (on_approach < 0.25 && flw_seed > 0.986 && in_cl.x >= 3.0 && in_cl.x <= 5.0 && in_cl.y >= 2.0 && in_cl.y < 4.0) {
			vec3 flw_col = vec3(0.56, 0.48, 0.34);
			if (flw_seed > 0.994) {
				flw_col = vec3(0.68, 0.62, 0.54);
			}
			flw_col = mix(flw_col, flw_col * vec3(1.04, 0.82, 0.62), m1);
			flw_col = mix(flw_col, vec3(0.42, 0.22, 0.34), m2);
			col = mix(col, flw_col, 0.52);
		}

		vec3 grass_cloud_tint = mix(mix(vec3(0.68, 0.75, 0.84), vec3(0.64, 0.60, 0.70), m1), vec3(0.64, 0.60, 0.74), m2);
		col *= mix(vec3(1.0), grass_cloud_tint, cloud);
	}

	// 4. Broad Volumetric Drifting Twilight Mist / Cloud Banks (Isle of Arrows atmospheric depth!)
	// Computes board diamond distance dynamically from live board_origin, tile_w & tile_h!
	vec2 board_center = board_origin + vec2(0.0, 3.0 * tile_h);
	vec2 bd = (px_board - board_center) / vec2(max(20.0, tile_w * 3.08), max(36.0, tile_h * 3.1));
	float board_d = abs(bd.x) + abs(bd.y);
	float outside_board = smoothstep(0.84, 1.32, board_d);

	// 2 gentle stepped pixel-art drifting mist ribbons strongest in outer chasm & under viaduct base
	float mist_a = eval_mist_bank(px, t, vec2(0.0074, 0.016), vec2(-0.048, -0.008), vec2(2.1, 7.4), 0.50, 0.82);
	float mist_b = eval_mist_bank(px, t, vec2(0.012, 0.024), vec2(0.034, -0.012), vec2(15.7, 3.2), 0.56, 0.86);
	// Quantize softly into broad painterly steps (zero noisy grain!)
	float mist_q_a = floor(mist_a * 4.0) / 4.0;
	float mist_q_b = floor(mist_b * 3.0) / 3.0;
	float chasm_weight = clamp(outside_board * 0.88 + smoothstep(board_center.y + tile_h * 2.2, board_center.y + tile_h * 4.4, px_board.y) * 0.55, 0.0, 1.0);
	float mist_strength = clamp((mist_q_a * 0.62 + mist_q_b * 0.38) * chasm_weight, 0.0, 1.0);
	vec3 mist_col = mix(
		mix(vec3(0.118, 0.212, 0.258), vec3(0.240, 0.168, 0.132), m1),
		vec3(0.195, 0.102, 0.215),
		m2
	);
	col = mix(col, mist_col, mist_strength * mix(0.46, 0.52, m2));

	// 5. Dynamic Firelight / Overclock Glow (V = m / (1 + 0.68 * m)) + 4 Persistent Corner Braziers!
	float m_dyn = eval_firelight(px_board, fire_light_0)
	            + eval_firelight(px_board, fire_light_1)
	            + eval_firelight(px_board, fire_light_2)
	            + eval_firelight(px_board, fire_light_3);

	float m_braz = eval_firelight(px_board, brazier_light_0)
	             + eval_firelight(px_board, brazier_light_1)
	             + eval_firelight(px_board, brazier_light_2)
	             + eval_firelight(px_board, brazier_light_3);

	if (m_braz > 0.015) {
		float vb = m_braz / (1.0 + 0.68 * m_braz);
		float dither_b = step(bayer * 0.72, clamp(vb * 0.88, 0.0, 1.0));
		vec3 braz_col = mix(vec3(0.70, 0.40, 0.14), vec3(0.92, 0.68, 0.26), smoothstep(0.28, 0.76, vb));
		col = mix(col, braz_col, mix(vb * 0.20, vb * 0.34, dither_b));
	}

	if (m_dyn > 0.02) {
		float v = m_dyn / (1.0 + 0.68 * m_dyn);
		float dither_hi = step(bayer, clamp(v * 1.04, 0.0, 1.0));
		float dither_core = step(bayer, clamp((v - 0.52) * 1.85, 0.0, 1.0));
		vec3 fire_lo = mix(vec3(0.88, 0.66, 0.26), vec3(0.86, 0.36, 0.18), m2 * 0.45);
		vec3 honey_gold = mix(fire_lo, vec3(0.98, 0.86, 0.50), dither_core);
		float root_keep = (in_water < 0.5 && mod(px.y, 3.0) < 0.5) ? 0.45 : mix(0.82, 0.90, m2);
		col = mix(col, honey_gold, dither_hi * root_keep * clamp(v * 1.08, 0.0, 1.0));
	}

	// 6. Restrained Dusk / Eclipse Viaduct Rim Glow
	float b_u = (board_d - 1.06) / 0.22;
	float rim_band = exp(-(b_u * b_u));
	float rim_pulse = 0.88 + 0.12 * sin(t * 1.8 + px_board.x * 0.028 + px_board.y * 0.019);
	float rim_dither = step(bayer * 0.68, rim_band * rim_pulse);
	vec3 dusk_rim = vec3(0.76, 0.48, 0.18) * (m1 * (1.0 - m2) * 0.16 * rim_band);
	vec3 eclipse_rim = mix(vec3(0.58, 0.12, 0.18), vec3(0.82, 0.34, 0.16), rim_dither) * (m2 * 0.36 * rim_band * rim_pulse);
	col += dusk_rim + eclipse_rim;

	// 7. Outer-Corner Sanctuary Glints ONLY (4-6 ultra-soft gold glints far outside the 6x6 board!)
	vec2 vig_uv = clamp((UV - vec2(0.5)) * 2.0, vec2(-1.0), vec2(1.0));
	float corner_d = length(vig_uv) * 0.72;
	float outer_only = smoothstep(0.68, 0.96, corner_d) * smoothstep(1.36, 1.75, board_d);
	if (outer_only > 0.01) {
		float glint_a = eval_outer_glint(px, t, vec2(144.0, 114.0), vec2(-3.3, -1.2), vec2(5.1, 13.7), 0.76);
		vec3 glint_col = mix(mix(vec3(0.82, 0.72, 0.44), vec3(0.86, 0.62, 0.30), m1), vec3(0.76, 0.36, 0.42), m2);
		col = mix(col, glint_col, glint_a * outer_only * 0.42);
	}

	// 8. Calm Sanctuary Framing Vignette (outer perimeter softly grounds the hero citadel!)
	float edge_d = max(abs(vig_uv.x), abs(vig_uv.y));
	float vig_t = max(edge_d, corner_d);
	float edge_vig = smoothstep(0.60, 1.12, vig_t);
	col *= mix(1.0, 0.68, edge_vig);

	COLOR = vec4(col, 1.0);
}
