shader_type canvas_item;

// Tints the edges of the screen and leaves the middle clear.
uniform vec4 tint : source_color = vec4(0.8, 0.03, 0.03, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float edge = smoothstep(0.25, 0.8, length(UV - vec2(0.5)));
	COLOR = vec4(tint.rgb, edge * intensity * tint.a);
}
