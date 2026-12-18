shader_type canvas_item;
// SHIFTWARD — Emissive 2-Frame Hit Flash Shader (Enemy Damage & Tower Drop-Slam)

uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.96, 0.88, 1.0);

void fragment() {
	vec4 base_col = texture(TEXTURE, UV) * COLOR;
	vec3 final_rgb = mix(base_col.rgb, flash_color.rgb, flash_amount);
	COLOR = vec4(final_rgb, base_col.a);
}
