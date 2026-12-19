shader_type canvas_item;
// SHIFTWARD v0.4 — Sculpted Nano Banana 3 TCG Frame Shader (Layer 2)
// - Synchronized True 3D Perspective Mouse-Tilt (`tilt_uv_3d` — 1:1 lockstep with relight_holo_card.gdshader!)
// - ZERO POM distortion & ZERO text blur: keeps 4x code-generated typography 100% razor-sharp
// - Mouse-reactive brushed antique-gold metallic sheen sweep + 4-point diamond micro-sparkles
//   strictly on carved gold filigree, corner scrolls, diamond medallions & faceted Cost crystal gem!

uniform vec2 tilt = vec2(0.0, 0.0);               // Synchronized normalized mouse tilt (-1.1 .. 1.1)
uniform vec3 rim_color = vec3(0.45, 0.86, 1.0);   // Element accent glint
uniform float foil_strength = 0.82;               // Overall metallic sparkle & sheen intensity
uniform int finish_tier = 3;                      // 0=PBR, 1=SAR, 2=Cosmos, 3=SSR Prism, 4=24K Gold
uniform float perspective_amt = 0.16;             // 3D perspective tilt radians (0.0 for flat cut-in, 0.16-0.22 for cards!)
uniform float aspect_ratio = 0.7045;              // Physical card slab aspect (732 / 1039)

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 43.21);
	return fract(p.x * p.y);
}

vec3 holo_spectrum(float t) {
	return 0.5 + 0.5 * cos(6.28318 * (t + vec3(0.0, 0.33, 0.67)));
}

// Exact 3D planar card perspective projection (1:1 identical with relight_holo_card.gdshader!)
vec2 tilt_uv_3d(vec2 uv, vec2 t_in, float max_rad, float aspect) {
	if (max_rad < 0.001) {
		return uv;
	}
	vec2 p = uv * 2.0 - 1.0;
	// Subtle 4% breathing inset so steeply tilted 3D corners never clip outside the Control rect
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

// Crisp twinkling 4-point diamond micro-sparkles dancing across carved gold filigree
float frame_diamond_glitter(vec2 uv, vec2 t_vec, float aspect) {
	float stars = 0.0;
	vec2 auv = vec2(uv.x * aspect, uv.y);
	vec2 at = vec2(t_vec.x * aspect, -t_vec.y);
	for (int layer = 0; layer < 2; layer++) {
		float fl = float(layer);
		vec2 grid = (auv + at * (0.014 + fl * 0.012)) * (54.0 + fl * 34.0);
		vec2 id = floor(grid);
		vec2 f = fract(grid) - 0.5;
		float rnd = hash21(id + fl * 29.7);
		vec2 off = (vec2(hash21(id * 1.9 + 5.1), hash21(id * 2.7 + 11.3)) - 0.5) * 0.48;
		vec2 d = f - off;
		float r = length(d);
		float cross_star = exp(-abs(d.x) * 32.0) * exp(-abs(d.y) * 7.5)
		                 + exp(-abs(d.y) * 32.0) * exp(-abs(d.x) * 7.5);
		float core = 1.0 - smoothstep(0.0, 0.14, r);
		float twinkle = pow(max(0.0, 0.5 + 0.5 * sin(rnd * 37.0 + t_vec.x * 13.5 - t_vec.y * 10.5 + TIME * 2.1)), 6.0);
		stars += step(0.76, rnd) * (core + cross_star * 0.85) * twinkle;
	}
	return stars;
}

void fragment() {
	vec2 fuv = tilt_uv_3d(UV, tilt, perspective_amt, aspect_ratio);
	float in_bounds = step(0.0, fuv.x) * step(fuv.x, 1.0) * step(0.0, fuv.y) * step(fuv.y, 1.0);
	if (in_bounds < 0.5) {
		COLOR = vec4(0.0);
	} else {
		vec4 tex = texture(TEXTURE, fuv);
		if (tex.a < 0.004) {
			COLOR = vec4(0.0);
		} else {
			vec3 col = tex.rgb;
			float luma = dot(col, vec3(0.299, 0.587, 0.114));
			float max_c = max(col.r, max(col.g, col.b));
			float min_c = min(col.r, min(col.g, col.b));
			float sat = (max_c - min_c) / (max_c + 0.001);

			// Detect ONLY sculpted metallic gold filigree, bevel ridges, brass nameplate & elemental crystal gem!
			// Dark obsidian glass backing (luma < 0.22) stays deep, velvety obsidian -> 100% crisp contrast!
			float warm_gold = smoothstep(0.05, 0.24, col.r - col.b) * smoothstep(0.22, 0.58, luma);
			float crystal_gem = smoothstep(0.28, 0.68, sat) * smoothstep(0.28, 0.78, luma);
			float metallic_edge = smoothstep(0.30, 0.68, luma) * 0.45;
			float metal_mask = clamp(max(max(warm_gold, crystal_gem), metallic_edge), 0.0, 1.0);

			// Keep text plaques crisp & glare-free while still letting gold letters catch subtle specular gleam
			float hi_guard = 1.0 - smoothstep(0.84, 0.98, luma) * 0.72;
			float tilt_wake = max(0.32, smoothstep(0.03, 0.55, length(tilt)));

			// 1. Sweeping diagonal brushed-gold specular sheen responding directly to mouse tilt!
			float diag = fuv.x * 0.72 + fuv.y * 0.68;
			float b1_u = diag - 0.52 + tilt.x * 0.48 - tilt.y * 0.34;
			float b2_u = diag - 0.14 + tilt.x * 0.36 - tilt.y * 0.24;
			float beam1 = exp(-(b1_u * b1_u) * 32.0);
			float beam2 = exp(-(b2_u * b2_u) * 48.0) * 0.55;
			float phase = diag * 1.9 + tilt.x * 1.65 - tilt.y * 1.35 + TIME * 0.10;

			vec3 sheen_col = vec3(1.0, 0.93, 0.74);
			if (finish_tier == 2) {
				sheen_col = mix(vec3(1.0, 0.95, 0.84), mix(vec3(0.76, 0.54, 0.98), rim_color, 0.45), 0.30);
			} else if (finish_tier == 3) {
				sheen_col = mix(vec3(1.0, 0.94, 0.80), mix(vec3(0.78, 0.50, 0.98), holo_spectrum(phase), 0.48), 0.34);
			} else if (finish_tier == 4) {
				sheen_col = mix(vec3(1.0, 0.82, 0.30), vec3(1.0, 0.98, 0.82), beam1);
			}

			vec3 gold_sheen = sheen_col * (beam1 + beam2) * metal_mask * (0.28 + 0.72 * tilt_wake) * 0.44 * foil_strength * hi_guard;

			// 2. Twinkling 4-point diamond micro-sparkles dancing across the carved filigree & Cost crystal!
			float glitter = frame_diamond_glitter(fuv, tilt, aspect_ratio);
			vec3 star_col = mix(vec3(1.0, 0.97, 0.88), mix(rim_color, vec3(0.84, 0.64, 1.0), 0.45), finish_tier >= 3 ? 0.42 : 0.20);
			vec3 sparkle = star_col * glitter * metal_mask * (0.38 + 0.62 * tilt_wake) * 0.88 * foil_strength;

			// 3. Subtle directional rim catch along the outer chamfered metallic border
			float edge_d = min(min(fuv.x, 1.0 - fuv.x), min(fuv.y, 1.0 - fuv.y));
			float outer_bevel = 1.0 - smoothstep(0.004, 0.022, edge_d);
			vec2 edge_raw = fuv - 0.5;
			float edge_len = length(edge_raw);
			vec2 dir_edge = edge_len > 0.0001 ? (edge_raw / edge_len) : vec2(0.0, -1.0);
			vec2 ldir_raw = vec2(-tilt.x, -tilt.y) + vec2(0.35, -0.35);
			float ldir_len = length(ldir_raw);
			vec2 ldir_n = ldir_len > 0.0001 ? (ldir_raw / ldir_len) : vec2(0.7071, -0.7071);
			float edge_catch = clamp(dot(dir_edge, ldir_n) * 0.5 + 0.5, 0.0, 1.0);
			vec3 bevel_glint = mix(vec3(1.0, 0.92, 0.70), rim_color, 0.35) * outer_bevel * edge_catch * tilt_wake * 0.26 * foil_strength;

			vec3 final_col = col + gold_sheen + sparkle + bevel_glint;
			// Soft highlight shoulder above 0.90 so gold never clips to chalky white
			vec3 peak = max(final_col - vec3(0.90), vec3(0.0));
			final_col = min(final_col, vec3(0.90)) + peak / (1.0 + peak * 2.5);

			// Clean anti-aliased edge alpha along tilted 3D slab bounds
			float edge_aa = smoothstep(0.0, 0.004, min(min(fuv.x, 1.0 - fuv.x), min(fuv.y, 1.0 - fuv.y)));
			COLOR = vec4(clamp(final_col, 0.0, 1.0), tex.a * COLOR.a * edge_aa);
		}
	}
}
