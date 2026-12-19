shader_type canvas_item;
// SHIFTWARD — Dual-Cast Card Fake-3D Hover Tilt & Tectonic Foil Sheen Shader

uniform float tilt_x : hint_range(-1.0, 1.0) = 0.0;
uniform float tilt_y : hint_range(-1.0, 1.0) = 0.0;
uniform float hover_amount : hint_range(0.0, 1.0) = 0.0;
uniform float shift_mode : hint_range(0.0, 1.0) = 0.0; // 0 = Amber Build, 1 = Teal Shift

void fragment() {
	vec4 base_col = texture(TEXTURE, UV) * COLOR;
	// Subtle specular diagonal sheen band driven by cursor tilt
	float diag = UV.x * 0.72 + UV.y * 0.55 - 0.55 + tilt_x * 0.28 + tilt_y * 0.18;
	float sheen = exp(-diag * diag * 38.0) * hover_amount * 0.32;
	vec3 tint = mix(vec3(1.0, 0.65, 0.20), vec3(0.18, 0.92, 0.86), shift_mode);

	// Rim glow along border when hovered or shifted
	float edge_x = min(UV.x, 1.0 - UV.x);
	float edge_y = min(UV.y, 1.0 - UV.y);
	float rim = (1.0 - smoothstep(0.0, 0.055, min(edge_x, edge_y))) * max(hover_amount * 0.65, shift_mode * 0.75);

	vec3 out_rgb = base_col.rgb + tint * (sheen + rim * 0.55);
	COLOR = vec4(out_rgb, base_col.a);
}
