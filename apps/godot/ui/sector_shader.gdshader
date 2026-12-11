// Secteur d'un peuple sur la table ronde : part angulaire d'un disque, texture ou teinte, multipliée sur le bois.
// Hors du secteur le résultat est blanc (la multiplication ne change rien).
shader_type canvas_item;
render_mode blend_mul;

uniform float angle_start = 0.0;    // degrés, 0° = haut, sens horaire
uniform float angle_width = 120.0;
uniform float radius = 0.4395;      // rayon du dessus (900 / 2048) en fraction de la toile
uniform vec4 tint : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform sampler2D zone_tex : source_color, filter_linear;
uniform bool use_tex = false;
uniform float strength = 0.5;

void fragment() {
	vec2 p = UV - vec2(0.5);
	float a = degrees(atan(p.x, -p.y));
	a = mod(a + 360.0, 360.0);
	// bords adoucis sur 8° et centre effacé (de 8 % à 34 % du rayon), comme le masque du web
	float t = mod(a - angle_start + 360.0, 360.0);
	float edge = step(t, angle_width) * smoothstep(0.0, 8.0, t) * (1.0 - smoothstep(angle_width - 8.0, angle_width, t));
	float centre = smoothstep(0.08, 0.34, length(p) / 0.5);
	float inside = edge * centre * step(length(p), radius);
	vec3 col = use_tex ? texture(zone_tex, UV).rgb : tint.rgb;
	vec3 mixed = mix(vec3(1.0), col, strength * inside);
	COLOR = vec4(mixed, 1.0);
}
