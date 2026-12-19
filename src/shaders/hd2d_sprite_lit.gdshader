shader_type canvas_item;
// SHIFTWARD — HD-2D Normal-Mapped Pixel Art Sprite Shader (Triangle Strategy × The Last Spell × Vespera)
// Renders Nano Banana 3 high-detail pixel sprites inside VoxelStackNode with:
// - Horizontal flip_x mirroring (with tangent-space normal X flip so key light stays world-locked!)
// - Quadratic-spring wind sway for banners & perimeter gothic foliage (roots pinned at UV.y = 1.0)
// - Cool moonlit upper-left key light + deep indigo ambient + grounded base AO
// - Warm corner-brazier & explosion firelight bounce (V = m / (1 + 0.68 * m))
// - Cloud shadow dimming, Cryo frost sheen, Overclock violet-gold rim, element hit-flash & opacity
// 100% WebGL2 / GL Compatibility safe.

uniform sampler2D albedo_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_tex : filter_linear_mipmap, repeat_disable;
uniform float has_normal = 1.0;

uniform float flip_x = 0.0;
uniform vec2 wind_bend = vec2(0.0, 0.0);
uniform float idle_breathe = 0.0;
uniform float cloud_dim = 0.0;
uniform float firelight_m = 0.0;
uniform float overclock_glow = 0.0;
uniform float freeze_tint = 0.0;
uniform float hit_flash = 0.0;
uniform vec3 hit_flash_color = vec3(0.96, 0.76, 0.42);
uniform float opacity = 1.0;
uniform float hero_rim_boost = 0.0;
uniform vec3 rim_tint = vec3(0.95, 0.84, 0.56);

void fragment() {
	vec2 uv = UV;
	// Quadratic-spring wind sway & feet-locked upper-body breathing (boots stay 100% anchored at UV.y = 1.0!)
	float h_norm = clamp(1.0 - uv.y, 0.0, 1.0);
	float upper_mask = smoothstep(0.18, 0.84, h_norm);
	uv.x -= wind_bend.x * (h_norm * h_norm) * 0.016;
	if (abs(idle_breathe) > 0.0001) {
		uv.y += idle_breathe * upper_mask * 0.011;
		uv.x = 0.5 + (uv.x - 0.5) * (1.0 - idle_breathe * upper_mask * 0.012);
	}
	if (flip_x > 0.5) {
		uv.x = 1.0 - uv.x;
	}
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		discard;
	}

	vec4 alb = texture(albedo_tex, uv);
	if (alb.a < 0.06) {
		discard;
	}
	float clean_a = smoothstep(0.06, 0.22, alb.a);

	vec3 N = vec3(0.0, 0.0, 1.0);
	if (has_normal > 0.5) {
		vec3 raw_n = texture(normal_tex, uv).rgb * 2.0 - 1.0;
		if (flip_x > 0.5) {
			raw_n.x = -raw_n.x;
		}
		N = normalize(vec3(raw_n.xy * 1.15, max(raw_n.z, 0.25)));
	}

	// Preserve razor-sharp dark pixel ink outlines (low luminance stays crisp!)
	float luma = dot(alb.rgb, vec3(0.299, 0.587, 0.114));
	float ink_keep = smoothstep(0.06, 0.20, luma);

	// HD-2D Tactical Lighting: cool moonlit upper-left key + subtle warm antique-gold bounce
	vec3 key_dir = normalize(vec3(-0.56, 0.62, 0.62));
	float ndl = clamp(dot(N, key_dir) * 0.5 + 0.5, 0.0, 1.0);
	vec3 shadow_col = vec3(0.76, 0.81, 0.96);
	vec3 lit_col = vec3(1.10, 1.07, 1.03);
	vec3 light_term = mix(shadow_col, lit_col, smoothstep(0.18, 0.88, ndl));

	// Grounded base AO where boots/plinth meet the obsidian slab
	float base_ao = mix(0.84, 1.0, smoothstep(1.0, 0.72, UV.y));
	vec3 col = alb.rgb * mix(vec3(1.0), light_term * base_ao, ink_keep);

	// Stepped Cloud Shadow Cooling (keeps units grounded in the living valley!)
	vec3 cloud_tint = vec3(0.74, 0.78, 0.90);
	col *= mix(vec3(1.0), cloud_tint, clamp(cloud_dim, 0.0, 1.0) * 0.82);

	// Warm Corner-Brazier & Combat Firelight Bounce (V = m / (1 + 0.68 * m))
	if (firelight_m > 0.01) {
		float v = firelight_m / (1.0 + 0.68 * firelight_m);
		float warm_side = clamp(dot(N, normalize(vec3(0.35, -0.45, 0.80))) * 0.5 + 0.5, 0.0, 1.0);
		col += vec3(0.98, 0.64, 0.24) * v * (0.20 + 0.24 * warm_side) * ink_keep;
	}

	// Crisp Silhouette Edge Rim for Legends, Stealth Enemies & Overclocked Units (reads cleanly at 720p & 1080p!)
	float edge_rim = clamp(1.0 - max(N.z, 0.0), 0.0, 1.0);
	if (hero_rim_boost > 0.01) {
		col += rim_tint * (0.04 + 0.30 * edge_rim) * hero_rim_boost * ink_keep;
	}
	if (overclock_glow > 0.01) {
		vec3 oc_col = mix(vec3(0.71, 0.51, 1.0), vec3(1.0, 0.83, 0.47), clamp(h_norm, 0.0, 1.0));
		col += oc_col * (0.14 + 0.52 * edge_rim) * clamp(overclock_glow, 0.0, 1.0) * ink_keep;
	}

	// Cryo Slow / Freeze Crystalline Frost Sheen
	if (freeze_tint > 0.01) {
		col = mix(col, vec3(0.56, 0.88, 1.0), clamp(freeze_tint, 0.0, 1.0) * 0.36 * ink_keep);
	}

	// Element-Tinted Hit Flash (strictly capped <= 0.58 for WCAG 2.3.1 safety)
	if (hit_flash > 0.005) {
		col = mix(col, hit_flash_color, clamp(hit_flash, 0.0, 0.58) * (0.35 + 0.65 * ink_keep));
	}

	// Do NOT multiply by COLOR.a here: Godot pre-multiplies unflipped draw_polygon TEXTURE alpha into COLOR.a,
	// which would erase non-symmetric silhouettes whenever flip_x == 1.0!
	COLOR = vec4(clamp(col, 0.0, 1.0), clean_a * clamp(opacity, 0.0, 1.0));
}
