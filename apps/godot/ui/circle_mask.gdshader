// Découpe une image en disque (portrait du héros).
shader_type canvas_item;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float d = length(UV - vec2(0.5));
	COLOR = vec4(c.rgb, c.a * step(d, 0.5));
}
