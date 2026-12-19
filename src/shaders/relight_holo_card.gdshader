shader_type canvas_item;
// SHIFTWARD v0.4 — Faithful Godot 4.7 GL Compatibility / WebGL2 Port of BlacksoilShi/banana-relight-card
// Full-Slab Collector TCG Card Shader:
// - Constant-bound Steep Parallax Occlusion Mapping (14 linear + 4 binary refinement steps) from _depth & _mask
// - 6-step clamped penumbra relief self-shadowing across 4 depth planes (Sky -> Hero -> Gold Frame -> Break-Frame Weapons!)
// - Color-preserving sRGB Cook-Torrance GGX specular with black-ink & porcelain-skin protection
// - Spot-UV chromatic crystal dispersion + Fresnel rim light + awakening scanline sweep
// - Anti-aliased rounded TCG card slab corners + dynamic metallic slab-edge shimmer
// - Built-in banana-relight-card Inspection Modes: 0=Final 3D Holo, 1=Live 2D|3D Compare Split, 2=Clay Sculpt Proof
// - All 5 Finish Tiers matching SHIFTWARD Awakening / Booster / Heirloom progression:
//     0 = PBR    (Lv1 Base: crisp 3D sculptural relight + GGX gold frame & armor)
//     1 = ETCH   (SAR Japanese topographic silk micro-etch foil)
//     2 = COSMOS (4-point starlight glitter + vintage bokeh foil orbs)
//     3 = PRISM  (SSR 360-deg rainbow diffraction ribbons + deep POM break-frame pop)
//     4 = GOLD   (24K anisotropic brushed liquid gold for engraved Heirlooms!)

uniform sampler2D depth_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D popout_zone_tex : filter_linear_mipmap, repeat_disable;

uniform vec2 tilt = vec2(0.0, 0.0);               // Normalized card tilt (-1.25 .. 1.25)
uniform vec2 light_pos_xy = vec2(0.42, -0.45);    // Dynamic spotlight XY in tangent space
uniform vec3 light_color = vec3(1.0, 0.96, 0.88);
uniform vec3 rim_color = vec3(0.45, 0.86, 1.0);

uniform float depth_amp = 0.056;                  // POM amplitude (higher on SSR Prism & Collector Inspector!)
uniform float normal_scale = 1.28;
uniform float light_power = 1.14;
uniform float ambient_floor = 0.44;
uniform float metallic = 0.86;
uniform float shadow_str = 0.54;
uniform float foil_strength = 0.78;
uniform int finish_tier = 0;                      // 0=pbr, 1=etch, 2=cosmos, 3=prism, 4=gold
uniform float reveal_amount = 1.0;                // 0 = flat 2D, 1 = full 3D relit holo
uniform float wave_pos = -0.5;                    // Awakening scanline sweep (-0.4..1.5)
uniform float aspect_ratio = 0.7045;              // Physical card slab aspect (512 / 727)
uniform float corner_radius = 0.036;              // Anti-aliased rounded TCG slab corner radius
uniform float perspective_amt = 0.16;             // Synchronized 3D planar mouse-tilt radians (matches card_frame_foil!)
uniform float popout_only = 0.0;                  // 0 = Layer 1 base art, 1 = Layer 3 3D frame-break pop-out + cast shadow!
uniform float card_scale = 1.0;                   // Relative card display scale (width / 220.0) for thumbnail anti-aliasing
uniform int pom_quality = 2;                      // 2=High (14-step POM + 6-step shadow), 1=Med (8-step), 0=Low (4-step)
uniform int debug_mode = 0;                       // 0=Final 3D, 1=2D|3D Compare Split, 2=Clay Sculpt Relight

// Exact 3D planar card perspective projection (1:1 lockstep with card_frame_foil.gdshader!)
vec2 tilt_uv_3d(vec2 uv, vec2 t_in, float max_rad, float aspect) {
	if (max_rad < 0.001) {
		return uv;
	}
	vec2 p = uv * 2.0 - 1.0;
	p *= 1.04;
	float ax = clamp(t_in.x, -1.15, 1.15) * max_rad;
	float ay = clamp(-t_in.y, -1.15, 1.15) * max_rad;
	float cx = cos(ax), sx = sin(ax);
	float cy = cos(ay), sy = sin(ay);
	float cam_z = 3.6;
	vec3 ro = vec3(0.0, 0.0, cam_z);
	vec3 rd = normalize(vec3(p.x * aspect, p.y, -cam_z));
	vec3 bx = vec3(cx, 0.0, -sx);
	vec3 by = vec3(sx * sy, cy, cx * sy);
	vec3 bn = normalize(cross(bx, by));
	float denom = dot(rd, bn);
	if (abs(denom) < 0.001) {
		return vec2(-2.0);
	}
	float dist_hit = -dot(ro, bn) / denom;
	vec3 hit = ro + rd * dist_hit;
	return vec2(dot(hit, bx) / max(aspect, 0.01), dot(hit, by)) * 0.5 + 0.5;
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec3 holo_spectrum(float t) {
	return 0.5 + 0.5 * cos(6.28318 * (t + vec3(0.0, 0.33, 0.67)));
}

// Signed distance to a rounded card slab in aspect-corrected centered space
float rounded_card_sdf(vec2 uv, float aspect, float r) {
	vec2 p = vec2((uv.x - 0.5) * aspect, uv.y - 0.5);
	vec2 b = vec2(0.5 * aspect - r, 0.5 - r);
	vec2 q = abs(p) - b;
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

// Constant-bound Steep POM (14 linear + 4 binary refinement = WebGL2 60 FPS safe!)
vec2 parallax_occlusion(vec2 uv, vec3 view_dir, float amp_in, out float hit_depth) {
	float edge_dist = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
	float border_guard = smoothstep(0.0, 0.044, edge_dist);
	float amp = amp_in * border_guard;
	if (amp < 0.0005) {
		hit_depth = texture(depth_tex, uv).r;
		return uv;
	}

	// Godot UV has +Y downward, tangent view_dir.y is +Y upward -> negate Y for UV shift
	vec2 shift_dir = vec2(view_dir.x, -view_dir.y) / max(view_dir.z, 0.52);
	vec2 max_shift = shift_dir * amp;
	vec2 start_uv = uv + max_shift * 0.55;
	vec2 end_uv = uv - max_shift * 0.45;
	int max_steps = (pom_quality >= 2) ? 14 : (pom_quality == 1 ? 8 : 4);
	float f_steps = float(max_steps);
	vec2 delta_uv = (end_uv - start_uv) / f_steps;

	float cur_layer = 1.0;
	float layer_step = 1.0 / f_steps;
	vec2 cur_uv = start_uv;
	float cur_h = texture(depth_tex, clamp(cur_uv, vec2(0.002), vec2(0.998))).r;

	for (int i = 0; i < 14; i++) {
		if (i >= max_steps || cur_layer <= cur_h) {
			break;
		}
		cur_uv += delta_uv;
		cur_layer -= layer_step;
		cur_h = texture(depth_tex, clamp(cur_uv, vec2(0.002), vec2(0.998))).r;
	}

	vec2 lo_uv = cur_uv - delta_uv;
	vec2 hi_uv = cur_uv;
	float lo_l = cur_layer + layer_step;
	float hi_l = cur_layer;
	int bin_steps = (pom_quality >= 2) ? 4 : (pom_quality == 1 ? 2 : 1);
	for (int j = 0; j < 4; j++) {
		if (j >= bin_steps) {
			break;
		}
		vec2 mid_uv = 0.5 * (lo_uv + hi_uv);
		float mid_l = 0.5 * (lo_l + hi_l);
		float mid_h = texture(depth_tex, clamp(mid_uv, vec2(0.002), vec2(0.998))).r;
		if (mid_l > mid_h) {
			lo_uv = mid_uv;
			lo_l = mid_l;
		} else {
			hi_uv = mid_uv;
			hi_l = mid_l;
		}
	}

	vec2 final_uv = clamp(0.5 * (lo_uv + hi_uv), vec2(0.002), vec2(0.998));
	hit_depth = texture(depth_tex, final_uv).r;
	return final_uv;
}

// 6-step clamped penumbra heightfield self-shadow
float relief_shadow(vec2 uv, float base_h, vec3 light_dir, float amp) {
	if (shadow_str <= 0.001 || amp <= 0.001 || pom_quality <= 0) {
		return 1.0;
	}
	vec2 ray_dir = vec2(light_dir.x, -light_dir.y) / max(light_dir.z, 0.55);
	float ray_len = length(ray_dir);
	if (ray_len > 1.35) {
		ray_dir *= (1.35 / ray_len);
	}
	vec2 step_uv = ray_dir * min(amp, 0.085) * 0.085;
	float occ = 0.0;
	float w_sum = 0.0;
	for (int i = 1; i <= 6; i++) {
		float fi = float(i);
		float t = fi / 6.0;
		vec2 suv = clamp(uv + step_uv * fi, vec2(0.002), vec2(0.998));
		float sh = texture(depth_tex, suv).r;
		float ray_h = base_h + max(light_dir.z, 0.45) * (t * 0.24);
		float diff = sh - ray_h;
		float w = 1.0 - t * 0.68;
		occ += smoothstep(0.01, 0.22, diff) * w;
		w_sum += w;
	}
	float soft_occ = clamp((occ / max(w_sum, 0.001)) * 1.42, 0.0, 1.0);
	return clamp(1.0 - soft_occ * shadow_str, 0.36, 1.0);
}

// Cook-Torrance GGX Microfacet Specular BRDF
float ggx_specular(vec3 N, vec3 V, vec3 L, float roughness) {
	vec3 h_raw = V + L;
	vec3 H = h_raw / max(length(h_raw), 0.0001);
	float ndh = max(dot(N, H), 0.0);
	float ndv = max(dot(N, V), 0.001);
	float ndl = max(dot(N, L), 0.001);
	float a = roughness * roughness;
	float a2 = a * a;
	float denom = ndh * ndh * (a2 - 1.0) + 1.0;
	float D = a2 / (3.14159 * denom * denom + 0.00001);
	float k = (roughness + 1.0) * (roughness + 1.0) * 0.125;
	float Gv = ndv / (ndv * (1.0 - k) + k);
	float Gl = ndl / (ndl * (1.0 - k) + k);
	return (D * Gv * Gl) / (4.0 * ndv * ndl + 0.001);
}

// Multi-layer Cosmos 4-point starlight glitter
float cosmos_sparkle(vec2 uv, vec2 t_vec, float mask, float aspect) {
	float stars = 0.0;
	vec2 asp_uv = vec2(uv.x * aspect, uv.y);
	vec2 asp_t = vec2(t_vec.x * aspect, -t_vec.y);
	for (int layer = 0; layer < 2; layer++) {
		float fl = float(layer);
		vec2 grid = (asp_uv + asp_t * (0.045 + fl * 0.035)) * (32.0 + fl * 24.0);
		vec2 id = floor(grid);
		vec2 f = fract(grid) - 0.5;
		float rnd = hash21(id + fl * 17.3);
		vec2 off = vec2(hash21(id * 1.7 + 3.1), hash21(id * 2.3 + 9.7)) - 0.5;
		vec2 p = f - off * 0.55;
		float d = length(p);
		float cross_flare = exp(-abs(p.x) * 28.0) * exp(-abs(p.y) * 6.0)
		                  + exp(-abs(p.y) * 28.0) * exp(-abs(p.x) * 6.0);
		float core = 1.0 - smoothstep(0.0, 0.16, d);
		float twinkle = pow(max(0.0, 0.5 + 0.5 * sin(rnd * 25.0 + t_vec.x * 11.0 - t_vec.y * 9.0 + TIME * 1.6)), 4.5);
		stars += step(0.73, rnd) * (core + cross_flare * 0.62) * twinkle;
	}
	return stars * mix(1.0, 0.34, mask);
}

// Vintage Cosmos Holo circular bokeh orbs
float cosmos_orbs(vec2 uv, vec2 t_vec, float mask, float aspect) {
	vec2 asp_uv = vec2(uv.x * aspect, uv.y);
	vec2 grid = (asp_uv + vec2(t_vec.x * aspect, -t_vec.y) * 0.062) * 14.0;
	vec2 id = floor(grid);
	vec2 f = fract(grid) - 0.5;
	float rnd = hash21(id + 41.7);
	vec2 off = (vec2(hash21(id * 2.1 + 1.3), hash21(id * 1.4 + 8.9)) - 0.5) * 0.40;
	float rad = 0.14 + 0.16 * hash21(id + 9.2);
	float d = length(f - off);
	float disc = 1.0 - smoothstep(max(0.0, rad - 0.035), max(0.001, rad), d);
	float catch_ang = pow(max(0.0, 0.5 + 0.5 * sin(rnd * 19.0 + t_vec.x * 9.5 - t_vec.y * 8.0 + TIME * 0.6)), 3.0);
	return step(0.56, rnd) * disc * catch_ang * (1.0 - mask * 0.78);
}

// Tactile Japanese SAR topographic silk micro-etch ridges (Moire-free)
float sar_micro_etch(vec2 uv, float depth, vec2 n_xy, float aspect, vec2 t_vec) {
	vec2 e_uv = vec2(uv.x * aspect, uv.y);
	float tilt_fade = 1.0 - 0.52 * clamp(length(t_vec) * 0.45, 0.0, 1.0);
	float flow1 = e_uv.x * 0.78 + e_uv.y * 0.56 + 0.055 * sin(e_uv.y * 8.5 + e_uv.x * 5.0) + depth * 0.52 + dot(n_xy, vec2(0.08, -0.07));
	float flow2 = e_uv.x * 0.52 - e_uv.y * 0.82 + 0.045 * cos(e_uv.x * 7.5 - e_uv.y * 6.0) - depth * 0.38;
	float silk = (0.5 + 0.5 * sin(flow1 * 110.0)) * 0.65 + (0.5 + 0.5 * sin(flow2 * 96.0)) * 0.35;
	float relief_weight = mix(0.26, 1.0, smoothstep(0.08, 0.52, length(n_xy)));
	return silk * tilt_fade * relief_weight;
}

void fragment() {
	vec2 base_uv = tilt_uv_3d(UV, tilt, perspective_amt, aspect_ratio);
	if (base_uv.x < 0.0 || base_uv.x > 1.0 || base_uv.y < 0.0 || base_uv.y > 1.0) {
		discard;
	}
	// Anti-aliased rounded TCG slab corner clip
	float slab_sdf = rounded_card_sdf(base_uv, aspect_ratio, corner_radius);
	float slab_alpha = 1.0 - smoothstep(-0.004, 0.002, slab_sdf);
	if (slab_alpha < 0.002) {
		discard;
	}

	// Fast early-out for Layer-3 3D Frame-Break Pop-Out (renders ONLY in safe side rails & angled corners!)
	vec2 pz = vec2(0.0);
	if (popout_only > 0.5) {
		pz = texture(popout_zone_tex, base_uv).rg;
		if (pz.x < 0.004) {
			discard;
		}
	}

	float rev = clamp(reveal_amount, 0.0, 1.0);
	float micro_atten = smoothstep(0.45, 0.92, card_scale);
	float micro_detail = mix(0.32, 1.0, micro_atten);
	float art_lod = clamp(log2(512.0 / max(64.0, card_scale * 220.0)) - 0.35, 0.0, 2.2);
	float eff_depth = depth_amp * (finish_tier == 3 ? 1.24 : 1.0) * (popout_only > 0.5 ? 1.16 : 1.0) * rev * mix(0.28, 1.0, micro_atten);

	// Off-axis tangent-space view vector (Godot UV y=0 top -> tangent +Y up)
	vec2 centered = vec2(base_uv.x - 0.5, 0.5 - base_uv.y);
	vec3 cam_pos = vec3(-tilt.x * 1.05, tilt.y * 1.05, 1.25);
	vec3 V = normalize(cam_pos - vec3(centered.x * 0.42 * aspect_ratio, centered.y * 0.42, 0.0));

	float hit_depth = 0.0;
	vec2 pom_uv = parallax_occlusion(base_uv, V, eff_depth, hit_depth);

	vec4 alb_sample = textureLod(TEXTURE, pom_uv, art_lod);
	vec3 flat_2d = textureLod(TEXTURE, base_uv, art_lod).rgb;
	vec3 albedo = alb_sample.rgb;
	vec3 raw_n = textureLod(normal_tex, pom_uv, art_lod).rgb;
	float mask = textureLod(mask_tex, pom_uv, art_lod).r;

	float eff_normal_scale = normal_scale * mix(0.62, 1.0, micro_atten);
	vec3 N = normalize(vec3((raw_n.xy * 2.0 - 1.0) * eff_normal_scale, max(raw_n.z * 2.0 - 1.0, 0.16)));

	vec3 surf_pos = vec3(centered.x * 2.0 * aspect_ratio, centered.y * 2.0, (hit_depth - 0.45) * 0.42);
	vec3 light_pos = vec3(light_pos_xy.x + tilt.x * 0.95, light_pos_xy.y + tilt.y * 0.95, 1.38);
	vec3 to_light = light_pos - surf_pos;
	float dist = length(to_light);
	vec3 L = to_light / max(dist, 0.001);

	float atten = 1.0 / (1.0 + 0.22 * dist * dist);
	float spot_beam = (1.0 - smoothstep(0.15, 2.55, dist)) * 0.65 + 0.35;
	float ndl = max(dot(N, L), 0.0);
	float wrap_diff = clamp((dot(N, L) + 0.28) / 1.28, 0.0, 1.0);
	float shadow = relief_shadow(pom_uv, hit_depth, L, eff_depth);

	float luma = dot(albedo, vec3(0.299, 0.587, 0.114));
	float max_c = max(albedo.r, max(albedo.g, albedo.b));
	float min_c = min(albedo.r, min(albedo.g, albedo.b));
	float sat = (max_c - min_c) / (max_c + 0.001);

	float slope_mag = length(N.xy);
	float bevel_mask = smoothstep(0.14, 0.68, slope_mag);
	float ink_guard = smoothstep(0.05, 0.24, luma);
	float hi_guard = 1.0 - smoothstep(0.60, 0.90, luma) * 0.88;

	// Porcelain anime skin guard (zero greasy plastic spots on faces!)
	float skin_hue = step(albedo.g, albedo.r) * step(albedo.b, albedo.g)
	               * (1.0 - smoothstep(0.14, 0.34, albedo.r - albedo.b))
	               * smoothstep(0.38, 0.84, luma);
	float skin_guard = clamp(skin_hue * (1.0 - smoothstep(0.18, 0.36, slope_mag)), 0.0, 1.0);
	float spec_safety = 1.0 - skin_guard * 0.82;

	vec3 rim_dir = normalize(vec3(-light_pos.x, -light_pos.y * 0.6, 0.65));
	float rim_align = clamp(dot(N, rim_dir) * 0.5 + 0.5, 0.0, 1.0);
	float fresnel = pow(max(0.0, 1.0 - max(dot(N, V), 0.0)), 3.2);
	float eff_bevel = bevel_mask * micro_detail;

	// Mode 2: Clay Sculpt Proof (silver relighting proof straight from banana-relight-card!)
	if (debug_mode == 2) {
		float clay_metal = clamp(mask * (0.35 + 0.65 * bevel_mask) * metallic, 0.0, 1.0);
		float clay_spec_b = ggx_specular(N, V, L, mix(0.42, 0.16, clay_metal));
		float clay_spec_s = ggx_specular(N, V, L, 0.09) * 0.42;
		vec3 clay_base = mix(vec3(0.36, 0.39, 0.45), vec3(0.76, 0.79, 0.85), mask);
		vec3 clay = clay_base * (0.24 + wrap_diff * shadow * light_power * atten * 0.98)
		          + vec3(1.0, 0.96, 0.90) * (clay_spec_b * 0.52 + clay_spec_s * 0.42) * ndl * shadow * atten
		          + rim_color * fresnel * (0.30 + 0.70 * rim_align) * (0.35 + 0.65 * mask) * 0.38;
		clay = clay / (clay + vec3(0.68));
		vec3 clay_out = pow(clamp(clay, 0.0, 1.0), vec3(0.95));
		if (popout_only > 0.5) {
			float pop_subj = max(smoothstep(0.30, 0.72, mask), smoothstep(0.14, 0.22, hit_depth));
			vec2 sh_uv = clamp(pom_uv + vec2(-0.013 - tilt.x * 0.014, -0.011 + tilt.y * 0.014), vec2(0.002), vec2(0.998));
			float sh_subj = max(smoothstep(0.28, 0.70, texture(mask_tex, sh_uv).r), smoothstep(0.14, 0.22, texture(depth_tex, sh_uv).r));
			float cast_sh = sh_subj * pz.y * pz.x * 0.64;
			float pop_a = pop_subj * pz.x;
			float out_a = clamp(pop_a + cast_sh * (1.0 - pop_a), 0.0, 1.0);
			vec3 out_rgb = mix(vec3(0.02, 0.01, 0.04), clay_out, clamp(pop_a / max(out_a, 0.001), 0.0, 1.0));
			COLOR = vec4(out_rgb, out_a * COLOR.a * slab_alpha);
		} else {
			COLOR = vec4(clay_out, alb_sample.a * COLOR.a * slab_alpha);
		}
	} else {
		vec3 h_raw = V + L;
		vec3 H = h_raw / max(length(h_raw), 0.0001);
	float ndh = max(dot(N, H), 0.0);
	float diag = dot(pom_uv, vec2(0.72, 0.69));
	float normal_warp = dot(N.xy, vec2(0.72, -0.58));
	float phase = diag * 1.55 + normal_warp * 0.80 + tilt.x * 1.48 - tilt.y * 1.18;

	// Subtle breathing shimmer even at rest for SSR/Gold/Cosmos; blooms dramatically on mouse tilt!
	float base_wake = (finish_tier >= 2) ? 0.24 : (finish_tier == 1 ? 0.16 : 0.08);
	float motion_shift = length(tilt) + length(light_pos_xy - vec2(0.42, -0.45)) * 0.48;
	float angle_wake = max(base_wake, smoothstep(0.02, 0.46, motion_shift));

	// 1. Vespera-calibrated sRGB sculptural shading + natural 4-plane Hero-over-Background depth pop!
	float diff_curve = smoothstep(-0.32, 0.86, dot(N, L));
	// Natural 3D relief shadow cast by elevated Hero onto rich, vibrant dragons/mirrors behind (never muddy!)
	float shadow_mix = mix(1.0, shadow, mix(0.54, 0.84, mask));
	float base_floor = clamp(ambient_floor + 0.29, 0.47, 0.86);
	float light_gain = clamp(0.94 + 0.16 * light_power * atten * spot_beam, 0.94, 1.16);
	float sculpt = mix(base_floor, light_gain, mix(0.54 + 0.46 * diff_curve, diff_curve, mask));

	float depth_sep = mix(0.90, 1.06, smoothstep(0.08, 0.88, hit_depth));
	float bg_calm = mix(0.93, 1.03, mask);
	vec3 shadow_tint = mix(vec3(0.92, 0.94, 1.0), vec3(1.0), shadow_mix * (0.4 + 0.6 * diff_curve));

	vec3 shaded = albedo * sculpt * shadow_mix * depth_sep * bg_calm * shadow_tint;

	// 2. Bevel-gated chroma-tinted GGX metallic specular (catches sculpted hero armor & weapons!)
	float metal_mask = clamp(mask * (0.14 + 0.86 * eff_bevel) * (0.35 + 0.65 * smoothstep(0.14, 0.74, luma)) * metallic, 0.0, 1.0);
	float roughness = mix(0.36, 0.12, metal_mask);
	float spec_broad = ggx_specular(N, V, L, roughness) * metal_mask;
	float spec_sharp = ggx_specular(N, V, L, 0.082) * metal_mask * eff_bevel * 0.62;
	vec3 metal_tint = mix(light_color, albedo * 1.32 + vec3(0.10), 0.62);
	vec3 spec_contrib = (spec_broad * 0.34 + spec_sharp * 0.40) * metal_tint * ndl * shadow * atten * light_power;
	shaded += min(spec_contrib, vec3(0.36)) * ink_guard * hi_guard * spec_safety;

	// 3. Sculpted Hero Silhouette Fresnel Rim Light (crisp rim hugging Main Hero — Vespera benchmark!)
	shaded += rim_color * fresnel * mask * (0.26 + 0.74 * eff_bevel) * (0.30 + 0.70 * rim_align)
	        * min(light_power, 1.50) * 0.28 * hi_guard * spec_safety;

	// 4. Spot-UV Chromatic Crystal Dispersion on vivid glowing gems, eyes, flames & weapons
	float spot_uv = smoothstep(0.44, 0.80, sat) * smoothstep(0.30, 0.86, luma) * mask * (1.0 - skin_guard);
	if (spot_uv > 0.01) {
		vec3 prism_glint = holo_spectrum(phase + 0.22);
		float crystal_catch = pow(max(0.0, ndh), 15.0) * (0.32 + 0.68 * angle_wake);
		shaded += mix(vec3(1.0), prism_glint, 0.68) * crystal_catch * spot_uv * 0.24 * hi_guard;
	}

	// 5. Collector Holographic Finish Tiers (0=PBR, 1=ETCH, 2=COSMOS, 3=PRISM, 4=24K GOLD!)
	if (foil_strength > 0.001 && finish_tier > 0) {
		vec3 foil_glow = vec3(0.0);
		float bg_zone = 1.0 - mask * 0.78;
		float b1_u = diag - 0.50 + tilt.x * 0.44 - tilt.y * 0.32;
		float b2_u = diag - 0.16 + tilt.x * 0.32 - tilt.y * 0.22;
		float beam1 = exp(-(b1_u * b1_u) * 24.0);
		float beam2 = exp(-(b2_u * b2_u) * 36.0) * 0.55;

		if (finish_tier == 1) {
			// 1 = SAR Textured Etch (Vespera champagne-gold topographic silk relief — ZERO rainbow wash!)
			float ridge = mix(0.55, sar_micro_etch(pom_uv, hit_depth, N.xy, aspect_ratio, tilt), micro_detail);
			vec3 sar_col = mix(vec3(0.98, 0.89, 0.66), mix(vec3(1.0, 0.96, 0.88), rim_color, 0.22), ridge);
			float sar_sweep = beam1 * 0.84 + beam2 * 0.48 + pow(max(0.0, ndh), 10.0) * 0.52;
			float sar_zone = bg_zone * 0.52 + mask * (0.14 + 0.86 * eff_bevel) * 0.86;
			foil_glow = sar_col * (0.24 + 0.76 * ridge) * sar_sweep * sar_zone * 0.66;
		} else if (finish_tier == 2) {
			// 2 = Vintage Cosmos Holo (restrained violet-pearl starlight strictly inside dark background void!)
			vec3 star_tint = mix(vec3(0.98, 0.95, 0.90), mix(vec3(0.76, 0.56, 0.98), rim_color, 0.45), 0.42);
			float stars = cosmos_sparkle(pom_uv, tilt, mask * 0.82, aspect_ratio) * micro_detail;
			float orbs = cosmos_orbs(pom_uv, tilt, mask, aspect_ratio);
			foil_glow = star_tint * stars * 1.12
			          + mix(vec3(0.68, 0.44, 0.94), rim_color, 0.45) * orbs * 0.44 * (1.0 - mask * 0.86)
			          + star_tint * (beam1 * bg_zone * 0.24 + fresnel * mask * eff_bevel * 0.34);
		} else if (finish_tier == 3) {
			// 3 = SSR Selective Prism Diffraction (Vespera arcane-violet + restrained prismatic foil strictly on masked highlights!)
			vec3 rainbow = holo_spectrum(phase + TIME * 0.06);
			rainbow = mix(vec3(dot(rainbow, vec3(0.333))), rainbow, 0.78);
			vec3 vesp_prism = mix(mix(vec3(0.78, 0.54, 0.98), vec3(0.98, 0.86, 0.56), beam1), rainbow, 0.48);
			float bg_ribbon = bg_zone * (beam1 * 0.72 + beam2 * 0.48) * 0.56;
			float hero_bevel = mask * eff_bevel * (pow(max(0.0, ndh), 10.5) * 1.05 + fresnel * 0.44) * (0.36 + 0.64 * metal_mask);
			vec3 tint_mix = mix(vec3(1.0), albedo * 1.28 + vec3(0.16), 0.38);
			foil_glow = vesp_prism * (bg_ribbon + hero_bevel * 0.82) * tint_mix;
		} else if (finish_tier == 4) {
			// 4 = 24K Gilded Heirloom Gold (anisotropic brushed antique gold!)
			float brushed = mix(0.96, 0.90 + 0.10 * sin((pom_uv.x * 112.0 - pom_uv.y * 64.0) + N.x * 8.0), micro_detail);
			vec3 gold = mix(vec3(0.96, 0.74, 0.24), vec3(1.0, 0.94, 0.70), pow(max(0.0, ndh), 5.5));
			float gold_zone = bg_zone * 0.44 + mask * (0.24 + 0.76 * eff_bevel) * 0.94;
			foil_glow = gold * ((beam1 * 0.64 + pow(max(0.0, ndh), 8.5) * 1.02) * brushed + fresnel * eff_bevel * 0.38) * gold_zone;
			shaded = mix(shaded, shaded * vec3(1.08, 0.96, 0.72), 0.20);
		}

		shaded += foil_glow * foil_strength * (0.10 + 0.90 * angle_wake) * 0.50 * ink_guard * hi_guard * spec_safety;
	}

	// Narrow diagonal UV-varnish champagne-ivory clear-coat glint (zero rainbow wash on neutral art!)
	float cc_u = (diag - 0.50 + tilt.x * 0.52 - tilt.y * 0.38) * 9.5;
	float clear_coat = exp(-(cc_u * cc_u));
	shaded += mix(vec3(1.0, 0.97, 0.90), rim_color, 0.18) * clear_coat * angle_wake * 0.13 * hi_guard;

	// Saturation-preserving highlight roll-off shoulder above 0.80 (zero washed-out chalk!)
	shaded = max(vec3(0.0), shaded);
	vec3 hi_peak = max(shaded - vec3(0.80), vec3(0.0));
	shaded = min(shaded, vec3(0.80)) + hi_peak / (1.0 + hi_peak * 3.0);

	// 2D -> 3D Awakening Scanline Wave (pure frameless character art — static vector frame sits cleanly on top!)
	float diag_coord = base_uv.x * 0.55 + base_uv.y * 0.45;
	float wave_edge = smoothstep(wave_pos - 0.14, wave_pos + 0.02, diag_coord);
	float local_rev = (wave_pos > -0.35 && wave_pos < 1.45) ? (1.0 - wave_edge) * rev : rev;
	float sc_u = (diag_coord - wave_pos) * 26.0;
	float scan_glow = (wave_pos > -0.35 && wave_pos < 1.45) ? exp(-(sc_u * sc_u)) * rev : 0.0;

	vec3 final_col = mix(flat_2d, shaded, local_rev);
	final_col += mix(vec3(0.45, 0.92, 1.0), vec3(1.0, 0.88, 0.55), 0.45) * scan_glow * 0.34 * hi_guard;
	vec3 post_peak = max(final_col - vec3(0.84), vec3(0.0));
	final_col = min(final_col, vec3(0.84)) + post_peak / (1.0 + post_peak * 2.8);

	// Mode 1: Live 2D (left) | 3D Relit Holo (right) Split Compare with sweeping divider line!
	if (debug_mode == 1) {
		float split_x = clamp(0.5 + tilt.x * 0.28, 0.18, 0.82);
		final_col = (base_uv.x < split_x) ? flat_2d : shaded;
		float line_m = 1.0 - smoothstep(0.001, 0.008, abs(base_uv.x - split_x));
		final_col = mix(final_col, vec3(0.95, 0.98, 1.0), line_m * 0.92);
	}

		vec3 final_rgb = clamp(final_col, 0.0, 1.0);
		if (popout_only > 0.5) {
			// Layer-3 3D Frame-Break Pop-Out (Marvel Snap depth pop + crisp directional cast shadow onto antique gold frame!)
			float pop_subj = max(smoothstep(0.28, 0.70, mask), smoothstep(0.14, 0.22, hit_depth));
			vec2 sh_uv = clamp(pom_uv + vec2(-0.016 - tilt.x * 0.018, -0.013 + tilt.y * 0.018), vec2(0.002), vec2(0.998));
			float sh_subj = max(smoothstep(0.26, 0.68, texture(mask_tex, sh_uv).r), smoothstep(0.14, 0.22, texture(depth_tex, sh_uv).r));
			float cast_sh = sh_subj * pz.y * pz.x * 0.76;
			float pop_a = pop_subj * pz.x;
			float out_a = clamp(pop_a + cast_sh * (1.0 - pop_a), 0.0, 1.0);
			vec3 out_rgb = mix(vec3(0.015, 0.01, 0.03), final_rgb, clamp(pop_a / max(out_a, 0.001), 0.0, 1.0));
			COLOR = vec4(out_rgb, out_a * COLOR.a * slab_alpha);
		} else {
			COLOR = vec4(final_rgb, alb_sample.a * COLOR.a * slab_alpha);
		}
	}
}
