shader_type canvas_item;
// SHIFTWARD v0.4 — Faithful Godot 4.7 GL Compatibility / WebGL2 Port of BlacksoilShi/banana-relight-card
// Features:
// - Constant-bound Steep Parallax Occlusion Mapping (12 linear + 4 binary refinement steps) from _depth & _mask
// - 6-step clamped penumbra relief self-shadowing
// - Color-preserving sRGB Cook-Torrance GGX specular with black-ink & porcelain-skin protection
// - Spot-UV chromatic crystal dispersion + Fresnel rim light + awakening light sweep
// - All 5 Finish Tiers matching SHIFTWARD Awakening / Booster / Heirloom progression:
//     0 = PBR    (Lv1 Base: crisp 3D sculptural relight + GGX metal)
//     1 = ETCH   (SAR Japanese topographic silk micro-etch foil)
//     2 = COSMOS (4-point starlight glitter + vintage bokeh foil orbs)
//     3 = PRISM  (SSR 360-deg rainbow diffraction ribbons + deep POM pop)
//     4 = GOLD   (24K anisotropic brushed liquid gold for engraved Heirlooms!)

uniform sampler2D depth_tex : filter_linear, repeat_disable;
uniform sampler2D normal_tex : filter_linear, repeat_disable;
uniform sampler2D mask_tex : filter_linear, repeat_disable;

uniform vec2 tilt = vec2(0.0, 0.0);               // Normalized card tilt (-1.2 .. 1.2)
uniform vec2 light_pos_xy = vec2(0.42, -0.45);    // Dynamic spotlight XY in tangent space
uniform vec3 light_color = vec3(1.0, 0.96, 0.88);
uniform vec3 rim_color = vec3(0.45, 0.86, 1.0);

uniform float depth_amp = 0.058;                  // POM amplitude (higher on SSR Prism!)
uniform float normal_scale = 1.24;
uniform float light_power = 1.12;
uniform float ambient_floor = 0.44;
uniform float metallic = 0.82;
uniform float shadow_str = 0.54;
uniform float foil_strength = 0.78;
uniform int finish_tier = 0;                      // 0=pbr, 1=etch, 2=cosmos, 3=prism, 4=gold
uniform float reveal_amount = 1.0;                // 0 = flat 2D, 1 = full 3D relit holo
uniform float wave_pos = -0.5;                    // Awakening scanline sweep (-0.4..1.5)
uniform float aspect_ratio = 0.6667;              // Card portrait aspect (width / height)

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec3 holo_spectrum(float t) {
	return 0.5 + 0.5 * cos(6.28318 * (t + vec3(0.0, 0.33, 0.67)));
}

// Constant-bound Steep POM (12 linear + 4 binary refinement = WebGL2 60 FPS safe!)
vec2 parallax_occlusion(vec2 uv, vec3 view_dir, float amp_in, out float hit_depth) {
	float edge_dist = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
	float border_guard = smoothstep(0.0, 0.048, edge_dist);
	float amp = amp_in * border_guard;
	if (amp < 0.0005) {
		hit_depth = texture(depth_tex, uv).r;
		return uv;
	}

	// Note: Godot UV has +Y downward, tangent view_dir.y is +Y upward -> negate Y for UV shift
	vec2 shift_dir = vec2(view_dir.x, -view_dir.y) / max(view_dir.z, 0.52);
	vec2 max_shift = shift_dir * amp;
	vec2 start_uv = uv + max_shift * 0.55;
	vec2 end_uv = uv - max_shift * 0.45;
	vec2 delta_uv = (end_uv - start_uv) / 12.0;

	float cur_layer = 1.0;
	float layer_step = 1.0 / 12.0;
	vec2 cur_uv = start_uv;
	float cur_h = texture(depth_tex, clamp(cur_uv, vec2(0.002), vec2(0.998))).r;

	for (int i = 0; i < 12; i++) {
		if (cur_layer <= cur_h) {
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
	for (int j = 0; j < 4; j++) {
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
	if (shadow_str <= 0.001 || amp <= 0.001) {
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
	vec3 H = normalize(V + L);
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
		float core = smoothstep(0.16, 0.0, d);
		float twinkle = pow(0.5 + 0.5 * sin(rnd * 25.0 + t_vec.x * 11.0 - t_vec.y * 9.0 + TIME * 1.6), 4.5);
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
	float disc = smoothstep(rad, rad - 0.035, d);
	float catch_ang = pow(0.5 + 0.5 * sin(rnd * 19.0 + t_vec.x * 9.5 - t_vec.y * 8.0 + TIME * 0.6), 3.0);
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
	float rev = clamp(reveal_amount, 0.0, 1.0);
	vec2 base_uv = UV;
	// Boost POM slightly on SSR Prism (finish_tier == 3) for break-out 3D card feel!
	float eff_depth = depth_amp * (finish_tier == 3 ? 1.24 : 1.0) * rev;

	// Off-axis tangent-space view vector (Godot UV y=0 top -> tangent +Y up)
	vec2 centered = vec2(base_uv.x - 0.5, 0.5 - base_uv.y);
	vec3 cam_pos = vec3(-tilt.x * 1.05, tilt.y * 1.05, 1.25);
	vec3 V = normalize(cam_pos - vec3(centered.x * 0.42 * aspect_ratio, centered.y * 0.42, 0.0));

	float hit_depth = 0.0;
	vec2 pom_uv = parallax_occlusion(base_uv, V, eff_depth, hit_depth);

	vec4 alb_sample = texture(TEXTURE, pom_uv);
	vec3 albedo = alb_sample.rgb;
	vec3 raw_n = texture(normal_tex, pom_uv).rgb;
	float mask = texture(mask_tex, pom_uv).r;

	vec3 N = normalize(vec3((raw_n.xy * 2.0 - 1.0) * normal_scale, max(raw_n.z * 2.0 - 1.0, 0.16)));

	vec3 surf_pos = vec3(centered.x * 2.0 * aspect_ratio, centered.y * 2.0, (hit_depth - 0.45) * 0.42);
	vec3 light_pos = vec3(light_pos_xy.x + tilt.x * 0.95, light_pos_xy.y + tilt.y * 0.95, 1.38);
	vec3 to_light = light_pos - surf_pos;
	float dist = length(to_light);
	vec3 L = to_light / max(dist, 0.001);

	float atten = 1.0 / (1.0 + 0.22 * dist * dist);
	float spot_beam = smoothstep(2.55, 0.15, dist) * 0.65 + 0.35;
	float ndl = max(dot(N, L), 0.0);
	float shadow = relief_shadow(pom_uv, hit_depth, L, eff_depth);

	float luma = dot(albedo, vec3(0.299, 0.587, 0.114));
	float max_c = max(albedo.r, max(albedo.g, albedo.b));
	float min_c = min(albedo.r, min(albedo.g, albedo.b));
	float sat = (max_c - min_c) / (max_c + 0.001);

	float slope_mag = length(N.xy);
	float bevel_mask = smoothstep(0.14, 0.68, slope_mag);
	float ink_guard = smoothstep(0.05, 0.24, luma);
	float hi_guard = 1.0 - smoothstep(0.79, 0.97, luma) * 0.80;

	// Porcelain anime skin guard (zero greasy plastic spots on faces!)
	float skin_hue = step(albedo.g, albedo.r) * step(albedo.b, albedo.g)
	               * (1.0 - smoothstep(0.14, 0.34, albedo.r - albedo.b))
	               * smoothstep(0.38, 0.84, luma);
	float skin_guard = clamp(skin_hue * (1.0 - smoothstep(0.18, 0.36, slope_mag)), 0.0, 1.0);
	float spec_safety = 1.0 - skin_guard * 0.82;

	vec3 rim_dir = normalize(vec3(-light_pos.x, -light_pos.y * 0.6, 0.65));
	float rim_align = clamp(dot(N, rim_dir) * 0.5 + 0.5, 0.0, 1.0);
	float fresnel = pow(1.0 - max(dot(N, V), 0.0), 3.2);

	vec3 H = normalize(V + L);
	float ndh = max(dot(N, H), 0.0);
	float diag = dot(pom_uv, vec2(0.72, 0.69));
	float normal_warp = dot(N.xy, vec2(0.72, -0.58));
	float phase = diag * 1.55 + normal_warp * 0.80 + tilt.x * 1.48 - tilt.y * 1.18;

	// Subtle breathing shimmer even at rest for SSR/Gold/Cosmos; blooms dramatically on mouse tilt!
	float base_wake = (finish_tier >= 2) ? 0.22 : (finish_tier == 1 ? 0.14 : 0.06);
	float motion_shift = length(tilt) + length(light_pos_xy - vec2(0.42, -0.45)) * 0.48;
	float angle_wake = max(base_wake, smoothstep(0.02, 0.48, motion_shift));

	// 1. Color-preserving sRGB sculptural shading + figure-ground depth pop
	float diff_curve = smoothstep(-0.32, 0.86, dot(N, L));
	float shadow_mix = mix(1.0, shadow, mix(0.30, 0.82, mask));
	float base_floor = clamp(ambient_floor + 0.28, 0.46, 0.84);
	float light_gain = clamp(0.92 + 0.16 * light_power * atten * spot_beam, 0.92, 1.14);
	float sculpt = mix(base_floor, light_gain, mix(0.54 + 0.46 * diff_curve, diff_curve, mask));

	float depth_sep = mix(0.90, 1.05, smoothstep(0.08, 0.86, hit_depth));
	float bg_calm = mix(0.93, 1.0, mask);
	vec3 shadow_tint = mix(vec3(0.92, 0.94, 1.0), vec3(1.0), shadow_mix * (0.4 + 0.6 * diff_curve));

	vec3 shaded = albedo * sculpt * shadow_mix * depth_sep * bg_calm * shadow_tint;

	// 2. Bevel-gated chroma-tinted GGX metallic specular
	float metal_mask = clamp(mask * (0.14 + 0.86 * bevel_mask) * (0.35 + 0.65 * smoothstep(0.14, 0.74, luma)) * metallic, 0.0, 1.0);
	float roughness = mix(0.36, 0.12, metal_mask);
	float spec_broad = ggx_specular(N, V, L, roughness) * metal_mask;
	float spec_sharp = ggx_specular(N, V, L, 0.082) * metal_mask * bevel_mask * 0.58;
	vec3 metal_tint = mix(light_color, albedo * 1.32 + vec3(0.10), 0.62);
	vec3 spec_contrib = (spec_broad * 0.36 + spec_sharp * 0.44) * metal_tint * ndl * shadow * atten * light_power;
	shaded += min(spec_contrib, vec3(0.46)) * ink_guard * hi_guard * spec_safety;

	// 3. Sculpted Fresnel Rim Light
	shaded += rim_color * fresnel * mask * (0.22 + 0.78 * bevel_mask) * (0.28 + 0.72 * rim_align)
	        * min(light_power, 1.65) * 0.28 * hi_guard * spec_safety;

	// 4. Spot-UV Chromatic Crystal Dispersion on vivid glowing weapons/eyes/flames
	float spot_uv = smoothstep(0.44, 0.80, sat) * smoothstep(0.30, 0.86, luma) * mask * (1.0 - skin_guard);
	if (spot_uv > 0.01) {
		vec3 prism_glint = holo_spectrum(phase + 0.22);
		float crystal_catch = pow(ndh, 15.0) * (0.32 + 0.68 * angle_wake);
		shaded += mix(vec3(1.0), prism_glint, 0.65) * crystal_catch * spot_uv * 0.36 * hi_guard;
	}

	// 5. Collector Holographic Finish Tiers (0=PBR, 1=ETCH, 2=COSMOS, 3=PRISM, 4=24K GOLD!)
	if (foil_strength > 0.001 && finish_tier > 0) {
		vec3 foil_glow = vec3(0.0);
		float bg_zone = 1.0 - mask * 0.80;
		float beam1 = exp(-pow((diag - 0.50 + tilt.x * 0.44 - tilt.y * 0.32), 2.0) * 26.0);
		float beam2 = exp(-pow((diag - 0.16 + tilt.x * 0.32 - tilt.y * 0.22), 2.0) * 38.0) * 0.55;

		if (finish_tier == 1) {
			// 1 = SAR Textured Etch (champagne-opal topographic silk relief!)
			float ridge = sar_micro_etch(pom_uv, hit_depth, N.xy, aspect_ratio, tilt);
			vec3 sar_col = mix(vec3(1.0, 0.96, 0.88), holo_spectrum(phase + ridge * 0.22), 0.52);
			float sar_sweep = beam1 * 0.88 + beam2 * 0.58 + pow(ndh, 9.0) * 0.52;
			float sar_zone = bg_zone * 0.72 + mask * (0.18 + 0.82 * bevel_mask) * 0.78;
			foil_glow = sar_col * (0.20 + 0.80 * ridge) * sar_sweep * sar_zone * 0.68;
		} else if (finish_tier == 2) {
			// 2 = Vintage Cosmos Holo (4-point starlight + circular bokeh discs!)
			vec3 opal = holo_spectrum(phase * 0.85 + 0.16);
			float stars = cosmos_sparkle(pom_uv, tilt, mask * 0.65, aspect_ratio);
			float orbs = cosmos_orbs(pom_uv, tilt, mask, aspect_ratio);
			foil_glow = mix(vec3(1.0, 0.98, 0.92), opal, 0.48) * stars * 1.18
			          + mix(opal, vec3(0.75, 0.94, 1.0), 0.32) * orbs * 0.56
			          + opal * (beam1 * bg_zone * 0.28 + fresnel * mask * bevel_mask * 0.36);
		} else if (finish_tier == 3) {
			// 3 = SSR Prism Diffraction (360-deg rainbow ribbons + crisp armor bevel glints!)
			vec3 rainbow = holo_spectrum(phase + TIME * 0.08);
			rainbow = mix(vec3(dot(rainbow, vec3(0.333))), rainbow, 1.24);
			float bg_ribbon = bg_zone * (beam1 + beam2) * 0.66;
			float hero_bevel = mask * bevel_mask * (pow(ndh, 10.0) * 1.05 + fresnel * 0.44) * (0.38 + 0.62 * metal_mask);
			vec3 tint_mix = mix(vec3(1.0), albedo * 1.35 + vec3(0.20), 0.34);
			foil_glow = rainbow * (bg_ribbon + hero_bevel * 0.78) * tint_mix;
		} else if (finish_tier == 4) {
			// 4 = 24K Gilded Heirloom Gold (anisotropic brushed liquid gold!)
			float brushed = 0.90 + 0.10 * sin((pom_uv.x * 112.0 - pom_uv.y * 64.0) + N.x * 8.0);
			vec3 gold = mix(vec3(1.0, 0.78, 0.24), vec3(1.0, 0.97, 0.78), pow(ndh, 5.0));
			float gold_zone = bg_zone * 0.48 + mask * (0.24 + 0.76 * bevel_mask) * 0.92;
			foil_glow = gold * ((beam1 * 0.64 + pow(ndh, 9.0) * 1.02) * brushed + fresnel * bevel_mask * 0.38) * gold_zone;
		}

		shaded += foil_glow * foil_strength * (0.08 + 0.92 * angle_wake) * 0.66 * ink_guard * hi_guard * spec_safety;
	}

	// Narrow diagonal UV-varnish clear-coat glint while tilting
	float clear_coat = exp(-pow((diag - 0.50 + tilt.x * 0.52 - tilt.y * 0.38) * 9.5, 2.0));
	shaded += mix(vec3(1.0), holo_spectrum(tilt.x + base_uv.y), foil_strength * 0.24) * clear_coat * angle_wake * 0.12 * hi_guard;

	// Saturation-preserving highlight roll-off shoulder above 0.84 (zero washed-out chalk!)
	shaded = max(vec3(0.0), shaded);
	vec3 hi_peak = max(shaded - vec3(0.84), vec3(0.0));
	shaded = min(shaded, vec3(0.84)) + hi_peak / (1.0 + hi_peak * 2.4);

	// 2D -> 3D Awakening Scanline Wave
	vec3 flat_2d = texture(TEXTURE, base_uv).rgb;
	float diag_coord = base_uv.x * 0.55 + base_uv.y * 0.45;
	float wave_edge = smoothstep(wave_pos - 0.14, wave_pos + 0.02, diag_coord);
	float local_rev = (wave_pos > -0.35 && wave_pos < 1.45) ? (1.0 - wave_edge) * rev : rev;
	float scan_glow = (wave_pos > -0.35 && wave_pos < 1.45) ? exp(-pow((diag_coord - wave_pos) * 26.0, 2.0)) * rev : 0.0;

	vec3 final_col = mix(flat_2d, shaded, local_rev);
	final_col += mix(vec3(0.45, 0.92, 1.0), vec3(1.0, 0.88, 0.55), 0.45) * scan_glow * 0.88;

	COLOR = vec4(clamp(final_col, 0.0, 1.0), alb_sample.a * COLOR.a);
}
