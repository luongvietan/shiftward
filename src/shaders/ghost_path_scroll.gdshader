shader_type canvas_item;
// SHIFTWARD — Live BFS Ghost Path Scrolling Chevron Shader

uniform vec4 path_color : source_color = vec4(0.18, 0.90, 0.84, 0.92);
uniform float scroll_speed : hint_range(0.5, 8.0) = 2.8;
uniform float chevron_density : hint_range(2.0, 24.0) = 9.0;
uniform float is_danger : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float v = abs(UV.y - 0.5) * 2.0; // 0 at center, 1 at edge
	float phase = fract(UV.x * chevron_density - TIME * scroll_speed - v * 0.38);
	float chevron = smoothstep(0.12, 0.25, phase) * (1.0 - smoothstep(0.52, 0.68, phase));
	float ribbon_alpha = 1.0 - smoothstep(0.25, 1.0, v);
	vec3 col = mix(path_color.rgb, vec3(0.95, 0.24, 0.29), is_danger);
	float pulse = 0.85 + 0.15 * sin(TIME * 6.0);
	float alpha = (0.20 + chevron * 0.80) * ribbon_alpha * path_color.a * COLOR.a * pulse;
	COLOR = vec4(col * (1.0 + chevron * 0.35), clamp(alpha, 0.0, 1.0));
}
