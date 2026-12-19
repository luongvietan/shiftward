shader_type canvas_item;
// SHIFTWARD — Twilight Emerald-Slate Sanctuary Meadow, Moonlit Mountain Stream,
// Sculpted Mossy Basalt Riverbanks, Ancient Viaduct Flagstone Approaches,
// Unified Vector Wind Field (restrained antique-gold crests + silky water ripples),
// Stepped Cloud Shadows, World-Locked 4x4 Bayer Firelight (V = m / (1 + 0.68 * m)),
// and Sanctuary Framing Vignette.
// 100% WebGL2 / GL Compatibility safe (every smoothstep keeps edge0 < edge1).

uniform vec2 world_size = vec2(426.0, 240.0);
uniform float sim_time = 0.0;
// 0.0 = Sunlit Morning (W1-2), 1.0 = Golden Tectonic Dusk (W3-4), 2.0 = Obsidian Crimson Eclipse (W5/Boss)
uniform float wave_mood = 0.0;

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

// Scenic diagonal highland mountain stream centerline (flows from upper-right under the bastion to lower-left)
float stream_center_x(float y) {
	return 118.0 + (240.0 - y) * 0.66 + sin(y * 0.036 + 0.4) * 14.0 + cos(y * 0.019) * 7.0;
}

float stream_half_width(float y) {
	return 17.5 + sin(y * 0.062) * 3.2 + cos(y * 0.029) * 1.8;
}

// Stepped drifting highland cloud shadow field (0.0 = sunlit, 1.0 = inside crisp cloud shadow)
float cloud_shadow_at(vec2 px, float t) {
	vec2 cp = px * 0.0115 + vec2(-t * 0.055, t * 0.022);
	float n = value_noise(cp) * 0.68 + value_noise(cp * 2.15 + vec2(4.7, 1.9)) * 0.32;
	return step(0.61, n);
}

// Evaluate one dynamic shockwave wind eye (returns vec3(wind_x, wind_y, ring_crest))
vec3 eval_wind_eye(vec2 px, vec4 eye, float t) {
	if (eye.w <= 0.005) {
		return vec3(0.0);
	}
	vec2 dvec = px - eye.xy;
	// Isometric 2:1 squash so wind eyes feel circular on the 2.5D ground plane
	vec2 iso_d = vec2(dvec.x, dvec.y * 1.85);
	float dist = length(iso_d);
	float r = max(1.0, eye.z);
	if (dist > r * 1.6) {
		return vec3(0.0);
	}
	vec2 dir = dist > 0.01 ? (iso_d / dist) : vec2(1.0, 0.0);
	// Counter-rotating tangential + radial gust
	vec2 swirl = vec2(-dir.y, dir.x) * 0.42 + dir * 0.88;
	float inner_depress = (1.0 - smoothstep(r * 0.20, r * 0.92, dist)) * eye.w;
	float w_u = (dist - r * 0.82) / max(3.5, r * 0.22);
	float ring_band = exp(-(w_u * w_u)) * eye.w;
	float ripple = sin(dist * 0.72 - t * 14.0) * 0.5 + 0.5;
	return vec3(swirl * (inner_depress + ring_band * 1.25), ring_band * 1.15 - inner_depress * 0.85 + ring_band * ripple * 0.35);
}

float eval_firelight(vec2 px, vec4 fl) {
	if (fl.w <= 0.005) {
		return 0.0;
	}
	vec2 d = (px - fl.xy) * vec2(1.0, 1.75);
	float dist = length(d);
	float r = max(1.0, fl.z);
	float falloff = clamp(1.0 - dist / r, 0.0, 1.0);
	return falloff * falloff * fl.w;
}

// Sparse world-grid airborne sunlit pollen mote / highland petal (1px, integer-snapped, zero shimmer)
float eval_ambient_mote(vec2 px, float t, vec2 cell_sz, vec2 drift, vec2 seed_off, float density_thr) {
	vec2 moved = px + floor(drift * t);
	vec2 cell_id = floor(moved / cell_sz);
	float h = hash21(cell_id + seed_off);
	float alive = step(density_thr, h);
	vec2 local = mod(moved, cell_sz);
	vec2 base_pos = floor(vec2(
		hash21(cell_id + seed_off + vec2(3.7, 9.1)),
		hash21(cell_id + seed_off + vec2(11.3, 2.9))
	) * (cell_sz - vec2(4.0))) + vec2(2.0);
	// Gentle integer-snapped breeze bob inside the cell
	vec2 bob = floor(vec2(
		sin(t * 1.15 + h * 19.0) * 1.2,
		cos(t * 1.45 + h * 27.0) * 1.1
	));
	vec2 target = clamp(base_pos + bob, vec2(0.0), cell_sz - vec2(1.0));
	float dx = step(abs(local.x - target.x), 0.25);
	float dy = step(abs(local.y - target.y), 0.25);
	float twinkle = 0.65 + 0.35 * sin(t * 2.1 + h * 31.0);
	return alive * dx * dy * twinkle;
}

void fragment() {
	vec2 px = floor(UV * world_size);
	float t = sim_time;
	float bayer = bayer4(px);
	float m1 = clamp(wave_mood, 0.0, 1.0);
	float m2 = clamp(wave_mood - 1.0, 0.0, 1.0);

	// 1. Unified Vector Wind Field (Rolling Spring Breeze + 4 Live Shockwave Wind Eyes)
	float breeze_phase = px.x * 0.036 + px.y * 0.028 - t * 2.55;
	float breeze_wave = 0.5 + 0.5 * sin(breeze_phase + value_noise(px * 0.04) * 2.2);
	vec2 wind_vec = vec2(1.0, 0.32) * (0.45 + 0.75 * breeze_wave);
	float eye_crest = 0.0;
	float eye_energy = 0.0;

	vec3 e0 = eval_wind_eye(px, wind_eye_0, t);
	vec3 e1 = eval_wind_eye(px, wind_eye_1, t);
	vec3 e2 = eval_wind_eye(px, wind_eye_2, t);
	vec3 e3 = eval_wind_eye(px, wind_eye_3, t);
	wind_vec += e0.xy + e1.xy + e2.xy + e3.xy;
	eye_crest = clamp(e0.z + e1.z + e2.z + e3.z, -1.0, 1.35);
	eye_energy = clamp(length(e0.xy) + length(e1.xy) + length(e2.xy) + length(e3.xy), 0.0, 1.5);

	// 2. Strict Water Mask: Zero grass in water, zero water on banks!
	float scx = stream_center_x(px.y);
	float shw = stream_half_width(px.y);
	// Quantized rocky bank jitter so shoreline is crisp sculpted pixel-art basalt
	float bank_jitter = (value_noise(floor(px * 0.16) + vec2(1.7, 3.3)) - 0.5) * 4.8;
	float sdist = abs(px.x - scx) + bank_jitter;
	float in_water = step(sdist, shw);
	float water_depth = clamp(1.0 - sdist / max(1.0, shw), 0.0, 1.0);
	float on_bank = step(shw, sdist) * step(sdist, shw + 4.5);

	// 3. Stepped Drifting Cloud Shadow
	float cloud = cloud_shadow_at(px, t);

	vec3 col = vec3(0.0);

	if (in_water > 0.5) {
		// === 5-LAYER MOONLIT MOUNTAIN STREAM ===
		// Layer 1 & 2: Deep slate-indigo channel + subtle submerged basalt stones
		vec2 peb_cell = floor(px / vec2(5.0, 3.0));
		float peb_h = hash21(peb_cell + vec2(2.3, 4.1));
		vec2 peb_local = fract(px / vec2(5.0, 3.0)) - 0.5;
		float is_pebble = step(length(peb_local), 0.34) * step(0.52, peb_h);

		vec3 col_deep = mix(mix(vec3(0.043, 0.110, 0.149), vec3(0.058, 0.068, 0.105), m1), vec3(0.032, 0.036, 0.082), m2);
		vec3 col_mid = mix(mix(vec3(0.075, 0.188, 0.239), vec3(0.115, 0.120, 0.150), m1), vec3(0.062, 0.062, 0.125), m2);
		vec3 col_shallow = mix(mix(vec3(0.118, 0.275, 0.329), vec3(0.195, 0.175, 0.170), m1), vec3(0.112, 0.092, 0.168), m2);
		vec3 col_peb_dark = mix(mix(vec3(0.068, 0.118, 0.142), vec3(0.085, 0.082, 0.100), m1), vec3(0.048, 0.046, 0.092), m2);
		vec3 col_peb_warm = mix(mix(vec3(0.145, 0.235, 0.255), vec3(0.240, 0.190, 0.150), m1), vec3(0.115, 0.098, 0.165), m2);

		float deep_blend = smoothstep(0.18, 0.44, water_depth);
		float core_blend = smoothstep(0.56, 0.80, water_depth);
		col = mix(col_shallow, col_mid, deep_blend);
		col = mix(col, col_deep, core_blend);
		vec3 peb_col = mix(col_peb_warm, col_peb_dark, smoothstep(0.28, 0.64, water_depth));
		col = mix(col, peb_col, is_pebble * mix(0.42, 0.26, water_depth));

		// Layer 3: Slender silky downstream moonlit ripples (zero blocky squares!)
		float flow_x = (px.x - scx) * 0.28;
		float flow_y = px.y * 0.10 - t * 1.45;
		float streak_a = value_noise(vec2(flow_x, flow_y));
		float streak_b = value_noise(vec2(flow_x * 1.8 + 4.3, flow_y * 1.35 - 1.9));
		float streak_line = smoothstep(0.66, 0.88, streak_a * 0.65 + streak_b * 0.35);
		float fine_ripple = step(0.64, sin(px.y * 0.38 - t * 2.1 + streak_a * 5.2 + (px.x - scx) * 0.08));
		vec3 streak_col = mix(mix(vec3(0.36, 0.56, 0.62), vec3(0.64, 0.46, 0.28), m1), vec3(0.38, 0.26, 0.46), m2);
		float in_stream_body = smoothstep(0.12, 0.30, water_depth);
		col = mix(col, streak_col, streak_line * in_stream_body * 0.36);
		col = mix(col, streak_col, fine_ripple * streak_line * in_stream_body * 0.24);

		// Soft pale-gold moonlit reflection shimmer on the upper gorge water bend
		float moon_v = (1.0 - smoothstep(10.0, 96.0, px.y)) * smoothstep(0.22, 0.72, water_depth);
		float moon_wave = value_noise(vec2((px.x - scx) * 0.18, px.y * 0.16 - t * 0.9));
		float moon_band = smoothstep(0.56, 0.82, moon_wave) * moon_v;
		vec3 moon_col = mix(mix(vec3(0.72, 0.78, 0.72), vec3(0.78, 0.58, 0.34), m1), vec3(0.46, 0.34, 0.58), m2);
		col = mix(col, moon_col, moon_band * 0.34);

		// Layer 4: Delicate bank mist foam + sparse calm moonlit wave glints
		float foam_edge = step(water_depth, 0.12 + 0.03 * sin(px.y * 0.30 - t * 3.2));
		float crest_noise = value_noise(floor(px / vec2(4.0, 3.0)) + vec2(2.1, 5.7));
		float crest_phase = 0.5 + 0.5 * sin(px.y * 0.38 - t * 2.2 + crest_noise * 4.2 + (px.x - scx) * 0.09);
		float in_crest = smoothstep(0.58, 0.94, crest_phase) * step(0.12, water_depth);
		float g_seed = hash21(px + vec2(7.3, 13.7));
		float g_twinkle = 0.5 + 0.5 * sin(t * (2.0 + g_seed * 2.2) + g_seed * 41.0);
		float sunlit = mix(1.0 - cloud, max(1.0 - cloud, 0.68), m2);
		float glint_core = step(0.972, g_seed) * step(0.84, g_twinkle * in_crest) * sunlit;
		float glint_soft = step(0.946, g_seed) * step(0.70, g_twinkle * in_crest) * sunlit * (1.0 - glint_core);
		vec3 foam_col = mix(mix(vec3(0.36, 0.56, 0.62), vec3(0.58, 0.46, 0.34), m1), vec3(0.42, 0.30, 0.48), m2);
		vec3 glint_soft_col = mix(mix(vec3(0.72, 0.78, 0.72), vec3(0.78, 0.58, 0.34), m1), vec3(0.62, 0.38, 0.56), m2);
		vec3 glint_core_col = mix(mix(vec3(0.92, 0.88, 0.74), vec3(0.94, 0.78, 0.50), m1), vec3(0.86, 0.56, 0.62), m2);
		col = mix(col, foam_col, foam_edge * 0.48);
		col = mix(col, glint_soft_col, glint_soft * 0.44);
		col = mix(col, glint_core_col, glint_core * 0.72);

		// Layer 5: Dynamic Wind-Eye Concentric Silky Ripples
		vec3 ripple_col = mix(mix(vec3(0.48, 0.72, 0.78), vec3(0.82, 0.64, 0.40), m1), vec3(0.60, 0.46, 0.72), m2);
		if (eye_energy > 0.08) {
			float ripple_wave = 0.5 + 0.5 * sin((px.x * 0.45 + px.y * 0.75) + eye_crest * 6.0 - t * 14.0);
			float ripple_mask = step(0.60, ripple_wave * eye_energy);
			col = mix(col, ripple_col, ripple_mask * 0.58);
		}

		// Cloud shadow cools stream into deeper twilight slate-indigo
		vec3 water_cloud_tint = mix(mix(vec3(0.68, 0.76, 0.86), vec3(0.64, 0.60, 0.74), m1), vec3(0.64, 0.60, 0.76), m2);
		col *= mix(vec3(1.0), water_cloud_tint, cloud);
	} else if (on_bank > 0.5) {
		// Sculpted dark mossy basalt cliff banks (widened to 4.5px)
		float bank_t = clamp((sdist - shw) / 4.5, 0.0, 1.0);
		vec2 boulder_id = floor(px / vec2(4.0, 3.0));
		float bh = hash21(boulder_id + vec2(3.1, 8.7));
		float rock_n = value_noise(px * 0.22 + vec2(1.4, 5.9));
		vec3 b_slate = mix(mix(vec3(0.082, 0.106, 0.141), vec3(0.110, 0.098, 0.105), m1), vec3(0.055, 0.052, 0.098), m2);
		vec3 b_hi = mix(mix(vec3(0.145, 0.188, 0.235), vec3(0.205, 0.168, 0.140), m1), vec3(0.105, 0.090, 0.155), m2);
		vec3 b_moss = mix(mix(vec3(0.106, 0.212, 0.188), vec3(0.155, 0.130, 0.100), m1), vec3(0.068, 0.062, 0.118), m2);
		float is_upper_side = step(px.x, scx) * 0.22 + smoothstep(0.45, 0.85, rock_n) * 0.65;
		col = mix(b_slate, b_hi, clamp(is_upper_side * step(0.32, bh), 0.0, 1.0));
		// Damp emerald moss clinging to outer rim touching the sanctuary meadow
		float moss_mask = smoothstep(0.54, 0.86, bank_t) * step(0.38, rock_n);
		col = mix(col, b_moss, moss_mask * 0.85);
		// Dark wet crevice right at waterline
		col *= mix(0.68, 1.0, smoothstep(0.0, 0.32, bank_t));
		vec3 bank_cloud_tint = mix(mix(vec3(0.70, 0.76, 0.84), vec3(0.66, 0.62, 0.72), m1), vec3(0.66, 0.62, 0.74), m2);
		col *= mix(vec3(1.0), bank_cloud_tint, cloud);
	} else {
		// === TWILIGHT EMERALD-SLATE SANCTUARY MEADOW (Smooth Organic Contours!) ===
		// Warp grass blade lookup subtly with column-offset phase (breaks horizontal scanline stripes!)
		float col_phase = floor(hash21(vec2(floor(px.x * 0.5), 1.0)) * 3.0);
		float blade_row = mod(px.y + col_phase, 3.0);
		vec2 sway_px = px - floor(wind_vec * (blade_row * 0.50));

		// Broad layered organic hillside elevation contours (zero noisy 4x3 block static!)
		float macro_hill = value_noise(px * 0.018 + vec2(3.1, 7.4));
		float med_contour = value_noise(px * 0.048 + vec2(11.3, 2.7));
		float soft_patch = value_noise(sway_px * 0.105 + vec2(5.2, 8.9));
		float micro_tuft = hash21(floor(sway_px / vec2(2.0, 1.0)) + vec2(17.1, 4.3));

		vec3 c_root_dark = mix(mix(vec3(0.055, 0.110, 0.114), vec3(0.068, 0.075, 0.095), m1), vec3(0.036, 0.040, 0.078), m2);
		vec3 c_teal_back = mix(mix(vec3(0.048, 0.098, 0.122), vec3(0.058, 0.066, 0.096), m1), vec3(0.030, 0.036, 0.074), m2);
		vec3 c_mid_green = mix(mix(vec3(0.090, 0.175, 0.165), vec3(0.145, 0.125, 0.105), m1), vec3(0.068, 0.064, 0.122), m2);
		vec3 c_lit_green = mix(mix(vec3(0.145, 0.258, 0.228), vec3(0.240, 0.185, 0.130), m1), vec3(0.112, 0.088, 0.165), m2);
		vec3 c_kajiya_gold = mix(mix(vec3(0.460, 0.415, 0.245), vec3(0.680, 0.460, 0.200), m1), vec3(0.560, 0.200, 0.240), m2);

		// Calm broad hillside shading with gentle organic elevation steps
		float contour = macro_hill * 0.54 + med_contour * 0.30 + soft_patch * 0.16;
		float mid_t = smoothstep(0.30, 0.52, contour);
		float hi_t = smoothstep(0.58, 0.78, contour);
		col = mix(c_root_dark, c_mid_green, mid_t);
		col = mix(col, c_lit_green, hi_t);
		// Subtle terrace rim line for painterly hillside depth
		float rim_step = step(0.47, contour) * step(contour, 0.50);
		col = mix(col, c_root_dark, rim_step * 0.28);

		// Sparse organic grass-fleck highlights (phase-broken per column, zero horizontal stripes!)
		float tuft_lit = step(0.84, micro_tuft) * step(1.5, blade_row);
		col = mix(col, c_lit_green, tuft_lit * 0.16);

		// Gorge drop-off shadow approaching basalt riverbanks
		float bank_ao = smoothstep(shw + 4.5, shw + 20.0, sdist);
		col *= mix(0.80, 1.0, bank_ao);

		// Ancient Weathered Mossy Flagstone Viaduct Approaches (NW & SE edges in isometric grid coords)
		vec2 rel_b = px - vec2(213.0, 44.0);
		float g_fx = (rel_b.x / 17.0 + rel_b.y / 8.5) * 0.5;
		float g_fy = (rel_b.y / 8.5 - rel_b.x / 17.0) * 0.5;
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
			// Gentle value-noise warp breaks rigid rectangles into organic hand-laid cobblestones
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
			// Softly rounded worn stone SDF blending naturally into twilight mossy turf
			float stone_d = length(max(abs(st_f_s - vec2(0.5)) - vec2(0.30, 0.26), vec2(0.0)));
			float stone_body = 1.0 - smoothstep(0.04, 0.19, stone_d);
			vec3 flag_dark = mix(mix(vec3(0.088, 0.118, 0.156), vec3(0.118, 0.104, 0.098), m1), vec3(0.060, 0.058, 0.094), m2);
			vec3 flag_lit = mix(mix(vec3(0.132, 0.172, 0.214), vec3(0.176, 0.148, 0.126), m1), vec3(0.096, 0.088, 0.132), m2);
			vec3 flag_moss = mix(c_root_dark, flag_dark, 0.32);
			vec3 stone_c = mix(flag_dark, flag_lit, clamp(st_hash * 0.65 + rock_var * 0.35, 0.0, 1.0));
			float bevel_hi = (1.0 - smoothstep(0.12, 0.34, st_f_s.y)) * stone_body * 0.08;
			stone_c += vec3(bevel_hi * 0.72, bevel_hi * 0.80, bevel_hi * 0.90);
			vec3 flag_c = mix(flag_moss, stone_c, stone_body * 0.86);
			// Organic tapering path fade — grounded at abutment, dissolving softly into grass
			float path_blend = smoothstep(0.04, 0.78, on_approach) * (0.58 + 0.32 * smoothstep(0.22, 0.82, rock_var));
			col = mix(col, flag_c, path_blend);
		}

		// Rolling Breeze + Dynamic Wind Eye Restrained Warm Lantern-Gold Crests & Teal Backs
		float kajiya_signal = breeze_wave * 0.54 + eye_crest * 0.82;
		if (eye_crest < -0.25) {
			float flat_m = step(bayer * 0.78, clamp(-eye_crest, 0.0, 1.0));
			col = mix(col, c_teal_back, flat_m * 0.74);
		} else if (kajiya_signal > 0.78 && blade_row >= 1.0) {
			float crest_m = step(bayer * 0.65, clamp((kajiya_signal - 0.75) * 1.9, 0.0, 1.0));
			col = mix(col, c_kajiya_gold, crest_m * 0.58 * (1.0 - on_approach * 0.85));
		}

		// Sparse refined twilight wildflowers strictly off the flagstones (flw_seed > 0.962)
		vec2 flw_cell = floor(sway_px / vec2(4.0, 3.0));
		float flw_seed = hash21(flw_cell + vec2(19.3, 47.1));
		vec2 in_cl = mod(sway_px, vec2(4.0, 3.0));
		if (on_approach < 0.25 && flw_seed > 0.962 && in_cl.x >= 1.0 && in_cl.x <= 2.0 && in_cl.y == 1.0) {
			vec3 flw_col = vec3(0.58, 0.52, 0.70); // Dusky violet
			if (flw_seed > 0.988) {
				flw_col = vec3(0.78, 0.75, 0.68);      // Muted twilight ivory
			} else if (flw_seed > 0.976) {
				flw_col = vec3(0.76, 0.52, 0.64);      // Dusk sakura petal
			} else if (flw_seed > 0.968) {
				flw_col = vec3(0.78, 0.66, 0.38);      // Warm antique-gold speck
			}
			flw_col = mix(flw_col, flw_col * vec3(1.04, 0.84, 0.64), m1);
			flw_col = mix(flw_col, mix(vec3(0.46, 0.18, 0.28), vec3(0.42, 0.30, 0.58), step(0.976, flw_seed)), m2);
			col = mix(col, flw_col, 0.84);
		}

		// Subtle twilight highland stepping under drifting cloud shadows
		vec3 grass_cloud_tint = mix(mix(vec3(0.68, 0.75, 0.84), vec3(0.64, 0.60, 0.70), m1), vec3(0.64, 0.60, 0.74), m2);
		col *= mix(vec3(1.0), grass_cloud_tint, cloud);
	}

	// 4. Firelight / Overclock Glow using EXACT V = m / (1 + 0.68 * m)
	//    + World-Locked 4x4 Bayer Ordered Dithering!
	float m = eval_firelight(px, fire_light_0)
	        + eval_firelight(px, fire_light_1)
	        + eval_firelight(px, fire_light_2)
	        + eval_firelight(px, fire_light_3);

	if (m > 0.02) {
		float v = m / (1.0 + 0.68 * m);
		float dither_hi = step(bayer, clamp(v * 1.04, 0.0, 1.0));
		float dither_core = step(bayer, clamp((v - 0.52) * 1.85, 0.0, 1.0));
		vec3 fire_lo = mix(vec3(0.88, 0.66, 0.26), vec3(0.86, 0.36, 0.18), m2 * 0.45);
		vec3 honey_gold = mix(fire_lo, vec3(0.98, 0.86, 0.50), dither_core);
		float root_keep = (in_water < 0.5 && mod(px.y, 3.0) < 0.5) ? 0.45 : mix(0.82, 0.90, m2);
		col = mix(col, honey_gold, dither_hi * root_keep * clamp(v * 1.08, 0.0, 1.0));
	}

	// 5. Restrained Dusk / Eclipse Viaduct Rim Glow + Sparse Calm Sanctuary Motes
	vec2 bd = (px - vec2(213.0, 95.0)) / vec2(106.0, 56.0);
	float board_d = abs(bd.x) + abs(bd.y);
	float outside_board = smoothstep(0.82, 1.18, board_d);

	float b_u = (board_d - 1.06) / 0.22;
	float rim_band = exp(-(b_u * b_u));
	float rim_pulse = 0.86 + 0.14 * sin(t * 2.0 + px.x * 0.042 + px.y * 0.028);
	float rim_dither = step(bayer * 0.68, rim_band * rim_pulse);
	vec3 dusk_rim = vec3(0.78, 0.50, 0.18) * (m1 * (1.0 - m2) * 0.16 * rim_band);
	vec3 eclipse_rim = mix(vec3(0.62, 0.12, 0.18), vec3(0.84, 0.36, 0.16), rim_dither) * (m2 * 0.42 * rim_band * rim_pulse);
	col += dusk_rim + eclipse_rim;

	float mote_sun = mix(0.28, 0.92, max(1.0 - cloud, m2 * 0.72));
	float mote_mask = mix(0.14, 1.0, outside_board) * mote_sun;

	float mote_far = eval_ambient_mote(px, t, vec2(38.0, 30.0), vec2(-4.0, -1.6), vec2(5.1, 13.7), 0.94);
	float mote_mid = eval_ambient_mote(px, t, vec2(32.0, 26.0), vec2(-6.8, -2.5), vec2(23.4, 8.9), 0.95);
	float petal_near = eval_ambient_mote(px, t, vec2(44.0, 34.0), vec2(-9.6, -3.6), vec2(41.2, 17.5), 0.96);

	vec3 mote_col_far = mix(mix(vec3(0.76, 0.68, 0.44), vec3(0.82, 0.58, 0.26), m1), vec3(0.56, 0.28, 0.62), m2);
	vec3 mote_col_mid = mix(mix(vec3(0.84, 0.76, 0.54), vec3(0.88, 0.64, 0.32), m1), vec3(0.76, 0.24, 0.32), m2);
	vec3 mote_col_near = mix(mix(vec3(0.86, 0.70, 0.78), vec3(0.84, 0.52, 0.30), m1), vec3(0.82, 0.42, 0.24), m2);

	col = mix(col, mote_col_far, mote_far * mix(0.32, 0.42, m2) * mote_mask);
	col = mix(col, mote_col_mid, mote_mid * mix(0.38, 0.46, m2) * mote_mask);
	col = mix(col, mote_col_near, petal_near * mix(0.42, 0.48, m2) * mote_mask);

	// 6. Subtle Sanctuary Framing Vignette (outer 18% perimeter gently darkens toward 0.72)
	vec2 vig_uv = (UV - vec2(0.5)) * 2.0;
	float edge_d = max(abs(vig_uv.x), abs(vig_uv.y));
	float corner_d = length(vig_uv) * 0.72;
	float vig_t = max(edge_d, corner_d);
	float edge_vig = smoothstep(0.64, 1.12, vig_t);
	col *= mix(1.0, 0.72, edge_vig);

	COLOR = vec4(col, 1.0);
}
