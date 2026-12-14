// Dessus de la table carrée en 3D : bois marqueté, grille hexagonale, secteurs de peuple teintés.
// Angles en degrés, 0° = haut de l'écran (−z), sens horaire. Au plus 4 secteurs : (début, largeur, éclat, actif) et (r, g, b, _).
shader_type spatial;

uniform sampler2D wood : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 sec[4];
uniform vec4 col[4];
uniform float radius = 0.4395;   // demi-côté du dessus en fraction de la toile
uniform float strength = 0.5;
uniform float hex_w = 200.0;     // largeur d'une case (unités de la toile de 2048)
uniform vec2 hover = vec2(0.0);  // point survolé, en unités de la toile (centre de la table en 0,0)
uniform float hover_on = 0.0;

varying vec2 uv_t;
varying vec2 pos_t;

void vertex() {
	uv_t = VERTEX.xz / 2048.0 + vec2(0.5);
	pos_t = VERTEX.xz;
}

// Centre de la case hexagonale (pointes en haut) la plus proche de `q`, en largeurs de case.
vec2 hex_centre(vec2 q) {
	float r = 0.8660254;
	vec2 a = vec2(round(q.x), 2.0 * round(q.y / (2.0 * r)) * r);
	vec2 b = vec2(round(q.x - 0.5) + 0.5, (2.0 * round((q.y / r - 1.0) / 2.0) + 1.0) * r);
	return dot(q - a, q - a) < dot(q - b, q - b) ? a : b;
}

void fragment() {
	vec2 p = uv_t - vec2(0.5);
	float a = mod(degrees(atan(p.x, -p.y)) + 360.0, 360.0);
	float centre = smoothstep(0.08, 0.34, length(p) / 0.5);
	vec3 tint = vec3(1.0);
	vec3 glow = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		if (sec[i].w > 0.5) {
			float t = mod(a - sec[i].x + 360.0, 360.0);
			float edge = step(t, sec[i].y) * smoothstep(0.0, 8.0, t) * (1.0 - smoothstep(sec[i].y - 8.0, sec[i].y, t));
			float inside = edge * centre * step(max(abs(p.x), abs(p.y)), radius);
			tint *= mix(vec3(1.0), col[i].rgb, strength * inside);
			glow += col[i].rgb * sec[i].z * inside;
		}
	}
	// bois : le centre de l'illustration (le soleil de marqueterie), recadré sur le carré du dessus
	vec2 uv_w = vec2(0.5) + (pos_t / 900.0) * 0.30;
	vec3 base = texture(wood, uv_w).rgb * tint;
	// grille : un trait sombre sur le bord de chaque case, la case survolée s'éclaircit
	vec2 q = pos_t / hex_w;
	vec2 c = hex_centre(q);
	vec2 d = abs(q - c);
	float m = max(d.x, d.x * 0.5 + d.y * 0.8660254);
	float line = smoothstep(0.5 - 0.035, 0.5 - 0.01, m);
	base = mix(base, base * 0.45, line * 0.8);
	vec2 hq = hover / hex_w;
	float is_hover = hover_on * step(length(c - hex_centre(hq)), 0.01);
	base += vec3(1.0, 0.9, 0.6) * 0.16 * is_hover * (1.0 - line * 0.6);
	ALBEDO = base;
	ROUGHNESS = 0.55;
	SPECULAR = 0.4;
	EMISSION = glow * 0.5;
}
