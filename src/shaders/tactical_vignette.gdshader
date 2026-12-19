shader_type canvas_item;
// SHIFTWARD — Tactical Slow-Mo (0.25x / Pause) Vignette & Cool-Slate Rim Overlay

uniform float slowmo_amount : hint_range(0.0, 1.0) = 0.0;
uniform float danger_pulse : hint_range(0.0, 1.0) = 0.0;
uniform vec4 slowmo_tint : source_color = vec4(0.11, 0.78, 0.75, 1.0);
uniform vec4 danger_tint : source_color = vec4(0.90, 0.22, 0.27, 1.0);
uniform float reduce_flashing : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float r = length(centered * vec2(1.18, 1.0));
	float vig = smoothstep(0.38, 0.86, r);

	float s_alpha = vig * slowmo_amount * 0.42;
	float d_alpha = vig * danger_pulse * 0.50;
	vec3 col = mix(slowmo_tint.rgb * 0.55, danger_tint.rgb, clamp(danger_pulse * 1.4, 0.0, 1.0));
	float pulse = mix(0.92 + 0.08 * sin(TIME * 4.5), 1.0, reduce_flashing);
	COLOR = vec4(col, clamp((s_alpha + d_alpha) * pulse, 0.0, 0.65));
}
