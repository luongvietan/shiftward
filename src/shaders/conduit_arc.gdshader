shader_type canvas_item;
// SHIFTWARD — Conduit & Faultline Overclock Energy Arc Shader (GL Compatibility safe)

uniform vec4 arc_color : source_color = vec4(0.18, 0.90, 0.84, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.95, 0.78, 1.0);
uniform float intensity : hint_range(0.2, 4.0) = 1.6;
uniform float scroll_speed : hint_range(0.5, 12.0) = 3.5;
uniform float jaggedness : hint_range(0.0, 0.45) = 0.16;
uniform float overclock_mode : hint_range(0.0, 1.0) = 0.0;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	float t = TIME * scroll_speed * (1.0 + overclock_mode * 1.4);
	float u = UV.x;
	float v = UV.y;

	// Jagged sine + pseudo-noise displacement across beam width
	float wave1 = sin(u * 26.0 - t * 6.5) * 0.5;
	float wave2 = sin(u * 53.0 + t * 11.0) * 0.3;
	float jitter = (hash11(floor(u * 18.0 + t * 3.0)) - 0.5) * 0.5;
	float center = 0.5 + (wave1 + wave2 + jitter) * jaggedness * (0.4 + overclock_mode * 0.8);

	float dist = abs(v - center);
	float core_w = mix(0.10, 0.17, overclock_mode);
	float glow_w = mix(0.36, 0.48, overclock_mode);

	float core = 1.0 - smoothstep(0.0, max(core_w, 0.001), dist);
	float glow = 1.0 - smoothstep(0.0, max(glow_w, 0.001), dist);

	// Pulse traveling along the tether
	float pulse = 0.72 + 0.28 * sin(u * 14.0 - t * 5.0);
	// Soft end caps
	float end_fade = smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.92, 1.0, u));

	vec3 col = mix(arc_color.rgb, core_color.rgb, core) * intensity * pulse;
	float alpha = clamp((glow * 0.75 + core) * end_fade * COLOR.a, 0.0, 1.0);
	COLOR = vec4(col, alpha);
}
