shader_type canvas_item;
// SHIFTWARD — Obsidian Slab Heat Crack & Molten Vein Shader (Heated / Overheated Axis feedback)

uniform float heat_level : hint_range(0.0, 2.0) = 0.0; // 0 = cool, 1 = heated, 2 = overheated
uniform vec4 ember_color : source_color = vec4(1.0, 0.45, 0.12, 1.0);
uniform vec4 hot_color : source_color = vec4(1.0, 0.86, 0.42, 1.0);
uniform float pulse_speed : hint_range(0.5, 8.0) = 3.2;
uniform float reduce_flashing : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec4 base_col = texture(TEXTURE, UV) * COLOR;
	if (heat_level <= 0.01) {
		COLOR = base_col;
	} else {
		vec2 g = UV * 7.0;
		vec2 cell = floor(g);
		float n = hash21(cell);
		float vein = abs(sin((UV.x * 16.0 + UV.y * 12.0) + n * 6.28));
		float crack = (1.0 - smoothstep(0.0, 0.14, vein)) * step(0.32, n);
		float edge_glow = smoothstep(0.55, 0.95, max(abs(UV.x - 0.5) * 2.0, abs(UV.y - 0.5) * 2.0));
		float pulse = mix(0.72 + 0.28 * sin(TIME * pulse_speed * heat_level), 0.85, reduce_flashing);
		float strength = clamp(heat_level * 0.5, 0.0, 1.0);
		vec3 molten = mix(ember_color.rgb, hot_color.rgb, clamp((heat_level - 1.0) + crack * 0.6, 0.0, 1.0));
		vec3 final_rgb = mix(base_col.rgb, molten * (1.1 + 0.3 * pulse), clamp((crack * 0.75 + edge_glow * 0.45) * strength * pulse, 0.0, 0.85));
		COLOR = vec4(final_rgb, base_col.a);
	}
}
