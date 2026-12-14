// Dessus de la table carrée en 3D : bois marqueté, grille hexagonale, secteurs de peuple teintés.
// Angles en degrés, 0° = haut de l'écran (−z), sens horaire. Au plus 4 secteurs : (début, largeur, éclat, 0 = inactif sinon 1 + rangée de tuiles du peuple) et (r, g, b, _).
// Les cases d'un secteur reçoivent la tuile de leur peuple (planche `tiles` : 4 colonnes = base, variante 1, variante 2, rare ; une rangée par peuple).
shader_type spatial;

uniform sampler2D wood : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D tiles : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float tile_rows = 6.0;
uniform float use_tiles = 0.0;
uniform float hole = 0.072;      // rayon du centre sans tuile, en fraction de la toile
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
	// tuile du peuple : chaque case dont le centre est dans un secteur reçoit sa tuile (variante tirée de la case)
	vec2 cq = pos_t / hex_w;
	vec2 cc = hex_centre(cq);
	vec2 cp = cc * hex_w / 2048.0;
	float ca = mod(degrees(atan(cp.x, -cp.y)) + 360.0, 360.0);
	float on_table = step(max(abs(cp.x), abs(cp.y)), radius) * step(hole, length(cp));
	vec3 tile = vec3(0.0);
	float tile_w = 0.0;
	vec3 tile_tint = vec3(1.0);
	for (int i = 0; i < 4; i++) {
		if (sec[i].w > 0.5) {
			float t = mod(ca - sec[i].x + 360.0, 360.0);
			if (t < sec[i].y && on_table > 0.5 && use_tiles > 0.5) {
				float h = fract(sin(dot(cc, vec2(12.9898, 78.233))) * 43758.5453);
				float col_i = h < 0.58 ? 0.0 : (h < 0.78 ? 1.0 : (h < 0.94 ? 2.0 : 3.0));
				vec2 u = clamp(vec2(0.5) + (cq - cc) / 1.16, 0.0, 1.0);
				u = 0.02 + 0.96 * u;
				vec2 auv = vec2((col_i + u.x) / 4.0, (sec[i].w - 1.0 + u.y) / tile_rows);
				tile = texture(tiles, auv).rgb;
				tile_w = 1.0;
				tile_tint = mix(vec3(1.0), col[i].rgb, 0.18);
			}
		}
	}
	// bois : le centre de l'illustration (le soleil de marqueterie), recadré sur le carré du dessus
	vec2 uv_w = vec2(0.5) + (pos_t / 900.0) * 0.30;
	vec3 base = mix(texture(wood, uv_w).rgb * tint, tile * tile_tint, tile_w);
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
