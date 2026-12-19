shader_type canvas_item;
// SHIFTWARD v0.4 — Pure-2D Articulated Voxel Sprite-Stacking Fragment Shader
// Directly inspired by @BeyondTheBoxCN (VX-92 Kestrel):
// - Zero 3D engine meshes: composites 2D horizontal cross-section pixel slice strips
//   (<name>_albedo.png & <name>_normal.png) top-down with exact yaw rotation!
// - Supports live 2.15x vertical slice expansion (X-Ray Slice Mode & Overclock Surge!).
// - Per-voxel dynamic 3D normal lighting with material-separated shading:
//     Alpha ~ 1.00 (255) = Matte Stone / Foliage (soft Lambertian diffuse)
//     Alpha ~ 0.75 (192) = Brushed Brass / Steel (sharp metallic specular)
//     Alpha ~ 0.50 (128) = Faceted Crystal / Glass (gleaming specular + Fresnel rim)
//     Alpha ~ 0.25 (64)  = Self-Lit Emissive Core (bypasses shadow, glows vividly)
// - Quadratic-spring height bending (wind_bend * h^2) for swaying sakura trees, pines & windsocks!
// - 100% WebGL2 / GL Compatibility safe (compile-time constant loop bound).

uniform sampler2D albedo_strip : filter_nearest, repeat_disable;
uniform sampler2D normal_strip : filter_nearest, repeat_disable;

uniform int slice_sx = 22;
uniform int slice_sy = 22;
uniform int slice_sz = 14;

uniform vec2 quad_size = vec2(44.0, 56.0);
uniform vec2 base_anchor = vec2(22.0, 46.0); // Pixel anchor (z=0 center) inside quad
uniform float yaw = 0.58;                    // Live rotation angle in radians!
uniform float z_stretch = 1.0;               // 1.0 normal, 2.15 X-Ray vertical slice split!
uniform float iso_squash = 0.56;             // 2.5D vertical perspective foreshortening

// Quadratic-spring wind sway (applied proportional to (z / sz)^2!)
uniform vec2 wind_bend = vec2(0.0, 0.0);

// World lighting & gameplay FX states
uniform float cloud_dim = 0.0;               // 0 = sunlit, 1 = inside stepped cloud shadow
uniform float hit_flash = 0.0;               // 0..0.58 readable rim/tinted hit flash
uniform float overclock_glow = 0.0;          // 1 = golden Faultline Overclock rim aura
uniform float freeze_tint = 0.0;             // 1 = Cryo frost chill
uniform float firelight_m = 0.0;             // Nearby firelight irradiance (V = m/(1+0.68m))
uniform float opacity = 1.0;                 // 0..1 translucent death ghosts (<= 0.62)
uniform vec3 hit_flash_color : source_color = vec3(0.96, 0.76, 0.42);
// Hero silhouette rim boost (1.0 for deployed Legends, 0.0 for enemies/props)
uniform float hero_rim_boost = 0.0;
uniform vec3 rim_tint : source_color = vec3(0.95, 0.84, 0.56);

void fragment() {
	vec2 qpx = floor(UV * quad_size) + vec2(0.5);
	float ca = cos(yaw);
	float sa = sin(yaw);
	float fsz = max(1.0, float(slice_sz));
	float fsx = max(1.0, float(slice_sx));
	float fsy = max(1.0, float(slice_sy));
	float total_w = max(1.0, fsx * fsz);

	bool hit = false;
	vec3 hit_rgb = vec3(0.0);
	vec3 hit_nrm = vec3(0.0, 0.0, 1.0);
	float hit_mat = 1.0;
	int hit_z = 0;

	// Scan slices top-down (sz-1 -> 0) with strict constant upper bound (WebGL2 safe, supports up to 34-slice Legends!)
	for (int i = 0; i < 36; i++) {
		int z = slice_sz - 1 - i;
		if (z < 0) {
			break;
		}
		float fz = float(z);
		float h_norm = fz / fsz;
		// Quadratic-spring wind deflection (roots bolted at z=0, canopy/flag bends gracefully!)
		vec2 bend_off = wind_bend * (h_norm * h_norm);

		// Screen offset relative to slice z center
		float rx = qpx.x - base_anchor.x - bend_off.x;
		float ry = (qpx.y - (base_anchor.y - fz * z_stretch) - bend_off.y) / max(iso_squash, 0.01);

		// Inverse yaw rotation into voxel model local XY grid
		float lx = rx * ca + ry * sa + fsx * 0.5;
		float ly = -rx * sa + ry * ca + fsy * 0.5;

		if (lx >= 0.0 && lx < fsx && ly >= 0.0 && ly < fsy) {
			float ix = floor(lx);
			float iy = floor(ly);
			vec2 suv = vec2((fz * fsx + ix + 0.5) / total_w, (iy + 0.5) / fsy);
			vec4 alb = texture(albedo_strip, suv);
			if (alb.a > 0.5) {
				vec4 nrm = texture(normal_strip, suv);
				hit = true;
				hit_rgb = alb.rgb;
				hit_nrm = nrm.rgb * 2.0 - 1.0;
				hit_mat = nrm.a;
				hit_z = z;
				break;
			}
		}
	}

	if (!hit) {
		discard;
	}

	// Rotate local 3D voxel normal by entity yaw so highlights glide naturally as turrets turn!
	vec3 n_raw = vec3(
		hit_nrm.x * ca - hit_nrm.y * sa,
		hit_nrm.x * sa + hit_nrm.y * ca,
		hit_nrm.z
	);
	float n_len = length(n_raw);
	vec3 n_rot = n_len > 0.0001 ? (n_raw / n_len) : vec3(0.0, 0.0, 1.0);

	// Warm highland sunlight from upper-left-front + cool alpine sky ambient
	vec3 sun_dir = normalize(vec3(-0.52, -0.44, 0.73));
	vec3 view_dir = normalize(vec3(0.0, 0.56, 0.83));
	vec3 half_v = normalize(sun_dir + view_dir);

	float ndotl = max(0.0, dot(n_rot, sun_dir));
	float ndoth = max(0.0, dot(n_rot, half_v));
	float ndotv = max(0.0, dot(n_rot, view_dir));

	// Stepped depth darkening & alternating slice contrast in X-Ray mode (>1.2x) so stacked
	// units and Vanguards stay crisp and separated instead of smearing white!
	float h_norm = clamp(float(hit_z) / max(1.0, fsz - 1.0), 0.0, 1.0);
	float slice_pop = 1.0;
	if (z_stretch > 1.2) {
		float depth_grad = mix(0.76, 0.98, h_norm);
		float stripe = (hit_z % 2 == 0) ? 0.80 : 0.98;
		slice_pop = depth_grad * stripe;
	}

	vec3 final_col;
	if (hit_mat < 0.36) {
		// Material 64 (0.25): Self-Lit Emissive Core — bypasses dark shadow without blowing out white!
		float emissive_gain = z_stretch > 1.2 ? 0.96 : 1.08;
		final_col = hit_rgb * emissive_gain * (z_stretch > 1.2 ? mix(0.84, 1.0, h_norm) : 1.0);
	} else {
		vec3 amb = mix(vec3(0.36, 0.41, 0.56), vec3(0.26, 0.31, 0.46), cloud_dim);
		vec3 sun_col = mix(vec3(0.92, 0.84, 0.70), vec3(0.30, 0.33, 0.45), cloud_dim);
		float spec = 0.0;
		vec3 rim = vec3(0.0);

		if (hit_mat < 0.62) {
			// Material 128 (0.50): Faceted Crystal / Canopy Glass (high specular + Fresnel rim)
			spec = pow(max(0.0, ndoth), 24.0) * 1.45 * (1.0 - cloud_dim * 0.6);
			rim = vec3(0.68, 0.78, 1.0) * pow(max(0.0, 1.0 - ndotv), 2.2) * 0.42;
		} else if (hit_mat < 0.86) {
			// Material 192 (0.75): Brushed Brass / Steel Metal (crisp warm metallic highlight)
			spec = pow(max(0.0, ndoth), 16.0) * 1.18 * (1.0 - cloud_dim * 0.55);
		}

		// Grounded contact ambient occlusion near z=0 so units anchor physically to obsidian slabs
		float base_ao = mix(0.70, 1.0, clamp(float(hit_z) / 4.5, 0.0, 1.0));
		final_col = hit_rgb * (amb + sun_col * ndotl) * base_ao * slice_pop
		          + vec3(1.0, 0.94, 0.80) * spec
		          + rim;
	}

	// Dynamic warm amber brazier & Core firelight bounce using V = m / (1 + 0.68 * m)
	if (firelight_m > 0.02 && hit_mat >= 0.36) {
		float v = firelight_m / (1.0 + 0.68 * firelight_m);
		final_col += vec3(0.98, 0.66, 0.22) * v * 0.34;
	}

	// Crisp upper-rim hero silhouette highlight + subtle lower-grazing ink contrast so Legends read sharply
	if (hero_rim_boost > 0.01) {
		float grazing = clamp(1.0 - ndotv, 0.0, 1.0);
		float hero_fresnel = pow(max(0.0001, grazing), 2.2);
		float upper_mask = smoothstep(0.22, 0.88, h_norm);
		float lower_edge = (1.0 - upper_mask) * smoothstep(0.55, 0.92, grazing) * step(0.36, hit_mat);
		final_col *= mix(1.0, 0.78, lower_edge * min(hero_rim_boost, 1.0));
		final_col += rim_tint * (hero_fresnel * upper_mask * hero_rim_boost * 0.34);
	}

	// Gameplay Status Tints (Cryo Slow, Overclock Gold Rim, Crisp Hit-Flash)
	if (freeze_tint > 0.01) {
		final_col = mix(final_col, vec3(0.56, 0.86, 1.0), freeze_tint * 0.45);
	}
	if (overclock_glow > 0.01) {
		float rim_f = pow(max(0.0, 1.0 - ndotv), 2.0);
		final_col += vec3(0.98, 0.72, 0.20) * (0.05 + rim_f * 0.28) * overclock_glow;
	}
	if (hit_flash > 0.01) {
		// Readable rim/tinted hit-flash: cap intensity <= 0.58 and modulate interior mix by lit
		// luminance so underlying 3D normal shading & enemy silhouettes stay crisp (zero white blob).
		float f_cap = clamp(hit_flash, 0.0, 0.58);
		float rim_f = pow(max(0.0001, 1.0 - ndotv), 1.65);
		float luma = dot(final_col, vec3(0.299, 0.587, 0.114));
		vec3 shaded_tint = hit_flash_color * mix(0.55, 1.10, clamp(luma * 1.15, 0.0, 1.0));
		final_col = mix(final_col, shaded_tint, f_cap * 0.52);
		final_col += hit_flash_color * rim_f * f_cap * 0.44;
	}

	COLOR = vec4(clamp(final_col, 0.0, 1.0), clamp(opacity, 0.0, 1.0));
}
