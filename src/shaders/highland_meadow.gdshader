shader_type canvas_item;
// SHIFTWARD v0.3 — Living Highland Wildflower Meadow, 5-Layer Pebbled Mountain Stream,
// Unified Vector Wind Field (Kajiya-Kay golden crests + concentric water ripples),
// Stepped Cloud Shadows & World-Locked 4x4 Bayer Firelight (V = m / (1 + 0.68 * m)).
// Directly applies @BeyondTheBoxCN's pure-2D pixel-art engineering techniques.
// 100% WebGL2 / GL Compatibility safe.

uniform vec2 world_size = vec2(426.0, 240.0);
uniform float sim_time = 0.0;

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
	float inner_depress = smoothstep(r * 0.92, r * 0.20, dist) * eye.w;
	float ring_band = exp(-pow((dist - r * 0.82) / max(3.5, r * 0.22), 2.0)) * eye.w;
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

void fragment() {
	vec2 px = floor(UV * world_size);
	float t = sim_time;
	float bayer = bayer4(px);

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
	// Quantized rocky bank jitter so shoreline is natural crisp pixel-art
	float bank_jitter = (value_noise(floor(px * 0.25)) - 0.5) * 4.2;
	float sdist = abs(px.x - scx) + bank_jitter;
	float in_water = step(sdist, shw);
	float water_depth = clamp(1.0 - sdist / max(1.0, shw), 0.0, 1.0);
	float on_bank = step(shw, sdist) * step(sdist, shw + 3.8);

	// 3. Stepped Drifting Cloud Shadow
	float cloud = cloud_shadow_at(px, t);

	vec3 col = vec3(0.0);

	if (in_water > 0.5) {
		// === 5-LAYER PEBBLED MOUNTAIN STREAM ===
		// Layer 1 & 2: Deep channel + Submerged world-locked round river pebbles
		vec2 peb_cell = floor(px / vec2(4.0, 3.0));
		float peb_h = hash21(peb_cell);
		vec2 peb_local = fract(px / vec2(4.0, 3.0)) - 0.5;
		float is_pebble = step(length(peb_local), 0.36) * step(0.42, peb_h);

		vec3 col_deep = vec3(0.082, 0.285, 0.375);      // Deep mountain cobalt-teal
		vec3 col_mid = vec3(0.145, 0.455, 0.530);       // Clear mid water
		vec3 col_shallow = vec3(0.245, 0.615, 0.640);   // Sunlit turquoise shallow bank
		vec3 col_peb_dark = vec3(0.20, 0.34, 0.38);
		vec3 col_peb_warm = vec3(0.46, 0.54, 0.50);

		if (water_depth > 0.62) {
			col = mix(col_deep, col_peb_dark, is_pebble * 0.48);
		} else if (water_depth > 0.24) {
			col = mix(col_mid, mix(col_peb_dark, col_peb_warm, step(0.70, peb_h)), is_pebble * 0.62);
		} else {
			col = mix(col_shallow, col_peb_warm, is_pebble * 0.68);
		}

		// Layer 3: Downstream flowing current streaks (moving along stream vector)
		float flow_u = (px.x - scx) * 0.45;
		float flow_v = px.y * 0.22 - t * 2.2;
		float streak = value_noise(vec2(floor(flow_u), floor(flow_v * 0.5)));
		if (streak > 0.78 && water_depth > 0.22) {
			col = mix(col, vec3(0.54, 0.86, 0.90), 0.55);
		}

		// Layer 4: Shoreline bank foam + sparkling sunlight pixel glints
		float foam_edge = step(water_depth, 0.14 + 0.04 * sin(px.y * 0.35 - t * 4.5));
		float glint = step(0.968, hash21(floor(px * 0.5) + floor(vec2(t * 2.5, t * 1.2)))) * (1.0 - cloud);
		col = mix(col, vec3(0.84, 0.96, 0.98), foam_edge * 0.88);
		col = mix(col, vec3(0.98, 1.0, 1.0), glint * 0.92);

		// Layer 5: Dynamic Wind-Eye Concentric White-Cyan Water Ripples + Whipped Foam!
		if (eye_energy > 0.08) {
			float ripple_wave = 0.5 + 0.5 * sin((px.x * 0.5 + px.y * 0.8) + eye_crest * 6.5 - t * 16.0);
			float ripple_mask = step(0.56, ripple_wave * eye_energy);
			col = mix(col, vec3(0.76, 0.97, 1.0), ripple_mask * 0.86);
		}

		// Cloud shadow cools stream into deeper alpine indigo
		col *= mix(vec3(1.0), vec3(0.66, 0.75, 0.88), cloud);
	} else if (on_bank > 0.5) {
		// Wet mossy river stones lining the mountain stream bank
		vec2 stone_id = floor(px / vec2(3.0, 2.0));
		float sh = hash21(stone_id);
		col = mix(vec3(0.24, 0.33, 0.27), vec3(0.45, 0.50, 0.42), step(0.45, sh));
		col = mix(col, vec3(0.18, 0.28, 0.22), step(0.78, sh));
		col *= mix(vec3(1.0), vec3(0.68, 0.74, 0.84), cloud);
	} else {
		// === 100K-DENSITY CLUSTERED WILDFLOWER MEADOW GRASS (3-6px Organic Clusters!) ===
		// Warp grass blade lookup subtly with wind vector while keeping roots anchored!
		float blade_row = mod(px.y, 3.0); // 0 = root, 1 = mid, 2 = sunlit swaying tip
		vec2 sway_px = px - floor(wind_vec * (blade_row * 0.58));

		// Group adjacent blades into 3-6px organic light/dark patches (Anti-Pitfall #3!)
		vec2 cluster_id = floor(sway_px / vec2(4.0, 3.0));
		float c_hash = hash21(cluster_id);
		float macro_patch = value_noise(px * 0.045 + vec2(3.1, 7.4));
		float micro_tuft = hash21(floor(sway_px / vec2(2.0, 2.0)));

		vec3 c_root_dark = vec3(0.135, 0.335, 0.235);  // Deep emerald root
		vec3 c_teal_back = vec3(0.115, 0.305, 0.295);  // Dark-teal flattened underside in wind eye!
		vec3 c_mid_green = vec3(0.235, 0.515, 0.285);  // Rich spring highland grass
		vec3 c_lit_green = vec3(0.415, 0.690, 0.315);  // Sunlit bright turf
		vec3 c_kajiya_gold = vec3(0.845, 0.885, 0.390); // Kajiya-Kay golden-yellow rim crest!

		// Base clustered meadow tone (clean stepped 3-6px clusters, never noisy static!)
		float tone = clamp(macro_patch * 0.55 + c_hash * 0.45, 0.0, 1.0);
		if (tone < 0.34) {
			col = c_root_dark;
		} else if (tone < 0.72) {
			col = c_mid_green;
		} else {
			col = c_lit_green;
		}

		// Subtle 1px blade tip highlight on sunlit rows
		if (blade_row > 1.5 && micro_tuft > 0.55) {
			col = mix(col, c_lit_green, 0.55);
		}

		// Rolling Spring Breeze + Dynamic Wind Eye Kajiya-Kay Golden Crests & Dark-Teal Backs!
		float kajiya_signal = breeze_wave * 0.58 + eye_crest * 0.85;
		if (eye_crest < -0.25) {
			// Inside shockwave eye: grass pressed flat exposing dark-teal undersides!
			float flat_m = step(bayer * 0.75, clamp(-eye_crest, 0.0, 1.0));
			col = mix(col, c_teal_back, flat_m * 0.82);
		} else if (kajiya_signal > 0.76 && blade_row >= 1.0) {
			// Golden-yellow sunlit wind wave crests!
			float crest_m = step(bayer * 0.55, clamp((kajiya_signal - 0.72) * 2.2, 0.0, 1.0));
			col = mix(col, c_kajiya_gold, crest_m * 0.82);
		}

		// Scattered Wildflowers anchored cleanly inside meadow clusters (Ivory, Sakura Pink, Buttercup, Lavender)
		float flw_seed = hash21(cluster_id + vec2(19.3, 47.1));
		vec2 in_cl = mod(sway_px, vec2(4.0, 3.0));
		if (flw_seed > 0.915 && in_cl.x >= 1.0 && in_cl.x <= 2.0 && in_cl.y == 1.0) {
			if (flw_seed > 0.978) {
				col = vec3(1.0, 0.97, 0.88);      // Ivory daisy
			} else if (flw_seed > 0.955) {
				col = vec3(0.98, 0.74, 0.83);     // Sakura blossom petal cluster
			} else if (flw_seed > 0.935) {
				col = vec3(1.0, 0.87, 0.36);      // Highland buttercup
			} else {
				col = vec3(0.80, 0.73, 0.96);     // Pale lavender
			}
		}

		// Subtle sunlit highland meadow stepping under drifting cloud shadows
		col *= mix(vec3(1.0), vec3(0.65, 0.73, 0.84), cloud);
	}

	// 4. ANTI-PITFALL #2: Firelight / Overclock Glow using EXACT V = m / (1 + 0.68 * m)
	//    + World-Locked 4x4 Bayer Ordered Dithering!
	//    Produces warm honey-gold lit grass tips while preserving deep emerald roots!
	float m = eval_firelight(px, fire_light_0)
	        + eval_firelight(px, fire_light_1)
	        + eval_firelight(px, fire_light_2)
	        + eval_firelight(px, fire_light_3);

	if (m > 0.02) {
		// Exact @BeyondTheBoxCN soft highlight compression formula:
		float v = m / (1.0 + 0.68 * m);
		// Strictly world-locked Bayer dithering threshold!
		float dither_hi = step(bayer, clamp(v * 1.08, 0.0, 1.0));
		float dither_core = step(bayer, clamp((v - 0.52) * 1.85, 0.0, 1.0));
		// Warm honey-gold on grass, shimmering amber-gold on water!
		vec3 honey_gold = mix(vec3(0.98, 0.76, 0.30), vec3(1.0, 0.90, 0.54), dither_core);
		// Preserve deep emerald roots on bottom blade row so grass stays lush & tactile!
		float root_keep = (in_water < 0.5 && mod(px.y, 3.0) < 0.5) ? 0.45 : 0.88;
		col = mix(col, honey_gold, dither_hi * root_keep * clamp(v * 1.15, 0.0, 1.0));
	}

	COLOR = vec4(col, 1.0);
}
