shader_type canvas_item;
// SHIFTWARD v0.3 — Pure-2D Articulated Voxel Sprite-Stacking Fragment Shader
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
uniform float hit_flash = 0.0;               // 1 = crisp warm white-gold hit flash
uniform float overclock_glow = 0.0;          // 1 = golden Faultline Overclock rim aura
uniform float freeze_tint = 0.0;             // 1 = Cryo frost chill
uniform float firelight_m = 0.0;             // Nearby firelight irradiance (V = m/(1+0.68m))
uniform vec3 hit_flash_color : source_color = vec3(1.0, 0.95, 0.82);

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

	// Scan slices top-down (sz-1 -> 0) with strict constant upper bound (WebGL2 safe!)
	for (int i = 0; i < 28; i++) {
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

	// Subtle vertical slice-edge contrast during 2.15x X-Ray expansion so every floating layer pops!
	float slice_pop = (z_stretch > 1.35 && (hit_z % 2 == 0)) ? 1.06 : 1.0;

	vec3 final_col;
	if (hit_mat < 0.36) {
		// Material 64 (0.25): Self-Lit Emissive Core — bypasses dark shadow!
		final_col = hit_rgb * 1.18;
	} else {
		vec3 amb = mix(vec3(0.42, 0.47, 0.58), vec3(0.32, 0.38, 0.50), cloud_dim);
		vec3 sun_col = mix(vec3(0.84, 0.79, 0.68), vec3(0.28, 0.32, 0.42), cloud_dim);
		float spec = 0.0;
		vec3 rim = vec3(0.0);

		if (hit_mat < 0.62) {
			// Material 128 (0.50): Faceted Crystal / Canopy Glass (high specular + Fresnel rim)
			spec = pow(max(0.0, ndoth), 24.0) * 1.45 * (1.0 - cloud_dim * 0.6);
			rim = vec3(0.58, 0.86, 1.0) * pow(max(0.0, 1.0 - ndotv), 2.2) * 0.42;
		} else if (hit_mat < 0.86) {
			// Material 192 (0.75): Brushed Brass / Steel Metal (crisp warm metallic highlight)
			spec = pow(max(0.0, ndoth), 16.0) * 1.15 * (1.0 - cloud_dim * 0.55);
		}

		// Subtle base ambient occlusion near z=0 for grounded contact depth
		float base_ao = mix(0.84, 1.0, clamp(float(hit_z) / 4.0, 0.0, 1.0));
		final_col = hit_rgb * (amb + sun_col * ndotl) * base_ao * slice_pop
		          + vec3(1.0, 0.95, 0.82) * spec
		          + rim;
	}

	// Dynamic warm honey-gold firelight bounce using V = m / (1 + 0.68 * m)
	if (firelight_m > 0.02 && hit_mat >= 0.36) {
		float v = firelight_m / (1.0 + 0.68 * firelight_m);
		final_col += vec3(0.95, 0.64, 0.20) * v * 0.36;
	}

	// Gameplay Status Tints (Cryo Slow, Overclock Gold Rim, Crisp Hit-Flash)
	if (freeze_tint > 0.01) {
		final_col = mix(final_col, vec3(0.56, 0.86, 1.0), freeze_tint * 0.45);
	}
	if (overclock_glow > 0.01) {
		float rim_f = pow(max(0.0, 1.0 - ndotv), 1.8);
		final_col += vec3(1.0, 0.78, 0.24) * (0.22 + rim_f * 0.68) * overclock_glow;
	}
	if (hit_flash > 0.01) {
		final_col = mix(final_col, hit_flash_color, hit_flash * 0.88);
	}

	COLOR = vec4(clamp(final_col, 0.0, 1.0), 1.0);
}
